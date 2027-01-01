#!/usr/bin/env python3
"""Read the file table of an exported Godot pack and assert on its contents.

An export can finish with exit code 0 and still ship a game that has no duel
engine in it: the `.gdextension` file can be dropped by the export filter, in
which case Godot leaves its line out of `.godot/extension_list.cfg` and the
runtime never even tries to load the library. Nothing in the engine's own
output fails in that case. This script is the check that does.

It understands a standalone `.pck` and an executable with an embedded pack
(`binary_format/embed_pck=true`, which is what this project's preset uses), and
reads the table with the same layout the engine uses in
core/io/file_access_pack.cpp at the 4.8-stable tag.

Usage:
    python3 tools/inspect_export_pck.py \
        --pack build/windows/OverTheNexusDemo.exe \
        --require-extension addons/ocgduel/ocgduel.gdextension \
        --forbid-glob '*.dll' --forbid-glob 'ocg/*' --list

Exit codes: 0 all checks passed, 1 a check failed, 2 the pack could not be read.
"""

from __future__ import annotations

import argparse
import fnmatch
import struct
import sys

PACK_HEADER_MAGIC = 0x43504447  # "GDPC", little endian
PACK_DIR_ENCRYPTED = 1 << 0
PACK_REL_FILEBASE = 1 << 1
PACK_FILE_ENCRYPTED = 1 << 1
PACK_FILE_REMOVAL = 1 << 2
EXTENSION_LIST = ".godot/extension_list.cfg"


class PackError(Exception):
    pass


def _u32(f) -> int:
    data = f.read(4)
    if len(data) != 4:
        raise PackError("truncated header")
    return struct.unpack("<I", data)[0]


def _u64(f) -> int:
    data = f.read(8)
    if len(data) != 8:
        raise PackError("truncated header")
    return struct.unpack("<Q", data)[0]


def _pe_pck_section_offset(f) -> int | None:
    """Offset of the embedded pack on Windows, or None.

    Windows embeds the pack in a PE section named `pck` rather than appending
    it, and OS_Windows::get_embedded_pck_offset reads that section's
    PointerToRawData. Same field order as the engine's reader.
    """
    f.seek(0x3C)
    raw = f.read(4)
    if len(raw) != 4:
        return None
    pe_pos = struct.unpack("<I", raw)[0]
    f.seek(pe_pos)
    if struct.unpack("<I", f.read(4))[0] != 0x00004550:  # "PE\0\0"
        return None

    header_pos = pe_pos + 4
    f.seek(header_pos + 2)
    num_sections = struct.unpack("<H", f.read(2))[0]
    f.seek(header_pos + 16)
    optional_header_size = struct.unpack("<H", f.read(2))[0]
    section_table = header_pos + 20 + optional_header_size

    for index in range(num_sections):
        position = section_table + index * 40
        f.seek(position)
        if f.read(8).rstrip(b"\x00") == b"pck":
            f.seek(position + 20)  # PointerToRawData
            return struct.unpack("<I", f.read(4))[0]
    return None


def _find_pack_start(f, path: str) -> int:
    f.seek(0, 2)
    size = f.tell()
    if size < 16:
        raise PackError(f"{path} is too small to hold a pack")

    # Windows: the pack lives in a PE section, and the section may not start on
    # the magic, so the engine scans a few bytes for it.
    pe_offset = _pe_pck_section_offset(f)
    if pe_offset:
        for delta in range(8):
            f.seek(pe_offset + delta)
            if _u32(f) == PACK_HEADER_MAGIC:
                return pe_offset + delta
        raise PackError(
            f"the PE section 'pck' at {pe_offset} does not start with a pack header"
        )

    f.seek(size - 4)
    if _u32(f) == PACK_HEADER_MAGIC:
        f.seek(size - 12)
        embedded_size = _u64(f)
        start = size - 12 - embedded_size
        if start < 0:
            raise PackError(f"embedded pack size {embedded_size} is larger than {path}")
        f.seek(start)
        if _u32(f) != PACK_HEADER_MAGIC:
            raise PackError("the embedded pack trailer points at no pack header")
        return start

    f.seek(0)
    if _u32(f) == PACK_HEADER_MAGIC:
        return 0

    raise PackError(
        "no pack found: not a .pck, no 'pck' PE section and no embedded pack "
        "trailer. If the preset has binary_format/embed_pck=false, point --pack "
        "at the .pck."
    )


def read_pack(path: str) -> tuple[dict[str, tuple[int, int, int]], int, int]:
    with open(path, "rb") as f:
        start = _find_pack_start(f, path)
        f.seek(start + 4)
        version = _u32(f)
        _major = _u32(f)
        _minor = _u32(f)
        _patch = _u32(f)
        flags = _u32(f)
        file_base = _u64(f)

        if version not in (2, 3, 4):
            raise PackError(f"unsupported pack format version {version}")
        if flags & PACK_DIR_ENCRYPTED:
            raise PackError(
                "the pack directory is encrypted; this check cannot read it "
                "(turn off encrypt_pck or verify the build by hand)"
            )

        if version in (3, 4):
            dir_offset = _u64(f) + start
            f.seek(dir_offset)
            base = start + file_base
        else:
            f.seek(start + 4 + 20 + 8 + 64)
            base = start + file_base if flags & PACK_REL_FILEBASE else file_base

        count = _u32(f)
        entries: dict[str, tuple[int, int, int]] = {}
        for _ in range(count):
            path_len = _u32(f)
            raw = f.read(path_len)
            if len(raw) != path_len:
                raise PackError("truncated file table")
            name = raw.rstrip(b"\x00").decode("utf-8", "replace")
            offset = _u64(f)
            size = _u64(f)
            f.read(16)  # md5
            file_flags = _u32(f)
            if file_flags & PACK_FILE_REMOVAL:
                entries.pop(name, None)
                continue
            if file_flags & PACK_FILE_ENCRYPTED:
                raise PackError(f"{name} is encrypted; this check cannot read it")
            entries[name] = (base + offset, size, file_flags)

        return entries, version, count


def read_entry(path: str, entry: tuple[int, int, int]) -> bytes:
    offset, size, _flags = entry
    with open(path, "rb") as f:
        f.seek(offset)
        data = f.read(size)
    if len(data) != size:
        raise PackError(f"file at {offset} claims {size} bytes and is truncated")
    return data


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--pack", required=True, help="exported .exe or .pck")
    parser.add_argument(
        "--require-extension",
        action="append",
        default=[],
        metavar="RES_PATH",
        help=(
            "require this .gdextension path (res://addons/... form) in the pack "
            "AND in the exported .godot/extension_list.cfg the runtime reads"
        ),
    )
    parser.add_argument(
        "--require-file", action="append", default=[], metavar="PATH_IN_PACK"
    )
    parser.add_argument(
        "--forbid-glob",
        action="append",
        default=[],
        metavar="GLOB",
        help="fail if any packed path matches this shell glob, e.g. '*.dll' or 'ocg/*'",
    )
    parser.add_argument("--list", action="store_true", help="print every packed path")
    args = parser.parse_args()

    try:
        entries, version, count = read_pack(args.pack)
    except (PackError, OSError) as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 2

    print(f"pack: {args.pack}")
    print(f"format: v{version}, {count} entries, {len(entries)} files after removals")

    failures: list[str] = []

    if args.list:
        for name in sorted(entries):
            print(f"  {entries[name][1]:>10}  {name}")

    for required in args.require_file:
        if required not in entries:
            failures.append(f"required file is not in the pack: {required}")

    extension_lines: list[str] = []
    if args.require_extension:
        if EXTENSION_LIST not in entries:
            failures.append(
                f"{EXTENSION_LIST} is not in the pack, so the runtime will load "
                "no GDExtension at all"
            )
        else:
            text = read_entry(args.pack, entries[EXTENSION_LIST]).decode(
                "utf-8", "replace"
            )
            extension_lines = [line.strip() for line in text.splitlines() if line.strip()]
            print(f"{EXTENSION_LIST}: {extension_lines or '(empty)'}")
        for res_path in args.require_extension:
            packed = res_path[6:] if res_path.startswith("res://") else res_path
            if packed not in entries:
                failures.append(f"required .gdextension is not in the pack: {packed}")
            listed = {line[6:] if line.startswith("res://") else line
                      for line in extension_lines}
            if packed not in listed:
                failures.append(
                    f"{res_path} is not in the exported extension list, so the "
                    "runtime will not try to load it"
                )

    for pattern in args.forbid_glob:
        matches = [name for name in entries if fnmatch.fnmatch(name, pattern)]
        if matches:
            shown = ", ".join(sorted(matches)[:5])
            more = "" if len(matches) <= 5 else f" (+{len(matches) - 5} more)"
            failures.append(
                f"{len(matches)} packed path(s) match forbidden pattern "
                f"{pattern!r}: {shown}{more}"
            )

    if failures:
        for failure in failures:
            print(f"FAIL: {failure}", file=sys.stderr)
        return 1

    print("OK: every pack check passed")
    return 0


if __name__ == "__main__":
    sys.exit(main())
