extends SceneTree
## The save's durability, and the rollbacks a failed save owes the player.
##
## Five things are checked here, each one a case a player meets only when
## something goes wrong:
##   1. a save is written through a temporary file and renamed, so a write that
##      cannot finish leaves the previous good save in place - the test truncates
##      a real save and proves the next boot still has the good one;
##   2. a result whose save fails puts the quest back as it was, including the HUD
##      text that otherwise announces a win the save refused;
##   3. a request whose save fails restores the duel that was already pending,
##      with its own seed and anchor, instead of wiping it;
##   4. a win writes the save once, not twice;
##   5. a seed written as 4242.0 or "4242" is a usable seed, and only a value that
##      is not a whole number is refused.
##
## Run: godot --headless --path . --script res://tests/crash_town_loop_save_atomicity_smoke.gd

const DUEL_ID := "duel.crash_town_challenger"
const NPC_ID := "npc.crash_town_duelist"
const QUEST_ID := "quest.crash_town_first_duel"
const ISOLATED := "user://saves/test_atomicity"
const BLOCKED := "user://saves/blocked_by_a_file_atomicity"

var failures := 0
var _writes := 0

func _initialize() -> void:
	call_deferred("_run")

func _fail(reason: String) -> void:
	push_error("SAVE ATOMICITY TEST FAILED: " + reason)
	print("RESULT: save atomicity failed - " + reason)
	quit(1)

func _check(condition: bool, label: String) -> void:
	if condition:
		print("PASS: " + label)
		return
	failures += 1
	print("FAIL: " + label)

func _on_save_written(_slot: String) -> void:
	_writes += 1

func _isolated_path(file_name: String) -> String:
	return ProjectSettings.globalize_path("%s/%s" % [ISOLATED, file_name])

## A directory where the save would go, so the write cannot complete. Used for the
## cases that only care that the write failed, not where it failed.
func _block_saves(save_manager: Node) -> void:
	var path := ProjectSettings.globalize_path(BLOCKED)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://saves"))
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_string("a file where a directory would have to be")
		file.close()
	save_manager.set("save_directory_override", BLOCKED)

func _unblock_saves(save_manager: Node) -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(BLOCKED))
	save_manager.set("save_directory_override", ISOLATED)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ISOLATED))

func _pending(seed_value: int) -> Dictionary:
	return {
		"duel_id": DUEL_ID,
		"npc_id": NPC_ID,
		"quest_id": QUEST_ID,
		"seed": seed_value,
		"return_position": [-4.4, 0.15, 0.4],
		"return_rotation_y": 0.0,
	}

func _saved_seed(slot_path: String) -> int:
	var config := ConfigFile.new()
	if config.load(slot_path) != OK:
		return -1
	var pending: Variant = config.get_value("duel", "pending", {})
	if typeof(pending) != TYPE_DICTIONARY:
		return -1
	return int((pending as Dictionary).get("seed", -1))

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

	# ---- 1. The save is written elsewhere and renamed into place ---------------
	loop.set("pending_duel", _pending(4242))
	_check(save_manager.call("save_game", "main") == OK, "a save with a pending duel is written")
	_check(not FileAccess.file_exists(_isolated_path("main.cfg.%d.tmp" % OS.get_process_id())), "a completed save leaves no temporary file behind")
	_check(_saved_seed(_isolated_path("main.cfg")) == 4242, "the saved file holds the pending duel's seed")

	# The write cannot complete because the temporary path is occupied by a
	# directory. The save that was already there has to survive it untouched.
	var temp_path := _isolated_path("main.cfg.%d.tmp" % OS.get_process_id())
	var bytes_before := FileAccess.get_file_as_bytes(_isolated_path("main.cfg"))
	DirAccess.make_dir_recursive_absolute(temp_path)
	loop.set("pending_duel", _pending(7777))
	var blocked_error: Error = save_manager.call("save_game", "main")
	_check(blocked_error != OK, "a save that cannot be written reports an error")
	_check(_saved_seed(_isolated_path("main.cfg")) == 4242, "a save that could not be written leaves the previous save as it was")
	# The property, not the error code: the slot on disk was never opened for
	# writing, so it is byte for byte the file it was before the attempt. This is
	# the case the old code failed - it wrote straight into the slot, so the same
	# attempt replaced the save with a new one.
	var bytes_after := FileAccess.get_file_as_bytes(_isolated_path("main.cfg"))
	_check(bytes_after == bytes_before, "the slot's bytes are unchanged by a write that never completed")
	_check(not FileAccess.file_exists(temp_path), "the failed write does not leave its temporary file behind")

	# The auditor's case: a save truncated to 212 bytes. After the fix a partial
	# write only ever lands on the temporary path, so the same damage there must
	# not cost the good save.
	loop.set("pending_duel", _pending(4242))
	_check(save_manager.call("save_game", "main") == OK, "the good save is written again")
	var good_bytes := FileAccess.get_file_as_bytes(_isolated_path("main.cfg"))
	_check(good_bytes.size() > 212, "the good save is larger than the truncation used here (%d bytes)" % good_bytes.size())
	var partial := good_bytes.slice(0, 212)
	# A failed write may have left the temporary path as a directory; clear it so
	# the truncation fixture can be created whatever happened above.
	if not FileAccess.file_exists(temp_path):
		DirAccess.remove_absolute(temp_path)
	var partial_file := FileAccess.open(temp_path, FileAccess.WRITE)
	if partial_file == null:
		_fail("the truncated-write fixture could not be created")
		return
	partial_file.store_buffer(partial)
	partial_file.close()
	_check(save_manager.call("load_game", "main") == OK, "a boot with a truncated temporary file still loads the save")
	_check(int((save_manager.get("loaded_state") as Dictionary).get("duel", {}).get("pending", {}).get("seed", -1)) == 4242, "the truncated temporary file was not read as the save")
	save_manager.call("take_loaded_state")
	# A leftover partial file must not poison the next write either: the write
	# clears it, completes, and leaves the slot correct with no temporary file.
	loop.set("pending_duel", _pending(5150))
	_check(save_manager.call("save_game", "main") == OK, "a save after a leftover partial temporary file completes")
	_check(_saved_seed(_isolated_path("main.cfg")) == 5150, "the save after a leftover partial file holds the new state")
	_check(not FileAccess.file_exists(temp_path), "the save after a leftover partial file leaves no temporary file")
	loop.set("pending_duel", _pending(4242))

	# ---- 2. A failed result save puts the quest back, HUD text included -------
	loop.set("pending_duel", _pending(99))
	quests.call("start_quest", QUEST_ID, "Answer the challenge", "Duel the challenger in Crash Town and win.")
	var title_before := String(quests.get("active_quest_title"))
	var objective_before := String(quests.get("active_objective"))
	var completed_before: Array = (quests.get("completed_quest_ids") as Array).duplicate()
	_block_saves(save_manager)
	var failed_result: Dictionary = loop.call("resolve_duel", "win")
	_check(not bool(failed_result.get("ok", false)), "a result whose save failed is not recorded")
	_check(String(quests.get("active_quest_id")) == QUEST_ID, "a failed result save keeps the quest active")
	_check(String(quests.get("active_quest_title")) == title_before, "a failed result save restores the quest title")
	_check(String(quests.get("active_objective")) == objective_before, "a failed result save restores the objective text")
	_check((quests.get("completed_quest_ids") as Array) == completed_before, "a failed result save completes no quest")
	var title_label: Label = quests.get("_title_label")
	var objective_label: Label = quests.get("_objective_label")
	_check(title_label != null and title_label.text != "Challenge answered", "the HUD does not announce a win the save refused")
	_check(objective_label != null and objective_label.text.find("You beat the challenger") < 0, "the HUD does not say the challenger was beaten")
	_unblock_saves(save_manager)

	# ---- 3. A failed request restores the duel that was already pending -------
	# The state is set directly rather than through an accepted request: an
	# accepted request changes the scene, and this check is about the state a
	# failed one leaves behind. The auditor's case: a pending duel with seed 4242,
	# a write that fails, and both the duel and its anchor still there.
	loop.set("pending_duel", _pending(4242))
	loop.set("_town_anchor", {"position": Vector3(-4.4, 0.15, 0.4), "rotation_y": 0.25})
	loop.set("_anchor_unapplied", true)
	var anchor_before: Dictionary = (loop.get("_town_anchor") as Dictionary).duplicate(true)
	var position_before: Array = ((loop.get("pending_duel") as Dictionary).get("return_position", []) as Array).duplicate()
	_block_saves(save_manager)
	var refused: Dictionary = loop.call("request_duel", DUEL_ID, NPC_ID, QUEST_ID, player)
	_check(not bool(refused.get("ok", false)), "a request whose save failed is refused")
	_check(int((loop.get("pending_duel") as Dictionary).get("seed", 0)) == 4242, "a failed request leaves the pending duel it found")
	_check(((loop.get("pending_duel") as Dictionary).get("return_position", []) as Array) == position_before, "a failed request leaves the return position it found")
	_check((loop.get("_town_anchor") as Dictionary) == anchor_before, "a failed request leaves the anchor it found")
	_check(bool(loop.get("_anchor_unapplied")), "a failed request leaves the anchor still to be applied")
	_check(current_scene == town, "a failed request does not change the scene")
	_unblock_saves(save_manager)

	# ---- 4. A win writes the save once ---------------------------------------
	loop.set("pending_duel", _pending(4242))
	loop.set("duel_results", {})
	loop.set("last_result", {})
	quests.call("reset")
	quests.call("start_quest", QUEST_ID, "Answer the challenge", "Duel the challenger in Crash Town and win.")
	_check(save_manager.call("save_game", "main") == OK, "the state before the result is saved")
	_writes = 0
	if not save_manager.is_connected("save_written", _on_save_written):
		save_manager.connect("save_written", _on_save_written)
	var recorded: Dictionary = loop.call("resolve_duel", "win")
	save_manager.disconnect("save_written", _on_save_written)
	_check(bool(recorded.get("ok", false)), "the win is recorded")
	_check(_writes == 1, "a win writes the save once (wrote %d times)" % _writes)
	var reload := ConfigFile.new()
	_check(reload.load(_isolated_path("main.cfg")) == OK, "the file the win wrote can be read")
	var results: Variant = reload.get_value("duel", "results", {})
	_check(typeof(results) == TYPE_DICTIONARY and String((results as Dictionary).get(DUEL_ID, "")) == "win", "the saved file records the win")

	# ---- 5. A seed is a number however the file spells it --------------------
	var float_seed := {"duel": {"pending": _pending(4242)}}
	float_seed["duel"]["pending"]["seed"] = 4242.0
	var float_result: Dictionary = loop.call("restore_state", float_seed)
	_check(int((loop.get("pending_duel") as Dictionary).get("seed", 0)) == 4242, "a seed written as 4242.0 is usable")
	_check(String(float_result.get("error", "")).is_empty(), "a seed written as 4242.0 restores without a refusal")
	var text_seed := {"duel": {"pending": _pending(4242)}}
	text_seed["duel"]["pending"]["seed"] = "4242"
	loop.call("restore_state", text_seed)
	_check(int((loop.get("pending_duel") as Dictionary).get("seed", 0)) == 4242, "a seed written as \"4242\" is usable")
	var nonsense_seed := {"duel": {"pending": _pending(4242)}}
	nonsense_seed["duel"]["pending"]["seed"] = "soon"
	var nonsense_result: Dictionary = loop.call("restore_state", nonsense_seed)
	_check((loop.get("pending_duel") as Dictionary).is_empty(), "a seed that is not a number is refused")
	_check(String(nonsense_result.get("error", "")).find("seed") >= 0, "the refusal for a non-numeric seed names the seed")

	save_manager.set("save_directory_override", "")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("%s/main.cfg" % ISOLATED))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ISOLATED))
	if failures > 0:
		_fail("%d check(s) failed" % failures)
		return
	print("SAVE ATOMICITY TESTS PASSED: a save is renamed into place so a failed or truncated write leaves the previous good save, a failed result save restores the quest and its HUD text, a failed request restores the pending duel it found, a win writes the save once, and a seed written as 4242.0 or \"4242\" is usable.")
	quit(0)
