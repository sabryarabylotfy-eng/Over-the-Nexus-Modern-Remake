extends SceneTree
## Main-project proof that DuelField starts the real OCG engine, renders a
## seat-0-safe field snapshot, and exposes a real engine-owned prompt.
## This does not claim opponent AI or a completed duel.

const FIELD_SCENE := "res://scenes/duel/duel_field.tscn"
const AWAITING_CHOICE := "awaiting_choice"

func _initialize() -> void:
	call_deferred("_run")

func _fail(reason: String) -> void:
	push_error("LIVE DUEL FIELD TEST FAILED: " + reason)
	print("RESULT: live duel field failed — " + reason)
	quit(1)

func _run() -> void:
	if not ClassDB.class_exists("OCGDuel"):
		_fail("main-project OCGDuel extension is not registered")
		return
	var field := load(FIELD_SCENE).instantiate()
	root.add_child(field)
	await process_frame
	if not bool(field.call("start_live_duel")):
		_fail("DuelField could not start a real duel: " + str(field.get("_status_label").text))
		return
	if not bool(field.get("_live_active")):
		_fail("DuelField did not remain connected to the live engine")
		return
	if field.get("_controllers").size() != 2:
		_fail("DuelField did not attach both fixed seat controllers")
		return
	var snapshot: Dictionary = field.get("state")
	var rival: Dictionary = snapshot.get("rival", {})
	if not rival.get("hand", []).is_empty():
		_fail("seat-1 hand identities were exposed to the seat-0 field")
		return
	if int(rival.get("hand_count", 0)) <= 0:
		_fail("the opponent hand count was not projected from the real engine")
		return
	var saw_prompt := false
	for cycle in range(160):
		field.call("_poll_live_controllers")
		for seat in range(2):
			var controller = field.get("_controllers")[seat]
			var view: Dictionary = controller.ui_state()
			var state_name := str(view.get("state", ""))
			if state_name == AWAITING_CHOICE:
				if int(view.get("prompt_id", 0)) <= 0:
					_fail("real prompt had no host-issued prompt ID")
					return
				if view.get("options", []).is_empty():
					_fail("real prompt did not expose any verified legal choices")
					return
				if seat == 0 and str(field.get("_status_label").text).find("Seat 0") < 0:
					_fail("seat-0 prompt was not routed to the human field")
					return
				saw_prompt = true
				break
			if state_name == "error" or state_name == "unsupported":
				_fail("seat %d did not safely handle the engine view: %s" % [seat, str(view.get("message", ""))])
				return
		if saw_prompt:
			break
		await process_frame
	if not saw_prompt:
		_fail("no real seat-owned prompt reached the field within the bounded poll window")
		return
	print("LIVE DUEL FIELD TESTS PASSED: native duel started; seat 0/1 attached; seat-0-safe zones rendered; opponent hand identities redacted; legal host-owned prompt exposed.")
	quit(0)
