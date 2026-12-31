extends SceneTree
## Link 3 of the Crash Town loop: saving and reloading restores where the player
## was and how the duel went, and a duel that was interrupted is recoverable
## rather than lost.
##
## A reload is simulated in-process the way a boot does it: the in-memory state is
## cleared, the save file is loaded through SaveManager, the loop adopts what the
## save layer read, and the town is built fresh. Nothing here reaches into the
## save file with a hand-built shape except the two cases that are about the file
## itself: a schema 1 file written exactly as tests/create_save_fixture.gd writes
## one, and a save whose position is outside the town.

const NPC_PATH := "CrashTownPrototype/DuelistNPC"
const DUEL_ID := "duel.crash_town_challenger"
const NPC_ID := "npc.crash_town_duelist"
const QUEST_ID := "quest.crash_town_first_duel"
const SLOT := "automated_crash_town_loop"

func _initialize() -> void:
	call_deferred("_run")

func _fail(reason: String) -> void:
	push_error("CRASH TOWN SAVE TEST FAILED: " + reason)
	print("RESULT: crash town save failed - " + reason)
	quit(1)

func _run() -> void:
	var save_manager: Node = root.get_node_or_null("SaveManager")
	var quest_manager: Node = root.get_node_or_null("QuestManager")
	var loop: Node = root.get_node_or_null("CrashTownLoop")
	if save_manager == null or quest_manager == null or loop == null:
		_fail("SaveManager, QuestManager or CrashTownLoop is missing")
		return
	save_manager.set("automatic_saves_enabled", false)
	# Isolate saves. A save already on this machine must not reach this suite - a
	# pending duel in the player's own slot would otherwise be adopted before the
	# first assertion - and this run must not leave anything in the player's slot.
	save_manager.set("save_directory_override", "user://saves/test_crash_town_save")
	save_manager.call("delete_save", "main")
	loop.set("pending_duel", {})
	loop.set("duel_results", {})
	loop.set("last_result", {})
	loop.set("_town_anchor", {})
	loop.set("_anchor_unapplied", false)
	loop.set("forced_seed", 11)
	if bool(save_manager.call("has_save", SLOT)):
		save_manager.call("delete_save", SLOT)
	quest_manager.call("reset")

	await _run_self_checks(save_manager, quest_manager, loop)

	# ---------------------------------------------------------------- a won duel
	var duel := await _enter_duel()
	if duel.is_empty():
		return
	var field: Node = duel["field"]
	var accepted_at: Vector3 = duel["accepted_at"]
	var seed_value := int(loop.call("take_pending_duel").get("seed", 0))
	if seed_value <= 0:
		_fail("the accepted duel has no seed")
		return
	field.set("_live_status", {"ended": true, "winner": 0, "lp": [8000, 0], "lp_reported": [true, true], "turn": 6, "phase": "end", "turn_player": 0})
	field.call("_end_live_session", "test: the engine reported the end of the duel")
	if String(loop.call("outcome_for", DUEL_ID)) != "win":
		_fail("the simulated ending did not record a win")
		return
	_press_back_to_town(field)
	await _await_scene_with("TownReturn")
	if current_scene == null or current_scene.get_node_or_null("TownReturn") == null:
		_fail("the player was not returned to the town")
		return

	# Save where the player is standing, with the win recorded.
	var save_error: Error = save_manager.call("save_game", SLOT)
	if save_error != OK:
		_fail("saving the loop state failed: " + str(save_manager.get("last_error")))
		return

	# ------------------------------------------------------------- the reload
	var restored := await _reload(save_manager, quest_manager, loop)
	if not bool(restored.get("ok", false)):
		_fail(str(restored.get("error", "the reload failed")))
		return
	await _await_scene_with("TownReturn")
	var town: Node = current_scene
	if town == null:
		_fail("the reload left no town")
		return
	for failure in _reload_failures(town, loop, quest_manager, accepted_at, "win"):
		_fail(failure)
		return
	print("PASS: a reload restored the position, the win, the completed quest and the town's banner")

	# ------------------------------------------------- an interrupted duel
	quest_manager.call("reset")
	loop.set("pending_duel", {})
	loop.set("duel_results", {})
	loop.set("last_result", {})
	save_manager.call("delete_save", SLOT)
	var second := await _enter_duel()
	if second.is_empty():
		return
	var second_seed := int(loop.call("take_pending_duel").get("seed", 0))
	var second_at: Vector3 = second["accepted_at"]
	# The player leaves mid-duel: Back to town, with no result.
	_press_back_to_town(second["field"])
	await _await_scene_with("TownReturn")
	if current_scene == null or current_scene.get_node_or_null("TownReturn") == null:
		_fail("leaving mid-duel did not return the player to the town")
		return
	if not bool(loop.call("is_pending")):
		_fail("leaving mid-duel dropped the pending duel instead of keeping it")
		return
	save_error = save_manager.call("save_game", SLOT)
	if save_error != OK:
		_fail("saving the interrupted duel failed: " + str(save_manager.get("last_error")))
		return
	restored = await _reload(save_manager, quest_manager, loop)
	if not bool(restored.get("ok", false)):
		_fail(str(restored.get("error", "the reload after an interruption failed")))
		return
	await _await_scene_with("TownReturn")
	town = current_scene
	if town == null:
		_fail("the reload after an interruption left no town")
		return
	var recovered: Dictionary = loop.call("take_pending_duel")
	for failure in _recovery_failures(recovered, DUEL_ID, second_seed, second_at):
		_fail(failure)
		return
	var notice: Label = (town.get_node("TownReturn") as Node).get("_notice") as Label
	if notice == null or not notice.visible:
		_fail("the town did not say a duel is unfinished")
		return
	if notice.text.find("unfinished") < 0 or notice.text.find("start it over") < 0:
		_fail("the town's unfinished-duel notice does not say the duel starts again: " + notice.text)
		return
	print("PASS: the interrupted duel survived the reload, and the town says it will start again")

	# Talking to the challenger resumes it instead of replaying the offer.
	var player: Node3D = town.get_node_or_null("Player") as Node3D
	var npc: Node3D = town.get_node_or_null(NPC_PATH) as Node3D
	if player == null or npc == null:
		_fail("the town has no Player or no challenger after the reload")
		return
	var noticed := false
	for _frame in range(180):
		await physics_frame
		if bool(npc.get("player_nearby")):
			noticed = true
			break
	if not noticed:
		_fail("the returned player was not placed next to the challenger")
		return
	await _press_interact()
	var dialogue_manager: Node = root.get_node_or_null("DialogueManager")
	if bool(dialogue_manager.get("dialogue_open")):
		_fail("resuming an unfinished duel replayed the challenger's dialogue instead of resuming it")
		return
	var resumed_field: Node = null
	for _frame in range(120):
		await process_frame
		if current_scene != null and current_scene.has_method("start_live_duel"):
			resumed_field = current_scene
			break
	if resumed_field == null:
		_fail("talking to the challenger did not resume the unfinished duel")
		return
	if int(resumed_field.get("_town_duel").get("seed", 0)) != second_seed:
		_fail("the resumed duel is a different duel: its seed changed")
		return
	print("PASS: the challenger resumed the unfinished duel with the same seed and no dialogue replay")

	# ------------------------------------------------------- a refused position
	save_manager.call("delete_save", SLOT)
	loop.set("pending_duel", {})
	loop.set("duel_results", {})
	loop.set("last_result", {})
	var refused := _write_position_save(save_manager, [900.0, 0.15, 900.0])
	if not bool(refused.get("ok", false)):
		_fail("could not write the out-of-town save fixture")
		return
	restored = await _reload(save_manager, quest_manager, loop, false)
	if not bool(restored.get("ok", false)):
		_fail("a save with an out-of-town position did not load: " + str(restored.get("error", "")))
		return
	await _await_scene_with("TownReturn")
	town = current_scene
	if town == null:
		_fail("the refused-position reload left no town")
		return
	for failure in _refusal_failures(town, loop):
		_fail(failure)
		return
	print("PASS: an out-of-town position was refused, said so, and left the player where the scene put them")

	# ------------------------------------------------------------ a schema 1 file
	save_manager.call("delete_save", SLOT)
	if not _write_legacy_save(save_manager):
		_fail("could not write the schema 1 fixture")
		return
	var legacy_error: Error = save_manager.call("load_game", SLOT)
	if legacy_error != OK:
		_fail("a schema 1 save was not loaded: " + str(save_manager.get("last_error")))
		return
	if not bool(quest_manager.call("is_quest_completed", "fixture_keep_me")):
		_fail("a schema 1 save did not restore its completed quest")
		return
	var legacy_state: Dictionary = save_manager.call("take_loaded_state")
	if not legacy_state.is_empty():
		_fail("a schema 1 save claimed town or duel state it never stored")
		return
	await _build_town()
	if current_scene != null:
		var legacy_player: Node3D = current_scene.get_node_or_null("Player") as Node3D
		if legacy_player != null and absf(legacy_player.global_position.z - 4.0) > 0.5:
			_fail("a schema 1 save moved the player even though it stored no position")
			return
	print("PASS: a schema 1 save loaded its quest progress and restored no position it never had")

	save_manager.call("delete_save", SLOT)
	print("CRASH TOWN SAVE TESTS PASSED: a save and reload restored the player's position, the win and the completed quest; an interrupted duel survived a reload and resumed with the same seed without replaying the dialogue; an out-of-town position was refused loudly; a schema 1 save loaded its progress and nothing more.")
	_drop_isolated_saves(save_manager)
	quit(0)

# ------------------------------------------------------------------ the drives

func _enter_duel() -> Dictionary:
	await _clear_scene()
	var packed: PackedScene = load("res://scenes/main.tscn")
	if packed == null:
		_fail("the main scene could not be loaded")
		return {}
	var town: Node = packed.instantiate()
	root.add_child(town)
	current_scene = town
	await process_frame
	var player: Node3D = town.get_node_or_null("Player") as Node3D
	var npc: Node3D = town.get_node_or_null(NPC_PATH) as Node3D
	if player == null or npc == null:
		_fail("the town has no Player or no challenger NPC")
		return {}
	player.global_position = npc.global_position + Vector3(0, 0.15, 2.0)
	var noticed := false
	for _frame in range(180):
		await physics_frame
		if bool(npc.get("player_nearby")):
			noticed = true
			break
	if not noticed:
		_fail("the challenger's area never noticed the player")
		return {}
	await _press_interact()
	var dialogue_manager: Node = root.get_node_or_null("DialogueManager")
	if not bool(dialogue_manager.get("dialogue_open")):
		_fail("the challenger's dialogue did not open")
		return {}
	var content_registry: Node = root.get_node_or_null("ContentRegistry")
	if content_registry == null:
		_fail("ContentRegistry autoload is missing")
		return {}
	var offer: Dictionary = content_registry.call("get_dialogue", "dialogue.crash_town_duelist.offer")
	var node_count := ((offer.get("nodes", [])) as Array).size()
	# The last press closes the dialogue, which accepts the duel and queues the
	# scene change; the old scene is freed before the next frame returns, so the
	# position is read before that press rather than after it.
	var accepted_at := Vector3.ZERO
	for index in range(node_count):
		if index == node_count - 1:
			accepted_at = player.global_position
		await _press_interact()
	var field: Node = null
	for _frame in range(120):
		await process_frame
		if current_scene != null and current_scene.has_method("start_live_duel"):
			field = current_scene
			break
	if field == null:
		_fail("the town did not hand the player to the field")
		return {}
	return {"field": field, "accepted_at": accepted_at}

## Clears everything in memory, then loads the slot the way a boot does: the save
## layer reads the file, the loop adopts what it read, and the town is rebuilt.
func _reload(save_manager: Node, quest_manager: Node, loop: Node, expect_ok: bool = true) -> Dictionary:
	loop.set("pending_duel", {})
	loop.set("duel_results", {})
	loop.set("last_result", {})
	loop.set("_town_anchor", {})
	loop.set("_anchor_unapplied", false)
	loop.set("last_refusal", "")
	quest_manager.call("reset")
	if current_scene != null:
		current_scene.queue_free()
		await process_frame
	var load_error: Error = save_manager.call("load_game", SLOT)
	if load_error != OK:
		return {"ok": false, "error": "loading the slot failed: " + str(save_manager.get("last_error"))}
	loop.call("restore_state", save_manager.call("take_loaded_state"))
	if expect_ok and not String(loop.get("last_refusal")).is_empty():
		return {"ok": false, "error": "the reload was refused: " + String(loop.get("last_refusal"))}
	await _build_town()
	return {"ok": true, "error": ""}

## A boot builds the town after the save has been read. The town's own return node
## is what applies the position and shows the result.
func _build_town() -> void:
	await _clear_scene()
	var packed: PackedScene = load("res://scenes/main.tscn")
	var town: Node = packed.instantiate()
	root.add_child(town)
	current_scene = town
	await process_frame
	await process_frame

## One town at a time: two Players in the group would make every position check
## ambiguous.
func _clear_scene() -> void:
	if current_scene != null and is_instance_valid(current_scene):
		current_scene.queue_free()
		await process_frame

func _await_scene_with(node_name: String) -> void:
	for _frame in range(120):
		await process_frame
		if current_scene != null and current_scene.get_node_or_null(node_name) != null:
			return

func _press_back_to_town(field: Node) -> void:
	for child in field.get_children():
		if child is Button and (child as Button).text == "Back to town":
			(child as Button).pressed.emit()
			return
	_fail("the field has no Back to town button")

func _press_interact() -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_E
		event.physical_keycode = KEY_E
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame

## Writes the slot with the loop's own state, but with the position replaced by
## one outside the town. Same file format the save layer writes.
func _write_position_save(save_manager: Node, position: Array) -> Dictionary:
	var loop: Node = root.get_node_or_null("CrashTownLoop")
	var exported: Dictionary = loop.call("export_state")
	var quests: Node = root.get_node_or_null("QuestManager")
	var config := ConfigFile.new()
	config.set_value("meta", "schema_version", 2)
	config.set_value("meta", "saved_at_unix", int(Time.get_unix_time_from_system()))
	config.set_value("progress", "completed_quest_ids", quests.get("completed_quest_ids").duplicate())
	config.set_value("town", "position", position)
	config.set_value("town", "rotation_y", 0.0)
	var duel: Dictionary = exported.get("duel", {})
	config.set_value("duel", "pending", duel.get("pending", {}))
	config.set_value("duel", "results", duel.get("results", {}))
	config.set_value("duel", "last_result", duel.get("last_result", {}))
	var directory_error := DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_fixture_directory(save_manager)))
	if directory_error != OK:
		return {"ok": false, "error": "could not create the save directory"}
	return {"ok": config.save(ProjectSettings.globalize_path("%s/%s.cfg" % [_fixture_directory(save_manager), SLOT])) == OK, "error": ""}

## Exactly what tests/create_save_fixture.gd writes: a real schema 1 file.
func _write_legacy_save(save_manager: Node) -> bool:
	var directory_error := DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_fixture_directory(save_manager)))
	if directory_error != OK:
		return false
	var config := ConfigFile.new()
	config.set_value("meta", "schema_version", 1)
	config.set_value("meta", "saved_at_unix", 123456789)
	config.set_value("progress", "completed_quest_ids", ["fixture_keep_me"])
	return config.save(ProjectSettings.globalize_path("%s/%s.cfg" % [_fixture_directory(save_manager), SLOT])) == OK

# ------------------------------------------------------------------ the guards

func _reload_failures(town: Node, loop: Node, quest_manager: Node, expected_position: Vector3, expected_outcome: String) -> Array[String]:
	var failures: Array[String] = []
	if String(loop.call("outcome_for", DUEL_ID)) != expected_outcome:
		failures.append("the reload lost the duel's outcome")
	if bool(loop.call("is_pending")):
		failures.append("the reload brought back a duel that had already finished")
	if not bool(quest_manager.call("is_quest_completed", QUEST_ID)):
		failures.append("the reload lost the completed quest")
	var player: Node3D = town.get_node_or_null("Player") as Node3D
	if player == null:
		failures.append("the town has no player")
		return failures
	var here: Vector3 = player.global_position
	if absf(here.x - expected_position.x) > 0.25 or absf(here.z - expected_position.z) > 0.25:
		failures.append("the reload did not restore the position: %s against %s" % [str(here), str(expected_position)])
	var banner: Label = (town.get_node("TownReturn") as Node).get("_banner") as Label
	if banner == null or not banner.visible or banner.text.find("WON") < 0:
		failures.append("the reload did not show the outcome the save carried")
	return failures

func _recovery_failures(recovered: Dictionary, expected_duel: String, expected_seed: int, expected_position: Vector3) -> Array[String]:
	var failures: Array[String] = []
	if recovered.is_empty():
		failures.append("the interrupted duel was not recovered")
		return failures
	if String(recovered.get("duel_id", "")) != expected_duel:
		failures.append("the recovered duel is not the one that was interrupted")
	if int(recovered.get("seed", 0)) != expected_seed:
		failures.append("the recovered duel lost its seed, so it is not the same duel")
	var stored: Variant = recovered.get("return_position", null)
	if typeof(stored) != TYPE_ARRAY or (stored as Array).size() != 3:
		failures.append("the recovered duel has no return position")
		return failures
	var here := Vector3(float(stored[0]), float(stored[1]), float(stored[2]))
	if absf(here.x - expected_position.x) > 0.25 or absf(here.z - expected_position.z) > 0.25:
		failures.append("the recovered duel does not return the player where they were")
	return failures

func _refusal_failures(town: Node, loop: Node) -> Array[String]:
	var failures: Array[String] = []
	if String(loop.get("last_refusal")).is_empty():
		failures.append("an out-of-town position was accepted without a refusal")
	var notice: Label = (town.get_node("TownReturn") as Node).get("_notice") as Label
	if notice == null or not notice.visible or notice.text.find("position") < 0:
		failures.append("the town did not tell the player that its saved position was refused")
	var player: Node3D = town.get_node_or_null("Player") as Node3D
	if player == null:
		failures.append("the town has no player")
		return failures
	var here: Vector3 = player.global_position
	if absf(here.x) > 24.5 or absf(here.z) > 24.5:
		failures.append("the refused position was applied anyway: the player is at %s" % str(here))
	return failures

## One knob per check in _refusal_failures, so a self-check case can break exactly
## one of them.
func _set_refusal_state(loop: Node, notice: Label, player: Node3D, refusal: String, notice_text: String, notice_visible: bool, position: Vector3) -> void:
	loop.set("last_refusal", refusal)
	notice.text = notice_text
	notice.visible = notice_visible
	player.global_position = position

## Each guard fed a state it must reject, and the clean state it must accept.
func _run_self_checks(save_manager: Node, quest_manager: Node, loop: Node) -> void:
	var town: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(town)
	current_scene = town
	await process_frame
	var player: Node3D = town.get_node_or_null("Player") as Node3D
	var town_return: Node = town.get_node_or_null("TownReturn")
	var at := Vector3(-4.4, 0.15, 0.4)

	loop.set("duel_results", {DUEL_ID: "win"})
	loop.set("pending_duel", {})
	quest_manager.call("reset")
	quest_manager.call("start_quest", QUEST_ID, "Answer the challenge", "Duel the challenger and win.")
	quest_manager.call("complete_quest", QUEST_ID)
	player.global_position = at
	var banner: Label = town_return.get("_banner") as Label
	banner.text = "YOU WON THE DUEL"
	banner.visible = true
	await process_frame
	if not _reload_failures(town, loop, quest_manager, at, "win").is_empty():
		_fail("the reload guard rejected a correct restored state")
		return

	loop.set("duel_results", {})
	var lost_outcome := _reload_failures(town, loop, quest_manager, at, "win").size()
	loop.set("duel_results", {DUEL_ID: "win"})
	player.global_position = Vector3(0.0, 0.15, 4.0)
	var wrong_place := _reload_failures(town, loop, quest_manager, at, "win").size()
	player.global_position = at
	banner.visible = false
	var no_banner := _reload_failures(town, loop, quest_manager, at, "win").size()
	banner.visible = true
	quest_manager.call("reset")
	var no_quest := _reload_failures(town, loop, quest_manager, at, "win").size()
	if lost_outcome != 1 or wrong_place != 1 or no_banner != 1 or no_quest != 1:
		_fail("the reload guard did not report each lost thing exactly once (%d/%d/%d/%d)" % [lost_outcome, wrong_place, no_banner, no_quest])
		return

	var clean_recovery := {"duel_id": DUEL_ID, "seed": 4242, "return_position": [at.x, at.y, at.z]}
	if not _recovery_failures(clean_recovery, DUEL_ID, 4242, at).is_empty():
		_fail("the recovery guard rejected a correct pending duel")
		return
	var wrong_seed := clean_recovery.duplicate(true)
	wrong_seed["seed"] = 9
	var moved_return := clean_recovery.duplicate(true)
	moved_return["return_position"] = [at.x, at.y, at.z + 12.0]
	var seed_count := _recovery_failures(wrong_seed, DUEL_ID, 4242, at).size()
	var moved_count := _recovery_failures(moved_return, DUEL_ID, 4242, at).size()
	var empty_count := _recovery_failures({}, DUEL_ID, 4242, at).size()
	if seed_count != 1 or moved_count != 1 or empty_count != 1:
		_fail("the recovery guard did not report each broken record exactly once (%d/%d/%d)" % [seed_count, moved_count, empty_count])
		return

	# The refusal guard is the one that stops a stale or corrupt position placing
	# the player somewhere wrong, so each of its three checks gets a state where it
	# is the only thing that can fire. A state that trips two of them would pass
	# with any two of the three broken.
	var notice: Label = town_return.get("_notice") as Label
	var refusal_text := "The saved position is not somewhere the town can place the player, so it was refused."
	var inside := Vector3(0.0, 0.15, 4.0)
	var outside := Vector3(900.0, 0.15, 900.0)

	_set_refusal_state(loop, notice, player, refusal_text, refusal_text, true, inside)
	if not _refusal_failures(town, loop).is_empty():
		_fail("the refusal guard rejected a correctly refused position")
		return

	# Only the record is missing.
	_set_refusal_state(loop, notice, player, "", refusal_text, true, inside)
	var unrecorded := _refusal_failures(town, loop).size()
	if unrecorded != 1:
		_fail("the refusal guard reported %d problems for a refusal that was never recorded, not 1" % unrecorded)
		return

	# Only the player is outside the town.
	_set_refusal_state(loop, notice, player, refusal_text, refusal_text, true, outside)
	var applied := _refusal_failures(town, loop).size()
	if applied != 1:
		_fail("the refusal guard reported %d problems for a player left outside the town, not 1" % applied)
		return

	# Only the notice is missing.
	_set_refusal_state(loop, notice, player, refusal_text, refusal_text, false, inside)
	var silent := _refusal_failures(town, loop).size()
	if silent != 1:
		_fail("the refusal guard reported %d problems for a hidden notice, not 1" % silent)
		return

	_set_refusal_state(loop, notice, player, "", "", false, inside)
	print("SELF-CHECK: the reload, recovery and refusal guards each report their broken case once and accept the clean one")

	quest_manager.call("reset")
	loop.set("duel_results", {})
	town.queue_free()
	await process_frame

func _drop_isolated_saves(save_manager: Node) -> void:
	var directory := String(save_manager.get("save_directory_override"))
	if directory.is_empty():
		return
	var path := ProjectSettings.globalize_path(directory)
	if DirAccess.dir_exists_absolute(path):
		for file_name in DirAccess.get_files_at(path):
			DirAccess.remove_absolute(path.path_join(file_name))
		DirAccess.remove_absolute(path)
	save_manager.set("save_directory_override", "")

## Where this suite's fixture files belong. The manager may have been pointed at
## an isolated directory so a save on this machine cannot reach the suite; the
## fixtures have to land in the same place the manager reads from.
func _fixture_directory(save_manager: Node) -> String:
	var directory := String(save_manager.get("save_directory_override"))
	return directory if not directory.is_empty() else "user://saves"

