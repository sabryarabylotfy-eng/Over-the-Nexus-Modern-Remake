#!/usr/bin/env bash
# Build the Windows real-duel proof for the owner's own PC.
#
# The package ships without card data by default: no cards.bin, no Lua scripts,
# so it is safe to upload as a CI artifact or attach to a release. A local build
# that needs a duel to actually run sets DUEL_PROOF_INCLUDE_DATA=1 and gets the
# deliberately partial script set (the support files the engine always loads
# plus the scripts the two test decks need). That package stays on the machine
# that built it and is never uploaded.
set -u

GODOT_VERSION="${GODOT_VERSION:-4.8-stable}"
P=duelproofsrc
OUT=proof-duel

rm -rf "$P" "$OUT" OCGDuelDuelProof-windows.zip
mkdir -p "$P/bin" "$P/scripts"

cp native/ocg_gdextension/project/bin/libocgduel.dll "$P/bin/" || true
cp native/ocg_bridge/libocgbridge.dll "$P/bin/" || true
cp core/bin/x64/release/ocgcore.dll "$P/bin/" || true
if [ -f "$P/bin/ocgcore.dll" ]; then
  x86_64-w64-mingw32-strip --strip-unneeded "$P/bin/ocgcore.dll" || true
fi
echo "=== libraries ==="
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

window/size/viewport_width=1000
window/size/viewport_height=560

[rendering]

renderer/rendering_method="gl_compatibility"
renderer/rendering_method.mobile="gl_compatibility"
PROJ

cat > "$P/main.gd" <<'MAIN'
extends Control

const Stream = preload("res://scripts/ocg_message_stream.gd")
const Decoder = preload("res://scripts/ocg_prompt_decoder.gd")
const Session = preload("res://scripts/ocg_duel_session.gd")

const DECK := [46986414,46986414,46986414,46986414,46986414, 55144522,55144522,55144522, 83764718,83764718, 26202165,26202165,26202165, 54652250,54652250, 89631139,89631139,89631139,89631139,89631139, 46986414,46986414,46986414,46986414,46986414, 55144522,55144522, 26202165,26202165,26202165, 54652250,54652250,54652250, 89631139,89631139,89631139, 46986414,46986414,46986414, 55144522,55144522,55144522]
## The core's retry frame. A response it could not use comes back as this and
## nothing else, so it must never be read as acceptance.
const MSG_RETRY := 1

var failures := 0

func _say(lines: Array[String], line: String) -> void:
	lines.append(line)
	print(line)

func _check(lines: Array[String], ok: bool, line: String) -> void:
	_say(lines, ("PASS  " if ok else "FAIL  ") + line)
	if not ok:
		failures += 1

## The message types in one process() batch, in order.
## The first choice the session will encode for this prompt, whichever kind it is.
func _first_legal_choice(session, prompt: Dictionary) -> Dictionary:
	var encoded: Dictionary = {"ok": false, "error": "no choice was offered"}
	if str(prompt.get("kind", "")) == "idle":
		for action in [7, 6, 3, 2, 1, 0, 8]:
			encoded = session.encode_idle_choice(prompt, action, 0)
			if bool(encoded.get("ok", false)):
				return encoded
	else:
		for action in [2, 3, 1, 0]:
			encoded = session.encode_battle_choice(prompt, action, 0)
			if bool(encoded.get("ok", false)):
				return encoded
	return encoded

func _frame_types(batch: PackedByteArray) -> Array[String]:
	var kinds: Array[String] = []
	var offset := 0
	while offset + 4 <= batch.size():
		var length := batch.decode_u32(offset)
		offset += 4
		if length == 0 or offset + length > batch.size():
			break
		kinds.append(str(batch[offset]))
		offset += length
	return kinds

func _report(lines: Array[String]) -> void:
	$Label.text = "\n".join(lines)
	print("----")
	print("EXIT=" + str(1 if failures > 0 else 0))
	print("Godot " + str(Engine.get_version_info().get("string", "?")))

func _ready() -> void:
	var lines: Array[String] = []
	var base := OS.get_executable_path().get_base_dir()
	var cards := base + "/cards.bin"
	var scripts := base + "/scripts"

	_say(lines, "Godot: " + str(Engine.get_version_info().get("string", "?")))
	_say(lines, "cards.bin: " + cards + "  ->  " + ("FOUND" if FileAccess.file_exists(cards) else "NOT FOUND"))
	_say(lines, "scripts:   " + scripts + "  ->  " + ("FOUND" if DirAccess.dir_exists_absolute(scripts) else "NOT FOUND"))

	var registered := ClassDB.class_exists("OCGDuel")
	_say(lines, "OCGDuel registered: " + ("YES" if registered else "NO"))
	if not registered:
		_check(lines, false, "the extension registered")
		_report(lines)
		return
	var duel = ClassDB.instantiate("OCGDuel")
	_check(lines, duel != null, "OCGDuel instantiated")
	if duel == null:
		_report(lines)
		return

	var opened := bool(duel.call("open", 11, scripts, cards))
	_check(lines, opened, "engine opened a duel" + ("" if opened else " (" + str(duel.call("last_error")) + ")"))
	if not opened:
		_report(lines)
		return

	var deck := PackedInt32Array(DECK)
	var seat0 := bool(duel.call("add_deck", 0, deck))
	var seat1 := bool(duel.call("add_deck", 1, deck))
	_check(lines, seat0 and seat1, "both decks accepted (" + str(deck.size()) + " cards each)")
	if not (seat0 and seat1):
		_report(lines)
		return

	duel.call("start")
	var session = Session.new()
	var prompt: Dictionary = {}
	var calls := 0
	for step in range(40):
		var batch: PackedByteArray = duel.call("process")
		calls += 1
		var kinds := _frame_types(batch)
		_say(lines, "call " + str(calls) + ": " + str(batch.size()) + " bytes, types " + (", ".join(kinds) if kinds.size() > 0 else "none"))
		var ingested: Dictionary = session.ingest_batch(batch)
		if not bool(ingested.get("ok", false)):
			_say(lines, "parse error: " + str(ingested.get("error", "")))
			break
		for event in ingested.get("events", []):
			if str(event.get("kind", "")) == "prompt":
				prompt = event.get("prompt", {})
				break
		if not prompt.is_empty():
			break
	_check(lines, not prompt.is_empty(), "a real engine prompt was decoded after " + str(calls) + " process() call(s)")
	if prompt.is_empty():
		_report(lines)
		return

	_say(lines, "prompt kind: " + str(prompt.get("kind", "?")) + "  player: " + str(prompt.get("player", "?")))
	var response: Dictionary = {}
	if str(prompt.get("kind", "")) == "idle":
		# The first idle prompt of a fresh duel offers no summon, set or
		# activation, so the indexed lists are empty. Ask for the end phase
		# first, then the other flag-only choices, then the lists.
		for action in [7, 6, 3, 2, 1, 0, 8]:
			response = session.encode_idle_choice(prompt, action, 0)
			if bool(response.get("ok", false)):
				break
	else:
		for action in [0, 1, 2]:
			response = session.encode_battle_choice(prompt, action, 0)
			if bool(response.get("ok", false)):
				break
	_check(lines, bool(response.get("ok", false)), "a valid response was encoded" + ("" if bool(response.get("ok", false)) else " (" + str(response.get("error", "")) + ")"))
	if not bool(response.get("ok", false)):
		_report(lines)
		return

	# The session returns the encoded bytes under "response". Reading "data" sent
	# an empty answer, which the core rejects with MSG_RETRY, and the old check
	# counted that retry as acceptance.
	# One accepted response is not the duel advancing. After an answer the core
	# emits a stream of batches and a new prompt can take several process() calls
	# to arrive, so this keeps calling until the engine asks for something again,
	# refusing a retry anywhere in between.
	var accepted_responses := 0
	var retried := false
	var advanced := false
	var current: Dictionary = response
	for round_index in range(3):
		var response_bytes: PackedByteArray = current.get("response", PackedByteArray())
		_check(lines, response_bytes.size() == 4, "response " + str(round_index + 1) + " is exactly four bytes")
		if response_bytes.size() != 4:
			break
		duel.call("respond", response_bytes)
		var next_prompt: Dictionary = {}
		var saw_frame := false
		for step in range(40):
			var batch: PackedByteArray = duel.call("process")
			var kinds := _frame_types(batch)
			if not kinds.is_empty():
				saw_frame = true
				_say(lines, "  after response " + str(round_index + 1) + ", call " + str(step + 1) + ": " + str(batch.size()) + " bytes, types " + ", ".join(kinds))
			if kinds.has(str(MSG_RETRY)):
				retried = true
				break
			if batch.is_empty():
				continue
			var ingested: Dictionary = session.ingest_batch(batch)
			if not bool(ingested.get("ok", false)):
				_check(lines, false, "the proof decoded the engine's messages after response " + str(round_index + 1) + " (" + str(ingested.get("error", "")) + ")")
				break
			for event in ingested.get("events", []):
				if str(event.get("kind", "")) == "prompt":
					next_prompt = event.get("prompt", {})
					break
			if not next_prompt.is_empty():
				break
		if retried:
			break
		_check(lines, saw_frame, "the engine sent something after response " + str(round_index + 1))
		if not saw_frame:
			break
		accepted_responses += 1
		if next_prompt.is_empty():
			break
		advanced = true
		_say(lines, "  the duel asked for something new after response " + str(round_index + 1) + ": " + str(next_prompt.get("kind", "?")))
		current = _first_legal_choice(session, next_prompt)
		if not bool(current.get("ok", false)):
			break

	_check(lines, not retried, "the engine did not answer any response with MSG_RETRY")
	_check(lines, accepted_responses >= 1, "the engine accepted a response")
	_check(lines, advanced, "the duel advanced to a new prompt after an accepted response, which is what a working duel does")
	_say(lines, "script misses: " + str(duel.call("script_misses")))
	_say(lines, "")
	if failures == 0:
		_say(lines, "RESULT: a real duel started, a real prompt was decoded and answered on this machine.")
	else:
		_say(lines, "RESULT: " + str(failures) + " check(s) failed. Send this screen back as it is.")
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
offset_left = 20.0
offset_top = 20.0
offset_right = 980.0
offset_bottom = 540.0
theme_override_font_sizes/font_size = 17
TSCN

# The decoder scripts live beside the Lua scripts, which is where
# ocg_duel_session.gd preloads them from; the engine only ever reads .lua there.
cp scripts/ocg_message_stream.gd "$P/scripts/"
cp scripts/ocg_prompt_decoder.gd "$P/scripts/"
cp scripts/ocg_duel_session.gd "$P/scripts/"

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

echo "=== card data, deliberately partial ==="
SRC_SCRIPTS=""
if [ -d ocg/scripts ]; then SRC_SCRIPTS="ocg/scripts"; fi
if [ -z "$SRC_SCRIPTS" ] && [ -d "$RUNNER_TEMP/cardscripts" ]; then SRC_SCRIPTS="$RUNNER_TEMP/cardscripts"; fi
if [ -f ocg/cards.bin ]; then cp ocg/cards.bin "$P/cards.bin"; fi

if [ -n "$SRC_SCRIPTS" ]; then
  for support in constant.lua utility.lua cards_specific_functions.lua archetype_setcode_constants.lua card_counter_constants.lua deprecated_functions.lua chain.lua; do
    [ -f "$SRC_SCRIPTS/$support" ] && cp "$SRC_SCRIPTS/$support" "$P/scripts/"
  done
  for id in 46986414 55144522 83764718 26202165 54652250 89631139; do
    for candidate in "$SRC_SCRIPTS/official/c$id.lua" "$SRC_SCRIPTS/c$id.lua" "$SRC_SCRIPTS/pre-errata/c$id.lua"; do
      if [ -f "$candidate" ]; then cp "$candidate" "$P/scripts/"; break; fi
    done
  done
fi
echo "cards.bin bytes: $(stat -c%s "$P/cards.bin" 2>/dev/null || echo missing)"
echo "script files: $(find "$P/scripts" -type f | wc -l)"
find "$P/scripts" -type f -printf "%f\n" | sort

echo "=== export templates ==="
TPL_DIR="$HOME/.local/share/godot/export_templates/4.8.stable"
mkdir -p "$TPL_DIR"
if [ ! -f "$TPL_DIR/windows_release_x86_64.exe" ]; then
  curl -sSL --fail --retry 3 -o templates.tpz "https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}/Godot_v${GODOT_VERSION}_export_templates.tpz"
  echo "templates download exit=$?"
  rm -rf /tmp/tpl && mkdir -p /tmp/tpl
  unzip -q -o templates.tpz -d /tmp/tpl
  cp /tmp/tpl/templates/* "$TPL_DIR/" 2>/dev/null
fi

echo "=== godot editor ==="
LINUX_GODOT="./Godot_v${GODOT_VERSION}_linux.x86_64"
if [ ! -x "$LINUX_GODOT" ]; then
  curl -sSL --fail -o godot-linux.zip "https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}/Godot_v${GODOT_VERSION}_linux.x86_64.zip"
  unzip -q -o godot-linux.zip
  chmod +x "$LINUX_GODOT"
fi

echo "=== export ==="
mkdir -p "$OUT"
timeout 300 "$LINUX_GODOT" --headless --path "$P" --export-release "Windows Desktop" "$PWD/$OUT/OCGDuelDuelProof.exe" > /tmp/export_duel.log 2>&1
echo "export exit=$?"
tail -10 /tmp/export_duel.log

echo "=== assemble ==="
cp "$P/bin/libocgduel.dll" "$OUT/" 2>/dev/null || true
cp "$P/bin/libocgbridge.dll" "$OUT/" 2>/dev/null || true
cp "$P/bin/ocgcore.dll" "$OUT/" 2>/dev/null || true
cp "$P/ocgduel.gdextension" "$OUT/" 2>/dev/null || true
# Card data is opt-in and the default is the safe one. A package built without
# it still loads the engine and still prints the two data lines; it cannot start
# a duel until cards.bin and scripts/ are placed beside the exe.
INCLUDE_DATA="${DUEL_PROOF_INCLUDE_DATA:-0}"
if [ "$INCLUDE_DATA" = "1" ]; then
  cp "$P/cards.bin" "$OUT/" 2>/dev/null || true
  cp -r "$P/scripts" "$OUT/" 2>/dev/null || true
  echo "card data INCLUDED: this package is for a local machine and must not be uploaded"
else
  echo "card data left OUT: the package loads the engine but cannot duel until data is added"
fi

cat > "$OUT/READ-ME-FIRST.txt" <<'README'
OCG duel proof
==============

Double-click OCGDuelDuelProof.exe. This one starts a real duel, not just the
engine.

Every line begins with PASS or FAIL. Read the RESULT line at the bottom.

The proof calls the engine repeatedly until a prompt arrives. Each call prints
one line, so you will see a few of these first:

  call 1: 50 bytes, types 90
  call 2: 50 bytes, types 90
  ...
  call 7: 120 bytes, types 11

The call numbers differ from machine to machine and from run to run; what
matters is that the last one carries type 11.

Type 90 is a draw, type 11 is a prompt. Nothing is wrong while the calls are
still draws. After the response, a type 2 or a new prompt means the engine took
the answer; a type 1 means it did not.

IF IT WORKED, the screen ends with:

  PASS  both decks accepted (42 cards each)
  PASS  a real engine prompt was decoded after 7 process() call(s)
  prompt kind: idle  player: 0
  PASS  a valid response was encoded
  PASS  the encoded response is exactly four bytes
  after response 1: 15 bytes, types 2
  PASS  the engine did not answer the response with MSG_RETRY
  PASS  the engine accepted the response and continued the duel
  RESULT: a real duel started, a real prompt was decoded and answered on this machine.

Type 1 is a retry: the engine did not accept the answer. If you see type 1, the
duel did not get past this point no matter what the earlier lines say.

IF IT DID NOT WORK, the first FAIL line says which step failed, and the last
line says how many checks failed. That is the answer to the question, not a
fault on your machine.

Also check the two data lines near the top. Each shows the full path and then
FOUND or NOT FOUND:

  cards.bin: C:/.../cards.bin  ->  FOUND
  scripts:   C:/.../scripts    ->  FOUND

This package ships WITHOUT the card database and the card scripts, so both
lines say NOT FOUND and the duel cannot start yet. That is deliberate: the card
data is not published. To run a real duel, put cards.bin and a scripts/ folder
beside OCGDuelDuelProof.exe from your own copy of the pinned data, then start it
again. The two lines should then say FOUND and the PASS lines should follow.

WHAT TO SEND BACK

A photo of the window, or the whole text copied out. Either is fine. The PASS
and FAIL lines are what matter.

WHAT IS IN THIS FOLDER

  OCGDuelDuelProof.exe   the proof
  libocgduel.dll         the Godot extension
  libocgbridge.dll       the bridge between the extension and the engine
  ocgcore.dll            the duel engine (stripped)
  ocgduel.gdextension    tells Godot which library to load
  READ-ME-FIRST.txt      this file

The "script misses" line counts Lua scripts the engine looked for and did not find.
It is expected to be nonzero in this data-free package: no Lua card scripts are
shipped. Supply the scripts directory from your own pinned data alongside the
executable before expecting the duel proof to pass.

Keep every file in the same folder. Windows will warn about an unknown
publisher; that is expected for an unsigned build.
README

echo "=== sizes ==="
find "$OUT" -maxdepth 1 -type f -printf "%f %s\n" | sort
echo "scripts bytes: $(du -sb "$OUT/scripts" 2>/dev/null | cut -f1)"
echo "proof total bytes: $(du -sb "$OUT" | cut -f1)"
( cd "$OUT" && zip -q -r ../OCGDuelDuelProof-windows.zip . )
echo "zip bytes: $(stat -c%s OCGDuelDuelProof-windows.zip)"

# The invariant, enforced where the package is made: a package that leaves this
# machine carries no card data. Only a local build that asked for it may.
if [ "${INCLUDE_DATA:-0}" != "1" ]; then
  if unzip -l OCGDuelDuelProof-windows.zip | awk '{print $4}' | grep -qiE '(^|/)cards\.bin$|\.lua$'; then
    echo "REFUSING: the package contains card data. Build without DUEL_PROOF_INCLUDE_DATA for anything that leaves this machine."
    exit 1
  fi
  echo "checked: the package carries no cards.bin and no .lua script"
fi
