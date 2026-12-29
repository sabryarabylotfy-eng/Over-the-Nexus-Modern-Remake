extends Node
## The garage loop, end to end, without a window.
##
## talk -> quest -> garage -> engine duel through the seat surface -> back in
## town -> quest completed -> save written.

const QUEST_ID := "quest.find_the_garage"

var failures := 0

func _ready() -> void:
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
	_expect(answered > 0, "the duel was driven through the seat surface")
	_expect(winner == 0, "seat 0 (the player) won the garage duel")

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
