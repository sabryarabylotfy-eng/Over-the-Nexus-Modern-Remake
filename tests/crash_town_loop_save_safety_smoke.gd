extends SceneTree
## What the loop does when a save write fails, and what a load does when the file
## is wrong. These are the failure paths that a player never sees until the day
## they matter, and every one of them used to leave the game in a state nobody
## chose: a duel the town could not remember, a result that vanished on restart,
## or quest progress replaced by a load that then reported an error.
##
## Run: godot --headless --path . --script res://tests/crash_town_loop_save_safety_smoke.gd

const DUEL_ID := "duel.crash_town_challenger"
const NPC_ID := "npc.crash_town_duelist"
const QUEST_ID := "quest.crash_town_first_duel"
const BLOCKED := "user://saves/blocked_by_a_file"
const ISOLATED := "user://saves/test_save_safety"

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _fail(reason: String) -> void:
	push_error("SAVE SAFETY TEST FAILED: " + reason)
	print("RESULT: save safety failed - " + reason)
	quit(1)

func _check(condition: bool, label: String) -> void:
	if condition:
		print("PASS: " + label)
		return
	failures += 1
	print("FAIL: " + label)

func _block_saves(save_manager: Node) -> void:
	var path := ProjectSettings.globalize_path(BLOCKED)
	var directory := ProjectSettings.globalize_path("user://saves")
	DirAccess.make_dir_recursive_absolute(directory)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_string("a file where a directory would have to be")
		file.close()
	save_manager.set("save_directory_override", BLOCKED)

func _unblock_saves(save_manager: Node) -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(BLOCKED))
	save_manager.set("save_directory_override", ISOLATED)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ISOLATED))

func _run() -> void:
	var loop: Node = root.get_node_or_null("CrashTownLoop")
	var save_manager: Node = root.get_node_or_null("SaveManager")
	var quests: Node = root.get_node_or_null("QuestManager")
	if loop == null or save_manager == null or quests == null:
		_fail("CrashTownLoop, SaveManager or QuestManager is missing")
		return
	save_manager.set("automatic_saves_enabled", true)
	_unblock_saves(save_manager)
	save_manager.call("delete_save", "main")

	var town: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(town)
	current_scene = town
	await process_frame
	var player: Node3D = town.get_node_or_null("Player") as Node3D
	player.global_position = Vector3(-4.4, 0.15, 0.4)
	loop.set("pending_duel", {})
	loop.set("duel_results", {})
	loop.set("last_result", {})
	quests.call("reset")

	# 1. A request whose save fails must not open the field.
	_block_saves(save_manager)
	var refused: Dictionary = loop.call("request_duel", DUEL_ID, NPC_ID, QUEST_ID, player)
	_check(not bool(refused.get("ok", false)), "a duel whose save failed is refused")
	_check((loop.get("pending_duel") as Dictionary).is_empty(), "a refused request leaves no pending duel behind")
	_check(String(loop.get("last_refusal")).length() > 0, "the refusal says why the duel did not start")
	_check(current_scene == town, "the field was not opened when the duel could not be saved")

	# 2. A resolution whose save fails must be recoverable and countable once.
	_unblock_saves(save_manager)
	var accepted: Dictionary = loop.call("request_duel", DUEL_ID, NPC_ID, QUEST_ID, player)
	_check(bool(accepted.get("ok", false)), "the same request succeeds once saves work again")
	var pending_seed := int((loop.get("pending_duel") as Dictionary).get("seed", 0))
	_check(pending_seed > 0, "the accepted duel carries a seed")
	_block_saves(save_manager)
	var lost: Dictionary = loop.call("resolve_duel", "win")
	_check(not bool(lost.get("ok", false)), "a result whose save failed is not reported as recorded")
	_check(not (loop.get("pending_duel") as Dictionary).is_empty(), "the pending duel survives a failed result save")
	_check(int((loop.get("pending_duel") as Dictionary).get("seed", 0)) == pending_seed, "the surviving pending duel keeps its seed")
	_check((loop.get("duel_results") as Dictionary).is_empty(), "a failed result save records no outcome")
	_check(not bool(quests.call("is_quest_completed", QUEST_ID)), "a failed result save completes no quest")
	_unblock_saves(save_manager)
	var recorded: Dictionary = loop.call("resolve_duel", "win")
	_check(bool(recorded.get("ok", false)), "the retry records the result")
	_check((loop.get("pending_duel") as Dictionary).is_empty(), "the retry clears the pending duel")
	_check(String(loop.call("outcome_for", DUEL_ID)) == "win", "the retry records the outcome once")
	_check(bool(quests.call("is_quest_completed", QUEST_ID)), "the retry completes the quest")

	# 3. A load with a corrupt section must not apply the parts that were fine.
	quests.call("reset")
	quests.call("start_quest", "quest.find_the_garage", "t", "o")
	quests.call("complete_quest", "quest.find_the_garage")
	var before: Array = (quests.get("completed_quest_ids") as Array).duplicate()
	var corrupt := ConfigFile.new()
	corrupt.set_value("meta", "schema_version", 2)
	corrupt.set_value("meta", "saved_at_unix", 1)
	corrupt.set_value("progress", "completed_quest_ids", ["quest.crash_town_first_duel"])
	corrupt.set_value("town", "position", ["not", "a", "vector"])
	corrupt.set_value("town", "rotation_y", 0.0)
	corrupt.save(ProjectSettings.globalize_path("%s/main.cfg" % ISOLATED))
	var load_error: Error = save_manager.call("load_game", "main")
	_check(load_error != OK, "a save with a corrupt position is refused")
	var after: Array = quests.get("completed_quest_ids")
	_check(after == before, "a refused load changes no quest progress (%s before, %s after)" % [str(before), str(after)])
	save_manager.call("delete_save", "main")

	# 4. A pending duel with no usable seed is refused, not silently re-seeded.
	var zero_seed_state := {"duel": {"pending": {
		"duel_id": DUEL_ID, "npc_id": NPC_ID, "quest_id": QUEST_ID,
		"seed": 0, "return_position": [-4.4, 0.0, 0.4], "return_rotation_y": 0.0,
	}}}
	var zero_result: Dictionary = loop.call("restore_state", zero_seed_state)
	_check((loop.get("pending_duel") as Dictionary).is_empty(), "a pending duel with seed 0 is not restored")
	_check(String(zero_result.get("error", "")).find("seed") >= 0, "the refusal names the seed")
	var negative_state := zero_seed_state.duplicate(true)
	negative_state["duel"]["pending"]["seed"] = -7
	loop.call("restore_state", negative_state)
	_check((loop.get("pending_duel") as Dictionary).is_empty(), "a pending duel with a negative seed is not restored")

	# 5. A pending duel that names content this build does not have is refused.
	var unknown_state := zero_seed_state.duplicate(true)
	unknown_state["duel"]["pending"]["seed"] = 4242
	unknown_state["duel"]["pending"]["npc_id"] = "npc.that_does_not_exist"
	loop.call("restore_state", unknown_state)
	_check((loop.get("pending_duel") as Dictionary).is_empty(), "a pending duel naming an unknown NPC is not restored")
	var mismatched := zero_seed_state.duplicate(true)
	mismatched["duel"]["pending"]["seed"] = 4242
	mismatched["duel"]["pending"]["duel_id"] = "duel.somewhere_else"
	loop.call("restore_state", mismatched)
	_check((loop.get("pending_duel") as Dictionary).is_empty(), "a duel id that is not the NPC's duel is not restored")
	var good := zero_seed_state.duplicate(true)
	good["duel"]["pending"]["seed"] = 4242
	var restored: Dictionary = loop.call("restore_state", good)
	_check(not (loop.get("pending_duel") as Dictionary).is_empty(), "a consistent pending duel is restored")
	_check(String(restored.get("error", "")).is_empty(), "a consistent pending duel is restored without a refusal")

	save_manager.set("save_directory_override", "")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("%s/main.cfg" % ISOLATED))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ISOLATED))
	if failures > 0:
		_fail("%d check(s) failed" % failures)
		return
	print("SAVE SAFETY TESTS PASSED: a duel whose save failed never opens the field, a result whose save failed stays pending and is recorded exactly once when retried, a corrupt save applies nothing, and a pending duel with no usable seed or with content this build does not have is refused at load.")
	quit(0)
