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
## The built library, whichever platform this checkout was built for. The
## descriptor generator already emits windows/macos entries when those binaries
## exist, so a Windows or macOS build must not be reported as missing.
const LIBRARY_CANDIDATES := [
	"res://addons/ocgduel/bin/libocgduel.so",
	"res://addons/ocgduel/bin/libocgduel.dll",
	"res://addons/ocgduel/bin/libocgduel.dylib",
]

func _library_present() -> bool:
	for path in LIBRARY_CANDIDATES:
		if FileAccess.file_exists(path):
			return true
	return false

const SEED := 11
const MAX_CALLS := 40
## The core's retry frame. A response it could not use comes back as this and
## nothing else, so it must never be read as acceptance.
const MSG_RETRY := 1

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
	if not (FileAccess.file_exists(DESCRIPTOR) and _library_present()):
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
		var kinds := _frame_types(batch)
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

	var encoded: Dictionary = {}
	if str(prompt.get("kind", "")) == "idle":
		# A fresh duel's first idle prompt offers no summon, set or activation,
		# so the indexed lists are empty; the end phase is the choice that is
		# always offered.
		for action in [7, 6, 3, 2, 1, 0, 8]:
			encoded = session.encode_idle_choice(prompt, action, 0)
			if bool(encoded.get("ok", false)):
				break
	else:
		for action in [2, 3, 1, 0]:
			encoded = session.encode_battle_choice(prompt, action, 0)
			if bool(encoded.get("ok", false)):
				break
	_check(bool(encoded.get("ok", false)), "the project encoded a valid response" + ("" if bool(encoded.get("ok", false)) else " (" + str(encoded.get("error", "")) + ")"))
	if not bool(encoded.get("ok", false)):
		_finish()
		return

	# The session returns the encoded bytes under "response". Reading "data" here
	# handed the engine an empty answer, which the core rejects with MSG_RETRY,
	# and the old check counted that retry as acceptance. Both halves are fixed:
	# the bytes are sent, and the answer is inspected.
	# One accepted response is not the duel advancing. After an answer the core
	# emits a stream of batches and a new prompt can take several process() calls
	# to arrive, so this keeps calling until the engine asks for something again,
	# refusing a retry anywhere in between. That is the difference between "the
	# answer was taken" and "the duel moved on".
	var accepted_responses := 0
	var retried := false
	var advanced := false
	var current: Dictionary = encoded
	for round_index in range(3):
		var response_bytes: PackedByteArray = current.get("response", PackedByteArray())
		_check(response_bytes.size() == 4, "response " + str(round_index + 1) + " is exactly four bytes")
		if response_bytes.size() != 4:
			break
		duel.call("respond", response_bytes)
		var next_prompt: Dictionary = {}
		var saw_frame := false
		for step in range(MAX_CALLS):
			var batch: PackedByteArray = duel.call("process")
			var kinds := _frame_types(batch)
			if not kinds.is_empty():
				saw_frame = true
				print("  after response " + str(round_index + 1) + ", call " + str(step + 1) + ": " + str(batch.size()) + " bytes, types " + ", ".join(kinds))
			if kinds.has(str(MSG_RETRY)):
				retried = true
				break
			if batch.is_empty():
				continue
			var ingested: Dictionary = session.ingest_batch(batch)
			if not bool(ingested.get("ok", false)):
				_check(false, "the project's decoder accepted the engine's messages after response " + str(round_index + 1) + " (" + str(ingested.get("error", "")) + ")")
				break
			for event in ingested.get("events", []):
				if str(event.get("kind", "")) == "prompt":
					next_prompt = event.get("prompt", {})
					break
			if not next_prompt.is_empty():
				break
		if retried:
			break
		_check(saw_frame, "the engine sent something after response " + str(round_index + 1))
		if not saw_frame:
			break
		accepted_responses += 1
		if next_prompt.is_empty():
			break
		advanced = true
		print("  the duel asked for something new after response " + str(round_index + 1) + ": " + str(next_prompt.get("kind", "?")))
		current = _first_legal_choice(session, next_prompt)
		if not bool(current.get("ok", false)):
			break

	_check(not retried, "the engine did not answer any response with MSG_RETRY")
	_check(accepted_responses >= 1, "the engine accepted a response")
	_check(advanced, "the duel advanced to a new prompt after an accepted response, which is what a working duel does")
	print("script misses: " + str(duel.call("script_misses")))
	_finish()
