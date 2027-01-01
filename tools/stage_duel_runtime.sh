#!/usr/bin/env bash
# Stage everything the OCG duel extension reads at runtime, then generate the
# descriptor the export reads.
#
# Nothing this writes is committed: addons/ocgduel/bin/, the generated
# addons/ocgduel/ocgduel.gdextension and ocg/ are all in .gitignore, because the
# card data is not redistributed and the binaries are build output.
#
#   tools/stage_duel_runtime.sh --platform windows \
#       --extension-dll native/ocg_gdextension/project/bin/libocgduel.dll \
#       --bridge-dll    native/ocg_bridge/libocgbridge.dll \
#       --core-dll      core/bin/x64/release/ocgcore.dll
#
# The three DLLs are the ones .github/workflows/windows-gdextension.yml builds.
# Card data is separate: pass --cards-bin/--scripts-dir to reuse a checkout you
# already have, or let this script fetch the pinned upstream data, or pass
# --skip-card-data to stage the engine alone. A build without card data still
# runs; the duel screen says the card table and scripts are not staged and the
# preview stays available.
#
# What this script refuses to do is leave a half-staged tree that looks fine:
# every copy is checked, the Windows DLL import closure is resolved against the
# files that will sit next to the extension, and the descriptor is written with
# --require so an empty bin directory is an error rather than a quiet "no
# descriptor".
set -euo pipefail

REPO_ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
cd "$REPO_ROOT"

BABELCDB_COMMIT=9dca79decba18fb0cdd1fa036867945b6a5c915e
BABELCDB_BLOB_SHA1=f6e9430b95bc3efc6fef521c29d6159ca5f18004
CARDSCRIPTS_COMMIT=247f3ba97eb1e163a64d8cb7c45262254b7db6a2

BIN_DIR=addons/ocgduel/bin
OCG_DIR=ocg
DESCRIPTOR=addons/ocgduel/ocgduel.gdextension

PLATFORM=windows
EXTENSION_DLL=""
BRIDGE_DLL=""
CORE_DLL=""
CARDS_BIN_IN=""
SCRIPTS_DIR_IN=""
SKIP_CARD_DATA=0
MINGW_GXX=${MINGW_GXX:-x86_64-w64-mingw32-g++}
MINGW_OBJDUMP=${MINGW_OBJDUMP:-x86_64-w64-mingw32-objdump}

die() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }
note() { printf '%s\n' "$*"; }

usage() {
	awk 'NR > 1 && /^#/ { sub(/^# ?/, ""); print; next } NR > 1 { exit }' "${BASH_SOURCE[0]}"
}

while [ $# -gt 0 ]; do
	case "$1" in
		--platform) PLATFORM=${2:?}; shift 2 ;;
		--extension-dll) EXTENSION_DLL=${2:?}; shift 2 ;;
		--bridge-dll) BRIDGE_DLL=${2:?}; shift 2 ;;
		--core-dll) CORE_DLL=${2:?}; shift 2 ;;
		--cards-bin) CARDS_BIN_IN=${2:?}; shift 2 ;;
		--scripts-dir) SCRIPTS_DIR_IN=${2:?}; shift 2 ;;
		--skip-card-data) SKIP_CARD_DATA=1; shift ;;
		-h|--help) usage; exit 0 ;;
		*) die "unknown argument: $1 (try --help)" ;;
	esac
done

case "$PLATFORM" in
	windows|linux|macos) ;;
	*) die "--platform must be windows, linux or macos, got '$PLATFORM'" ;;
esac

[ -f project.godot ] || die "run this from the repository root (project.godot not found in $REPO_ROOT)"

# The bin directory is made to match exactly what this run stages. A leftover
# library from an earlier attempt is a library that ships, so it is removed
# rather than added to.
rm -rf "$BIN_DIR"
mkdir -p "$BIN_DIR"

copy_into_bin() {
	local src=$1 label=$2
	[ -n "$src" ] || die "$label was not given; pass its flag (see --help)"
	[ -f "$src" ] || die "$label not found: $src"
	cp -f "$src" "$BIN_DIR/"
	note "staged $label: $src -> $BIN_DIR/$(basename "$src") ($(stat -c%s "$src") bytes)"
}

# --- the three libraries the extension itself needs -------------------------

if [ "$PLATFORM" = windows ]; then
	copy_into_bin "$EXTENSION_DLL" "--extension-dll"
	copy_into_bin "$BRIDGE_DLL" "--bridge-dll"
	copy_into_bin "$CORE_DLL" "--core-dll"

	# The core is a MinGW C++ shared library, so a machine without MinGW needs
	# the runtime DLLs beside it. Ask the same compiler that built it where they
	# are; a name it cannot resolve is not an error, because a statically linked
	# core needs none of them.
	for runtime in libgcc_s_seh-1.dll libstdc++-6.dll libwinpthread-1.dll; do
		resolved=$("$MINGW_GXX" -print-file-name="$runtime" 2>/dev/null || true)
		if [ -n "$resolved" ] && [ -f "$resolved" ]; then
			cp -f "$resolved" "$BIN_DIR/"
			note "staged MinGW runtime: $runtime ($(stat -c%s "$resolved") bytes)"
		else
			note "note: $MINGW_GXX does not provide $runtime; only a problem if a DLL below imports it"
		fi
	done
else
	# The Linux build finds its libraries through RPATH in development and
	# beside the binary in an exported build; the same staging rule applies.
	copy_into_bin "$EXTENSION_DLL" "--extension-dll"
	if [ -n "$BRIDGE_DLL" ]; then copy_into_bin "$BRIDGE_DLL" "--bridge-dll"; fi
	if [ -n "$CORE_DLL" ]; then copy_into_bin "$CORE_DLL" "--core-dll"; fi
fi

# --- prove the DLL import closure -------------------------------------------
#
# The export copies these files next to the executable, and Windows resolves
# each DLL's imports from that directory. A DLL that imports something absent is
# the failure this project already hit once under a different name, so check the
# imports here rather than on the player's machine.

if [ "$PLATFORM" = windows ]; then
	command -v "$MINGW_OBJDUMP" >/dev/null 2>&1 \
		|| die "$MINGW_OBJDUMP not found; it is part of mingw-w64 and the import check needs it"

	system_dll='^(kernel32|user32|gdi32|advapi32|shell32|shlwapi|ole32|oleaut32|comdlg32|comctl32|ws2_32|winmm|dbghelp|bcrypt|ntdll|msvcrt|ucrtbase|ucrtbased|version|setupapi|imm32|wininet|dinput8|xinput.*|d3d.*|dxgi|opengl32|winspool|iphlpapi|rpcrt4|crypt32|secur32|psapi|powrprof|userenv|mpr|netapi32|uxtheme|dwmapi|api-ms-win-.*|ext-ms-.*)\.dll$'

	missing=0
	# Windows resolves DLL names case-insensitively and the imports in a PE are
	# usually upper case, so compare lower case on both sides.
	shopt -s nullglob
	lower_names=()
	for staged in "$BIN_DIR"/*; do
		lower_names+=("$(basename "$staged" | tr '[:upper:]' '[:lower:]')")
	done
	shopt -u nullglob
	while IFS= read -r dll; do
		if ! dump=$("$MINGW_OBJDUMP" -p "$dll" 2>/dev/null); then
			die "$(basename "$dll") is not a PE file that $MINGW_OBJDUMP can read; the export would ship it anyway"
		fi
		imports=$(printf '%s\n' "$dump" | awk '/DLL Name:/ {print $3}')
		while IFS= read -r import; do
			[ -n "$import" ] || continue
			import_lc=$(printf '%s' "$import" | tr '[:upper:]' '[:lower:]')
			if [[ "$import_lc" =~ $system_dll ]]; then
				continue
			fi
			if [[ " ${lower_names[*]-} " == *" $import_lc "* ]]; then
				continue
			fi
			printf 'ERROR: %s imports %s, which is not in %s\n' "$(basename "$dll")" "$import" "$BIN_DIR" >&2
			missing=1
		done <<<"$imports"
	done < <(find "$BIN_DIR" -maxdepth 1 -type f -name '*.dll' | sort)

	[ "$missing" -eq 0 ] || die "the DLL import closure is incomplete; the export would ship a library that cannot load"
	note "import closure OK: every non-system DLL import is present in $BIN_DIR"
fi

# --- card data --------------------------------------------------------------

if [ "$SKIP_CARD_DATA" -eq 1 ]; then
	note "note: --skip-card-data, so ocg/cards.bin and ocg/scripts are not staged."
	note "      The exported game will show 'Native card table/scripts are not staged'"
	note "      on the duel screen and keep the preview. Duels will not start."
	if [ -f "$OCG_DIR/cards.bin" ] || [ -d "$OCG_DIR/scripts" ]; then
		note "note: an ocg/ directory is already present and was left alone; export with"
		note "      --no-card-data if this build must not carry it."
	fi
else
	mkdir -p "$OCG_DIR"

	if [ -n "$CARDS_BIN_IN" ]; then
		[ -f "$CARDS_BIN_IN" ] || die "--cards-bin not found: $CARDS_BIN_IN"
		cp -f "$CARDS_BIN_IN" "$OCG_DIR/cards.bin"
		note "staged cards.bin from $CARDS_BIN_IN"
	else
		tmp_cdb=$(mktemp)
		note "fetching the pinned card database (BabelCDB $BABELCDB_COMMIT)"
		curl -sSL --fail --retry 3 -o "$tmp_cdb" \
			"https://raw.githubusercontent.com/ProjectIgnis/BabelCDB/$BABELCDB_COMMIT/cards.cdb" \
			|| die "could not download the pinned cards.cdb"
		# The pinned value is a git blob hash (that is what the existing workflow
		# compares with git hash-object), not a plain sha1 of the file, so compute
		# the same thing here instead of a sha1sum that would never match.
		actual=$(git hash-object "$tmp_cdb")
		[ "$actual" = "$BABELCDB_BLOB_SHA1" ] \
			|| die "cards.cdb has git blob hash $actual, expected $BABELCDB_BLOB_SHA1; refusing to build a card table from it"
		python3 native/ocg_bridge/cards_bin.py --cdb "$tmp_cdb" --out "$OCG_DIR/cards.bin" \
			|| die "cards_bin.py failed"
		rm -f "$tmp_cdb"
		note "built ocg/cards.bin from the pinned cards.cdb"
	fi

	if [ -n "$SCRIPTS_DIR_IN" ]; then
		[ -d "$SCRIPTS_DIR_IN" ] || die "--scripts-dir not found: $SCRIPTS_DIR_IN"
		rm -rf "$OCG_DIR/scripts"
		# -L so a symlinked checkout is materialised: the core reads these as
		# plain files beside the executable, where a link into a temp directory
		# would not survive the copy.
		cp -RL "$SCRIPTS_DIR_IN" "$OCG_DIR/scripts"
		note "staged ocg/scripts from $SCRIPTS_DIR_IN"
	else
		tmp_scripts=$(mktemp -d)
		note "fetching the pinned card scripts (CardScripts $CARDSCRIPTS_COMMIT)"
		curl -sSL --fail --retry 3 -o "$tmp_scripts/scripts.tar.gz" \
			"https://codeload.github.com/ProjectIgnis/CardScripts/tar.gz/$CARDSCRIPTS_COMMIT" \
			|| die "could not download the pinned CardScripts archive"
		tar xzf "$tmp_scripts/scripts.tar.gz" -C "$tmp_scripts" --strip-components=1 \
			|| die "could not extract the CardScripts archive"
		rm -rf "$OCG_DIR/scripts"
		mv "$tmp_scripts" "$OCG_DIR/scripts"
		rm -f "$OCG_DIR/scripts/scripts.tar.gz"
		note "staged ocg/scripts from the pinned archive"
	fi

	[ -f "$OCG_DIR/scripts/constant.lua" ] || die "ocg/scripts/constant.lua is missing; the core refuses to open a duel without it"
	[ -f "$OCG_DIR/scripts/utility.lua" ] || die "ocg/scripts/utility.lua is missing; the core refuses to open a duel without it"
	if find "$OCG_DIR/scripts" -name '*.gd' | grep -q .; then
		die "ocg/scripts contains GDScript; that is not a CardScripts checkout"
	fi

	# The extension reads this file itself: 4-byte magic, u32 count, then
	# count * 50-byte packed records. A truncated or mismatched file fails at
	# open() with a message no one reads until a player presses Start, so fail
	# here instead.
	python3 - "$OCG_DIR/cards.bin" <<'PY' || die "ocg/cards.bin is not a card table the extension will accept"
import struct
import sys
from pathlib import Path

RECORD = 50  # sizeof(rec) in native/ocg_gdextension/src/ocg_duel.cpp
path = Path(sys.argv[1])
data = path.read_bytes()
if len(data) < 8:
    sys.exit("card file too small to be a card table")
magic, count = struct.unpack("<4sI", data[:8])
if magic != b"OCGD":
    sys.exit(f"bad magic {magic!r}")
expected = 8 + count * RECORD
if count == 0 or count > 200000 or expected != len(data):
    sys.exit(f"count={count} size={len(data)} expected={expected}")
print(f"cards.bin: {count} cards, {len(data)} bytes")
PY
fi

# --- descriptor -------------------------------------------------------------

python3 tools/write_gdextension_descriptor.py \
	--bin-dir "$BIN_DIR" \
	--out "$DESCRIPTOR" \
	--require "$PLATFORM" \
	|| die "the descriptor could not be written for $PLATFORM; the export would have no duel engine"

# --- manifest ---------------------------------------------------------------

note ""
note "=== staged for the export ==="
find "$BIN_DIR" -maxdepth 1 -type f -printf '%12s  %p\n' | sort -k2
if [ "$SKIP_CARD_DATA" -eq 0 ] && [ -f "$OCG_DIR/cards.bin" ]; then
	printf '%12s  %s\n' "$(stat -c%s "$OCG_DIR/cards.bin")" "$OCG_DIR/cards.bin"
	printf '%12s  %s (%s lua files)\n' \
		"$(du -sb "$OCG_DIR/scripts" | awk '{print $1}')" \
		"$OCG_DIR/scripts" \
		"$(find "$OCG_DIR/scripts" -name '*.lua' | wc -l)"
fi
printf '%12s  %s\n' "$(stat -c%s "$DESCRIPTOR")" "$DESCRIPTOR"
note ""
note "next: tools/export_windows_with_duel.sh"
