extends Node
## The demo must play the same way on the second launch as on the first.
##
## Before this, a completed quest survived in the save, so the next run walked
## into the garage with the quest already done: no duel, and no explanation.

const QUEST := "quest.find_the_garage"
const PauseMenu := preload("res://scripts/pause_menu.gd")

var failures := 0

func _pass(m: String) -> void:
	print("PASS: ", m)

func _fail(m: String) -> void:
	failures += 1
	print("FAIL: ", m)

func _ready() -> void:
	await _main()

func _main() -> void:
	await get_tree().process_frame
	# Restart Demo reloads the current scene, which would free this test; move it
	# onto the root so it can watch what the button does.
	var root := get_tree().root
	if get_parent() != root:
		get_parent().remove_child(self)
		root.add_child(self)
	# 1. Play the quest through and save it, the way a session ends.
	QuestManager.reset()
	SaveManager.delete_save()
	QuestManager.start_quest(QUEST, "Find the garage", "Walk into the garage")
	QuestManager.complete_quest(QUEST)
	SaveManager.save_game()
	if not QuestManager.is_quest_completed(QUEST):
		_fail("the quest did not complete, so the rest of this proves nothing")
		_finish()
		return
	if not SaveManager.has_save():
		_fail("no save was written, so the second-launch case cannot be reproduced")
		_finish()
		return
	_pass("a session can leave a save with the quest completed")

	# 2. Reload it, the way the next launch does.
	QuestManager.reset()
	SaveManager.load_game()
	if QuestManager.is_quest_completed(QUEST):
		_pass("the next launch really does restore the completed quest, which is the bug he hit")
	else:
		_fail("the save did not restore the completed quest, so this test is not reproducing his case")

	# 3. The restart button is what a player has, so it is what the test uses.
	var menu: Node = PauseMenu.new()
	add_child(menu)
	menu.call("reset_progress")
	await get_tree().process_frame
	if QuestManager.is_quest_completed(QUEST):
		_fail("Restart Demo left the quest completed, so the demo is one-shot")
	else:
		_pass("Restart Demo clears the completed quest")
	if SaveManager.has_save():
		_fail("Restart Demo left the save on disk, so the next launch would restore it again")
	else:
		_pass("Restart Demo deletes the save, so the next launch starts fresh")
	menu.queue_free()
	_finish()

func _finish() -> void:
	print("FRESH START TESTS %s: %d" % ["PASSED" if failures == 0 else "FAILED", failures])
	get_tree().quit(0 if failures == 0 else 1)
