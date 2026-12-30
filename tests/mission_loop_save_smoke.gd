extends SceneTree
## The loop across a save and a reload, driven the way the game drives it: the
## flow accepts a challenge and writes the marker itself, finishes and clears it
## itself, and a marker read back from disk is recovered to a trusted spawn.
##
## The player's position is deliberately not saved. What is saved for a pending
## duel is the challenge, its quest, and the return spawn the challenge record
## names, so a reload is deterministic instead of restoring a coordinate.
##
## The two corruption cases make `SaveManager` push a warning on purpose. The CI
## step for this file allows those two messages and nothing else.

const Flow = preload("res://scripts/mission_duel_flow.gd")
const FakeDriver = preload("res://tests/fake_duel_driver.gd")
const Seam = preload("res://scripts/duel_seam.gd")

const SLOT := "mission_loop_test"

## A save manager that always fails to write, for the durability path.
class FailingSave:
	extends RefCounted
	var pending_duel: Dictionary = {}
	var writes := 0

	func save_game(_slot_name: String = "") -> int:
		writes += 1
		return ERR_FILE_CANT_WRITE

## Fails once, then succeeds, so the recovery test can prove a safe retry.
class RetrySave:
	extends RefCounted
	var pending_duel: Dictionary = {}
	var writes := 0

	func save_game(_slot_name: String = "") -> int:
		writes += 1
		return ERR_FILE_CANT_WRITE if writes == 1 else OK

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

func _slot_path() -> String:
	return ProjectSettings.globalize_path(_save.SAVE_DIRECTORY) + "/" + SLOT + ".cfg"

func _forget_everything() -> void:
	_save.pending_duel = {}
	_quest.completed_quest_ids.clear()

func _write_marker_save(marker: Variant) -> bool:
	# Writes a save file directly, the way an older build or a damaged file
	# would arrive: no in-memory state involved.
	var config := ConfigFile.new()
	config.set_value("meta", "schema_version", _save.SAVE_SCHEMA_VERSION)
	config.set_value("meta", "saved_at_unix", 0)
	config.set_value("progress", "completed_quest_ids", [])
	config.set_value("mission", "pending_duel", marker)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_save.SAVE_DIRECTORY))
	return config.save(_slot_path()) == OK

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
	_forget_everything()

	_test_accepting_writes_the_marker()
	_test_a_finished_duel_clears_it()
	_test_an_old_save_without_the_marker_still_loads()
	_test_the_marker_carries_no_position()
	_test_recovery_returns_to_a_trusted_spawn()
	_test_recovery_refuses_an_unknown_spawn()
	_test_recovery_refuses_an_unknown_challenge()
	_test_a_corrupt_marker_is_refused()
	_test_a_failed_marker_write_is_not_called_durable()
	_test_a_failed_recovery_write_keeps_marker_retryable()

	_save.delete_save(SLOT)
	_forget_everything()
	print("----")
	if failures == 0:
		print("MISSION LOOP SAVE TESTS PASSED")
	else:
		print("MISSION LOOP SAVE TESTS FAILED: %d failure(s)" % failures)
	print("EXIT=" + str(1 if failures > 0 else 0))
	quit(1 if failures > 0 else 0)

func _test_accepting_writes_the_marker() -> void:
	_save.delete_save(SLOT)
	_forget_everything()
	var flow = Flow.new()
	flow.bind_save(_save, SLOT)
	_expect(bool(flow.offer(_challenge()).get("ok", false)), "the challenge can be offered")
	var accepted: Dictionary = flow.accept(FakeDriver.new())
	_expect(bool(accepted.get("ok", false)), "the offered challenge is accepted")
	_expect(bool(accepted.get("durable", false)), "an accepted duel is reported as durable")
	# Nothing here assigns the marker: the flow is the thing that writes it.
	_expect(_save.pending_duel.get("challenge_id", "") == "crash_town_garage_01", "accepting writes the marker without the caller touching it")
	_expect(_save.pending_duel.get("return_spawn", "") == "spawn_crash_town_garage_door", "the written marker names the return spawn")
	_expect(FileAccess.file_exists(_slot_path()), "accepting wrote the save to disk")

	_forget_everything()
	_expect(_save.load_game(SLOT) == OK, "the save with a pending duel loads")
	_expect(_save.pending_duel.get("challenge_id", "") == "crash_town_garage_01", "the pending duel is still pending after the reload")
	_expect(_save.pending_duel.get("quest_id", "") == "quest_crash_town_garage", "the marker still names its quest")

func _test_a_finished_duel_clears_it() -> void:
	_save.delete_save(SLOT)
	_forget_everything()
	var flow = Flow.new()
	flow.bind_save(_save, SLOT)
	var driver = FakeDriver.new()
	flow.offer(_challenge())
	flow.accept(driver)
	_expect(not _save.pending_duel.is_empty(), "the marker is there while the duel runs")
	flow.choose(str(flow.view()["duel"]["options"][0]["id"]))
	var finished: Dictionary = flow.finish()
	_expect(bool(finished.get("ok", false)), "the duel finishes with a result")
	_expect(bool(finished.get("durable", false)), "finishing the duel updates the save")
	_expect(_save.pending_duel.is_empty(), "finishing clears the marker without the caller touching it")
	# The mission layer does the quest work the hook asks for.
	if str(finished.get("outcome", "")) == Seam.OUTCOME_WIN:
		_quest.completed_quest_ids.append("quest_crash_town_garage")
	_expect(_save.save_game(SLOT) == OK, "the save after the quest work is written")

	_forget_everything()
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
	_expect(config.save(_slot_path()) == OK, "an old-format save can be written for the test")
	_save.pending_duel = {"challenge_id": "stale"}
	_expect(_save.load_game(SLOT) == OK, "an old save without the marker still loads")
	_expect(_save.pending_duel.is_empty(), "an old save leaves no duel pending rather than keeping stale memory")
	_expect(_quest.completed_quest_ids.has("quest.find_the_garage"), "the old save's quest progress still loads")

func _test_the_marker_carries_no_position() -> void:
	var flow = Flow.new()
	flow.bind_save(_save, SLOT)
	flow.offer(_challenge())
	flow.accept(FakeDriver.new())
	var marker: Dictionary = flow.pending_marker()
	for key in marker.keys():
		_expect(not str(key).contains("position") and not str(key).contains("transform"), "the marker carries no position field: " + str(key))
	_expect(marker.size() == 3, "the marker holds exactly the challenge, the quest and the return spawn")

func _test_recovery_returns_to_a_trusted_spawn() -> void:
	_expect(_write_marker_save({
		"challenge_id": "crash_town_garage_01",
		"quest_id": "quest_crash_town_garage",
		"return_spawn": "spawn_crash_town_garage_door",
	}), "a save with a pending marker can be written")
	_forget_everything()
	_expect(_save.load_game(SLOT) == OK, "the recovery save loads")
	var flow = Flow.new()
	flow.bind_save(_save, SLOT)
	var recovered: Dictionary = flow.recover_pending_duel()
	_expect(bool(recovered.get("ok", false)), "a marker naming a known spawn is recovered")
	_expect(str(recovered.get("spawn", "")) == "spawn_crash_town_garage_door", "the recovery names the spawn the challenge record named")
	_expect(_save.pending_duel.is_empty(), "a successful recovery clears the marker")
	_forget_everything()
	_expect(_save.load_game(SLOT) == OK, "the save after recovery loads")
	_expect(_save.pending_duel.is_empty(), "the cleared marker is what the next load sees, so the duel is never recovered twice")

func _test_recovery_refuses_an_unknown_spawn() -> void:
	_expect(_write_marker_save({
		"challenge_id": "crash_town_garage_01",
		"quest_id": "quest_crash_town_garage",
		"return_spawn": "spawn_that_does_not_exist",
	}), "a save naming an unknown spawn can be written")
	_forget_everything()
	_expect(_save.load_game(SLOT) == OK, "the save with an unknown spawn loads")
	var flow = Flow.new()
	flow.bind_save(_save, SLOT)
	var recovered: Dictionary = flow.recover_pending_duel()
	_expect(not bool(recovered.get("ok", true)), "a marker naming a spawn this build does not know is refused")
	_expect(_save.pending_duel.get("return_spawn", "") == "spawn_that_does_not_exist", "a refused recovery keeps the marker so it can be tried again")

func _test_recovery_refuses_an_unknown_challenge() -> void:
	_expect(_write_marker_save({
		"challenge_id": "challenge_this_build_never_had",
		"quest_id": "quest_crash_town_garage",
		"return_spawn": "spawn_crash_town_garage_door",
	}), "a save naming an unknown challenge can be written")
	_forget_everything()
	_expect(_save.load_game(SLOT) == OK, "the save with an unknown challenge loads")
	var flow = Flow.new()
	flow.bind_save(_save, SLOT)
	var recovered: Dictionary = flow.recover_pending_duel()
	_expect(not bool(recovered.get("ok", true)), "a marker naming a challenge this build does not know is refused")
	_expect(not _save.pending_duel.is_empty(), "a refused recovery of an unknown challenge keeps the marker")

func _test_a_corrupt_marker_is_refused() -> void:
	# A marker that is not a dictionary at all.
	_expect(_write_marker_save("not a dictionary"), "a save with a non-dictionary marker can be written")
	_save.pending_duel = {"challenge_id": "sentinel"}
	_expect(_save.load_game(SLOT) == ERR_FILE_CORRUPT, "a marker that is not a dictionary is refused as corrupt")
	_expect(_save.pending_duel.get("challenge_id", "") == "sentinel", "a refused load does not partially replace what is in memory")

	# A marker whose fields are not text.
	_expect(_write_marker_save({"challenge_id": 5, "quest_id": "quest_crash_town_garage", "return_spawn": "spawn_crash_town_garage_door"}), "a save with a non-text field can be written")
	_save.pending_duel = {"challenge_id": "sentinel"}
	_expect(_save.load_game(SLOT) == ERR_FILE_CORRUPT, "a marker whose fields are not text is refused as corrupt")
	_expect(_save.pending_duel.get("challenge_id", "") == "sentinel", "a refused load leaves memory alone for the second case too")

func _test_a_failed_marker_write_is_not_called_durable() -> void:
	var failing := FailingSave.new()
	var flow = Flow.new()
	flow.bind_save(failing, SLOT)
	flow.offer(_challenge())
	var accepted: Dictionary = flow.accept(FakeDriver.new())
	_expect(bool(accepted.get("ok", false)), "the duel still starts when the save cannot be written")
	_expect(not bool(accepted.get("durable", true)), "a duel whose marker could not be written is not reported as durable")
	_expect(failing.writes > 0, "the flow really did try to write the save")
	_expect(not str(accepted.get("durability_error", "")).is_empty(), "the refusal says why the duel is not durable")
func _test_a_failed_recovery_write_keeps_marker_retryable() -> void:
	var retry_save := RetrySave.new()
	var marker := {
		"challenge_id": "crash_town_garage_01",
		"quest_id": "quest_crash_town_garage",
		"return_spawn": "spawn_crash_town_garage_door",
	}
	retry_save.pending_duel = marker.duplicate(true)
	var flow = Flow.new()
	flow.bind_save(retry_save, SLOT)

	var first: Dictionary = flow.recover_pending_duel()
	_expect(not bool(first.get("ok", true)), "a failed recovery save is reported as not recovered")
	_expect(retry_save.pending_duel == marker, "a failed recovery save restores the original marker in memory")
	_expect(retry_save.writes == 1, "the first recovery really attempted one save")

	var second: Dictionary = flow.recover_pending_duel()
	_expect(bool(second.get("ok", false)), "the same pending duel can be recovered on retry")
	_expect(retry_save.pending_duel.is_empty(), "a successful retry clears the marker")
	_expect(retry_save.writes == 2, "the retry performs a second save")
