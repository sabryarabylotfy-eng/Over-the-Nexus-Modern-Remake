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
	_check(MENU_SCRIPT.active_id(["quest.story.akiza_izinski_encounter", "quest.story.jack_atlas_encounter"]) == "jack", "The most recently completed story milestone becomes the lead")
	var summary := MENU_SCRIPT.history_summary([{"outcome":"win"}, {"outcome":"loss"}, {"outcome":"draw"}])
	_check(summary.total == 3 and summary.wins == 1 and summary.losses == 1 and summary.draws == 1, "Duel history summary counts results")
	var menu := MENU_SCENE.instantiate()
	root.add_child(menu)
	await process_frame
	await process_frame
	_check(menu.get_node_or_null("MenuDesignCanvas") is Control, "Responsive design canvas is created")
	var quest_manager := root.get_node_or_null("QuestManager")
	_check(quest_manager == null or not quest_manager.visible, "Exploration HUD stays hidden on the title screen")
	_check(menu.get_node_or_null("MenuDesignCanvas/MainMenuButtons") is VBoxContainer, "Menu button stack is created")
	var options := menu.get_node_or_null("MenuDesignCanvas/MainMenuButtons") as VBoxContainer
	_check(options != null and options.get_child_count() == 6, "All six menu actions exist")
	_check(menu.get_node_or_null("MenuDesignCanvas/CharacterPreview/CharacterViewport") is SubViewport, "Character preview viewport exists")
	menu.open_duel_history()
	_check(menu.get_node_or_null("DuelHistoryOverlay/HistoryPanel") is PanelContainer, "Duel history overlay opens")
	var back_event := InputEventAction.new()
	back_event.action = "ui_cancel"
	back_event.pressed = true
	menu._unhandled_input(back_event)
	await process_frame
	_check(menu.get_node_or_null("DuelHistoryOverlay") == null, "Back closes duel history")
	menu.queue_free()
	await process_frame
	if failures.is_empty():
		print("MAIN MENU TESTS PASSED")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)

func _check(ok: bool, message: String) -> void:
	if ok:
		print("PASS: " + message)
	else:
		failures.append("FAIL: " + message)
