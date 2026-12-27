extends SceneTree
## Verifies local save/load without touching the player's default save slot.

const TEST_SLOT := "automated_test_slot"
const TEST_QUEST_ID := "automated_save_test_quest"
const LEGACY_QUEST_ID := "find_the_garage"
const MIGRATED_QUEST_ID := "quest.find_the_garage"
const UNKNOWN_LEGACY_ID := "legacy.unmapped_quest"

func _initialize() -> void:
	call_deferred("_run_tests")

func _run_tests() -> void:
	var save_manager: Node = root.get_node_or_null("SaveManager")
	var quest_manager: Node = root.get_node_or_null("QuestManager")
	if save_manager == null or quest_manager == null:
		_fail("SaveManager or QuestManager autoload is missing.")
		return

	if save_manager.has_save(TEST_SLOT):
		var cleanup_error: Error = save_manager.delete_save(TEST_SLOT)
		if cleanup_error != OK:
			_fail("Could not remove stale test save before running.")
			return

	quest_manager.completed_quest_ids.clear()
	quest_manager.completed_quest_ids.append(TEST_QUEST_ID)
	quest_manager.completed_quest_ids.append(LEGACY_QUEST_ID)
	quest_manager.completed_quest_ids.append(UNKNOWN_LEGACY_ID)
	var save_error: Error = save_manager.save_game(TEST_SLOT)
	if save_error != OK:
		_fail("Saving a test slot failed: " + save_manager.last_error)
		return

	quest_manager.completed_quest_ids.clear()
	var load_error: Error = save_manager.load_game(TEST_SLOT)
	if load_error != OK:
		_fail("Loading a test slot failed: " + save_manager.last_error)
		return
	if not quest_manager.is_quest_completed(TEST_QUEST_ID):
		_fail("Completed quest progress was not restored from disk.")
		return
	if not quest_manager.is_quest_completed(MIGRATED_QUEST_ID) or quest_manager.is_quest_completed(LEGACY_QUEST_ID):
		_fail("Legacy garage quest ID was not migrated to its stable ID.")
		return
	if not quest_manager.is_quest_completed(UNKNOWN_LEGACY_ID):
		_fail("Unknown legacy quest progress was not preserved.")
		return

	var delete_error: Error = save_manager.delete_save(TEST_SLOT)
	if delete_error != OK or save_manager.has_save(TEST_SLOT):
		_fail("Deleting a save slot did not remove its file.")
		return

	print("SAVE SYSTEM TESTS PASSED: save, load, restore completed quest, migrate legacy IDs, preserve unknown IDs, and delete isolated slot.")
	quit(0)

func _fail(message: String) -> void:
	push_error("SAVE SYSTEM TEST FAILED: " + message)
	quit(1)
