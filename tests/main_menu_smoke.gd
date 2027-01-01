extends SceneTree

const MENU_SCRIPT := preload("res://scripts/main_menu.gd")
const MENU_SCENE := preload("res://scenes/main_menu.tscn")
var failures: PackedStringArray = []

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	_check(MENU_SCRIPT.unlocked_ids([]).size() == 1, "Only the opening lead is unlocked")
	var jack := ["quest.story.jack_atlas_encounter"]
	_check(MENU_SCRIPT.active_id(jack) == "jack", "The active lead follows story progress")
	var summary := MENU_SCRIPT.history_summary([{"outcome":"win"},{"outcome":"loss"},{"outcome":"draw"}])
	_check(summary.total == 3 and summary.wins == 1 and summary.losses == 1 and summary.draws == 1, "Duel history summary counts results")
	var menu := MENU_SCENE.instantiate()
	root.add_child(menu)
	await process_frame
	await process_frame
	_check(menu.get_node_or_null("MainMenuButtons/Menu_new") is Button, "New Game button exists")
	_check(menu.get_node_or_null("MainMenuButtons/Menu_history") is Button, "Duel Record button exists")
	_check(menu.get_node_or_null("CharacterPreview/CharacterViewport") is SubViewport, "Character preview viewport exists")
	menu.queue_free()
	if failures.is_empty():
		print("MAIN MENU TESTS PASSED")
		quit(0)
	else:
		for failure in failures: push_error(failure)
		quit(1)

func _check(ok: bool, message: String) -> void:
	if ok: print("PASS: " + message)
	else: failures.append("FAIL: " + message)
