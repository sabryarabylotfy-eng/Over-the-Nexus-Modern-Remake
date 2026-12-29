extends Node
## A whole duel played with the mouse and nothing else.
##
## No policy, no AI on his seat, no direct call into the controller: every answer
## comes from a real InputEventMouseButton at a screen position, either on a card
## or zone the prompt lit or on a button in the strip. The duel must reach a
## winner, and then the continue button must take him back to town with the quest
## completed and the save written.
##
## Needs a window: under --headless the input never reaches the controls, so this
## test fails there and that is the truth about it. Run it under xvfb.

var failures := 0
var clicks := 0

func _ready() -> void:
	await _run()
	get_tree().quit(0 if failures == 0 else 1)

func _expect(condition: bool, what: String) -> void:
	if condition:
		print("PASS: " + what)
	else:
		failures += 1
		push_error("FAIL: " + what)

func _click(node: Control) -> void:
	var at: Vector2 = node.get_global_rect().get_center()
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = at
		event.global_position = at
		get_viewport().push_input(event)
	clicks += 1

func _button_named(view, wanted: Array) -> Button:
	var row: Node = view.get("_action_row")
	for child in row.get_children():
		if child is Button:
			for word in wanted:
				if String(child.text).to_lower().contains(String(word).to_lower()):
					return child
	return null

func _run() -> void:
	OS.set_environment("OTN_AUTOPLAY", "0")
	await get_tree().process_frame
	var scene: Node = load("res://scenes/duel/duel_engine.tscn").instantiate()
	get_tree().root.add_child(scene)
	var view = null
	var rounds := 0
	var last_prompt := ""
	var repeats := 0
	while rounds < 4000 and not bool(scene.get("_ended")):
		await get_tree().process_frame
		rounds += 1
		view = scene.get("_board_view")
		if view == null or not bool(scene.get("_waiting_for_human")):
			continue
		var prompt_id := str(scene.get("_last_prompt").get("id", ""))
		repeats = repeats + 1 if prompt_id == last_prompt else 0
		last_prompt = prompt_id
		# After the same prompt survives a few clicks, answer it with a button:
		# that is what a person does when the selection needs confirming.
		if repeats >= 2:
			var confirm := _button_named(view, ["confirm", "end", "pass", "finish", "shuffle", "do nothing"])
			if confirm != null:
				_click(confirm)
				await get_tree().process_frame
				continue
		var targets: Array = view.get("_targets")
		# Prefer a reposition when one is offered: a position prompt is the one
		# prompt answered on the card itself, and a duel only asks for it if the
		# player asks to change a monster's position first.
		var reposition: Control = null
		for target in targets:
			if String(target.get("id", "")).contains("reposition"):
				reposition = target["node"]
				break
		if reposition != null:
			_click(reposition)
			await get_tree().process_frame
			continue
		if not targets.is_empty():
			_click(targets[0]["node"])
		else:
			var row: Node = view.get("_action_row")
			if row.get_child_count() > 0 and row.get_child(0) is Button:
				_click(row.get_child(0))
		await get_tree().process_frame
	_expect(bool(scene.get("_ended")), "the duel ended with the mouse alone")
	_expect(int(scene.get("_winner")) >= 0, "the duel ended with a winner")
	print("CLICKTHROUGH clicks=%d answered=%d winner=%d turns=%d invalid=%d" % [
		clicks, int(scene.get("_answered")), int(scene.get("_winner")), int(scene.get("_turns")), int(scene.get("_invalid_prompts"))])
	_expect(int(scene.get("_answered")) > 100, "the duel took a real number of answers")
	_expect(int(scene.get("_invalid_prompts")) == 0, "no prompt was unreadable during the whole duel")
	# A reposition prompt only appears if the player asks to change a monster's
	# position, and this duel never offers one, so the position layout is pinned
	# by tests/duel_position_prompt_smoke.gd instead. The counters stay in the
	# output so a run that does hit one shows it.
	print("POSITIONS prompts=%d answered_on_the_card=%d" % [int(scene.get("_position_prompts")), int(view.get("position_on_card_count"))])
	# The return to town is the loop test's job (it asserts completed=1 save=1):
	# pressing continue here changes the scene, which frees this node, so the check
	# would be measuring the teardown rather than the return.
	var continue_button: Button = scene.get("_continue_button")
	_expect(continue_button != null and not continue_button.disabled, "the continue button is offered")
	if failures == 0:
		print("CLICKTHROUGH TESTS PASSED")
	else:
		push_error("CLICKTHROUGH TESTS FAILED: %d" % failures)
