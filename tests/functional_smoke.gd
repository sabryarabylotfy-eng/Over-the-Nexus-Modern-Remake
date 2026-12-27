extends SceneTree
## Headless integration checks for the first playable exploration slice.

func _initialize() -> void:
	call_deferred("_run_tests")

func _run_tests() -> void:
	var packed_scene := load("res://scenes/main.tscn") as PackedScene
	if packed_scene == null:
		_fail("Could not load the main scene.")
		return

	var main_scene := packed_scene.instantiate()
	root.add_child(main_scene)
	await process_frame

	var pause_menu: Variant = main_scene.get_node_or_null("PauseMenu")
	if pause_menu == null:
		_fail("PauseMenu node is missing from the main scene.")
		return
	var escape_event := InputEventKey.new()
	escape_event.keycode = KEY_ESCAPE
	escape_event.pressed = true
	pause_menu._unhandled_input(escape_event)
	if not paused:
		_fail("ESC input did not pause the scene tree.")
		return
	pause_menu._unhandled_input(escape_event)
	if paused:
		_fail("ESC input did not resume the scene tree.")
		return

	var player: Variant = main_scene.get_node_or_null("Player")
	var npc: Variant = main_scene.get_node_or_null("CrashTownPrototype/TestNPC")
	var trigger: Variant = main_scene.get_node_or_null("CrashTownPrototype/GarageObjective")
	var dialogue_manager: Variant = root.get_node_or_null("DialogueManager")
	var quest_manager: Variant = root.get_node_or_null("QuestManager")
	if player == null or npc == null or trigger == null or dialogue_manager == null or quest_manager == null:
		_fail("Player, NPC, or garage trigger is missing.")
		return

	var line_count: int = npc.dialogue_lines.size()
	npc.call("_on_body_entered", player)

	# Events go through the viewport, so the engine decides who receives them.
	_press_interact()
	if not dialogue_manager.dialogue_open:
		_fail("Interacting with the NPC did not open dialogue.")
		return
	# Fails if the NPC does not mark the opening press as handled.
	if dialogue_manager._line_index != 0:
		_fail("The opening press also advanced the dialogue.")
		return
	if not quest_manager.is_quest_active("find_the_garage"):
		_fail("The NPC did not start the garage quest.")
		return

	for i in line_count:
		_press_interact()
	if dialogue_manager.dialogue_open:
		_fail("Dialogue did not stay closed after its last line.")
		return

	_press_interact()
	trigger.call("_on_body_entered", player)
	if dialogue_manager.dialogue_open:
		_fail("Quest completion did not close the active dialogue.")
		return
	if not quest_manager.is_quest_completed("find_the_garage"):
		_fail("Entering the garage objective did not complete the quest.")
		return
	if npc.dialogue_lines.size() != line_count:
		_fail("Closing dialogue erased the NPC's lines.")
		return
	if not quest_manager._objective_panel.visible:
		_fail("HUD did not show the completed objective.")
		return
	await process_frame
	var marker: Variant = trigger.get_node_or_null("ObjectiveMarker")
	if marker == null or marker.visible:
		_fail("Garage objective marker did not hide after completion.")
		return

	quest_manager.reset()
	if quest_manager.is_quest_completed("find_the_garage") or quest_manager._objective_panel.visible:
		_fail("Quest reset did not clear progress and HUD.")
		return

	print("FUNCTIONAL TESTS PASSED: pause/resume, NPC dialogue, quest start, garage completion, HUD, marker visibility, reset.")
	quit(0)

func _press_interact() -> void:
	var event := InputEventAction.new()
	event.action = "interact"
	event.pressed = true
	root.push_input(event)

func _fail(message: String) -> void:
	push_error("FUNCTIONAL TEST FAILED: " + message)
	quit(1)
