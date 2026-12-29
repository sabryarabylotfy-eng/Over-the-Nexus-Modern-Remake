extends SceneTree
## Checks that the controller UI scene renders exactly the state it is given:
## one button per controller option id, and no action buttons for unsupported,
## error or unavailable states.

const UiScene = preload("res://scenes/duel/duel_controller_ui.tscn")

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
