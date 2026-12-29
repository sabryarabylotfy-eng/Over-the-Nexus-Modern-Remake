extends Node
## A position change is answered on the card it changes.
##
## Plays a real duel with real mouse clicks until a monster of his stands on his
## own field, then hands the board a position prompt for that monster's code and
## clicks the choice with a real InputEventMouseButton. What is being checked is
## the layout and the hit target: the two choices must live inside the monster's
## own zone, and a click anywhere else must send nothing.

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

func _first_monster_zone(view) -> int:
	var entries: Array = view.get("_you_zone_entries")
	for i in range(min(5, entries.size())):
		var entry: Dictionary = entries[i]
		if not entry.is_empty() and int(entry.get("code", 0)) > 0:
			return i
	return -1

func _inside(node: Node, ancestor: Node) -> bool:
	var walk := node
	while walk != null:
		if walk == ancestor:
			return true
		walk = walk.get_parent()
	return false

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

	# Play on with the mouse until one of his monsters is on his own field.
	var prompts := 0
	while _first_monster_zone(view) < 0 and prompts < 80:
		var targets: Array = view.get("_targets")
		if targets.is_empty():
			var button = view.get("_continue_button")
			if button != null and button.is_visible_in_tree():
				_click(button)
			else:
				break
		else:
			_click(targets[0]["node"])
		for i in range(4):
			await get_tree().process_frame
		prompts += 1
	var zone := _first_monster_zone(view)
	_expect(zone >= 0, "one of his monsters stands on his own field")
	if zone < 0:
		push_error("POSITION PROMPT TESTS FAILED: %d" % failures)
		return
	var code := int((view.get("_you_zone_entries") as Array)[zone].get("code", 0))
	var slot: Node = (view.get("_you_zones") as Array)[0][zone]

	# Freeze the duel: the engine re-hands the board its real prompt every poll,
	# and this test is about what the board draws for a position prompt.
	scene.set_process(false)
	var got: Array = []
	var record := func(option_id: String) -> void:
		got.append(option_id)
	view.set_options([
		{"id": "position:1", "label": "Attack"},
		{"id": "position:4", "label": "Defense"},
	], record, "position", code)
	await get_tree().process_frame

	_expect(int(view.get("position_on_card_count")) == 1, "the position prompt was answered on the card")
	var targets: Array = view.get("_targets")
	var ids: Array = []
	for target in targets:
		ids.append(str(target.get("id", "")))
	_expect(targets.size() == 2, "the card offers exactly the two positions the core named (got %d: %s)" % [targets.size(), str(ids)])
	var on_card := 0
	for target in targets:
		if _inside(target["node"], slot):
			on_card += 1
	_expect(on_card == 2, "both choices sit inside the monster's own zone")
	var strip: Node = view.get("_action_row")
	var in_strip := 0
	for target in targets:
		if _inside(target["node"], strip):
			in_strip += 1
	_expect(in_strip == 0, "neither choice was left behind in the strip at the bottom")
	_expect(slot.get_child_count() > 1, "the choices are drawn over the monster's own card")

	# The lit monster is not a button: clicking the card itself must send nothing.
	_click(slot)
	await get_tree().process_frame
	print("AFTER-SLOT-CLICK got=%s slotrect=%s" % [str(got), str(slot.get_global_rect())])
	_expect(got.is_empty(), "a click on the lit monster itself answered nothing")

	# A click on a zone the prompt did not name must send nothing.
	var other_slot: Node = (view.get("_you_zones") as Array)[0][(zone + 1) % 5]
	_click(other_slot)
	await get_tree().process_frame
	_expect(got.is_empty(), "a click on another zone answered nothing")

	# The choice itself, clicked where a person would click it.
	_click(targets[1]["node"])
	await get_tree().process_frame
	_expect(got == ["position:4"], "clicking the choice on the card sent that exact option id")

	var shot := OS.get_environment("OTN_POSITION_SHOT")
	if shot != "":
		await get_tree().process_frame
		var image: Image = get_viewport().get_texture().get_image()
		image.save_png(shot)
		print("SHOT " + shot)

	if failures == 0:
		print("POSITION PROMPT TESTS PASSED")
	else:
		push_error("POSITION PROMPT TESTS FAILED: %d" % failures)
