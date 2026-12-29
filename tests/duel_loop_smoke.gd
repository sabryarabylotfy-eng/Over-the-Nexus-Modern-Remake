extends Node
## The garage loop, end to end, without a window.
##
## talk -> quest -> garage -> engine duel through the seat surface -> back in
## town -> quest completed -> save written.

const QUEST_ID := "quest.find_the_garage"

var failures := 0

func _ready() -> void:
	# The screen now waits for a person. This test plays the whole loop on its
	# own, so it turns the autoplay on: the same button path, picked for it.
	OS.set_environment("OTN_AUTOPLAY", "ai")
	await _run()
	get_tree().quit(0 if failures == 0 else 1)

func _expect(condition: bool, what: String) -> void:
	if condition:
		print("PASS: " + what)
	else:
		failures += 1
		push_error("FAIL: " + what)

func _run() -> void:
	await get_tree().process_frame
	SaveManager.automatic_saves_enabled = true
	SaveManager.delete_save("main")
	LoopState.reset()
	QuestManager.reset()

	var started := QuestManager.start_quest(QUEST_ID, "Find the old garage", "Reach the garage and win the duel.")
	_expect(started, "the resident's quest can be taken")

	LoopState.begin_duel(QUEST_ID)
	var duel_scene: Node = load("res://scenes/duel/duel_engine.tscn").instantiate()
	get_tree().root.add_child(duel_scene)
	var waited := 0
	while not bool(duel_scene.get("_ended") == true) and waited < 600:
		await get_tree().process_frame
		waited += 1
	_expect(duel_scene.get("_ended") == true, "the engine duel reached an end")
	var winner := int(duel_scene.get("_winner"))
	var turns := int(duel_scene.get("_turns"))
	var answered := int(duel_scene.get("_answered"))
	print("duel: winner=%d turns=%d answered=%d failed=%s" % [winner, turns, answered, str(duel_scene.get("_failed"))])
	# These three are the ones a stub cannot write. A test that only reads
	# _ended/_winner/_answered passes on an eight-line stub that sets those
	# fields; it cannot pass on a stub that must also hold a live engine with real
	# seat tokens and a deck it can still answer a card query for.
	var engine = duel_scene.get("_duel")
	var tokens_ok := false
	var query_ok := false
	if engine != null:
		tokens_ok = int(engine.seat_token(0)) != 0 and int(engine.seat_token(1)) != 0 \
			and int(engine.seat_token(0)) != int(engine.seat_token(1))
		var deck_query: PackedByteArray = engine.seat_query_location(0, 0, 1, 0x1)
		query_ok = deck_query.size() > 4 and deck_query.decode_u32(0) == deck_query.size() - 4
	_expect(engine != null, "the loop holds a real duel object")
	_expect(tokens_ok, "the duel object hands out two distinct seat tokens")
	_expect(query_ok, "the duel object still answers a seat-relative card query")
	# A stub can set _answered to anything. It cannot make the core write a
	# damage frame or a WIN frame, so those are what this check stands on.
	var damage_frames := int(duel_scene.get("_damage_frames"))
	var win_frames := int(duel_scene.get("_win_frames"))
	print("LOOP FRAMES damage=%d win=%d" % [damage_frames, win_frames])
	_expect(damage_frames > 0, "the duel carried at least one MSG_DAMAGE frame")
	_expect(win_frames > 0, "the engine sent its own MSG_WIN frame")
	_expect(winner == 0, "seat 0 (the player) won the garage duel")
	# A result line that prints a number nobody increments is worse than no line.
	_expect(turns > 0, "the duel counted the turns it played")

	LoopState.finish_duel(winner, turns)
	duel_scene.queue_free()
	var town: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(town)
	await get_tree().process_frame
	_expect(QuestManager.is_quest_completed(QUEST_ID), "the quest completed on return to town")
	_expect(SaveManager.has_save("main"), "the save was written on completion")

	QuestManager.reset()
	var loaded := SaveManager.load_game("main")
	_expect(loaded == OK, "the save loads again")
	_expect(QuestManager.is_quest_completed(QUEST_ID), "the completed quest survived the round trip")

	if failures == 0:
		print("LOOP TESTS PASSED")
	else:
		push_error("LOOP TESTS FAILED: %d" % failures)
