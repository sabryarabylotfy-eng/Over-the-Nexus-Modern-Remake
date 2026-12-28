#!/usr/bin/env bash
# Build a small Windows proof of the duel extension for a real PC.
#
# Produces proof/ containing the exported exe, the three DLLs beside it, the
# .gdextension descriptor, and a plain text file saying what the reader should
# see if the engine loaded and what they should see if it did not. Then zips it.
#
# Run from the repository root on a machine with mingw-w64 and the extension
# already built for Windows (native/ocg_gdextension/project/bin/libocgduel.dll).
set -u

GODOT_VERSION="${GODOT_VERSION:-4.8-stable}"
P=proofsrc

rm -rf "$P" proof OCGDuelProof-windows.zip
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

config/name="OCG Duel Engine Proof"
run/main_scene="res://main.tscn"
config/features=PackedStringArray("4.8", "GL Compatibility")

[display]

window/size/viewport_width=960
window/size/viewport_height=420

[rendering]

renderer/rendering_method="gl_compatibility"
renderer/rendering_method.mobile="gl_compatibility"
PROJ

cat > "$P/main.gd" <<'MAIN'
extends Control

func _ready() -> void:
	var lines: Array[String] = []
	var registered := ClassDB.class_exists("OCGDuel")
	lines.append("OCGDuel registered: " + ("YES" if registered else "NO"))
	if registered:
		var duel = ClassDB.instantiate("OCGDuel")
		lines.append("OCGDuel instantiated: " + ("YES" if duel != null else "NO"))
		if duel != null:
			var base := OS.get_executable_path().get_base_dir()
			lines.append("cards.bin found: " + str(FileAccess.file_exists(base + "/cards.bin")))
			lines.append("scripts folder found: " + str(DirAccess.dir_exists_absolute(base + "/scripts")))
		lines.append("")
		lines.append("PASS means the extension registered and instantiated.")
	else:
		lines.append("")
		lines.append("The engine did not register, so the DLLs beside this exe did not load.")
		lines.append("That is the answer to the question, not a crash.")
	$Label.text = "\n".join(lines)
	print("\n".join(lines))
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
offset_bottom = 396.0
theme_override_font_sizes/font_size = 22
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
include_filter="bin/*"
exclude_filter=""
export_path="../proof/OCGDuelProof.exe"
encryption_include_filters=""
encryption_exclude_filters=""
encrypt_pck=false
encrypt_directory=false
script_export_mode=2

[preset.0.options]

binary_format/embed_pck=false
application/modify_resources=false
application/product_name="OCG Duel Engine Proof"
application/file_description="OCG duel engine load proof"
PRESET

echo "=== export templates ==="
TPL_DIR="$HOME/.local/share/godot/export_templates/4.8.stable"
mkdir -p "$TPL_DIR"
if [ ! -f "$TPL_DIR/windows_release_x86_64.exe" ]; then
  curl -sSL --fail --retry 3 -o templates.tpz \
    "https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}/Godot_v${GODOT_VERSION}_export_templates.tpz"
  echo "templates download exit=$?"
  ls -l templates.tpz
  rm -rf /tmp/tpl && mkdir -p /tmp/tpl
  unzip -q -o templates.tpz -d /tmp/tpl
  cp /tmp/tpl/templates/* "$TPL_DIR/" 2>/dev/null
fi
ls "$TPL_DIR" | head -5

echo "=== godot editor ==="
LINUX_GODOT="./Godot_v${GODOT_VERSION}_linux.x86_64"
if [ ! -x "$LINUX_GODOT" ]; then
  curl -sSL --fail -o godot-linux.zip \
    "https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}/Godot_v${GODOT_VERSION}_linux.x86_64.zip"
  unzip -q -o godot-linux.zip
  chmod +x "$LINUX_GODOT"
fi

echo "=== export ==="
mkdir -p proof
timeout 300 "$LINUX_GODOT" --headless --path "$P" --export-release "Windows Desktop" "$PWD/proof/OCGDuelProof.exe" > /tmp/export.log 2>&1
echo "export exit=$?"
tail -15 /tmp/export.log
ls -l proof

echo "=== assemble ==="
cp "$P/bin/libocgduel.dll" proof/ 2>/dev/null || true
cp "$P/bin/libocgbridge.dll" proof/ 2>/dev/null || true
cp "$P/bin/ocgcore.dll" proof/ 2>/dev/null || true
cp "$P/ocgduel.gdextension" proof/ 2>/dev/null || true

cat > proof/READ-ME-FIRST.txt <<'README'
OCG duel engine proof
=====================

Double-click OCGDuelProof.exe.

WHAT YOU SHOULD SEE IF THE ENGINE LOADED

  OCGDuel registered: YES
  OCGDuel instantiated: YES
  cards.bin found: False
  scripts folder found: False
  PASS means the extension registered and instantiated.

The two "found: False" lines are expected: this proof ships without the card
database and the card scripts, which are large. They test the data paths, not
the engine.

WHAT YOU SHOULD SEE IF IT DID NOT LOAD

  OCGDuel registered: NO
  The engine did not register, so the DLLs beside this exe did not load.

If it says NO, nothing is broken on your machine: it means the Windows build of
the extension does not load, which is the thing this proof exists to find out.
Please send me the text on the screen either way.

WHAT IS IN THIS FOLDER

  OCGDuelProof.exe      the proof itself
  libocgduel.dll        the Godot extension
  libocgbridge.dll      the bridge between the extension and the engine
  ocgcore.dll           the duel engine (stripped)
  ocgduel.gdextension   tells Godot which library to load
  READ-ME-FIRST.txt     this file

Keep all of these in the same folder. Windows will ask about an unknown
publisher; that is expected for an unsigned build.
README

echo "=== sizes ==="
find proof -maxdepth 1 -type f -printf "%f %s\n" | sort
echo "proof total bytes: $(du -sb proof | cut -f1)"
( cd proof && zip -q -r ../OCGDuelProof-windows.zip . )
echo "zip bytes: $(stat -c%s OCGDuelProof-windows.zip)"
