extends SceneTree
## Checks that real mouse input reaches the duel prototype UI while the
## DialogueManager and QuestManager autoload overlays exist, and that dialogue,
## quest, pause-menu and gameplay input keep working through the real input path.
## The player's default save is never written, and the test verifies that.

var _save_path := ""
var _save_existed := false
var _save_bytes := PackedByteArray()

func _initialize() -> void:
	call_deferred("_run_tests")

func _run_tests() -> void:
	# Let the autoloads finish their deferred startup, including the save load.
	await process_frame

	var dialogue_manager: Variant = root.get_node_or_null("DialogueManager")
	var quest_manager: Variant = root.get_node_or_null("QuestManager")
	var save_manager: Variant = root.get_node_or_null("SaveManager")
	if dialogue_manager == null or quest_manager == null or save_manager == null:
		_fail("DialogueManager, QuestManager or SaveManager autoload is missing.")
		return

	# Snapshot the default save, then isolate this run from the player's progress.
	_save_path = "%s/%s.cfg" % [save_manager.SAVE_DIRECTORY, save_manager.DEFAULT_SLOT]
	_save_existed = FileAccess.file_exists(_save_path)
	if _save_existed:
		_save_bytes = FileAccess.get_file_as_bytes(_save_path)
	save_manager.automatic_saves_enabled = false
	quest_manager.reset()

	print("MOUSE QA: starting duel UI clicks")
	# --- Duel prototype: real mouse clicks must reach its buttons. ---
	var duel_scene := load("res://scenes/duel/duel_prototype.tscn") as PackedScene
	if duel_scene == null:
		_fail("Could not load the duel prototype scene.")
		return
	var duel := duel_scene.instantiate() as Control
	root.add_child(duel)
	current_scene = duel
	await process_frame
	await process_frame

	var next_btn := _find_button(duel, "NEXT PHASE")
	var summon_btn := _find_button(duel, "DEMO SUMMON")
	var ace_btn := _find_button(duel, "ACE PRESENTATION")
	var card_btn := _find_button(duel, "Junk Synchron")
	if next_btn == null or summon_btn == null or ace_btn == null or card_btn == null:
		_fail("Duel prototype buttons were not found.")
		return

	await _click_canvas(next_btn.get_global_rect().get_center())
	await _click_canvas(next_btn.get_global_rect().get_center())
	if duel.get("phase_index") != 2:
		_fail("A real mouse click on NEXT PHASE did not advance the duel to Main 1.")
		return

	await _click_canvas(card_btn.get_global_rect().get_center())
	var status: Label = duel.get("_status_label")
	if status == null or not status.text.begins_with("Selected: Junk Synchron"):
		_fail("A real mouse click on a hand card did not select it.")
		return

	await _click_canvas(summon_btn.get_global_rect().get_center())
	var player_monster: Label = duel.get("_player_monster_label")
	if not duel.get("normal_summon_used") or player_monster == null or not player_monster.text.contains("JUNK SYNCHRON"):
		_fail("A real mouse click on DEMO SUMMON did not place the selected card in the presentation slot.")
		return

	await _click_canvas(ace_btn.get_global_rect().get_center())
	var ace_overlay: ColorRect = duel.get("_ace_overlay")
	if ace_overlay == null or not ace_overlay.visible:
		_fail("A real mouse click on ACE PRESENTATION did not open the Ace overlay.")
		return

	var continue_btn := _find_button(duel, "CONTINUE DUEL")
	if continue_btn == null:
		_fail("CONTINUE button was not found in the Ace overlay.")
		return
	await _click_canvas(continue_btn.get_global_rect().get_center())
	if ace_overlay.visible:
		_fail("A real mouse click on CONTINUE did not close the Ace overlay.")
		return

	var return_btn := _find_button(duel, "RETURN TO CRASH TOWN")
	if return_btn == null:
		_fail("RETURN TO CRASH TOWN button was not found.")
		return
	await _click_canvas(return_btn.get_global_rect().get_center())
	for i in 3:
		await process_frame
	var main_scene := current_scene
	if main_scene == null or main_scene.name != "Main":
		_fail("A real mouse click on RETURN TO CRASH TOWN did not return to the main scene.")
		return

	print("MOUSE QA: duel UI clicks passed; checking pause menu")
	# --- Pause menu: ESC and real mouse clicks on its buttons still work. ---
	await _send_key(KEY_ESCAPE, true)
	await _send_key(KEY_ESCAPE, false)
	if not paused:
		_fail("ESC did not pause the main scene.")
		return
	var resume_btn := _find_button(main_scene, "Resume")
	if resume_btn == null:
		_fail("Resume button was not found.")
		return
	await _click_canvas(resume_btn.get_global_rect().get_center())
	if paused:
		_fail("A real mouse click on Resume did not unpause the game.")
		return

	await _send_key(KEY_ESCAPE, true)
	await _send_key(KEY_ESCAPE, false)
	var restart_btn := _find_button(main_scene, "Restart Demo")
	if restart_btn == null:
		_fail("Restart Demo button was not found.")
		return
	await _click_canvas(restart_btn.get_global_rect().get_center())
	for i in 3:
		await process_frame
	main_scene = current_scene
	if paused or main_scene == null or main_scene.get_node_or_null("Player") == null:
		_fail("A real mouse click on Restart Demo did not reload the scene.")
		return

	print("MOUSE QA: pause/resume/restart passed; checking NPC and movement")
	# --- NPC dialogue, quest trigger and gameplay input still work. ---
	var player: Variant = main_scene.get_node_or_null("Player")
	var npc: Variant = main_scene.get_node_or_null("CrashTownPrototype/TestNPC")
	var trigger: Variant = main_scene.get_node_or_null("CrashTownPrototype/GarageObjective")
	if player == null or npc == null or trigger == null:
		_fail("Player, NPC or garage trigger is missing after restart.")
		return

	npc.call("_on_body_entered", player)
	await _send_key(KEY_E, true)
	await _send_key(KEY_E, false)
	if not dialogue_manager.dialogue_open:
		_fail("A real E input event did not open NPC dialogue.")
		return
	if not quest_manager.is_quest_active("quest.find_the_garage"):
		_fail("The NPC did not start the garage quest.")
		return

	# Mouse clicks must not break the open dialogue (it advances by keyboard only).
	var viewport_center: Vector2 = root.get_visible_rect().size * 0.5
	await _click_canvas(viewport_center)
	if not dialogue_manager.dialogue_open:
		_fail("A mouse click closed the open dialogue.")
		return

	for i in dialogue_manager._lines.size():
		await _send_key(KEY_E, true)
		await _send_key(KEY_E, false)
	if dialogue_manager.dialogue_open:
		_fail("Keyboard E did not close the dialogue after its lines.")
		return

	await _send_key(KEY_E, true)
	await _send_key(KEY_E, false)
	if not dialogue_manager.dialogue_open:
		_fail("The dialogue did not reopen.")
		return
	# The garage starts the duel now; the quest completes on the return to town
	# after a win. The old assertion here expected entering the garage to
	# complete it, which was true before the loop landed and is false now.
	var loop_state: Node = root.get_node_or_null("LoopState")
	if loop_state == null:
		_fail("LoopState autoload is missing.")
		return
	trigger.call("_on_body_entered", player)
	await process_frame
	if dialogue_manager.dialogue_open:
		_fail("Entering the garage did not close the active dialogue.")
		return
	if str(loop_state.pending_quest_id) != "quest.find_the_garage":
		_fail("Entering the garage did not start a duel for the quest (pending='%s')." % str(loop_state.pending_quest_id))
		return
	if quest_manager.is_quest_completed("quest.find_the_garage"):
		_fail("The quest completed at the garage instead of on the return to town.")
		return

	# Back to town the way the loop returns the player, with the duel won, so the
	# movement checks below run in a live town rather than in the duel scene.
	loop_state.finish_duel(0, 7)
	var previous: Node = current_scene
	var town: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(town)
	current_scene = town
	await process_frame
	await process_frame
	if previous != null and is_instance_valid(previous):
		previous.queue_free()
	for i in range(3):
		await process_frame
	main_scene = town
	player = town.get_node_or_null("Player")
	if player == null:
		_fail("The return to town did not rebuild the exploration scene.")
		return
	if not quest_manager.is_quest_completed("quest.find_the_garage"):
		_fail("Returning to town after a won duel did not complete the quest.")
		return
	var returned_trigger: Variant = town.get_node_or_null("CrashTownPrototype/GarageObjective")
	var marker: Variant = returned_trigger.get_node_or_null("ObjectiveMarker") if returned_trigger != null else null
	if marker == null or marker.visible:
		_fail("The garage objective marker did not hide after the quest completed.")
		return

	# WASD movement still moves the player while the HUD is on screen.
	print("MOUSE QA: dialogue and quest passed; checking WASD movement")
	var start_position: Vector3 = player.global_position
	await _send_key(KEY_W, true)
	for i in 20:
		await process_frame
	await _send_key(KEY_W, false)
	var travelled: Vector3 = player.global_position - start_position
	travelled.y = 0.0
	# W is camera-relative forward: player_controller.gd builds its direction from
	# -camera_pivot.global_basis.z, so "forward" here means along that axis, not
	# along world -Z. Moving the wrong way still clears a distance check, which is
	# why this asserts the sign as well as the distance.
	var pivot: Node3D = player.get_node("CameraPivot")
	var forward_axis := -pivot.global_basis.z
	forward_axis.y = 0.0
	forward_axis = forward_axis.normalized()
	var right_axis := pivot.global_basis.x
	right_axis.y = 0.0
	right_axis = right_axis.normalized()
	var along_forward: float = travelled.dot(forward_axis)
	var along_right: float = absf(travelled.dot(right_axis))
	if travelled.length() < 0.2:
		_fail("Holding W no longer moves the player.")
		return
	if along_forward < 0.2:
		_fail("Holding W moved the player %.2f m along the camera's forward axis (expected forward, more than 0.2 m)." % along_forward)
		return
	if along_right > along_forward:
		_fail("Holding W moved the player sideways (%.2f m across, %.2f m forward)." % [along_right, along_forward])
		return

	print("MOUSE QA: movement frames completed; checking save isolation")
	if not _default_save_unchanged():
		_fail("The default save changed during the test.")
		return

	print("MOUSE INPUT TESTS PASSED: real mouse clicks reach the duel prototype buttons, the pause menu, while dialogue, quest trigger, pause/resume and WASD movement still work. Default save unchanged.")
	quit(0)

func _default_save_unchanged() -> bool:
	if FileAccess.file_exists(_save_path) != _save_existed:
		return false
	return not _save_existed or FileAccess.get_file_as_bytes(_save_path) == _save_bytes

func _find_button(node: Node, text_start: String) -> Button:
	if node is Button and node.text.begins_with(text_start):
		return node
	for child in node.get_children():
		var found := _find_button(child, text_start)
		if found != null:
			return found
	return null

func _click_canvas(canvas_point: Vector2) -> void:
	# Push the mouse events into the root viewport in canvas coordinates, so the
	# click goes through the same GUI picking a physical mouse click does.
	var motion := InputEventMouseMotion.new()
	motion.position = canvas_point
	motion.global_position = canvas_point
	root.push_input(motion, true)
	await process_frame
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.button_mask = MOUSE_BUTTON_MASK_LEFT
	down.position = canvas_point
	down.global_position = canvas_point
	root.push_input(down, true)
	await process_frame
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = canvas_point
	up.global_position = canvas_point
	root.push_input(up, true)
	await process_frame

func _send_key(keycode: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.physical_keycode = keycode
	event.pressed = pressed
	Input.parse_input_event(event)
	await process_frame

func _fail(message: String) -> void:
	if not _save_path.is_empty() and not _default_save_unchanged():
		push_error("MOUSE INPUT TEST FAILED: the default save changed.")
	push_error("MOUSE INPUT TEST FAILED: " + message)
	quit(1)
