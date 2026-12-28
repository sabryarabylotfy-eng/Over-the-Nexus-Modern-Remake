extends SceneTree
## Checks that the controller UI scene renders exactly the state it is given:
## one button per controller option id, and no action buttons for unsupported,
## error or unavailable states.

const UiScene = preload("res://scenes/duel/duel_controller_ui.tscn")

var failures := 0

class RejectingController extends RefCounted:
	var current_view: Dictionary
	func ui_state() -> Dictionary:
		return current_view.duplicate(true)
	func choose(_option_id: String) -> Dictionary:
		return {"ok": false, "error": "stale option id"}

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
		"player": 0,
		"prompt": null,
		"awaiting_player_input": true,
		"options": [{"id": "malformed:option", "kind": "action"}],
	})
	await process_frame
	_expect(ui.option_button_ids().is_empty(), "a null prompt fails closed without rendering options")

	ui.render({
		"state": "awaiting_choice",
		"message": "A verified idle prompt is awaiting a choice from player 0.",
		"player": 0,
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

	var rejecting := RejectingController.new()
	rejecting.current_view = {
		"state": "awaiting_choice",
		"player": 0,
		"prompt": {"player": 0, "kind": "idle"},
		"prompt_kind": "idle",
		"awaiting_player_input": true,
		"options": [],
	}
	ui.controller = rejecting
	ui._on_option_pressed("stale:option")
	_expect(ui.get_node("Margin/Column/MessageLabel").text.find("stale option id") != -1, "rejected choices retain visible feedback after state refresh")
	ui.controller = null


	ui.render({
		"state": "awaiting_choice",
		"message": "A verified battle prompt is awaiting a choice from player 1.",
		"player": 1,
		"prompt_kind": "opponent_turn",
		"prompt": {"player": 1, "kind": "opponent_turn"},
		"awaiting_player_input": false,
		"engine_actions_available": false,
		"events": [],
		"options": [],
	})
	await process_frame
	_expect(ui.option_button_ids().is_empty(), "seat 1 prompts never create human action buttons")
	_expect(ui.get_node("Margin/Column/PromptLabel").text == "opponent_turn prompt  |  player 1", "the sanitized opponent prompt remains visible without its payload")
	_expect(ui.get_node("Margin/Column/MessageLabel").text.find("AI opponent is not connected yet") != -1, "seat 1 clearly reports that opponent AI is not connected")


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
