extends SceneTree
## The loop across a save and a reload: a duel that was accepted is still
## pending after the game restarts, a duel that finished is not, and the quest
## state survives both.
##
## The player's position is deliberately not saved. What is saved for a pending
## duel is the challenge, its quest, and the return spawn the challenge record
## names, so a reload is deterministic instead of restoring a coordinate.

const Flow = preload("res://scripts/mission_duel_flow.gd")
const FakeDriver = preload("res://tests/fake_duel_driver.gd")
const Seam = preload("res://scripts/duel_seam.gd")

const SLOT := "mission_loop_test"

var failures := 0
var _save: Node = null
var _quest: Node = null

func _initialize() -> void:
	call_deferred("_run")

func _expect(condition: bool, description: String) -> void:
	if condition:
		print("PASS: " + description)
	else:
		failures += 1
		push_error("FAIL: " + description)

func _challenge() -> Dictionary:
	return {
		"challenge_id": "crash_town_garage_01",
		"opponent_id": "npc_garage_keeper",
		"quest_id": "quest_crash_town_garage",
		"return_spawn": "spawn_crash_town_garage_door",
		"seed": 11,
		"on_win": {"complete_quest": "quest_crash_town_garage"},
		"on_loss": {"keep_quest_open": true},
	}

func _run() -> void:
	# Autoloads are runtime nodes, so they are resolved here rather than used as
	# compile-time names.
	_save = get_root().get_node_or_null("SaveManager")
	_quest = get_root().get_node_or_null("QuestManager")
	if _save == null or _quest == null:
		push_error("FAIL: the SaveManager or QuestManager autoload is missing.")
		quit(1)
		return
	_save.delete_save(SLOT)
	_quest.completed_quest_ids.clear()
	_save.pending_duel = {}

	_test_a_pending_duel_survives_a_reload()
	_test_a_finished_duel_does_not()
	_test_an_old_save_without_the_marker_still_loads()
	_test_the_marker_carries_no_position()

	_save.delete_save(SLOT)
	_save.pending_duel = {}
	print("----")
	if failures == 0:
		print("MISSION LOOP SAVE TESTS PASSED")
	else:
		print("MISSION LOOP SAVE TESTS FAILED: %d failure(s)" % failures)
	print("EXIT=" + str(1 if failures > 0 else 0))
	quit(1 if failures > 0 else 0)

func _test_a_pending_duel_survives_a_reload() -> void:
	var flow = Flow.new()
	flow.offer(_challenge())
	flow.accept(FakeDriver.new())
	_expect(flow.state == Flow.STATE_DUEL_PENDING, "the flow is in a duel")
	_save.pending_duel = flow.pending_marker()
	_expect(_save.pending_duel.get("challenge_id", "") == "crash_town_garage_01", "the marker names the challenge")
	_expect(_save.pending_duel.get("return_spawn", "") == "spawn_crash_town_garage_door", "the marker names the return spawn")
	_expect(_save.save_game(SLOT) == OK, "the save with a pending duel is written")

	# Forget everything, as a restart would.
	_save.pending_duel = {}
	_quest.completed_quest_ids.clear()
	_expect(_save.load_game(SLOT) == OK, "the save with a pending duel loads")
	_expect(_save.pending_duel.get("challenge_id", "") == "crash_town_garage_01", "the pending duel is still pending after the reload")
	_expect(_save.pending_duel.get("return_spawn", "") == "spawn_crash_town_garage_door", "the return spawn survives the reload")
	_expect(_save.pending_duel.get("quest_id", "") == "quest_crash_town_garage", "the marker still names its quest")

func _test_a_finished_duel_does_not() -> void:
	var flow = Flow.new()
	var driver = FakeDriver.new()
	flow.offer(_challenge())
	flow.accept(driver)
	_save.pending_duel = flow.pending_marker()
	flow.choose(str(flow.view()["duel"]["options"][0]["id"]))
	var finished: Dictionary = flow.finish()
	_expect(bool(finished.get("ok", false)), "the duel finishes with a result")
	# The mission layer does the quest work the hook asks for.
	if str(finished.get("outcome", "")) == Seam.OUTCOME_WIN:
		_quest.completed_quest_ids.append("quest_crash_town_garage")
	_save.pending_duel = flow.pending_marker()
	_expect(_save.pending_duel.is_empty(), "a finished duel leaves no marker behind")
	_expect(_save.save_game(SLOT) == OK, "the save after the duel is written")

	_save.pending_duel = {}
	_quest.completed_quest_ids.clear()
	_expect(_save.load_game(SLOT) == OK, "the save after the duel loads")
	_expect(_save.pending_duel.is_empty(), "no duel is pending after reloading a finished one")
	_expect(_quest.completed_quest_ids.has("quest_crash_town_garage"), "the completed quest survives the reload")

func _test_an_old_save_without_the_marker_still_loads() -> void:
	# A save written before this change has no [mission] section at all.
	var config := ConfigFile.new()
	config.set_value("meta", "schema_version", _save.SAVE_SCHEMA_VERSION)
	config.set_value("meta", "saved_at_unix", 0)
	config.set_value("progress", "completed_quest_ids", ["quest.find_the_garage"])
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_save.SAVE_DIRECTORY))
	_expect(config.save(ProjectSettings.globalize_path(_save.SAVE_DIRECTORY) + "/" + SLOT + ".cfg") == OK, "an old-format save can be written for the test")
	_save.pending_duel = {"challenge_id": "stale"}
	_expect(_save.load_game(SLOT) == OK, "an old save without the marker still loads")
	_expect(_save.pending_duel.is_empty(), "an old save leaves no duel pending rather than keeping stale memory")
	_expect(_quest.completed_quest_ids.has("quest.find_the_garage"), "the old save's quest progress still loads")

func _test_the_marker_carries_no_position() -> void:
	var flow = Flow.new()
	flow.offer(_challenge())
	flow.accept(FakeDriver.new())
	var marker: Dictionary = flow.pending_marker()
	for key in marker.keys():
		_expect(not str(key).contains("position") and not str(key).contains("transform"), "the marker carries no position field: " + str(key))
	_expect(marker.size() == 3, "the marker holds exactly the challenge, the quest and the return spawn")
