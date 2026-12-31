extends SceneTree
## Starts the real OCG engine through DuelField, then checks that a live
## seat-owned prompt reaches the player-facing controller without exposing
## opponent hand identities to the human field.
##
## The panel checks are the ones that would have caught a real defect: the
## prompt panel used to be rebuilt on every 200ms poll, which freed a button
## between mouse-down and mouse-up so an ordinary click never fired, emptied
## the scroll of a long option list, and wiped the refusal message. This test
## presses a button with real mouse input held across a poll, and it proves its
## own guards can fail by injecting the faults they are meant to catch.

func _initialize() -> void:
	call_deferred("_run")

const LEAKED_CARD := 46986414

func _fail(reason: String) -> void:
	push_error("LIVE DUEL FIELD TEST FAILED: " + reason)
	print("RESULT: live duel field failed — " + reason)
	quit(1)

# ---------------------------------------------------------------- self-checks

## The guard the field's own redaction check uses, isolated so a leaked
## snapshot can be fed to it on purpose.
func _hand_failures(snapshot: Dictionary) -> Array[String]:
	var failures: Array[String] = []
	var player: Dictionary = snapshot.get("player", {})
	var rival: Dictionary = snapshot.get("rival", {})
	if player.get("hand", []).is_empty():
		failures.append("the player's hand was not projected at all")
	for code in rival.get("hand", []):
		if int(code) != 0:
			failures.append("seat-1 hand identities were exposed to the seat-0 field")
			break
	if int(rival.get("hand_count", 0)) != player.get("hand", []).size():
		failures.append("the opponent hand count does not match the projected hand size")
	return failures

## The panel must show exactly one button per legal option, and none of those
## buttons may be freed or queued for deletion while it is on screen.
func _prompt_binding_failures(buttons: Array, ids: Array) -> Array[String]:
	var failures: Array[String] = []
	if buttons.size() != ids.size():
		failures.append("the panel has %d buttons for %d legal options" % [buttons.size(), ids.size()])
	for index in mini(buttons.size(), ids.size()):
		var button: Variant = buttons[index]
		if not is_instance_valid(button):
			failures.append("button %d was freed while it was on screen" % index)
		elif (button as Button).is_queued_for_deletion():
			failures.append("button %d is queued for deletion while it is on screen" % index)
	return failures

func _run_self_checks() -> void:
	var clean := {
		"player": {"hand": [111, 222, 333, 444, 555]},
		"rival": {"hand": [0, 0, 0, 0, 0], "hand_count": 5},
	}
	var leaked: Dictionary = clean.duplicate(true)
	leaked["rival"]["hand"][2] = LEAKED_CARD
	var clean_failures := _hand_failures(clean)
	var leaked_failures := _hand_failures(leaked)
	if not clean_failures.is_empty() or leaked_failures.size() != 1:
		_fail("the hand-redaction guard did not discriminate a clean snapshot from a leaked one (%d / %d)" % [clean_failures.size(), leaked_failures.size()])
		return
	print("SELF-CHECK HAND LEAK: injected %d into rival.hand, guard reported: %s" % [LEAKED_CARD, leaked_failures[0]])

	# A seat-1 prompt must never be presented as the human's turn.
	var seat1_view := {"state": "awaiting_choice", "player": 1, "prompt_id": 7, "options": []}
	var seat0_view := {"state": "awaiting_choice", "player": 0, "prompt_id": 8, "options": []}
	if not (field_human_prompt_view([seat1_view, {}]) as Dictionary).is_empty():
		_fail("a seat-1 prompt was accepted as the human prompt")
		return
	if (field_human_prompt_view([seat0_view, {}]) as Dictionary).is_empty():
		_fail("a seat-0 prompt was refused as the human prompt")
		return
	print("SELF-CHECK SEAT ROUTING: a seat-1 prompt is refused and a seat-0 prompt is accepted")

	# The button binding must fail on a count mismatch and on a freed button.
	var live_button := Button.new()
	root.add_child(live_button)
	var freed_button := Button.new()
	root.add_child(freed_button)
	freed_button.queue_free()
	var mismatched := _prompt_binding_failures([live_button], ["a", "b"])
	var freed := _prompt_binding_failures([freed_button], ["a"])
	if mismatched.size() != 1 or freed.size() != 1:
		_fail("the button-binding guard did not report a count mismatch and a freed button (%d / %d)" % [mismatched.size(), freed.size()])
		return
	live_button.queue_free()
	print("SELF-CHECK BUTTON BINDING: a count mismatch and a freed button are both reported")

# The field's own routing rule, called through the scene script.
func field_human_prompt_view(views: Array) -> Dictionary:
	var script: GDScript = load("res://scripts/duel_field.gd")
	return script.human_prompt_view(views)

# ---------------------------------------------------------------- real input

func _press(button: Button) -> bool:
	# Real input across frames, held longer than one 200ms poll. Under the old
	# rebuild-every-poll panel the button was freed before the release landed and
	# pressed never fired.
	var point := button.get_global_rect().get_center()
	if button.get_global_rect().size.x <= 0.0 or button.get_global_rect().size.y <= 0.0:
		_fail("the prompt button has no on-screen size, so a real press cannot land on it")
		return false
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	root.push_input(motion, true)
	await process_frame
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.button_mask = MOUSE_BUTTON_MASK_LEFT
	down.position = point
	down.global_position = point
	root.push_input(down, true)
	await create_timer(0.35).timeout
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = point
	up.global_position = point
	root.push_input(up, true)
	await process_frame
	return true

func _buttons_in(actions: VBoxContainer) -> Array[Button]:
	var found: Array[Button] = []
	for child in actions.get_children():
		if child is Button:
			found.append(child as Button)
	return found

# ---------------------------------------------------------------- real path

func _run() -> void:
	_run_self_checks()
	if not ClassDB.class_exists("OCGDuel"):
		_fail("main-project OCGDuel extension is not registered")
		return
	var field: Node = load("res://scenes/duel/duel_field.tscn").instantiate()
	root.add_child(field)
	await process_frame
	if not bool(field.call("start_live_duel", 11)):
		_fail("DuelField could not start a real duel: " + str(field.get("_status_label").text))
		return
	if not bool(field.get("_live_active")):
		_fail("DuelField did not remain connected to the live engine")
		return
	if field.get("_controllers").size() != 2:
		_fail("DuelField did not attach both fixed seat controllers")
		return
	var snapshot: Dictionary = field.get("state")
	var player: Dictionary = snapshot.get("player", {})
	var rival: Dictionary = snapshot.get("rival", {})
	if player.get("hand", []).size() != 5:
		_fail("the player's opening hand was not projected from the real engine")
		return
	for failure in _hand_failures(snapshot):
		_fail(failure)
		return
	var saw_prompt := false
	for _cycle in range(160):
		field.call("_poll_live_controllers")
		for seat in range(2):
			var controller = field.get("_controllers")[seat]
			var view: Dictionary = controller.ui_state()
			var state_name := str(view.get("state", ""))
			if state_name == "awaiting_choice":
				if int(view.get("prompt_id", 0)) <= 0:
					_fail("real prompt had no host-issued prompt ID")
					return
				if view.get("options", []).is_empty():
					_fail("real prompt did not expose verified legal choices")
					return
				if seat != 0:
					_fail("fixed test seed 11 did not route the opening prompt to human seat 0")
					return
				if str(field.get("_status_label").text).find("Seat 0") < 0:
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

	var controllers: Array = field.get("_controllers")
	var human_controller: RefCounted = controllers[0]
	var actions: VBoxContainer = field.get("_prompt_actions") as VBoxContainer
	var options_now: Array = human_controller.call("ui_state").get("options", [])
	var ids_now: Array[String] = []
	for option in options_now:
		ids_now.append(str(option.get("id", "")))
	var buttons_before := _buttons_in(actions)
	for failure in _prompt_binding_failures(buttons_before, ids_now):
		_fail(failure)
		return
	if buttons_before.is_empty():
		_fail("the human prompt showed no Field button")
		return

	# The panel must survive further polls unchanged: same instances, still live.
	var watched: Button = buttons_before[0]
	var prompt_before := int(human_controller.call("ui_state").get("prompt_id", 0))
	for _extra in 3:
		field.call("_poll_live_controllers")
		await process_frame
	var prompt_after := int(human_controller.call("ui_state").get("prompt_id", 0))
	if prompt_after == prompt_before:
		if not is_instance_valid(watched):
			_fail("the prompt panel rebuilt and freed its button while the same prompt was still open")
			return
		if watched.is_queued_for_deletion():
			_fail("the prompt panel queued its button for deletion while the same prompt was still open")
			return
		if not _buttons_in(actions).has(watched):
			_fail("the prompt panel replaced its button while the same prompt was still open")
			return
		print("PASS: the prompt panel kept the same button instance across three extra live polls.")

	var prompt_submitted := false
	for _choice_cycle in range(64):
		var view: Dictionary = human_controller.call("ui_state")
		if str(view.get("state", "")) != "awaiting_choice":
			break
		var options: Array = view.get("options", [])
		var ids: Array[String] = []
		for option in options:
			ids.append(str(option.get("id", "")))
		var buttons := _buttons_in(actions)
		for failure in _prompt_binding_failures(buttons, ids):
			_fail(failure)
			return
		var chosen_index := -1
		# Multi-card prompts expose Submit only after the required minimum is
		# selected. Prefer it whenever it becomes available.
		for option_index in range(options.size()):
			var option: Dictionary = options[option_index]
			if str(option.get("kind", "")) == "submit":
				chosen_index = option_index
				break
		if chosen_index < 0:
			for option_index in range(options.size()):
				var option: Dictionary = options[option_index]
				var kind := str(option.get("kind", ""))
				if kind == "cancel" or (kind == "card" and bool(option.get("selected", false))):
					continue
				chosen_index = option_index
				break
		if chosen_index < 0:
			_fail("the human prompt had no actionable Field button")
			return
		var pressed: bool = await _press(buttons[chosen_index])
		if not pressed:
			return
		# The button callback and controller response dispatch are synchronous
		# with the release. Check the accepted action before the next live poll
		# replaces the transient status text with the waiting-for-prompt state.
		view = human_controller.call("ui_state")
		var after_state := str(view.get("state", ""))
		if after_state == "ready":
			if str(field.get("_status_label").text).find("Action sent to the OCG engine") < 0:
				_fail("the Field did not report the accepted player action")
				return
			prompt_submitted = true
			break
		if after_state != "awaiting_choice":
			_fail("the Field button left the controller in an unexpected state: " + after_state)
			return
		await process_frame
	if not prompt_submitted:
		_fail("the player-facing Field button did not submit a complete legal response")
		return
	print("PASS: a real mouse press held 0.35s submitted a legal answer through the host-issued prompt ID.")
	# Every live error used to end the session with the Start Duel button still
	# disabled, which is a dead end in that scene. Disable it first so the check
	# is not passing on a button that was never disabled.
	var start_button: Button = field.get("_start_button")
	if start_button == null:
		_fail("the field has no Start Duel button")
		return
	start_button.disabled = true
	field.call("_end_live_session", "test: session ended on purpose")
	if bool(field.get("_live_active")):
		_fail("ending a live session left the field connected to the engine")
		return
	if start_button.disabled:
		_fail("a live session that ended left Start Duel disabled with no way back")
		return
	if not (field.get("_preview") as Control).visible:
		_fail("a live session that ended did not return the field to its preview")
		return
	print("PASS: a live session that ends re-enables Start Duel and returns the preview instead of leaving a dead button.")
	print("LIVE DUEL FIELD TESTS PASSED: real duel started; fixed seats attached; live field projected through viewer seat 0; opponent hand identities redacted; a host-owned legal prompt reached the field; the prompt panel kept its button instances across polls; a real 0.35s mouse press on a Field button submitted an accepted player action.")
	quit(0)
