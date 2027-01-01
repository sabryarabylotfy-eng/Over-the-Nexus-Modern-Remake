extends SceneTree
## Checks that the controller UI scene renders exactly the state it is given:
## one button per controller option id, and no action buttons for unsupported,
## error or unavailable states.

const UiScene = preload("res://scenes/duel/duel_controller_ui.tscn")

class FakeController:
	extends RefCounted
	var prompt_id := 501
	var choices: Array[Dictionary] = []

	func ui_state() -> Dictionary:
		return {
			"state": "awaiting_choice",
			"message": "Waiting for a choice.",
			"seat": 0,
			"player": 0,
			"prompt_id": prompt_id,
			"prompt_kind": "yesno",
			"awaiting_player_input": true,
			"engine_actions_available": true,
			"options": [
				{"id": "yesno:yes", "kind": "yes"},
				{"id": "yesno:no", "kind": "no"},
			],
		}

	func choose(option_id: String, expected_prompt_id: int) -> Dictionary:
		choices.append({"id": option_id, "prompt_id": expected_prompt_id})
		if expected_prompt_id != prompt_id:
			return {"ok": false, "error": "stale prompt id"}
		return {"ok": true, "error": ""}

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var ui = UiScene.instantiate()
	root.add_child(ui)
	await process_frame

	ui.render({})
	_expect(ui.option_button_ids().is_empty(), "an empty state renders no action buttons")

	ui.render({
		"state": "awaiting_choice",
		"message": "A verified idle prompt is awaiting a choice from player 0.",
		"player": 0,
		"seat": 0,
		"prompt_id": 501,
		"prompt_kind": "idle",
		"awaiting_player_input": true,
		"engine_actions_available": true,
		"options": [
			{"id": "idle:summon:0", "kind": "summon", "action_type": 0, "index": 0, "entry": {"code": 46986414}},
			{"id": "idle:to_battle:0", "kind": "to_battle", "action_type": 6, "index": 0, "entry": {}},
		],
	})
	await process_frame
	var ids: Array = ui.option_button_ids()
	_expect(ids.size() == 2, "one button per controller option")
	_expect(ids.has("idle:summon:0") and ids.has("idle:to_battle:0"), "buttons carry the controller's option ids")
	_expect(ui.option_button_prompt_ids() == [501, 501], "each UI button captures the prompt_id it was rendered for")

	# A named option (a race, an attribute, a number) renders the name the
	# controller published, not its raw kind, bit value or index.
	ui.render({
		"state": "awaiting_choice",
		"message": "A verified announce_race prompt is awaiting a choice from player 0.",
		"player": 0,
		"seat": 0,
		"prompt_id": 503,
		"prompt_kind": "announce_race",
		"awaiting_player_input": true,
		"engine_actions_available": true,
		"options": [
			{"id": "announce_race:dragon", "kind": "race", "action_type": -1, "index": 8192, "entry": {"label": "dragon", "value": 8192}},
			{"id": "announce_number:1", "kind": "number", "action_type": -1, "index": 1, "entry": {"label": "5", "value": 5}},
		],
	})
	await process_frame
	var labels: Array = []
	for child in ui.get_node("Margin/Column/OptionsBox").get_children():
		labels.append(str(child.text))
	_expect(labels.has("dragon"), "a named option renders its name")
	_expect(not labels.has("race  |  #8192"), "a named option does not fall back to its kind and bit value")
	_expect(labels.has("5"), "a number option renders the value the engine offered")

	# Keep a reference to a button rendered for prompt 501, then redraw the
	# UI for prompt 502. A delayed press must still submit its captured old ID.
	var fake_controller := FakeController.new()
	ui.set_controller(fake_controller)
	await process_frame
	var old_button: Button = ui.get_node("Margin/Column/OptionsBox").get_child(0)
	fake_controller.prompt_id = 502
	ui.render(fake_controller.ui_state())
	old_button.pressed.emit()
	_expect(fake_controller.choices.size() == 1, "a delayed old button invokes exactly one controller choice")
	_expect(fake_controller.choices[0].prompt_id == 501, "the delayed button keeps the prompt_id from its own render")
	_expect(fake_controller.prompt_id == 502, "the controller's current prompt remains newer than the delayed action")

	ui.render({
		"state": "unsupported",
		"message": "The engine is waiting on prompt type 16.",
		"player": -1,
		"prompt_kind": "",
		"awaiting_player_input": false,
		"engine_actions_available": false,
		"options": [],
	})
	await process_frame
	_expect(ui.option_button_ids().is_empty(), "an unsupported prompt renders no action buttons")
	_expect(ui.get_node("Margin/Column/StateLabel").text == "STATE: UNSUPPORTED", "the unsupported state is labelled")

	ui.render({
		"state": "unavailable",
		"message": "The OCG duel extension is not available.",
		"options": [],
		"awaiting_player_input": false,
	})
	await process_frame
	_expect(ui.option_button_ids().is_empty(), "a missing extension renders no action buttons")
	_expect(ui.get_node("Margin/Column/MessageLabel").text.find("not available") != -1, "the unavailable reason is shown")

	if failures == 0:
		print("DUEL CONTROLLER UI TESTS PASSED")
		quit(0)
	else:
		push_error("DUEL CONTROLLER UI TESTS FAILED: %d failure(s)" % failures)
		quit(1)

func _expect(condition: bool, description: String) -> void:
	if condition:
		print("PASS: " + description)
	else:
		failures += 1
		push_error("FAIL: " + description)
