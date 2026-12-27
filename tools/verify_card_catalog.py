#!/usr/bin/env python3
"""Verify curated card identities against the legacy pool, CDB export, and pinned Lua scripts."""
from __future__ import annotations

import argparse
import hashlib
import json
import struct
import sys
from pathlib import Path
from typing import Any

RECORD_FORMAT = "<IIIIIQiiIIIH"
RECORD_SIZE = struct.calcsize(RECORD_FORMAT)


def git_blob_sha1(content: bytes) -> str:
    header = f"blob {len(content)}\0".encode("ascii")
    return hashlib.sha1(header + content).hexdigest()


def load_card_codes(cards_bin_path: Path) -> set[int]:
    data = cards_bin_path.read_bytes()
    if len(data) < 8 or data[:4] != b"OCGD":
        raise ValueError("card binary has an invalid OCGD header")
    count = struct.unpack_from("<I", data, 4)[0]
    expected_size = 8 + count * RECORD_SIZE
    if count == 0 or len(data) != expected_size:
        raise ValueError(f"card binary length mismatch: count={count}, expected={expected_size}, actual={len(data)}")
    codes: set[int] = set()
    for index in range(count):
        code = struct.unpack_from("<I", data, 8 + index * RECORD_SIZE)[0]
        if code == 0 or code in codes:
            raise ValueError(f"card binary contains invalid or duplicate passcode at record {index}: {code}")
        codes.add(code)
    return codes


def validate_catalog(
    manifest_path: Path,
    legacy_pool_path: Path,
    cards_bin_path: Path,
    scripts_dir: Path,
    cdb_path: Path | None = None,
    strict_legacy_pool: bool = False,
    strict_legacy_scripts: bool = False,
) -> list[str]:
    errors: list[str] = []
    manifest: Any = json.loads(manifest_path.read_text(encoding="utf-8"))
    legacy: Any = json.loads(legacy_pool_path.read_text(encoding="utf-8"))
    if not isinstance(manifest, dict) or manifest.get("format_version") != 1:
        return ["card manifest root/format_version is invalid"]
    if not isinstance(legacy, list):
        return ["legacy card pool root must be an array"]
    if cdb_path is not None:
        source_projects = manifest.get("source_projects", {})
        database = source_projects.get("database", {}) if isinstance(source_projects, dict) else {}
        expected_cdb_sha = database.get("database_blob_sha") if isinstance(database, dict) else None
        try:
            actual_cdb_sha = git_blob_sha1(cdb_path.read_bytes())
        except OSError as exc:
            errors.append(f"cannot read pinned BabelCDB file: {exc}")
        else:
            if not isinstance(expected_cdb_sha, str) or actual_cdb_sha != expected_cdb_sha:
                errors.append(f"BabelCDB Git blob SHA mismatch: expected={expected_cdb_sha}, actual={actual_cdb_sha}")

    legacy_by_id: dict[str, dict[str, Any]] = {}
    for index, entry in enumerate(legacy):
        if not isinstance(entry, dict):
            errors.append(f"legacy pool entry {index} is not an object")
            continue
        card_id = str(entry.get("id", ""))
        if not card_id.isdigit() or card_id in legacy_by_id:
            errors.append(f"legacy pool entry {index} has invalid/duplicate ID {card_id!r}")
            continue
        legacy_by_id[card_id] = entry

    try:
        cdb_codes = load_card_codes(cards_bin_path)
    except (OSError, ValueError, struct.error) as exc:
        return errors + [f"cannot read CDB card export: {exc}"]

    legacy_script_ids = [
        str(entry["id"]) for entry in legacy
        if isinstance(entry, dict) and entry.get("has_script") is True
    ]
    legacy_scripts_missing: list[str] = []
    for card_id in legacy_script_ids:
        candidates = (
            scripts_dir / "official" / f"c{card_id}.lua",
            scripts_dir / "pre-errata" / f"c{card_id}.lua",
        )
        if not any(path.is_file() for path in candidates):
            legacy_scripts_missing.append(card_id)
    legacy_scripts_found = len(legacy_script_ids) - len(legacy_scripts_missing)
    print(
        f"Legacy CardScripts coverage: {legacy_scripts_found}/{len(legacy_script_ids)} "
        f"scripted cards ({len(legacy_scripts_missing)} missing)."
    )
    if legacy_scripts_missing:
        print("First missing legacy script IDs: " + ", ".join(legacy_scripts_missing[:30]))
        if strict_legacy_scripts:
            errors.append(
                f"{len(legacy_scripts_missing)} legacy cards marked has_script=true have no matching official/pre-errata Lua file"
            )

    legacy_missing_in_cdb = sorted(
        card_id for card_id in legacy_by_id if int(card_id) not in cdb_codes
    )
    legacy_found_in_cdb = len(legacy_by_id) - len(legacy_missing_in_cdb)
    print(
        f"Legacy pool BabelCDB coverage: {legacy_found_in_cdb}/{len(legacy_by_id)} "
        f"passcodes ({len(legacy_missing_in_cdb)} missing)."
    )
    if legacy_missing_in_cdb:
        print("First missing legacy passcodes: " + ", ".join(legacy_missing_in_cdb[:30]))
        if strict_legacy_pool:
            errors.append(
                f"{len(legacy_missing_in_cdb)} legacy passcodes do not resolve in the pinned BabelCDB export"
            )

    cards = manifest.get("cards")
    if not isinstance(cards, list) or not cards:
        return errors + ["card manifest cards must be a non-empty array"]
    seen: set[str] = set()
    for index, entry in enumerate(cards):
        if not isinstance(entry, dict):
            errors.append(f"manifest card {index} is not an object")
            continue
        card_id = str(entry.get("id", ""))
        name = str(entry.get("name", "")).strip()
        zone = entry.get("zone")
        if not card_id.isdigit() or len(card_id) > 9:
            errors.append(f"manifest card {index} has invalid passcode {card_id!r}")
            continue
        if card_id in seen:
            errors.append(f"manifest contains duplicate passcode {card_id}")
            continue
        seen.add(card_id)
        if not name:
            errors.append(f"{card_id}: name is required")
        if zone not in {"main", "extra"}:
            errors.append(f"{card_id}: zone must be main or extra")
        legacy_entry = legacy_by_id.get(card_id)
        if legacy_entry is None:
            errors.append(f"{card_id}: passcode is absent from the legacy card pool")
        elif str(legacy_entry.get("name", "")).strip() != name:
            errors.append(f"{card_id}: manifest name does not match legacy pool ({legacy_entry.get('name')!r})")
        if int(card_id) not in cdb_codes:
            errors.append(f"{card_id}: passcode does not resolve in the pinned BabelCDB export")

        if entry.get("script_expected") is True:
            script_path = entry.get("script_path")
            expected_sha = entry.get("script_blob_sha")
            if not isinstance(script_path, str) or not script_path or Path(script_path).is_absolute() or ".." in Path(script_path).parts:
                errors.append(f"{card_id}: script_path is missing or unsafe")
                continue
            if not isinstance(expected_sha, str) or len(expected_sha) != 40:
                errors.append(f"{card_id}: expected Git blob SHA is invalid")
                continue
            path = scripts_dir / script_path
            try:
                actual_sha = git_blob_sha1(path.read_bytes())
            except OSError:
                errors.append(f"{card_id}: expected Lua script is missing: {script_path}")
                continue
            if actual_sha != expected_sha:
                errors.append(f"{card_id}: Lua script blob mismatch for {script_path}")
    if not errors:
        print(f"Card catalog verified: {len(cards)} identities match the legacy pool, BabelCDB, and pinned CardScripts.")
    return errors


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--manifest", type=Path, default=Path("data/cards/yusei_starter_pool.json"))
    parser.add_argument("--legacy-pool", type=Path, default=Path("data/legacy/card_pool.json"))
    parser.add_argument("--cards-bin", type=Path, required=True)
    parser.add_argument("--scripts-dir", type=Path, required=True)
    parser.add_argument("--cdb", type=Path, required=True)
    parser.add_argument("--strict-legacy-pool", action="store_true")
    parser.add_argument("--strict-legacy-scripts", action="store_true")
    args = parser.parse_args()
    errors = validate_catalog(
        args.manifest, args.legacy_pool, args.cards_bin, args.scripts_dir,
        args.cdb, args.strict_legacy_pool, args.strict_legacy_scripts
    )
    if errors:
        print("\n".join(errors), file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
