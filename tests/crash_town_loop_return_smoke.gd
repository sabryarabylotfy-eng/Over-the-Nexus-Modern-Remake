extends SceneTree
## Link 2 of the Crash Town loop: the duel's result comes back to the town, and
## the player is standing where they were.
##
## The proof is not "the scene changed". It is that the town ends up holding the
## outcome the field read, the quest the outcome completes, and a player at the
## position the duel was accepted from.
##
## Two paths, one test:
##   - with the built extension, a real duel is played to a result through the
##     field's own seat-0 controller and opponent, and that result is what comes
##     back to the town;
##   - without it, the field's terminal handler is driven with a status shaped
##     exactly like OCGDuelStatus reports one, so the return path is still
##     exercised rather than skipped.

const NPC_PATH := "CrashTownPrototype/DuelistNPC"
const DUEL_ID := "duel.crash_town_challenger"
const NPC_ID := "npc.crash_town_duelist"
const QUEST_ID := "quest.crash_town_first_duel"
const MAX_CYCLES := 20000
const STALL_LIMIT := 600

func _initialize() -> void:
	call_deferred("_run")

func _fail(reason: String) -> void:
	push_error("CRASH TOWN RETURN TEST FAILED: " + reason)
	print("RESULT: crash town return failed - " + reason)
	quit(1)

func _run() -> void:
	var save_manager: Node = root.get_node_or_null("SaveManager")
	var quest_manager: Node = root.get_node_or_null("QuestManager")
	var loop: Node = root.get_node_or_null("CrashTownLoop")
	if save_manager == null or quest_manager == null or loop == null:
		_fail("SaveManager, QuestManager or CrashTownLoop is missing")
		return
	# Before anything else: the self-check completes a quest, which would
	# otherwise checkpoint into the player's own save slot.
	save_manager.set("automatic_saves_enabled", false)
	# Isolate saves. A save already on this machine must not reach this suite - a
	# pending duel in the player's own slot would otherwise be adopted before the
	# first assertion - and this run must not leave anything in the player's slot.
	save_manager.set("save_directory_override", "user://saves/test_crash_town_return")
	save_manager.call("delete_save", "main")
	loop.set("pending_duel", {})
	loop.set("duel_results", {})
	loop.set("last_result", {})
	loop.set("_town_anchor", {})
	loop.set("_anchor_unapplied", false)
	# A fixed seed so a real duel played through the field is reproducible.
	loop.set("forced_seed", 11)
	quest_manager.call("reset")
	await _run_self_checks()
	quest_manager.call("reset")

	var entry := await _enter_duel()
	if entry.is_empty():
		return
	var field: Node = entry["field"]
	var accepted_at: Vector3 = entry["accepted_at"]

	var engine_path := ClassDB.class_exists("OCGDuel") and DirAccess.dir_exists_absolute(ProjectSettings.globalize_path("res://ocg/scripts"))
	var expected := ""
	if engine_path:
		var played := await _play_to_a_result(field)
		if not played:
			return
		# The engine decides who won, and the loop's job is to map its winner, so
		# the expectation comes from the engine's own status rather than from a
		# guess about which side plays better. A real opponent beats seat 0.
		expected = _outcome_for_winner(field.get("_duel_status"))
		if expected.is_empty():
			_fail("the engine's status carries no winner the loop can map")
			return
	else:
		# A status in the exact shape OCGDuelStatus.to_ui() produces. The field's
		# terminal handler is the same one a real ending runs through.
		field.set("_live_status", {"ended": true, "winner": 0, "lp": [8000, 0], "lp_reported": [true, true], "turn": 4, "phase": "end", "turn_player": 0})
		field.call("_end_live_session", "test: the engine reported the end of the duel")
		expected = "win"
		print("NOTE: no OCGDuel extension here, so the ending was driven through the field's terminal handler with an engine-shaped status")

	var recorded: String = String(loop.call("outcome_for", DUEL_ID))
	if recorded.is_empty():
		_fail("the field did not report a result for the town's duel: " + str(field.get("_status_label").text))
		return
	if recorded != expected:
		_fail("the loop recorded '%s' for an engine result of '%s'" % [recorded, expected])
		return
	if bool(loop.call("is_pending")):
		_fail("a resolved duel is still pending")
		return
	print("PASS: the field recorded the engine's own result as '%s' and cleared the pending duel" % expected)

	_press_back_to_town(field)
	var town: Node = null
	for _frame in range(120):
		await process_frame
		if current_scene != null and current_scene.get_node_or_null("TownReturn") != null:
			town = current_scene
			break
	if town == null:
		_fail("Back to town did not return the player to the town")
		return

	for failure in _return_failures(town, loop, quest_manager, accepted_at, expected):
		_fail(failure)
		return
	print("PASS: the town holds the result ('%s'), the quest state that result implies, and a player standing where the duel was accepted" % expected)
	# ------------------------------------------------------------ a lost duel
	# A loss is what a player meets most often against a real opponent, and it has
	# its own path: the outcome is recorded, the quest stays open so the duel can be
	# retried, and the town says the duel was lost. Forced through the terminal
	# handler with a rival winner so it runs with or without the extension.
	quest_manager.call("reset")
	loop.set("pending_duel", {})
	loop.set("duel_results", {})
	loop.set("last_result", {})
	loop.set("_town_anchor", {})
	loop.set("_anchor_unapplied", false)
	var lost := await _enter_duel()
	if lost.is_empty():
		return
	var lost_field: Node = lost["field"]
	var lost_at: Vector3 = lost["accepted_at"]
	lost_field.set("_live_status", {"ended": true, "winner": 1, "lp": [0, 6100], "lp_reported": [true, true], "turn": 9, "phase": "end", "turn_player": 1})
	lost_field.call("_end_live_session", "test: the engine reported the end of the duel")
	if String(loop.call("outcome_for", DUEL_ID)) != "loss":
		_fail("a rival win was recorded as '%s', not a loss" % String(loop.call("outcome_for", DUEL_ID)))
		return
	if bool(quest_manager.call("is_quest_completed", QUEST_ID)):
		_fail("a lost duel completed its quest")
		return
	if not bool(quest_manager.call("is_quest_active", QUEST_ID)):
		_fail("a lost duel closed its quest instead of leaving it open to retry")
		return
	print("PASS: a rival win was recorded as a loss and left the quest open")
	_press_back_to_town(lost_field)
	var lost_town: Node = null
	for _frame in range(120):
		await process_frame
		if current_scene != null and current_scene.get_node_or_null("TownReturn") != null:
			lost_town = current_scene
			break
	if lost_town == null:
		_fail("a lost duel did not return the player to the town")
		return
	for failure in _return_failures(lost_town, loop, quest_manager, lost_at, "loss"):
		_fail(failure)
		return
	print("PASS: after a loss the town says the duel was lost, the quest is still open and the player is back where they were")
	print("CRASH TOWN RETURN TESTS PASSED: the engine's own result reached the town through the loop's mapping, the quest state followed that result (completed on a win, left open on a loss), the pending duel cleared, the player was put back at the position the duel was accepted from, and the town's banner named the result.")
	_drop_isolated_saves(save_manager)
	quit(0)

# ------------------------------------------------------------------ the drive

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

## Plays the field's own duel to a terminal state: seat 0 answered here, seat 1 by
## the field's opponent, both through DuelController.
func _play_to_a_result(field: Node) -> bool:
	if not bool(field.get("_live_active")):
		_fail("the field did not start a real duel: " + str(field.get("_status_label").text))
		return false
	var stall := 0
	var cycles := 0
	while cycles < MAX_CYCLES:
		if not bool(field.get("_live_active")):
			break
		cycles += 1
		var progressed := false
		field.call("_poll_live_controllers")
		var controllers: Array = field.get("_controllers")
		if controllers.size() != 2:
			break
		var human: Object = controllers[0]
		if str(human.call("ui_state").get("state", "")) == "awaiting_choice":
			var choice: Dictionary = _human_side_choice(human)
			if not bool(choice.get("ok", false)):
				_fail("seat 0 could not answer a prompt: " + str(choice.get("error", choice.get("reason", ""))))
				return false
			progressed = true
		if progressed:
			stall = 0
		else:
			stall += 1
			if stall >= STALL_LIMIT:
				_fail("the real duel stopped asking either seat for %d cycles" % STALL_LIMIT)
				return false
		await process_frame
	if cycles >= MAX_CYCLES:
		_fail("the real duel did not reach a result within %d cycles" % MAX_CYCLES)
		return false
	return true

## Seat 0's policy, deliberately the opposite end of the opponent's: the last
## offered option and the highest card codes, so a defect in one cannot hide
## behind the other.
func _human_side_choice(controller: Object) -> Dictionary:
	var view: Dictionary = controller.call("ui_state")
	var options: Array = view.get("options", [])
	if options.is_empty():
		return {"ok": false, "reason": "the prompt offered nothing"}
	var kind := str(view.get("prompt_kind", ""))
	var prompt_id := int(view.get("prompt_id", 0))
	if kind == "select_card" or kind == "select_tribute":
		var flags: Dictionary = view.get("flags", {})
		var minimum := int(flags.get("min", 1))
		var selection: Array = view.get("selection", [])
		var submit := ""
		var cancel := ""
		var candidates: Array = []
		for option in options:
			match str(option.get("kind", "")):
				"submit": submit = str(option["id"])
				"cancel": cancel = str(option["id"])
				"card": candidates.append(option)
		if kind == "select_card" and selection.size() >= minimum and not submit.is_empty():
			return controller.call("choose", submit, prompt_id)
		if kind == "select_tribute":
			var released := 0
			for option in candidates:
				if selection.has(int(option.get("index", -1))):
					released += int(option.get("entry", {}).get("release", 0))
			if released >= minimum and not submit.is_empty():
				return controller.call("choose", submit, prompt_id)
		if selection.size() >= int(flags.get("max", 1)) and not submit.is_empty():
			return controller.call("choose", submit, prompt_id)
		var best := {}
		for option in candidates:
			if selection.has(int(option.get("index", -1))):
				continue
			if best.is_empty() or int(option.get("entry", {}).get("code", 0)) > int(best.get("entry", {}).get("code", 0)):
				best = option
		if best.is_empty():
			if not cancel.is_empty():
				return controller.call("choose", cancel, prompt_id)
			return {"ok": false, "reason": "no further card could be chosen"}
		return controller.call("choose", str(best["id"]), prompt_id)
	var best_id := ""
	for option in options:
		var candidate_id := str(option.get("id", ""))
		if candidate_id > best_id:
			best_id = candidate_id
	if best_id.is_empty():
		return {"ok": false, "reason": "the prompt offered nothing"}
	return controller.call("choose", best_id, prompt_id)

## One town at a time: two Players in the group would make every position check
## ambiguous.
func _clear_scene() -> void:
	if current_scene != null and is_instance_valid(current_scene):
		current_scene.queue_free()
		await process_frame

## The loop's mapping, taken from the status object the engine filled in. Seat 0 is
## the human, so the engine's 0 is a win, 1 a loss and 2 a draw.
func _outcome_for_winner(status: Variant) -> String:
	if status == null:
		return ""
	var winner := int(status.get("winner"))
	match winner:
		0: return "win"
		1: return "loss"
		2: return "draw"
	return ""

func _press_back_to_town(field: Node) -> void:
	for child in field.get_children():
		if child is Button and (child as Button).text == "Back to town":
			(child as Button).pressed.emit()
			return
	_fail("the field has no Back to town button")

# ------------------------------------------------------------------ the guard

## Everything the town must hold after a win: the outcome, the cleared pending
## duel, the completed quest, the banner, and the player where they were.
func _return_failures(town: Node, loop: Node, quest_manager: Node, expected_position: Vector3, expected_outcome: String) -> Array[String]:
	var failures: Array[String] = []
	if String(loop.call("outcome_for", DUEL_ID)) != expected_outcome:
		failures.append("the town does not hold the duel's outcome")
	if bool(loop.call("is_pending")):
		failures.append("the town still thinks a duel is pending after a result")
	if expected_outcome == "win":
		if not bool(quest_manager.call("is_quest_completed", QUEST_ID)):
			failures.append("the duel's quest was not completed by the win")
	elif bool(quest_manager.call("is_quest_completed", QUEST_ID)):
		failures.append("a duel that was not won completed its quest")
	var player: Node3D = town.get_node_or_null("Player") as Node3D
	if player == null:
		failures.append("the town has no player")
		return failures
	var here: Vector3 = player.global_position
	if absf(here.x - expected_position.x) > 0.2 or absf(here.z - expected_position.z) > 0.2:
		failures.append("the player is at %s, not where the duel was accepted (%s)" % [str(here), str(expected_position)])
	if absf(here.y - expected_position.y) > 0.6:
		failures.append("the player is at a different height than where the duel was accepted")
	var town_return: Node = town.get_node_or_null("TownReturn")
	if town_return == null:
		failures.append("the town has no return banner node")
		return failures
	var banner: Label = town_return.get("_banner") as Label
	var expected_word := ""
	match expected_outcome:
		"win": expected_word = "WON"
		"loss": expected_word = "LOST"
		"draw": expected_word = "DRAW"
	if expected_word.is_empty():
		failures.append("the field reported an outcome the town has no banner for")
	elif banner == null or not banner.visible:
		failures.append("the town did not show the duel's result")
	elif banner.text.find(expected_word) < 0:
		failures.append("the town's banner does not say the duel was %s: %s" % [expected_outcome, banner.text])
	return failures

## Proof that the guard discriminates: the same town state with each thing
## removed must be reported.
func _run_self_checks() -> void:
	var town: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(town)
	current_scene = town
	await process_frame
	var loop: Node = root.get_node_or_null("CrashTownLoop")
	var quest_manager: Node = root.get_node_or_null("QuestManager")
	var at := Vector3(-4.4, 0.15, 0.4)

	# A clean state: the outcome recorded, the quest completed, the player placed,
	# and a banner saying so. Built here so the broken copies below differ by one
	# thing each.
	loop.set("duel_results", {DUEL_ID: "win"})
	loop.set("pending_duel", {})
	quest_manager.call("reset")
	quest_manager.call("start_quest", QUEST_ID, "Answer the challenge", "Duel the challenger and win.")
	quest_manager.call("complete_quest", QUEST_ID)
	var player: Node3D = town.get_node_or_null("Player") as Node3D
	player.global_position = at
	var town_return: Node = town.get_node_or_null("TownReturn")
	var banner: Label = town_return.get("_banner") as Label
	banner.text = "YOU WON THE DUEL"
	banner.visible = true
	await process_frame

	if not _return_failures(town, loop, quest_manager, at, "win").is_empty():
		_fail("the return guard rejected a correct town state")
		return

	loop.set("duel_results", {})
	var no_outcome := _return_failures(town, loop, quest_manager, at, "win").size()
	loop.set("duel_results", {DUEL_ID: "win"})

	loop.set("pending_duel", {"duel_id": DUEL_ID, "npc_id": NPC_ID, "quest_id": QUEST_ID, "seed": 1, "return_position": [at.x, at.y, at.z], "return_rotation_y": 0.0})
	var still_pending := _return_failures(town, loop, quest_manager, at, "win").size()
	loop.set("pending_duel", {})

	player.global_position = Vector3(2.0, 0.15, -3.0)
	var moved := _return_failures(town, loop, quest_manager, at, "win").size()
	player.global_position = at

	banner.text = ""
	var no_banner := _return_failures(town, loop, quest_manager, at, "win").size()
	banner.text = "YOU WON THE DUEL"

	quest_manager.call("reset")
	var no_quest := _return_failures(town, loop, quest_manager, at, "win").size()

	if no_outcome != 1 or still_pending != 1 or moved != 1 or no_banner != 1 or no_quest != 1:
		_fail("the return guard did not report each missing thing exactly once (%d/%d/%d/%d/%d)" % [no_outcome, still_pending, moved, no_banner, no_quest])
		return
	# The loss branch: a recorded loss must not be treated as a completed quest,
	# and the banner has to say lost rather than won.
	loop.set("duel_results", {DUEL_ID: "loss"})
	banner.text = "YOU LOST THE DUEL"
	quest_manager.call("reset")
	if not _return_failures(town, loop, quest_manager, at, "loss").is_empty():
		_fail("the return guard rejected a correctly recorded loss")
		return
	quest_manager.call("start_quest", QUEST_ID, "Answer the challenge", "Duel the challenger and win.")
	quest_manager.call("complete_quest", QUEST_ID)
	var loss_completed := _return_failures(town, loop, quest_manager, at, "loss").size()
	if loss_completed != 1:
		_fail("the return guard reported %d problems for a loss that completed its quest, not 1" % loss_completed)
		return

	print("SELF-CHECK: the return guard reports a missing outcome, a duel still pending, a player in the wrong place, a missing banner, an incomplete quest and a loss that completed its quest, one each")

	# Leave the tree and the loop clean for the real run.
	quest_manager.call("reset")
	loop.set("duel_results", {})
	loop.set("pending_duel", {})
	loop.set("last_result", {})
	loop.set("_town_anchor", {})
	loop.set("_anchor_unapplied", false)
	town.queue_free()
	await process_frame

func _press_interact() -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_E
		event.physical_keycode = KEY_E
		event.pressed = pressed
		Input.parse_input_event(event)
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
