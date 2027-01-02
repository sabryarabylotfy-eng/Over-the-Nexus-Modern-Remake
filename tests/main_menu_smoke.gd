extends SceneTree
## Entry-screen tests: the game boots on the menu, New Game opens Crash Town,
## Continue is disabled without a save and loads one when it exists, and the
## placeholder items open an honest panel instead of pretending to be built.

const TITLE_SCENE := "res://scenes/menu/title_screen.tscn"
const TOWN_SCENE := "res://scenes/main.tscn"
const SLOT := "main"
const SETTINGS_PATH := "user://saves/test_main_menu_settings/settings.cfg"

var _failed := false

func _initialize() -> void:
	call_deferred("_run")

func _fail(reason: String) -> void:
	_failed = true
	push_error("MAIN MENU TEST FAILED: " + reason)
	print("RESULT: main menu failed - " + reason)
	quit(1)

func _run() -> void:
	var save_manager: Node = root.get_node_or_null("SaveManager")
	var quest_manager: Node = root.get_node_or_null("QuestManager")
	var loop: Node = root.get_node_or_null("CrashTownLoop")
	var settings: Node = root.get_node_or_null("Settings")
	if save_manager == null or quest_manager == null or loop == null:
		_fail("SaveManager, QuestManager or CrashTownLoop is missing")
		return
	if settings == null:
		_fail("Settings is missing")
		return
	# The menu's words come from the interface language, so this test pins it to
	# English and keeps its own settings file away from the player's.
	settings.set("config_path_override", SETTINGS_PATH)
	settings.call("set_language", "en")
	save_manager.set("automatic_saves_enabled", false)
	save_manager.set("save_directory_override", "user://saves/test_main_menu")
	save_manager.call("delete_save", SLOT)
	loop.call("reset_state")
	quest_manager.call("reset")

	# The project's own main scene must be the menu host.
	var configured := String(ProjectSettings.get_setting("application/run/main_scene", ""))
	if configured != TITLE_SCENE:
		_fail("project main scene is '%s', not the title screen" % configured)
		return

	# ------------------------------------------------------- no save yet
	var screen: Control = await _open_title()
	var menu: Control = screen.get_node_or_null("MainMenu")
	if menu == null:
		_fail("the title screen has no MainMenu node")
		return
	if not bool(menu.call("is_item_disabled", "continue")):
		_fail("Continue is enabled with no save on disk")
		return
	print("PASS: Continue is disabled when no save exists")

	# The town HUD is an autoload and shares the bottom-left corner with the
	# menu's A/B badges, so it must be off while the menu is up. This is the
	# defect a player saw first: "WASD MOVE / E INTERACT / ESC PAUSE" drawn over
	# "A Confirm" and "B Back".
	if bool(quest_manager.get("visible")):
		_fail("the town HUD is visible on the title screen")
		return
	print("PASS: the town HUD is hidden on the title screen")

	# Navigation skips the disabled row: down from New Game lands on Duel Log.
	await _send_action("ui_down")
	await _send_action("ui_up")
	if int(menu.get("_selected")) != 0:
		_fail("the cursor did not start on New Game")
		return
	await _send_action("ui_down")
	if int(menu.get("_selected")) != 2:
		_fail("keyboard navigation landed on %d instead of skipping the disabled Continue row" % int(menu.get("_selected")))
		return
	print("PASS: keyboard navigation skips the disabled Continue row")

	# Activating Continue while disabled does nothing.
	menu.call("select", 1)
	var action_seen := {"id": ""}
	menu.menu_action.connect(func(id): action_seen["id"] = id)
	await _send_action("ui_accept")
	if String(action_seen["id"]) != "":
		_fail("the disabled Continue row emitted '%s'" % String(action_seen["id"]))
		return
	if current_scene != screen:
		_fail("the disabled Continue row left the title screen")
		return
	print("PASS: the disabled Continue row cannot be activated")

	# Duel Log opens a panel that says it is not built, and closes on cancel.
	menu.call("select", 2)
	await _send_action("ui_accept")
	var overlay: Control = screen.get_node_or_null("PanelOverlay")
	if overlay == null or not overlay.visible:
		_fail("Duel Log did not open a panel")
		return
	var body: Label = screen.get("_panel_body")
	if body == null or body.text.find("not built") < 0:
		_fail("the Duel Log panel does not say it is not built in English")
		return
	await _send_action("ui_cancel")
	if overlay.visible:
		_fail("Escape did not close the panel")
		return
	print("PASS: Duel Log opens an honest not-built panel and closes on cancel")

	# New Game opens Crash Town with a fresh run.
	quest_manager.call("start_quest", "test_stale_quest", "Stale", "Stale objective.")
	menu.call("select", 0)
	await _send_action("ui_accept")
	await _await_scene("Main")
	if current_scene == null or current_scene.name != "Main":
		_fail("New Game did not open Crash Town")
		return
	if quest_manager.call("is_quest_active", "test_stale_quest") or not (quest_manager.get("completed_quest_ids") as Array).is_empty():
		_fail("New Game did not clear the previous run's quest state")
		return
	if not bool(current_scene.get_node_or_null("Player") != null):
		_fail("Crash Town opened without a Player")
		return
	print("PASS: New Game opens Crash Town with a fresh run")
	# ...and the HUD is back on, or the hint a player needs in the town is gone.
	if not bool(quest_manager.get("visible")):
		_fail("the town HUD is hidden in Crash Town")
		return
	print("PASS: the town HUD is visible in Crash Town")

	# ------------------------------------------------------- save present
	save_manager.call("delete_save", SLOT)
	await _close_town()
	quest_manager.call("reset")
	loop.call("reset_state")
	# A valid schema 2 save: one completed quest and a town position.
	var config := ConfigFile.new()
	config.set_value("meta", "schema_version", 2)
	config.set_value("meta", "saved_at_unix", 123456789)
	config.set_value("progress", "completed_quest_ids", ["quest.find_the_garage"])
	config.set_value("town", "position", [3.0, 0.15, -2.0])
	config.set_value("town", "rotation_y", 0.5)
	config.set_value("duel", "pending", {})
	config.set_value("duel", "results", {})
	config.set_value("duel", "last_result", {})
	var save_dir := ProjectSettings.globalize_path("user://saves/test_main_menu")
	DirAccess.make_dir_recursive_absolute(save_dir)
	var write_error := config.save(save_dir.path_join("main.cfg"))
	if write_error != OK:
		_fail("could not write the save fixture: %s" % error_string(write_error))
		return

	screen = await _open_title()
	menu = screen.get_node_or_null("MainMenu")
	if bool(menu.call("is_item_disabled", "continue")):
		_fail("Continue stayed disabled when a save exists")
		return
	menu.call("select", 1)
	await _send_action("ui_accept")
	await _await_scene("Main")
	if current_scene == null or current_scene.name != "Main":
		_fail("Continue did not open Crash Town")
		return
	if not bool(quest_manager.call("is_quest_completed", "quest.find_the_garage")):
		_fail("Continue did not restore the saved quest progress")
		return
	await process_frame
	await process_frame
	var player: Node3D = current_scene.get_node_or_null("Player") as Node3D
	if player == null:
		_fail("Continue opened Crash Town without a Player")
		return
	if player.global_position.distance_to(Vector3(3.0, 0.15, -2.0)) > 0.5:
		_fail("Continue did not place the player at the saved position: %s" % str(player.global_position))
		return
	print("PASS: Continue is enabled with a save and restores progress and position")

	# ------------------------------------------------------- quit
	save_manager.call("delete_save", SLOT)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://saves/test_main_menu"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS_PATH))
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://saves/test_main_menu_settings"))
	print("MAIN MENU TESTS PASSED: the menu boots as the entry screen, Continue reflects the save on disk, the placeholder items open honest panels, New Game opens Crash Town fresh, and Continue restores the save.")
	# Leave an empty tree before quitting. Quitting with Crash Town still loaded
	# leaves the scene's nodes and one of its resources alive at exit, which the
	# workflow's (ERROR|WARNING): gate reads as a failure even though every
	# assertion passed.
	await _close_town()
	# And every other child the test added to the root, not just the last scene:
	# the title screens and the panels they opened are separate instances, and
	# leaving any of them behind holds a resource alive at exit.
	for child in root.get_children():
		child.free()
	await process_frame
	await process_frame
	quit(0)


func _open_title() -> Control:
	var packed: PackedScene = load(TITLE_SCENE)
	var screen: Control = packed.instantiate()
	root.add_child(screen)
	current_scene = screen
	await process_frame
	await process_frame
	return screen


func _close_town() -> void:
	if current_scene != null:
		current_scene.queue_free()
		current_scene = null
	await process_frame
	await process_frame


func _await_scene(scene_name: String) -> void:
	for _i in range(120):
		await process_frame
		if current_scene != null and current_scene.name == scene_name:
			return


func _send_action(action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	Input.parse_input_event(event)
	await process_frame
	await process_frame
	var release := InputEventAction.new()
	release.action = action
	release.pressed = false
	Input.parse_input_event(release)
	await process_frame
