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
	current_scene = main_scene
	await process_frame

	var pause_menu: Variant = main_scene.get_node_or_null("PauseMenu")
	if pause_menu == null:
		_fail("PauseMenu node is missing from the main scene.")
		return
	await _send_key(KEY_ESCAPE, true)
	await _send_key(KEY_ESCAPE, false)
	if not paused:
		_fail("A real ESC input event did not pause the scene tree.")
		return
	await _send_key(KEY_ESCAPE, true)
	await _send_key(KEY_ESCAPE, false)
	if paused:
		_fail("A real ESC input event did not resume the scene tree.")
		return

	var player: Variant = main_scene.get_node_or_null("Player")
	var npc: Variant = main_scene.get_node_or_null("CrashTownPrototype/TestNPC")
	var trigger: Variant = main_scene.get_node_or_null("CrashTownPrototype/GarageObjective")
	var dialogue_manager: Variant = root.get_node_or_null("DialogueManager")
	var quest_manager: Variant = root.get_node_or_null("QuestManager")
	if player == null or npc == null or trigger == null or dialogue_manager == null or quest_manager == null:
		_fail("Player, NPC, or garage trigger is missing.")
		return
	var initial_player_position: Vector3 = player.global_position
	var original_dialogue_count: int = npc.dialogue_lines.size()

	# Put the player in interaction range, then inject a physical E key event
	# through Godot's input pipeline instead of calling _unhandled_input.
	npc.call("_on_body_entered", player)
	await _send_key(KEY_E, true)
	await _send_key(KEY_E, false)
	if not dialogue_manager.dialogue_open:
		_fail("A real E input event did not open NPC dialogue.")
		return
	if not quest_manager.is_quest_active("find_the_garage"):
		_fail("The NPC did not start the garage quest.")
		return

	for i in original_dialogue_count:
		await _send_key(KEY_E, true)
		await _send_key(KEY_E, false)
	if dialogue_manager.dialogue_open:
		_fail("Dialogue did not close after advancing through its lines.")
		return

	# Reopen dialogue through the same input pipeline; the garage trigger
	# should complete the quest and close the dialogue.
	await _send_key(KEY_E, true)
	await _send_key(KEY_E, false)
	trigger.call("_on_body_entered", player)
	if dialogue_manager.dialogue_open:
		_fail("Quest completion did not close the active dialogue.")
		return
	if not quest_manager.is_quest_completed("find_the_garage"):
		_fail("Entering the garage objective did not complete the quest.")
		return
	if not quest_manager._objective_panel.visible or quest_manager._title_label.text != "Objective complete":
		_fail("Quest completion toast did not appear.")
		return
	if npc.dialogue_lines.size() != original_dialogue_count:
		_fail("Closing dialogue erased the NPC's lines.")
		return
	await process_frame
	var marker: Variant = trigger.get_node_or_null("ObjectiveMarker")
	if marker == null or marker.visible:
		_fail("Garage objective marker did not hide after completion.")
		return

	# Restart must reload this scene while preserving autoload quest progress.
	pause_menu.call("_restart")
	await process_frame
	await process_frame
	var restarted_scene: Node = current_scene
	if restarted_scene == null:
		_fail("Restart did not leave a current scene loaded.")
		return
	var restarted_player: Variant = restarted_scene.get_node_or_null("Player")
	var restarted_npc: Variant = restarted_scene.get_node_or_null("CrashTownPrototype/TestNPC")
	var restarted_trigger: Variant = restarted_scene.get_node_or_null("CrashTownPrototype/GarageObjective")
	if restarted_player == null or restarted_npc == null or restarted_trigger == null:
		_fail("Restart did not rebuild the current exploration scene.")
		return
	if restarted_player.global_position.distance_to(initial_player_position) > 0.1:
		_fail("Restart did not return the player to the scene start.")
		return
	if restarted_npc.player_nearby:
		_fail("Restart retained transient NPC proximity state.")
		return
	if dialogue_manager.dialogue_open:
		_fail("Restart left dialogue open.")
		return
	if not quest_manager.is_quest_completed("find_the_garage"):
		_fail("Restart incorrectly erased completed quest progress.")
		return
	if quest_manager._objective_panel.visible:
		_fail("Restart retained a stale completion toast.")
		return
	var restarted_marker: Variant = restarted_trigger.get_node_or_null("ObjectiveMarker")
	if restarted_marker == null or restarted_marker.visible:
		_fail("Completed objective marker reappeared after restart.")
		return

	# Verify the completion toast also expires on its own, independently of Restart.
	quest_manager.start_quest("toast_timer_test", "Toast timer test", "Temporary objective.")
	quest_manager.complete_quest("toast_timer_test")
	await create_timer(4.2).timeout
	if quest_manager._objective_panel.visible:
		_fail("Completion toast did not hide automatically after four seconds.")
		return

	# A stale completion timer must never hide a newer active objective.
	quest_manager.start_quest("toast_timer_old", "Old objective", "Old objective text.")
	quest_manager.complete_quest("toast_timer_old")
	await create_timer(1.0).timeout
	quest_manager.start_quest("toast_timer_new", "New objective", "Keep this objective visible.")
	await create_timer(3.2).timeout
	if not quest_manager.is_quest_active("toast_timer_new") or not quest_manager._objective_panel.visible:
		_fail("An old completion timer hid a newer active quest objective.")
		return
	if quest_manager._objective_label.text != "Keep this objective visible.":
		_fail("A stale completion timer changed the newer objective text.")
		return

	print("FUNCTIONAL TESTS PASSED: real ESC/E input routing, NPC dialogue, quest start/completion, toast timeout/dismissal, stale timer isolation, and restart with retained progress.")
	quit(0)

func _send_key(keycode: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.physical_keycode = keycode
	event.pressed = pressed
	Input.parse_input_event(event)
	await process_frame

func _fail(message: String) -> void:
	push_error("FUNCTIONAL TEST FAILED: " + message)
	quit(1)
