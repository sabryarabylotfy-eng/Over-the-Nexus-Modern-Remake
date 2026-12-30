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

func _is_new_prompt_for_seat(seat: int, prompt_id: int, last_seen_by_seat: Array, answered_seat: int, answered_prompt_id: int) -> bool:
	if seat < 0 or seat > 1 or prompt_id <= 0:
		return false
	if prompt_id <= int(last_seen_by_seat[seat]):
		return false
	if seat == answered_seat and prompt_id == answered_prompt_id:
		return false
	return true

func _test_prompt_identity() -> bool:
	var last_seen: Array[int] = [1, 0]
	# prompt_id=1 is new for seat 1 even though seat 0 also answered prompt 1.
	if not _is_new_prompt_for_seat(1, 1, last_seen, 0, 1):
		push_error("FAIL: prompt IDs must be compared per seat, not globally.")
		return false
	# The same seat/id pair is stale, while the next ID for that same seat is new.
	if _is_new_prompt_for_seat(0, 1, last_seen, 0, 1):
		push_error("FAIL: the just-answered seat/prompt pair must not count as new.")
		return false
	if not _is_new_prompt_for_seat(0, 2, last_seen, 0, 1):
		push_error("FAIL: a higher prompt ID for the same seat must count as new.")
		return false
	if _is_new_prompt_for_seat(1, 0, last_seen, 0, 1):
		push_error("FAIL: zero is not a valid host prompt ID.")
		return false
	print("PASS: prompt identity is scoped by (seat, prompt_id), not a global counter.")
	return true

func _run() -> void:
	if not _test_prompt_identity():
		_fail("the per-seat prompt identity regression failed")
		return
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
	var last_prompt_id_by_seat: Array[int] = [0, 0]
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
			# Keep a short, non-payload diagnostic trace after the first answer.
			# It records only controller state, seat-scoped prompt ID/retry, and
			# native host waiting/refusal counters; never prints prompt bytes.
			if answered_seat >= 0 and polls <= 18:
				print("TRACE: seat=%d state=%s prompt_id=%d retry=%s waiting=[%d,%d] refusals=[%d,%d,%d,%d]" % [
					seat, state_name, int(state.get("prompt_id", 0)), str(bool(state.get("is_retry", false))),
					int(duel.call("seat_waiting", 0)), int(duel.call("seat_waiting", 1)),
					int(duel.call("seat_refusals", 2)), int(duel.call("seat_refusals", 3)),
					int(duel.call("seat_refusals", 4)), int(duel.call("seat_refusals", 5)),
				])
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
				var unsupported_prompt_id: int = controller.current_prompt_id()
				if answered_seat >= 0 and unsupported_message.begins_with("Seat %d received unsupported prompt type " % seat) and _is_new_prompt_for_seat(seat, unsupported_prompt_id, last_prompt_id_by_seat, answered_seat, answered_prompt_id):
					last_prompt_id_by_seat[seat] = unsupported_prompt_id
					advanced = true
					print("PASS: seat %d received a subsequent host-owned unsupported prompt (prompt_id=%d); controller exposed no action" % [seat, unsupported_prompt_id])
					break
				_fail("seat %d failed closed before a supported answer/verified next prompt: %s" % [seat, unsupported_message])
				return
			if state_name == Controller.STATE_AWAITING_CHOICE:
				var prompt_id: int = controller.current_prompt_id()
				if answered_seat < 0:
					if not _is_new_prompt_for_seat(seat, prompt_id, last_prompt_id_by_seat, -1, 0):
						_fail("seat %d first prompt has an invalid or stale host prompt_id" % seat)
						return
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
					last_prompt_id_by_seat[seat] = answered_prompt_id
					answered_this_cycle = true
					print("PASS: seat %d controller submitted its first offered %s option (prompt_id=%d, option=%s)" % [seat, str(state.get("prompt_kind", "")), answered_prompt_id, ids[0]])
					break
				elif _is_new_prompt_for_seat(seat, prompt_id, last_prompt_id_by_seat, answered_seat, answered_prompt_id):
					last_prompt_id_by_seat[seat] = prompt_id
					advanced = true
					print("PASS: seat %d controller received a new seat-scoped prompt_id=%d after (seat=%d,prompt_id=%d)" % [seat, prompt_id, answered_seat, answered_prompt_id])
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
