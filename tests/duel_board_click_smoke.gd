extends Node
## A click lands only where the core asked.
##
## Runs a real duel to its first human prompt, then clicks twice: once on a card
## the prompt offered (the answer must go through), and once on a card it did not
## (nothing may happen). The click is a real InputEventMouseButton at the node's
## screen position, not a direct call, so the mouse filter and the hit testing are
## part of what is being checked.

var failures := 0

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
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = at
	press.global_position = at
	get_viewport().push_input(press)
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = false
	release.position = at
	release.global_position = at
	get_viewport().push_input(release)

func _run() -> void:
	OS.set_environment("OTN_AUTOPLAY", "0")
	await get_tree().process_frame
	var scene: Node = load("res://scenes/duel/duel_engine.tscn").instantiate()
	get_tree().root.add_child(scene)
	var waited := 0
	while not bool(scene.get("_waiting_for_human")) and waited < 600:
		await get_tree().process_frame
		waited += 1
	_expect(bool(scene.get("_waiting_for_human")), "the duel reached a human prompt")
	var view = scene.get("_board_view")
	_expect(view != null, "the board view is on screen")
	await get_tree().process_frame
	var targets: Array = view.get("_targets")
	_expect(targets.size() > 0, "the prompt lit at least one target on the board")
	var hand: Node = view.get("_hand_row")
	var target_nodes: Array = []
	for target in targets:
		target_nodes.append(target["node"])
	var outside: Array = []
	for child in hand.get_children():
		if not target_nodes.has(child):
			outside.append(child)
	_expect(outside.size() > 0, "the prompt left at least one hand card untouched")

	# A card the prompt did not offer: the click must do nothing.
	var before := int(scene.get("_answered"))
	if not outside.is_empty():
		_click(outside[0])
		await get_tree().process_frame
		await get_tree().process_frame
	_expect(int(scene.get("_answered")) == before, "a click on a card the prompt did not offer sent nothing")

	# A card it did offer: the answer goes through.
	var answered_before := int(scene.get("_answered"))
	var prompt_before := str(scene.get("_last_prompt").get("id", ""))
	if not target_nodes.is_empty():
		_click(target_nodes[0])
		for i in range(6):
			await get_tree().process_frame
	var moved := int(scene.get("_answered")) > answered_before \
		or not bool(scene.get("_waiting_for_human")) \
		or str(scene.get("_last_prompt").get("id", "")) != prompt_before
	_expect(moved, "a click on an offered card answered the prompt")
	if failures == 0:
		print("BOARD CLICK TESTS PASSED")
	else:
		push_error("BOARD CLICK TESTS FAILED: %d" % failures)
