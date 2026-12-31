extends SceneTree
## Link 1 of the Crash Town loop: an NPC in the town starts a duel.
##
## This drives the interaction rather than asserting that a signal exists: the
## player is put next to the challenger, the Area3D has to notice them, a real E
## key event has to open the challenger's dialogue, the player has to read it,
## and only then does the duel start and the scene change to the field.
##
## What it cannot do here: play the duel. Without the built extension the field
## says so and keeps the duel pending, which is asserted. With the extension the
## same test also checks that the seat-0 projection of the new duel still hides
## the opponent's hand.

const NPC_PATH := "CrashTownPrototype/DuelistNPC"
const DUEL_ID := "duel.crash_town_challenger"
const NPC_ID := "npc.crash_town_duelist"
const QUEST_ID := "quest.crash_town_first_duel"
## The rival's hand must arrive as zeros in the seat-0 projection.
const LEAKED_CARD := 46986414

func _initialize() -> void:
	call_deferred("_run")

func _fail(reason: String) -> void:
	push_error("CRASH TOWN ENTRY TEST FAILED: " + reason)
	print("RESULT: crash town entry failed - " + reason)
	quit(1)

func _run() -> void:
	_run_self_checks()

	var save_manager: Node = root.get_node_or_null("SaveManager")
	var quest_manager: Node = root.get_node_or_null("QuestManager")
	var dialogue_manager: Node = root.get_node_or_null("DialogueManager")
	var loop: Node = root.get_node_or_null("CrashTownLoop")
	if save_manager == null or quest_manager == null or dialogue_manager == null or loop == null:
		_fail("SaveManager, QuestManager, DialogueManager or CrashTownLoop is missing")
		return
	# Never checkpoint this run into the player's own slot.
	save_manager.set("automatic_saves_enabled", false)
	# Isolate saves. A save already on this machine must not reach this suite - a
	# pending duel in the player's own slot would otherwise be adopted before the
	# first assertion - and this run must not leave anything in the player's slot.
	save_manager.set("save_directory_override", "user://saves/test_crash_town_entry")
	save_manager.call("delete_save", "main")
	loop.set("pending_duel", {})
	loop.set("duel_results", {})
	loop.set("last_result", {})
	loop.set("_town_anchor", {})
	loop.set("_anchor_unapplied", false)
	# A fixed seed so the real-engine section plays the same duel every run.
	loop.set("forced_seed", 11)
	quest_manager.call("reset")

	var packed: PackedScene = load("res://scenes/main.tscn")
	if packed == null:
		_fail("the main scene could not be loaded")
		return
	var town: Node = packed.instantiate()
	root.add_child(town)
	current_scene = town
	await process_frame

	var player: Node3D = town.get_node_or_null("Player") as Node3D
	var npc: Node3D = town.get_node_or_null(NPC_PATH) as Node3D
	if player == null or npc == null:
		_fail("the town has no Player or no challenger NPC at " + NPC_PATH)
		return

	# Walk up to the challenger. The Area3D has to notice the player on its own:
	# a duel that only starts from a script call is not a player walking up.
	var standing_at := npc.global_position + Vector3(0, 0.15, 2.0)
	player.global_position = standing_at
	var noticed := false
	for _frame in range(180):
		await physics_frame
		if bool(npc.get("player_nearby")):
			noticed = true
			break
	if not noticed:
		_fail("the challenger's interaction area never noticed the player standing 2m away")
		return
	print("PASS: the challenger's Area3D noticed the player on its own")

	await _press_interact()
	if not bool(dialogue_manager.get("dialogue_open")):
		_fail("a real E key event did not open the challenger's dialogue")
		return
	if not bool(quest_manager.call("is_quest_active", QUEST_ID)):
		_fail("the challenger did not start its quest")
		return
	# A --script main loop does not resolve autoloads as compile-time globals, so
	# every autoload is reached through the tree here, as tests/functional_smoke.gd
	# does. The nodes exist at runtime; only the bare identifier does not compile.
	var content_registry: Node = root.get_node_or_null("ContentRegistry")
	if content_registry == null:
		_fail("ContentRegistry autoload is missing")
		return
	var npc_record: Dictionary = content_registry.call("get_npc", NPC_ID)
	var dialogue_record: Dictionary = content_registry.call("get_dialogue", String(npc_record.get("dialogue_id", "")))
	var node_count := (dialogue_record.get("nodes", []) as Array).size()
	if node_count < 1:
		_fail("the challenger's dialogue record has no nodes")
		return
	var lines: Array = dialogue_manager.get("_lines")
	if lines.size() != node_count:
		_fail("the dialogue showed %d lines for a %d-node record" % [lines.size(), node_count])
		return

	# Read it to the end. The duel starts from the close, not from the interact
	# that opened the dialogue, so a player can still read the offer.
	# Read the position before the last press: that press closes the dialogue,
	# which accepts the duel and queues the scene change, and the old scene is
	# freed before the next frame returns.
	var accepted_at := Vector3.ZERO
	for index in range(node_count):
		if index == node_count - 1:
			accepted_at = player.global_position
		await _press_interact()
	if bool(dialogue_manager.get("dialogue_open")):
		_fail("the dialogue did not close after its last line")
		return

	var pending: Dictionary = loop.call("take_pending_duel")
	for failure in _entry_failures(pending, DUEL_ID, NPC_ID, QUEST_ID, accepted_at):
		_fail(failure)
		return
	print("PASS: reading the offer recorded a pending duel with its NPC, quest, seed and return position")

	var field: Node = null
	for _frame in range(120):
		await process_frame
		if current_scene != null and current_scene.has_method("start_live_duel"):
			field = current_scene
			break
	if field == null:
		_fail("the town did not hand the player to the duel field")
		return
	if String(field.get("_town_duel").get("duel_id", "")) != DUEL_ID:
		_fail("the field did not pick up the town's duel request")
		return
	print("PASS: the field opened on the town's duel request")

	if ClassDB.class_exists("OCGDuel") and DirAccess.dir_exists_absolute(ProjectSettings.globalize_path("res://ocg/scripts")):
		if not bool(field.get("_live_active")):
			_fail("the field did not start the real duel: " + str(field.get("_status_label").text))
			return
		var snapshot: Dictionary = field.get("state")
		var hand: Array = snapshot.get("player", {}).get("hand", [])
		if hand.size() != 5:
			_fail("the seat-0 projection of the town's duel has no opening hand")
			return
		for failure in _hand_failures(snapshot):
			_fail(failure)
			return
		print("PASS: the town's duel runs on the real engine with the opponent's hand still redacted in seat 0")
	else:
		# No extension here: the duel must not pretend to run, and it must stay
		# pending so the town can offer it again instead of losing it.
		if bool(field.get("_live_active")):
			_fail("the field claims a live duel without the extension")
			return
		var status := str(field.get("_status_label").text)
		if status.find("extension") < 0:
			_fail("the field did not say why the duel could not start: " + status)
			return
		if not bool(loop.call("is_pending")):
			_fail("a duel that could not start was dropped instead of staying pending")
			return
		print("PASS: without the extension the field says so and the duel stays pending")

	print("CRASH TOWN ENTRY TESTS PASSED: the challenger's area noticed the player, a real E opened the offer, reading it recorded the duel with its NPC, quest, seed and return position, the field opened on that request, and the duel either ran on the real engine with seat-0 redaction intact or stayed pending with a stated reason.")
	_drop_isolated_saves(save_manager)
	quit(0)

func _press_interact() -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_E
		event.physical_keycode = KEY_E
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame

## The entry record's guard, isolated so a broken record can be fed to it.
func _entry_failures(pending: Dictionary, expected_duel: String, expected_npc: String, expected_quest: String, expected_position: Vector3) -> Array[String]:
	var failures: Array[String] = []
	if pending.is_empty():
		failures.append("no duel was pending after the challenger offered one")
		return failures
	if String(pending.get("duel_id", "")) != expected_duel:
		failures.append("the pending duel is '%s', not '%s'" % [String(pending.get("duel_id", "")), expected_duel])
	if String(pending.get("npc_id", "")) != expected_npc:
		failures.append("the pending duel does not name the NPC that offered it")
	if String(pending.get("quest_id", "")) != expected_quest:
		failures.append("the pending duel does not name its quest")
	if int(pending.get("seed", 0)) <= 0:
		failures.append("the pending duel has no seed, so it could not be started again")
	var stored: Variant = pending.get("return_position", null)
	if typeof(stored) != TYPE_ARRAY or (stored as Array).size() != 3:
		failures.append("the pending duel has no return position")
		return failures
	var here := Vector3(float(stored[0]), float(stored[1]), float(stored[2]))
	if absf(here.x - expected_position.x) > 0.15 or absf(here.z - expected_position.z) > 0.15:
		failures.append("the return position is not where the player accepted the duel")
	return failures

func _hand_failures(snapshot: Dictionary) -> Array[String]:
	var failures: Array[String] = []
	var player: Dictionary = snapshot.get("player", {})
	var rival: Dictionary = snapshot.get("rival", {})
	if (player.get("hand", []) as Array).is_empty():
		failures.append("the player's hand was not projected at all")
	for code in rival.get("hand", []):
		if int(code) != 0:
			failures.append("seat-1 hand identities were exposed to the seat-0 field")
			break
	return failures

## Proof that the two guards above discriminate: each is fed a record it must
## reject, and the clean record it must accept.
func _run_self_checks() -> void:
	var clean := {
		"duel_id": DUEL_ID,
		"npc_id": NPC_ID,
		"quest_id": QUEST_ID,
		"seed": 77,
		"return_position": [-4.4, 0.15, 0.4],
	}
	var at := Vector3(-4.4, 0.15, 0.4)
	if not _entry_failures(clean, DUEL_ID, NPC_ID, QUEST_ID, at).is_empty():
		_fail("the entry guard rejected a correct record")
		return
	var wrong_duel := clean.duplicate(true)
	wrong_duel["duel_id"] = "duel.something_else"
	var moved := clean.duplicate(true)
	moved["return_position"] = [-4.4, 0.15, 10.4]
	var no_seed := clean.duplicate(true)
	no_seed["seed"] = 0
	var wrong_count := _entry_failures(wrong_duel, DUEL_ID, NPC_ID, QUEST_ID, at).size()
	var moved_count := _entry_failures(moved, DUEL_ID, NPC_ID, QUEST_ID, at).size()
	var seed_count := _entry_failures(no_seed, DUEL_ID, NPC_ID, QUEST_ID, at).size()
	var empty_count := _entry_failures({}, DUEL_ID, NPC_ID, QUEST_ID, at).size()
	if wrong_count != 1 or moved_count != 1 or seed_count != 1 or empty_count != 1:
		_fail("the entry guard did not report each broken record exactly once (%d/%d/%d/%d)" % [wrong_count, moved_count, seed_count, empty_count])
		return

	var redacted := {"player": {"hand": [111, 222, 333, 444, 555]}, "rival": {"hand": [0, 0, 0, 0, 0]}}
	var leaked := redacted.duplicate(true)
	leaked["rival"]["hand"][2] = LEAKED_CARD
	if not _hand_failures(redacted).is_empty() or _hand_failures(leaked).size() != 1:
		_fail("the hand guard did not tell a redacted projection from a leaked one")
		return
	print("SELF-CHECK: the entry guard rejects a wrong duel, a moved return position, a seedless record and an empty record; the hand guard rejects a leaked card")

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
