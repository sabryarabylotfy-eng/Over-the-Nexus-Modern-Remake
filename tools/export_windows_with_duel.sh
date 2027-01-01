#!/usr/bin/env bash
# Export the Windows demo with the OCG duel engine inside it, in one command.
#
#   tools/export_windows_with_duel.sh
#
# Run tools/stage_duel_runtime.sh first: it stages the DLLs, the card table and
# the Lua scripts and generates the descriptor. This script refuses to export if
# any of that is missing, because the failure it exists to prevent is a build
# that looks finished and has no engine in it.
#
#   --no-card-data   export without cards.bin and the Lua scripts (the game then
#                    shows "Native card table/scripts are not staged" and keeps
#                    the preview). Use it for the redistributable artifact.
#   --clean          delete build/windows before exporting.
#   --zip            also produce build/OverTheNexusDemo-windows.zip.
#
# GODOT_BIN overrides the Godot binary (default: godot, must be 4.8).
set -euo pipefail

REPO_ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
cd "$REPO_ROOT"

GODOT_BIN=${GODOT_BIN:-godot}
PRESET=${PRESET:-Windows Desktop}
OUT=${OUT:-build/windows/OverTheNexusDemo.exe}
OUT_DIR=$(dirname "$OUT")
LOG_DIR=$(dirname "$OUT_DIR")
BIN_DIR=addons/ocgduel/bin
OCG_DIR=ocg
DESCRIPTOR=addons/ocgduel/ocgduel.gdextension
MINGW_OBJDUMP=${MINGW_OBJDUMP:-x86_64-w64-mingw32-objdump}

NO_CARD_DATA=0
DO_CLEAN=0
DO_ZIP=0

die() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }
note() { printf '%s\n' "$*"; }

usage() {
	awk 'NR > 1 && /^#/ { sub(/^# ?/, ""); print; next } NR > 1 { exit }' "${BASH_SOURCE[0]}"
}

while [ $# -gt 0 ]; do
	case "$1" in
		--no-card-data) NO_CARD_DATA=1; shift ;;
		--clean) DO_CLEAN=1; shift ;;
		--zip) DO_ZIP=1; shift ;;
		-h|--help) usage; exit 0 ;;
		*) die "unknown argument: $1 (try --help)" ;;
	esac
done

[ -f project.godot ] || die "run this from the repository root (project.godot not found in $REPO_ROOT)"
command -v "$GODOT_BIN" >/dev/null 2>&1 || die "$GODOT_BIN not found on PATH; set GODOT_BIN"

# --- preflight: everything the extension needs at runtime, in one list ------
#
# One list, not a first-failure exit: whoever runs this should see the whole
# gap at once instead of rediscovering it one export at a time.

missing=()
[ -f "$DESCRIPTOR" ] || missing+=("$DESCRIPTOR (run tools/stage_duel_runtime.sh)")

extension_lib=""
for candidate in "$BIN_DIR/libocgduel.dll" "$BIN_DIR/ocgduel.dll"; do
	if [ -f "$candidate" ]; then extension_lib=$candidate; break; fi
done
[ -n "$extension_lib" ] || missing+=("$BIN_DIR/libocgduel.dll or ocgduel.dll (the extension itself)")
[ -f "$BIN_DIR/libocgbridge.dll" ] || missing+=("$BIN_DIR/libocgbridge.dll (bridge)")
[ -f "$BIN_DIR/ocgcore.dll" ] || missing+=("$BIN_DIR/ocgcore.dll (duel core)")

if [ "$NO_CARD_DATA" -eq 0 ]; then
	[ -f "$OCG_DIR/cards.bin" ] || missing+=("$OCG_DIR/cards.bin (card table)")
	[ -f "$OCG_DIR/scripts/constant.lua" ] || missing+=("$OCG_DIR/scripts/constant.lua (card scripts)")
	[ -f "$OCG_DIR/scripts/utility.lua" ] || missing+=("$OCG_DIR/scripts/utility.lua (card scripts)")
fi

if [ ${#missing[@]} -gt 0 ]; then
	printf 'ERROR: refusing to export: the build would ship without a working duel engine.\n' >&2
	printf '       missing:\n' >&2
	for item in "${missing[@]}"; do printf '         - %s\n' "$item" >&2; done
	printf '       stage them with:\n' >&2
	printf '         tools/stage_duel_runtime.sh --platform windows \\\n' >&2
	printf '             --extension-dll native/ocg_gdextension/project/bin/libocgduel.dll \\\n' >&2
	printf '             --bridge-dll native/ocg_bridge/libocgbridge.dll \\\n' >&2
	printf '             --core-dll core/bin/x64/release/ocgcore.dll\n' >&2
	printf '       (or pass --no-card-data to export a build that keeps the preview only)\n' >&2
	exit 1
fi

note "godot: $("$GODOT_BIN" --version 2>&1 | tail -1)"

if [ "$DO_CLEAN" -eq 1 ]; then
	rm -rf "$OUT_DIR"
	note "cleaned $OUT_DIR"
fi
mkdir -p "$OUT_DIR" "$LOG_DIR"

# --- import: this is what writes .godot/extension_list.cfg -------------------
#
# The descriptor has to exist before the scan, not after it. The runtime loads
# extensions only from the paths listed in extension_list.cfg, and the exporter
# keeps a line only if that file is also in the exported file set. Generating
# the descriptor after the import step is the quiet way to lose the extension.

note "importing the project (writes .godot/extension_list.cfg)"
"$GODOT_BIN" --headless --editor --path . --quit >"$LOG_DIR/import.log" 2>&1 \
	|| { tail -40 "$LOG_DIR/import.log" >&2; die "the project import failed"; }

[ -f .godot/extension_list.cfg ] \
	|| die "the import wrote no .godot/extension_list.cfg, so nothing will load the extension"
if ! grep -qxF 'res://addons/ocgduel/ocgduel.gdextension' .godot/extension_list.cfg; then
	note "--- .godot/extension_list.cfg ---"
	cat .godot/extension_list.cfg >&2
	die "the engine did not register $DESCRIPTOR; the export would contain no duel engine"
fi
note "extension list: $(tr '\n' ' ' < .godot/extension_list.cfg)"
if grep -q "Error loading extension" "$LOG_DIR/import.log"; then
	note "note: 'Error loading extension' in the import log is expected when the build host"
	note "      cannot load a Windows DLL (cross-export on Linux). It is not the export failing."
fi

# --- export -----------------------------------------------------------------

note "exporting preset '$PRESET' -> $OUT"
"$GODOT_BIN" --headless --path . --export-release "$PRESET" "$OUT" 2>&1 \
	| tee "$LOG_DIR/export.log"
[ -s "$OUT" ] || die "the export produced no $OUT"

if grep -qE 'No "[^"]+" library found for GDExtension' "$LOG_DIR/export.log"; then
	grep -E 'No "[^"]+" library found for GDExtension' "$LOG_DIR/export.log" >&2
	die "the exporter found no Windows library for the descriptor; check that $BIN_DIR holds the DLL the descriptor names"
fi
if grep -qE 'Failed to export|Export failed' "$LOG_DIR/export.log"; then
	die "the export reported a failure (see $LOG_DIR/export.log)"
fi

# --- assert what the pack actually carries ----------------------------------
#
# This is the check that catches a dropped .gdextension: Godot exits 0 and says
# nothing when the export filter removes it.

note "checking the packed file table"
python3 tools/inspect_export_pck.py \
	--pack "$OUT" \
	--require-extension res://addons/ocgduel/ocgduel.gdextension \
	--forbid-glob '*.dll' \
	--forbid-glob '*.so' \
	--forbid-glob 'ocg/*' \
	|| die "the exported pack does not carry the extension the way the runtime needs it"

# --- loose runtime data beside the executable -------------------------------
#
# The core opens these with fopen on a path the game builds from
# ProjectSettings.globalize_path("res://ocg/..."), which in an exported build is
# the executable's directory. They are deliberately not inside the pack: the
# core cannot read from a pack, and the card data is not redistributed.

# The DLLs first. The exporter copies the library named in the descriptor and
# anything under [dependencies] beside the executable; this copies whatever it
# did not, so the shipped set does not depend on that block being understood,
# and then asserts the whole set is there.
shipped_dlls=0
for dll in "$BIN_DIR"/*.dll; do
	[ -f "$dll" ] || continue
	name=$(basename "$dll")
	if [ -f "$OUT_DIR/$name" ]; then
		note "exporter placed $name beside the executable"
	else
		cp -f "$dll" "$OUT_DIR/$name"
		note "copied $name beside the executable (the exporter did not)"
	fi
	shipped_dlls=$((shipped_dlls + 1))
done
[ "$shipped_dlls" -gt 0 ] || die "no DLL was shipped; the export has no duel engine"
for required in libocgbridge.dll ocgcore.dll; do
	[ -f "$OUT_DIR/$required" ] || die "$required is not beside the executable"
done
if [ ! -f "$OUT_DIR/libocgduel.dll" ] && [ ! -f "$OUT_DIR/ocgduel.dll" ]; then
	die "the extension library is not beside the executable"
fi

if [ "$NO_CARD_DATA" -eq 0 ]; then
	rm -rf "$OUT_DIR/ocg"
	mkdir -p "$OUT_DIR/ocg"
	cp -fL "$OCG_DIR/cards.bin" "$OUT_DIR/ocg/cards.bin"
	cp -RL "$OCG_DIR/scripts" "$OUT_DIR/ocg/scripts"
	[ -f "$OUT_DIR/ocg/cards.bin" ] || die "cards.bin did not reach $OUT_DIR/ocg"
	[ -f "$OUT_DIR/ocg/scripts/constant.lua" ] || die "constant.lua did not reach $OUT_DIR/ocg/scripts"
	[ -f "$OUT_DIR/ocg/scripts/utility.lua" ] || die "utility.lua did not reach $OUT_DIR/ocg/scripts"
	note "staged the card table and scripts beside the executable"
else
	note "--no-card-data: no cards.bin and no Lua scripts. Duels will not start in this build;"
	note "the duel screen says so and the preview stays available."
fi

# --- the shipped file set, and whether it can run on a bare machine ---------

note ""
note "=== what this build ships ($OUT_DIR) ==="
find "$OUT_DIR" -maxdepth 1 -type f -printf '%12s  %f\n' | sort -k2
if [ -d "$OUT_DIR/ocg" ]; then
	printf '%12s  %s\n' "$(stat -c%s "$OUT_DIR/ocg/cards.bin" 2>/dev/null || echo 0)" "ocg/cards.bin"
	printf '%12s  %s (%s files)\n' \
		"$(du -sb "$OUT_DIR/ocg/scripts" | awk '{print $1}')" \
		"ocg/scripts/" \
		"$(find "$OUT_DIR/ocg/scripts" -type f | wc -l)"
fi
total=$(du -sb "$OUT_DIR" | awk '{print $1}')
note "total: $total bytes"

if command -v "$MINGW_OBJDUMP" >/dev/null 2>&1; then
	note ""
	note "=== import closure of everything shipped (what a bare Windows machine must resolve) ==="
	# Everything Windows itself supplies. A name here is not shipped beside the
	# exe because the operating system provides it; anything not here and not
	# in the build directory fails the export. The list is the import table of
	# a real exported build, plus the usual Graphics/audio/DirectX families.
	system_dll='^(kernel32|user32|gdi32|advapi32|shell32|shlwapi|ole32|oleaut32|comdlg32|comctl32|ws2_32|wsock32|winmm|dbghelp|bcrypt|ntdll|msvcrt|ucrtbase|ucrtbased|version|setupapi|imm32|wininet|winhttp|dinput8|xinput.*|d3d.*|dxgi|dwrite|dwmapi|dcomp|dnsapi|opengl32|winspool|iphlpapi|rpcrt4|crypt32|secur32|psapi|powrprof|userenv|mpr|netapi32|uxtheme|combase|uiautomationcore|avrt|hid|shcore|api-ms-win-.*|ext-ms-.*)\.dll$'
	unresolved=0
	shopt -s nullglob
	lower_names=()
	for shipped in "$OUT_DIR"/*; do
		lower_names+=("$(basename "$shipped" | tr '[:upper:]' '[:lower:]')")
	done
	shopt -u nullglob
	while IFS= read -r binary; do
		if ! dump=$("$MINGW_OBJDUMP" -p "$binary" 2>/dev/null); then
			die "$(basename "$binary") is not a PE file that $MINGW_OBJDUMP can read"
		fi
		imports=$(printf '%s\n' "$dump" | awk '/DLL Name:/ {print $3}')
		while IFS= read -r import; do
			[ -n "$import" ] || continue
			import_lc=$(printf '%s' "$import" | tr '[:upper:]' '[:lower:]')
			if [[ "$import_lc" =~ $system_dll ]]; then continue; fi
			if [[ " ${lower_names[*]-} " == *" $import_lc "* ]]; then continue; fi
			printf 'ERROR: %s imports %s, which is not shipped beside it\n' "$(basename "$binary")" "$import" >&2
			unresolved=1
		done <<<"$imports"
	done < <(find "$OUT_DIR" -maxdepth 1 -type f \( -name '*.exe' -o -name '*.dll' \) | sort)
	if [ "$unresolved" -ne 0 ]; then
		die "this build needs a DLL that is not in $OUT_DIR; it would fail to start on a machine without it"
	fi
	note "OK: every non-system import is shipped in the same directory"
else
	note "note: $MINGW_OBJDUMP not found, so the import closure was not checked"
fi

if [ "$DO_ZIP" -eq 1 ]; then
	zip_path=build/OverTheNexusDemo-windows.zip
	rm -f "$zip_path"
	(cd "$OUT_DIR" && zip -qr "../$(basename "$zip_path")" .) || die "zip failed"
	note "zip: $zip_path ($(stat -c%s "$zip_path") bytes)"
fi

note ""
if [ "$NO_CARD_DATA" -eq 0 ]; then
	note "EXPORT OK: $OUT carries the duel engine and the card data it needs."
	note "Unpack the whole $OUT_DIR directory onto a Windows machine and run"
	note "$(basename "$OUT"): the DLLs and ocg/ must stay beside it, and nothing else needs installing."
else
	note "EXPORT OK: $OUT carries the duel engine, without card data."
	note "Duels will not start in this build: the duel screen says the card table and"
	note "scripts are not staged, and the preview stays available. Copy ocg/cards.bin and"
	note "ocg/scripts beside the executable to make it playable."
fi
