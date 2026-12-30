extends SceneTree
## Main-project proof for the seat-only OCG GDExtension API.
## This intentionally stops after one valid response and a distinct host-owned next prompt.
## It is not AI, a full match, or proof of transactional response acceptance.

const Session = preload("res://scripts/ocg_duel_session.gd")
const SEED := 11
const MAX_POLL_CYCLES := 160
const CARDS_BIN := "res://ocg/cards.bin"
const CARD_SCRIPTS := "res://ocg/scripts"
const DESCRIPTOR := "res://addons/ocgduel/ocgduel.gdextension"
const LIBRARY_CANDIDATES := [
	"res://addons/ocgduel/bin/libocgduel.so",
	"res://addons/ocgduel/bin/libocgduel.dll",
	"res://addons/ocgduel/bin/libocgduel.dylib",
]
const DECK := [
	46986414, 46986414, 46986414, 46986414, 46986414,
	55144522, 55144522, 55144522, 83764718, 83764718,
	26202165, 26202165, 26202165, 54652250, 54652250,
	89631139, 89631139, 89631139, 89631139, 89631139,
	46986414, 46986414, 46986414, 46986414, 46986414,
	55144522, 55144522, 26202165, 26202165, 26202165,
	54652250, 54652250, 54652250, 89631139, 89631139,
	89631139, 46986414, 46986414, 46986414, 55144522,
	55144522, 55144522,
]

func _initialize() -> void:
	call_deferred("_run")

func _fail(reason: String) -> void:
	push_error("MAIN PROJECT SEAT DUEL TEST FAILED: " + reason)
	print("RESULT: failed — " + reason)
	quit(1)

func _library_present() -> bool:
	for path in LIBRARY_CANDIDATES:
		if FileAccess.file_exists(path):
			return true
	return false

func _first_legal_choice(session, prompt: Dictionary) -> Dictionary:
	var encoded: Dictionary = {"ok": false, "error": "unsupported first prompt"}
	var kind := str(prompt.get("kind", ""))
	if kind == "idle":
		for action in [7, 6, 3, 2, 1, 0, 8]:
			encoded = session.encode_idle_choice(prompt, action, 0)
			if bool(encoded.get("ok", false)):
				return encoded
	elif kind == "battle":
		for action in [2, 3, 1, 0]:
			encoded = session.encode_battle_choice(prompt, action, 0)
			if bool(encoded.get("ok", false)):
				return encoded
	return encoded

func _run() -> void:
	if not ClassDB.class_exists("OCGDuel"):
		_fail("the OCGDuel extension class is not registered in the main project")
		return
	if not FileAccess.file_exists(DESCRIPTOR) or not _library_present():
		_fail("the main-project extension descriptor or native library is missing")
		return
	if not FileAccess.file_exists(CARDS_BIN):
		_fail("the pinned card table is missing from the ephemeral CI data staging")
		return
	var scripts_path: String = ProjectSettings.globalize_path(CARD_SCRIPTS)
	var cards_path: String = ProjectSettings.globalize_path(CARDS_BIN)
	if not DirAccess.dir_exists_absolute(scripts_path):
		_fail("the pinned Lua card scripts directory is missing")
		return

	var duel = ClassDB.instantiate("OCGDuel")
	if duel == null:
		_fail("Godot registered OCGDuel but could not instantiate it")
		return
	if not bool(duel.call("open", SEED, scripts_path, cards_path)):
		_fail("the native duel failed to open: " + str(duel.call("last_error")))
		return
	var deck := PackedInt32Array(DECK)
	if not bool(duel.call("add_deck", 0, deck)) or not bool(duel.call("add_deck", 1, deck)):
		_fail("the native core rejected a test deck: " + str(duel.call("last_error")))
		return
	duel.call("start")
	if not bool(duel.call("seat_open", SEED)):
		_fail("the native seat host failed to open: " + str(duel.call("last_error")))
		return

	var sessions: Array = [Session.new(), Session.new()]
	var answered_seat := -1
	var answered_prompt_id := 0
	var advanced := false
	var polls := 0
	for cycle in range(MAX_POLL_CYCLES):
		# The owner of the last response polls first so it can handle a retry
		# before a different seat pumps the shared native duel.
		var first_seat := 0 if answered_seat < 0 else answered_seat
		var answered_this_cycle := false
		for offset in range(2):
			var seat := (first_seat + offset) % 2
			var view: Dictionary = sessions[seat].poll_seat(duel, seat)
			polls += 1
			if not bool(view.get("ok", false)):
				_fail("seat %d view was refused: %s" % [seat, str(view.get("error", ""))])
				return
			if bool(view.get("is_retry", false)):
				_fail("seat %d received an engine retry frame" % seat)
				return
			var current_prompt_id := int(view.get("prompt_id", 0))
			if answered_seat >= 0 and current_prompt_id > answered_prompt_id:
				advanced = true
				var decoded_prompt := false
				for pending_event in view.get("events", []):
					if str(pending_event.get("kind", "")) == "prompt":
						decoded_prompt = true
						var pending_prompt: Dictionary = pending_event.get("prompt", {})
						if int(pending_prompt.get("player", -1)) != seat:
							_fail("seat %d decoded a prompt owned by player %d" % [seat, int(pending_prompt.get("player", -1))])
							return
				print("PASS: native host returned a new seat-owned prompt to seat %d (prompt_id=%d, decoded_idle_or_battle=%s)" % [seat, current_prompt_id, str(decoded_prompt)])
				break
			for event in view.get("events", []):
				if str(event.get("kind", "")) == "raw_message" and int(event.get("type", -1)) == 1:
					_fail("the core emitted MSG_RETRY after the seat-view operation")
					return
				if str(event.get("kind", "")) != "prompt":
					continue
				var prompt: Dictionary = event.get("prompt", {})
				if int(prompt.get("player", -1)) != seat:
					_fail("seat %d received a prompt owned by player %d" % [seat, int(prompt.get("player", -1))])
					return
				var prompt_id := int(view.get("prompt_id", 0))
				if prompt_id <= 0:
					_fail("a real prompt reached seat %d without a native prompt_id" % seat)
					return
				if answered_seat < 0:
					var encoded := _first_legal_choice(sessions[seat], prompt)
					if not bool(encoded.get("ok", false)):
						_fail("the first real prompt had no supported legal response: " + str(encoded.get("error", "")))
						return
					var response: PackedByteArray = encoded.get("response", PackedByteArray())
					if response.size() != 4:
						_fail("the idle/battle response was not exactly four bytes")
						return
					var result: Dictionary = sessions[seat].answer(duel, seat, prompt_id, response)
					if not bool(result.get("ok", false)):
						_fail("the native seat host refused the shape-checked response: " + str(result.get("error", "")))
						return
					answered_seat = seat
					answered_prompt_id = prompt_id
					answered_this_cycle = true
					print("PASS: seat %d answered its first verified %s prompt (prompt_id=%d, response=%d)" % [seat, str(prompt.get("kind", "")), prompt_id, response.decode_s32(0)])
					break
				elif seat != answered_seat or prompt_id != answered_prompt_id:
					advanced = true
					print("PASS: the engine issued a distinct next prompt to seat %d (prompt_id=%d)" % [seat, prompt_id])
					break
			if advanced or answered_this_cycle:
				break
		if advanced:
			break

	if answered_seat < 0:
		_fail("no supported real prompt reached either seat within the poll budget")
		return
	if not advanced:
		_fail("the native host did not return a higher seat-owned prompt_id after the response within the poll budget")
		return
	print("RESULT: main project opened a real duel, answered one seat-owned prompt, and the native host returned a higher prompt_id for a seat-owned next prompt.")
	print("PROOF: polls=%d answered_seat=%d answered_prompt_id=%d" % [polls, answered_seat, answered_prompt_id])
	quit(0)
