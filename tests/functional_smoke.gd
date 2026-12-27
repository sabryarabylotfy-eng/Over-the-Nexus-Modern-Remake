extends SceneTree
## Headless integration checks for the first playable exploration slice.

var _finished := false
var _current_stage := "initializing"

func _initialize() -> void:
	var watchdog := create_timer(180.0)
	watchdog.timeout.connect(_on_watchdog_timeout)
	call_deferred("_run_tests")

func _set_stage(stage: String) -> void:
	_current_stage = stage
	print("FUNCTIONAL TEST STAGE: " + stage)

func _on_watchdog_timeout() -> void:
	if _finished:
		return
	push_error("FUNCTIONAL TEST TIMEOUT after 180 seconds; last stage: " + _current_stage)
	_finished = true
	quit(1)

func _run_tests() -> void:
	_set_stage("autoload startup")
	# Let autoload _ready/deferred startup work (including loading the user's
	# save) finish before taking the snapshot and resetting test-only state.
	await process_frame
	var save_manager: Node = root.get_node_or_null("SaveManager")
	var quest_manager: Node = root.get_node_or_null("QuestManager")
	if save_manager == null or quest_manager == null:
		_fail("SaveManager or QuestManager autoload is missing.")
		return

	_set_stage("save isolation snapshot")
	# This test intentionally exercises a fresh quest flow regardless of the
	# developer's real progress. Never checkpoint its synthetic completion to
	# the player's default slot, and prove the existing file remains byte-identical.
	var default_save_path := ProjectSettings.globalize_path("%s/%s.cfg" % [SaveManager.SAVE_DIRECTORY, SaveManager.DEFAULT_SLOT])
	var had_default_save := FileAccess.file_exists(default_save_path)
	var default_save_before: PackedByteArray = FileAccess.get_file_as_bytes(default_save_path) if had_default_save else PackedByteArray()
	save_manager.automatic_saves_enabled = false
	quest_manager.reset()

	_set_stage("load main scene")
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
	_set_stage("pause and resume input")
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

	_set_stage("NPC and quest prerequisites")
	var player: Variant = main_scene.get_node_or_null("Player")
	var npc: Variant = main_scene.get_node_or_null("CrashTownPrototype/TestNPC")
	var trigger: Variant = main_scene.get_node_or_null("CrashTownPrototype/GarageObjective")
	var dialogue_manager: Variant = root.get_node_or_null("DialogueManager")
	if player == null or npc == null or trigger == null or dialogue_manager == null:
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

	_set_stage("advance NPC dialogue")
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
	if npc.dialogue_lines.size() != original_dialogue_count:
		_fail("Closing dialogue erased the NPC's lines.")
		return
	await process_frame
	var marker: Variant = trigger.get_node_or_null("ObjectiveMarker")
	if marker == null or marker.visible:
		_fail("Garage objective marker did not hide after completion.")
		return

	_set_stage("restart scene and retain quest state")
	# Restart must reload this scene while preserving in-memory quest progress.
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
	var restarted_marker: Variant = restarted_trigger.get_node_or_null("ObjectiveMarker")
	if restarted_marker == null or restarted_marker.visible:
		_fail("Completed objective marker reappeared after restart.")
		return

	_set_stage("verify default save unchanged")
	var has_default_save_after := FileAccess.file_exists(default_save_path)
	if had_default_save != has_default_save_after:
		_fail("Functional test created or removed the player's default save slot.")
		return
	if had_default_save and FileAccess.get_file_as_bytes(default_save_path) != default_save_before:
		_fail("Functional test modified the player's existing default save slot.")
		return

	_finished = true
	_set_stage("passed")
	print("FUNCTIONAL TESTS PASSED: isolated user save, real ESC/E input routing, NPC dialogue, quest start/completion, marker visibility, and restart with retained progress.")
	quit(0)

func _send_key(keycode: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.physical_keycode = keycode
	event.pressed = pressed
	Input.parse_input_event(event)
	await process_frame

func _fail(message: String) -> void:
	_finished = true
	push_error("FUNCTIONAL TEST FAILED: " + message)
	quit(1)
