extends SceneTree
## Does the main game project play a real duel through the native engine?
##
## The load smoke proves the extension loads. This proves the game project can
## drive it: open a duel from the project's own data paths, start it, process
## the engine until it asks for something, decode that prompt with the
## project's own decoder, answer it, and see the engine accept the answer and
## continue.
##
## It runs headless and needs no window, no scene and no player-facing UI. When
## the extension is not built it prints one line saying so and exits 0, the same
## convention as the load smoke, so a checkout without a local build stays
## green. With the extension built, anything short of the full sequence fails.

const Session = preload("res://scripts/ocg_duel_session.gd")

const CARDS_BIN := "res://ocg/cards.bin"
const CARD_SCRIPTS := "res://ocg/scripts"
const DESCRIPTOR := "res://addons/ocgduel/ocgduel.gdextension"
const LIBRARY := "res://addons/ocgduel/bin/libocgduel.so"

const SEED := 11
const MAX_CALLS := 40

# A fixed two-deck duel: identical decks, every card from the pinned BabelCDB
# export, so the run is deterministic and needs no legacy deck file.
const DECK := [
	46986414, 46986414, 46986414, 46986414, 46986414,
	55144522, 55144522, 55144522,
	83764718, 83764718,
	26202165, 26202165, 26202165,
	54652250, 54652250,
	89631139, 89631139, 89631139, 89631139, 89631139,
	46986414, 46986414, 46986414, 46986414, 46986414,
	55144522, 55144522,
	26202165, 26202165, 26202165,
	54652250, 54652250, 54652250,
	89631139, 89631139, 89631139,
	46986414, 46986414, 46986414,
	55144522, 55144522, 55144522,
]

var failures := 0

func _check(ok: bool, line: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + line)
	if not ok:
		failures += 1

func _finish() -> void:
	print("----")
	if failures == 0:
		print("RESULT: the game project opened a real duel, decoded a real prompt and answered it.")
	else:
		print("RESULT: " + str(failures) + " check(s) failed.")
	print("EXIT=" + str(1 if failures > 0 else 0))
	quit(1 if failures > 0 else 0)

func _init() -> void:
	if not ClassDB.class_exists("OCGDuel"):
		print("SKIPPED: the OCGDuel extension is not built, so the game project cannot drive a duel.")
		quit(0)
		return
	if not (FileAccess.file_exists(DESCRIPTOR) and FileAccess.file_exists(LIBRARY)):
		print("SKIPPED: OCGDuel is registered but this project's descriptor or library is missing.")
		quit(0)
		return

	var cards_path: String = ProjectSettings.globalize_path(CARDS_BIN)
	var scripts_path: String = ProjectSettings.globalize_path(CARD_SCRIPTS)
	if not FileAccess.file_exists(CARDS_BIN):
		_check(false, "the card database exists at " + cards_path)
		_finish()
		return
	if not DirAccess.dir_exists_absolute(scripts_path):
		_check(false, "the card scripts directory exists at " + scripts_path)
		_finish()
		return
	print("cards.bin: " + cards_path)
	print("scripts:   " + scripts_path)

	var duel = ClassDB.instantiate("OCGDuel")
	_check(duel != null, "OCGDuel instantiated")
	if duel == null:
		_finish()
		return

	var opened := bool(duel.call("open", SEED, scripts_path, cards_path))
	_check(opened, "engine opened a duel" + ("" if opened else " (" + str(duel.call("last_error")) + ")"))
	if not opened:
		_finish()
		return

	var deck := PackedInt32Array(DECK)
	var seat0 := bool(duel.call("add_deck", 0, deck))
	var seat1 := bool(duel.call("add_deck", 1, deck))
	_check(seat0 and seat1, "both decks accepted (" + str(deck.size()) + " cards each)")
	if not (seat0 and seat1):
		_finish()
		return

	duel.call("start")
	var session = Session.new()
	var prompt: Dictionary = {}
	var calls := 0
	for step in range(MAX_CALLS):
		var batch: PackedByteArray = duel.call("process")
		calls += 1
		var kinds: Array[String] = []
		var offset := 0
		while offset + 4 <= batch.size():
			var length := batch.decode_u32(offset)
			offset += 4
			if length == 0 or offset + length > batch.size():
				break
			kinds.append(str(batch[offset]))
			offset += length
		print("call " + str(calls) + ": " + str(batch.size()) + " bytes, types " + (", ".join(kinds) if kinds.size() > 0 else "none"))
		var ingested: Dictionary = session.ingest_batch(batch)
		if not bool(ingested.get("ok", false)):
			_check(false, "the project's decoder accepted the engine's messages (" + str(ingested.get("error", "")) + ")")
			_finish()
			return
		for event in ingested.get("events", []):
			if str(event.get("kind", "")) == "prompt":
				prompt = event.get("prompt", {})
				break
		if not prompt.is_empty():
			break

	_check(not prompt.is_empty(), "the project decoded a real engine prompt after " + str(calls) + " process() call(s)")
	if prompt.is_empty():
		_finish()
		return
	print("prompt kind: " + str(prompt.get("kind", "?")) + "  player: " + str(prompt.get("player", "?")))

	var response: Dictionary = {}
	if str(prompt.get("kind", "")) == "idle":
		# A fresh duel's first idle prompt offers no summon, set or activation,
		# so the indexed lists are empty; the end phase is the choice that is
		# always offered.
		for action in [7, 6, 3, 2, 1, 0, 8]:
			response = session.encode_idle_choice(prompt, action, 0)
			if bool(response.get("ok", false)):
				break
	else:
		for action in [2, 3, 1, 0]:
			response = session.encode_battle_choice(prompt, action, 0)
			if bool(response.get("ok", false)):
				break
	_check(bool(response.get("ok", false)), "the project encoded a valid response" + ("" if bool(response.get("ok", false)) else " (" + str(response.get("error", "")) + ")"))
	if not bool(response.get("ok", false)):
		_finish()
		return

	duel.call("respond", response.get("data", PackedByteArray()))
	var next_batch: PackedByteArray = duel.call("process")
	_check(next_batch.size() > 0, "the engine accepted the response and sent " + str(next_batch.size()) + " more bytes")
	print("script misses: " + str(duel.call("script_misses")))
	_finish()
