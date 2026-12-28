#!/usr/bin/env bash
# Build a Windows proof that opens a real duel, for a person's own PC.
#
# Unlike build_windows_proof.sh this one ships the card database and the Lua
# card scripts, because a duel cannot start without them, and it reports how
# many messages the engine returned from the first process() call plus the
# first message types it saw.
set -u

GODOT_VERSION="${GODOT_VERSION:-4.8-stable}"
P=duelproofsrc

rm -rf "$P" proof-duel OCGDuelDuelProof-windows.zip
mkdir -p "$P/bin"

cp native/ocg_gdextension/project/bin/libocgduel.dll "$P/bin/" || true
cp native/ocg_bridge/libocgbridge.dll "$P/bin/" || true
cp core/bin/x64/release/ocgcore.dll "$P/bin/" || true
if [ -f "$P/bin/ocgcore.dll" ]; then
  x86_64-w64-mingw32-strip --strip-unneeded "$P/bin/ocgcore.dll" || true
fi
echo "=== libraries to ship ==="
find "$P/bin" -maxdepth 1 -type f -printf "%f %s\n" | sort

cat > "$P/ocgduel.gdextension" <<'GDEXT'
[configuration]
entry_symbol = "ocg_library_init"
compatibility_minimum = "4.1"
reloadable = false

[libraries]
windows.editor.x86_64 = "res://bin/libocgduel.dll"
windows.debug.x86_64 = "res://bin/libocgduel.dll"
windows.release.x86_64 = "res://bin/libocgduel.dll"
GDEXT

cat > "$P/project.godot" <<'PROJ'
config_version=5

[application]

config/name="OCG Duel Proof"
run/main_scene="res://main.tscn"
config/features=PackedStringArray("4.8", "GL Compatibility")

[display]

window/size/viewport_width=960
window/size/viewport_height=480

[rendering]

renderer/rendering_method="gl_compatibility"
renderer/rendering_method.mobile="gl_compatibility"
PROJ

cat > "$P/main.gd" <<'MAIN'
extends Control

const DECK := [46986414,46986414,46986414,46986414,46986414, 55144522,55144522,55144522, 83764718,83764718, 26202165,26202165,26202165, 54652250,54652250, 89631139,89631139,89631139,89631139,89631139, 46986414,46986414,46986414,46986414,46986414, 55144522,55144522, 26202165,26202165,26202165, 54652250,54652250,54652250, 89631139,89631139,89631139, 46986414,46986414,46986414, 55144522,55144522,55144522]

func _report(lines: Array[String]) -> void:
	$Label.text = "\n".join(lines)
	print("\n".join(lines))

func _ready() -> void:
	var lines: Array[String] = []
	var base := OS.get_executable_path().get_base_dir()
	var registered := ClassDB.class_exists("OCGDuel")
	lines.append("OCGDuel registered: " + ("YES" if registered else "NO"))
	if not registered:
		lines.append("")
		lines.append("The engine did not register, so the DLLs beside this exe did not load.")
		lines.append("That is the answer to the question, not a crash.")
		_report(lines)
		return
	var duel = ClassDB.instantiate("OCGDuel")
	lines.append("OCGDuel instantiated: " + ("YES" if duel != null else "NO"))
	if duel == null:
		_report(lines)
		return
	var opened := bool(duel.call("open", 11, base + "/scripts", base + "/cards.bin"))
	lines.append("engine opened a duel: " + ("YES" if opened else "NO"))
	if not opened:
		lines.append("last error: " + str(duel.call("last_error")))
		_report(lines)
		return
	var deck := PackedInt32Array(DECK)
	lines.append("deck accepted for seat 0: " + str(bool(duel.call("add_deck", 0, deck))))
	lines.append("deck accepted for seat 1: " + str(bool(duel.call("add_deck", 1, deck))))
	duel.call("start")
	var batch: PackedByteArray = duel.call("process")
	lines.append("first process() returned " + str(batch.size()) + " bytes")
	var messages := 0
	var offset := 0
	var kinds: Array[String] = []
	while offset + 4 <= batch.size():
		var length := batch.decode_u32(offset)
		offset += 4
		if length == 0 or offset + length > batch.size():
			break
		messages += 1
		if kinds.size() < 6:
			kinds.append(str(batch[offset]))
		offset += length
	lines.append("messages in the first batch: " + str(messages))
	lines.append("first message types: " + ", ".join(kinds))
	lines.append("script misses: " + str(duel.call("script_misses")))
	lines.append("")
	lines.append("PASS means a real duel started on this machine." if messages > 0 else "FAIL means the engine did not start a duel on this machine.")
	_report(lines)
MAIN

cat > "$P/main.tscn" <<'TSCN'
[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://main.gd" id="1"]

[node name="Root" type="Control"]
layout_mode = 3
anchors_preset = 15
anchor_right = 1.0
anchor_bottom = 1.0
script = ExtResource("1")

[node name="Label" type="Label" parent="."]
layout_mode = 1
offset_left = 24.0
offset_top = 24.0
offset_right = 936.0
offset_bottom = 456.0
theme_override_font_sizes/font_size = 20
TSCN

cat > "$P/export_presets.cfg" <<'PRESET'
[preset.0]

name="Windows Desktop"
platform="Windows Desktop"
runnable=true
advanced_options=false
dedicated_server=false
custom_features=""
export_filter="all_resources"
include_filter=""
exclude_filter=""
export_path="../proof-duel/OCGDuelDuelProof.exe"
encryption_include_filters=""
encryption_exclude_filters=""
encrypt_pck=false
encrypt_directory=false
script_export_mode=2

[preset.0.options]

binary_format/embed_pck=false
application/modify_resources=false
application/product_name="OCG Duel Proof"
application/file_description="OCG duel start proof"
PRESET

echo "=== card data ==="
mkdir -p "$P/scripts"
if [ -f ocg/cards.bin ]; then cp ocg/cards.bin "$P/cards.bin"; fi
if [ -d ocg/scripts ]; then cp -r ocg/scripts/. "$P/scripts/" 2>/dev/null || true; fi
if [ ! -f "$P/cards.bin" ] && [ -d "$RUNNER_TEMP/cardscripts" ]; then
  cp -r "$RUNNER_TEMP/cardscripts/." "$P/scripts/" 2>/dev/null || true
fi
echo "cards.bin bytes: $(stat -c%s "$P/cards.bin" 2>/dev/null || echo missing)"
echo "script files: $(find "$P/scripts" -type f | wc -l)"

echo "=== export templates ==="
TPL_DIR="$HOME/.local/share/godot/export_templates/4.8.stable"
mkdir -p "$TPL_DIR"
if [ ! -f "$TPL_DIR/windows_release_x86_64.exe" ]; then
  curl -sSL --fail --retry 3 -o templates.tpz \
    "https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}/Godot_v${GODOT_VERSION}_export_templates.tpz"
  echo "templates download exit=$?"
  rm -rf /tmp/tpl && mkdir -p /tmp/tpl
  unzip -q -o templates.tpz -d /tmp/tpl
  cp /tmp/tpl/templates/* "$TPL_DIR/" 2>/dev/null
fi

echo "=== godot editor ==="
LINUX_GODOT="./Godot_v${GODOT_VERSION}_linux.x86_64"
if [ ! -x "$LINUX_GODOT" ]; then
  curl -sSL --fail -o godot-linux.zip \
    "https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}/Godot_v${GODOT_VERSION}_linux.x86_64.zip"
  unzip -q -o godot-linux.zip
  chmod +x "$LINUX_GODOT"
fi

echo "=== export ==="
mkdir -p proof-duel
timeout 300 "$LINUX_GODOT" --headless --path "$P" --export-release "Windows Desktop" "$PWD/proof-duel/OCGDuelDuelProof.exe" > /tmp/export_duel.log 2>&1
echo "export exit=$?"
tail -12 /tmp/export_duel.log
ls -l proof-duel

echo "=== assemble ==="
cp "$P/bin/libocgduel.dll" proof-duel/ 2>/dev/null || true
cp "$P/bin/libocgbridge.dll" proof-duel/ 2>/dev/null || true
cp "$P/bin/ocgcore.dll" proof-duel/ 2>/dev/null || true
cp "$P/ocgduel.gdextension" proof-duel/ 2>/dev/null || true
cp "$P/cards.bin" proof-duel/ 2>/dev/null || true
cp -r "$P/scripts" proof-duel/ 2>/dev/null || true

cat > proof-duel/READ-ME-FIRST.txt <<'README'
OCG duel proof
==============

Double-click OCGDuelDuelProof.exe. This one opens a real duel, not just the
engine.

WHAT YOU SHOULD SEE IF IT WORKS

  OCGDuel registered: YES
  OCGDuel instantiated: YES
  engine opened a duel: YES
  deck accepted for seat 0: True
  deck accepted for seat 1: True
  first process() returned <a number> bytes
  messages in the first batch: <a number, more than zero>
  first message types: <a few numbers>
  script misses: <a number>
  PASS means a real duel started on this machine.

WHAT YOU SHOULD SEE IF IT DOES NOT WORK

  OCGDuel registered: NO
  or
  engine opened a duel: NO, with a last error line under it.

Either of those is the answer to the question, not a fault on your machine.
Please send me the text on the screen either way.

WHAT IS IN THIS FOLDER

  OCGDuelDuelProof.exe   the proof
  libocgduel.dll         the Godot extension
  libocgbridge.dll       the bridge between the extension and the engine
  ocgcore.dll            the duel engine (stripped)
  cards.bin              the card database it needs
  scripts/               the Lua card scripts it needs
  ocgduel.gdextension    tells Godot which library to load
  READ-ME-FIRST.txt      this file

Keep all of these together. The scripts folder must stay next to the exe this
time, it is not optional. Windows will warn about an unknown publisher; that is
expected for an unsigned build.
README

echo "=== sizes ==="
find proof-duel -maxdepth 1 -type f -printf "%f %s\n" | sort
echo "scripts bytes: $(du -sb proof-duel/scripts 2>/dev/null | cut -f1)"
echo "proof total bytes: $(du -sb proof-duel | cut -f1)"
( cd proof-duel && zip -q -r ../OCGDuelDuelProof-windows.zip . )
echo "zip bytes: $(stat -c%s OCGDuelDuelProof-windows.zip)"
