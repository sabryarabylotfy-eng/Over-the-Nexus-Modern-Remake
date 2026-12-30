extends SceneTree
## Main-project proof for the seat-only OCG GDExtension API.
## This intentionally stops after one valid response and a distinct host-owned next prompt.
## It is not AI, a full match, or proof of transactional response acceptance.

const Controller = preload("res://scripts/duel_controller.gd")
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

	var controllers: Array = [Controller.new(), Controller.new()]
	for seat in range(2):
		if not controllers[seat].attach(duel, seat):
			_fail("seat %d controller could not attach: %s" % [seat, controllers[seat].message])
			return

	var answered_seat := -1
	var answered_prompt_id := 0
	var advanced := false
	var polls := 0
	for cycle in range(MAX_POLL_CYCLES):
		var first_seat := 0 if answered_seat < 0 else answered_seat
		var answered_this_cycle := false
		for offset in range(2):
			var seat := (first_seat + offset) % 2
			var controller = controllers[seat]
			var state: Dictionary = controller.poll()
			polls += 1
			var state_name := str(state.get("state", ""))
			if state_name == Controller.STATE_ERROR or state_name == Controller.STATE_UNAVAILABLE:
				_fail("seat %d controller failed closed: %s" % [seat, str(state.get("message", ""))])
				return
			if state_name == Controller.STATE_ENDED:
				if answered_seat < 0:
					_fail("the duel ended before any real prompt could be answered")
					return
				advanced = true
				print("PASS: the controller observed a terminal engine state after the submitted answer")
				break
			if state_name == Controller.STATE_UNSUPPORTED:
				var unsupported_message := str(state.get("message", ""))
				if answered_seat >= 0 and unsupported_message.begins_with("Seat %d received unsupported prompt type " % seat):
					advanced = true
					print("PASS: seat %d received a subsequent host-owned unsupported prompt; controller exposed no action" % seat)
					break
				_fail("seat %d failed closed before a supported answer/verified next prompt: %s" % [seat, unsupported_message])
				return
			if state_name == Controller.STATE_AWAITING_CHOICE:
				var prompt_id: int = controller.current_prompt_id()
				if answered_seat < 0:
					var ids: Array[String] = controller.option_ids()
					if ids.is_empty() or prompt_id <= 0:
						_fail("seat %d received an actionable prompt without legal option ids/prompt_id" % seat)
						return
					var choice: Dictionary = controller.choose(ids[0], prompt_id)
					if not bool(choice.get("ok", false)):
						_fail("the controller/native host refused its first legal option: " + str(choice.get("error", "")))
						return
					answered_seat = seat
					answered_prompt_id = int(choice.get("prompt_id", prompt_id))
					answered_this_cycle = true
					print("PASS: seat %d controller submitted its first offered %s option (prompt_id=%d, option=%s)" % [seat, str(state.get("prompt_kind", "")), answered_prompt_id, ids[0]])
					break
				elif prompt_id > answered_prompt_id:
					advanced = true
					print("PASS: seat %d controller received a higher, distinct prompt_id=%d" % [seat, prompt_id])
					break
			if state_name == Controller.STATE_READY:
				continue
		if advanced:
			break
		if answered_this_cycle:
			continue

	if answered_seat < 0:
		_fail("no supported real prompt reached either seat within the poll budget")
		return
	if not advanced:
		_fail("the controller did not observe a later seat-owned prompt or terminal state after the response within the poll budget")
		return
	print("RESULT: main project opened a real duel, answered through DuelController, and observed a subsequent host-owned prompt or terminal state.")
	print("PROOF: polls=%d answered_seat=%d answered_prompt_id=%d" % [polls, answered_seat, answered_prompt_id])
	quit(0)
