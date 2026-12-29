extends SceneTree
## Headless integration checks for the first playable exploration slice.

func _initialize() -> void:
	call_deferred("_run_tests")

func _run_tests() -> void:
	# Let autoload _ready/deferred startup work (including loading the user's
	# save) finish before taking the snapshot and resetting test-only state.
	await process_frame
	var save_manager: Node = root.get_node_or_null("SaveManager")
	var quest_manager: Node = root.get_node_or_null("QuestManager")
	var content_registry: Node = root.get_node_or_null("ContentRegistry")
	if save_manager == null or quest_manager == null or content_registry == null:
		_fail("SaveManager, QuestManager or ContentRegistry autoload is missing.")
		return
	if not content_registry.has_record("npcs", "npc.crash_town_resident"):
		_fail("Runtime content package did not register the Crash Town NPC.")
		return
	if content_registry.get_localized_text("dialogue.crash_town_resident.greeting").is_empty():
		_fail("Runtime localization catalog did not resolve the NPC greeting.")
		return

	# This test intentionally exercises a fresh quest flow regardless of the
	# developer's real progress. Never checkpoint its synthetic completion to
	# the player's default slot, and prove the existing file remains byte-identical.
	var default_save_path := ProjectSettings.globalize_path("user://saves/main.cfg")
	var had_default_save := FileAccess.file_exists(default_save_path)
	var default_save_before: PackedByteArray = FileAccess.get_file_as_bytes(default_save_path) if had_default_save else PackedByteArray()
	save_manager.automatic_saves_enabled = false
	quest_manager.reset()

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
	if player == null or npc == null or trigger == null or dialogue_manager == null:
		_fail("Player, NPC, or garage trigger is missing.")
		return
	# Let the player come to rest before this snapshot: it is authored at y=0.15
	# and drops to the ground on the first frames, so a snapshot taken mid-fall
	# makes the restart comparison below fail for a reason that has nothing to do
	# with restart.
	for _settle_before in range(10):
		await process_frame
	var initial_player_position: Vector3 = player.global_position

	# Put the player in interaction range, then inject a physical E key event
	# through Godot's input pipeline instead of calling _unhandled_input.
	npc.call("_on_body_entered", player)
	await _send_key(KEY_E, true)
	await _send_key(KEY_E, false)
	if not dialogue_manager.dialogue_open:
		_fail("A real E input event did not open NPC dialogue.")
		return
	if not quest_manager.is_quest_active("quest.find_the_garage"):
		_fail("The NPC did not start the garage quest.")
		return
	var npc_data: Dictionary = content_registry.get_npc("npc.crash_town_resident")
	var dialogue_data: Dictionary = content_registry.get_dialogue(String(npc_data.get("dialogue_id", "")))
	var dialogue_nodes: Array = dialogue_data.get("nodes", [])
	var first_node: Dictionary = dialogue_nodes[0]
	var second_node: Dictionary = dialogue_nodes[1]
	var expected_first_line: String = content_registry.get_localized_text(String(first_node.get("line_key", "")))
	var expected_second_line: String = content_registry.get_localized_text(String(second_node.get("line_key", "")))
	var name_tag := npc.get_node("NameTag") as Label3D
	if dialogue_manager._lines.size() != 2 or dialogue_manager._lines[0] != expected_first_line or dialogue_manager._lines[1] != expected_second_line:
		_fail("NPC dialogue did not match both localized content nodes.")
		return
	if dialogue_manager._speaker_label.text != content_registry.get_localized_text(String(npc_data.get("display_name_key", ""))):
		_fail("NPC speaker name did not come from the localization catalog.")
		return
	if name_tag == null or name_tag.text != dialogue_manager._speaker_label.text:
		_fail("NPC world name tag did not come from the localization catalog.")
		return
	if quest_manager.active_quest_title != content_registry.get_localized_text("quest.find_the_garage.title"):
		_fail("Quest title was not resolved from content data.")
		return
	if quest_manager.active_objective != content_registry.get_localized_text("quest.find_the_garage.objective"):
		_fail("Quest objective was not resolved from content data.")
		return

	for i in range(2):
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
	if not quest_manager.is_quest_completed("quest.find_the_garage"):
		_fail("Entering the garage objective did not complete the quest.")
		return
	var garage_quest: Dictionary = content_registry.get_quest("quest.find_the_garage")
	if quest_manager.active_quest_title != content_registry.get_localized_text(String(garage_quest.get("completion_title_key", ""))):
		_fail("Quest completion title did not come from its content record.")
		return
	if quest_manager.active_objective != content_registry.get_localized_text(String(garage_quest.get("completion_text_key", ""))):
		_fail("Quest completion text did not come from its content record.")
		return
	await process_frame
	var marker: Variant = trigger.get_node_or_null("ObjectiveMarker")
	if marker == null or marker.visible:
		_fail("Garage objective marker did not hide after completion.")
		return

	# Restart must reload this scene while preserving in-memory quest progress.
	# The player is authored at y=0.15 and falls to rest, so the comparison below
	# has to be taken once it has settled: two frames after a restart leaves it
	# mid-fall, exactly 0.1 above where the earlier snapshot found it, which is the
	# assertion's own tolerance and fails for a reason that has nothing to do with
	# restart. Settle both sides and compare resting positions.
	# Move the player away before restarting. A restart check run against a player
	# that never left the start proves nothing, so the move is asserted first: if
	# it silently fails, this test would pass for the wrong reason.
	var away: Vector3 = initial_player_position + Vector3(0.0, 0.0, 8.0)
	player.global_position = away
	await process_frame
	if player.global_position.distance_to(initial_player_position) < 4.0:
		_fail("The player could not be moved away from the scene start, so the restart check would prove nothing.")
		return
	pause_menu.call("_restart")
	for _settle in range(10):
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
	if not quest_manager.is_quest_completed("quest.find_the_garage"):
		_fail("Restart incorrectly erased completed quest progress.")
		return
	if quest_manager._objective_panel.visible:
		_fail("Restart retained a stale completion toast.")
		return
	var restarted_marker: Variant = restarted_trigger.get_node_or_null("ObjectiveMarker")
	if restarted_marker == null or restarted_marker.visible:
		_fail("Completed objective marker reappeared after restart.")
		return

	var has_default_save_after := FileAccess.file_exists(default_save_path)
	if had_default_save != has_default_save_after:
		_fail("Functional test created or removed the player's default save slot.")
		return
	if had_default_save and FileAccess.get_file_as_bytes(default_save_path) != default_save_before:
		_fail("Functional test modified the player's existing default save slot.")
		return

	# The completion notice must expire independently of scene restart.
	quest_manager.start_quest("toast_timer_test", "Toast timer test", "Temporary objective.")
	quest_manager.complete_quest("toast_timer_test")
	if not quest_manager._objective_panel.visible:
		_fail("Quest completion toast did not appear.")
		return
	if quest_manager._objective_label.text != content_registry.get_localized_text("quest.generic.completion_text"):
		_fail("A quest without completion content did not use the generic completion message.")
		return
	await create_timer(4.2).timeout
	if quest_manager._objective_panel.visible:
		_fail("Completion toast did not hide automatically after four seconds.")
		return

	# An old timer must not hide a newer active objective.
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

	print("FUNCTIONAL TESTS PASSED: isolated user save, NPC dialogue, quest completion, temporary toast, stale-timer isolation, and restart with retained progress.")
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
