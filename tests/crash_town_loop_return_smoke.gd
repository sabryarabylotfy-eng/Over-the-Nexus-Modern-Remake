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
	if engine_path:
		var played := await _play_to_a_result(field)
		if not played:
			return
	else:
		# A status in the exact shape OCGDuelStatus.to_ui() produces. The field's
		# terminal handler is the same one a real ending runs through.
		field.set("_live_status", {"ended": true, "winner": 0, "lp": [8000, 0], "lp_reported": [true, true], "turn": 4, "phase": "end", "turn_player": 0})
		field.call("_end_live_session", "test: the engine reported the end of the duel")
		print("NOTE: no OCGDuel extension here, so the ending was driven through the field's terminal handler with an engine-shaped status")

	var recorded: String = String(loop.call("outcome_for", DUEL_ID))
	if recorded.is_empty():
		_fail("the field did not report a result for the town's duel: " + str(field.get("_status_label").text))
		return
	if recorded != "win":
		_fail("the reported outcome was '%s', not a win" % recorded)
		return
	if bool(loop.call("is_pending")):
		_fail("a resolved duel is still pending")
		return
	print("PASS: the field reported the win and cleared the pending duel")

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

	for failure in _return_failures(town, loop, quest_manager, accepted_at, "win"):
		_fail(failure)
		return
	print("PASS: the town holds the win, the completed quest and a player standing where the duel was accepted")
	print("CRASH TOWN RETURN TESTS PASSED: the duel's outcome reached the town, the quest completed from it, the pending duel cleared, the player was put back at the position the duel was accepted from, and the town's banner names the win.")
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
	player.global_position = Vector3(-13.0, 0.15, 8.0)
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
	if not bool(quest_manager.call("is_quest_completed", QUEST_ID)):
		failures.append("the duel's quest was not completed by the win")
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
	if banner == null or not banner.visible:
		failures.append("the town did not show the duel's result")
	elif banner.text.find("WON") < 0:
		failures.append("the town's banner does not say the duel was won: " + banner.text)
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
	var at := Vector3(-13.0, 0.15, 8.0)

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
	print("SELF-CHECK: the return guard reports a missing outcome, a duel still pending, a player in the wrong place, a missing banner and an incomplete quest, one each")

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
