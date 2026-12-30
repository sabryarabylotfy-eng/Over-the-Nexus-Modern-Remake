extends SceneTree
## Starts the real OCG engine through DuelField, then checks that a live
## seat-owned prompt reaches the player-facing controller without exposing
## opponent hand identities to the human field.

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
	for code in rival.get("hand", []):
		if int(code) != 0:
			_fail("seat-1 hand identities were exposed to the seat-0 field")
			return
	if int(rival.get("hand_count", 0)) != 5:
		_fail("the opponent opening hand count was not projected")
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
	var prompt_submitted := false
	for _choice_cycle in range(64):
		var view: Dictionary = human_controller.call("ui_state")
		if str(view.get("state", "")) != "awaiting_choice":
			break
		var options: Array = view.get("options", [])
		var actions: VBoxContainer = field.get("_prompt_actions") as VBoxContainer
		var buttons: Array[Button] = []
		for child in actions.get_children():
			if child is Button:
				buttons.append(child as Button)
		if buttons.size() != options.size():
			_fail("the visible Field buttons do not match the controller's legal options")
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
		buttons[chosen_index].emit_signal("pressed")
		# The button callback and controller response dispatch are synchronous.
		# Check the accepted action before the next frame's live poll replaces
		# the transient status text with the normal waiting-for-prompt state.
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
	print("PASS: a visible seat-0 Field button submitted a legal answer through the host-issued prompt ID.")
	print("LIVE DUEL FIELD TESTS PASSED: real duel started; fixed seats attached; live field projected through viewer seat 0; opponent hand identities redacted; a host-owned legal prompt reached the field; a visible Field button submitted an accepted player action.")
	quit(0)
