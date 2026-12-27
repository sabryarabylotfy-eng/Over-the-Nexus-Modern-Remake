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

	npc.call("_on_body_entered", player)
	Input.action_press("interact")
	npc.call("_process", 0.016)
	Input.action_release("interact")
	if not dialogue_manager.dialogue_open:
		_fail("Interacting with the NPC did not open dialogue.")
		return
	if not quest_manager.is_quest_active("find_the_garage"):
		_fail("The NPC did not start the garage quest.")
		return

	dialogue_manager.advance_dialogue()
	dialogue_manager.advance_dialogue()
	if dialogue_manager.dialogue_open:
		_fail("Dialogue did not close after advancing through its lines.")
		return

	# Reopen the NPC dialogue to verify quest completion dismisses stale dialogue UI.
	var lines: Array[String] = ["The old garage is just ahead."]
	dialogue_manager.show_dialogue("Town Resident", lines)
	trigger.call("_on_body_entered", player)
	if dialogue_manager.dialogue_open:
		_fail("Quest completion did not close the active dialogue.")
		return
	if not quest_manager.is_quest_completed("find_the_garage"):
		_fail("Entering the garage objective did not complete the quest.")
		return
	await process_frame
	var marker: Variant = trigger.get_node_or_null("ObjectiveMarker")
	if marker == null or marker.visible:
		_fail("Garage objective marker did not hide after completion.")
		return

	print("FUNCTIONAL TESTS PASSED: pause/resume, NPC dialogue, quest start, garage completion, marker visibility.")
	quit(0)

func _fail(message: String) -> void:
	push_error("FUNCTIONAL TEST FAILED: " + message)
	quit(1)
