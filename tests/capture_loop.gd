extends Node
## Captures the loop as frames, for looking at rather than trusting.

const SHOT_DIR := "/downloads/loop_shots"

var _index := 0

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(SHOT_DIR)
	var town: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(town)
	await get_tree().process_frame
	await _shot("01_town_start")
	QuestManager.start_quest("quest.find_the_garage", "Find the old garage", "Reach the garage and win the duel.")
	await _shot("02_quest_taken")
	town.queue_free()
	await get_tree().process_frame
	LoopState.begin_duel("quest.find_the_garage")
	var duel: Node = load("res://scenes/duel/duel_engine.tscn").instantiate()
	get_tree().root.add_child(duel)
	await get_tree().process_frame
	await _shot("03_duel_start")
	var waited := 0
	while not bool(duel.get("_ended") == true) and waited < 600:
		await get_tree().process_frame
		waited += 1
		if waited == 2:
			await _shot("04_duel_running")
	await _shot("05_duel_end")
	LoopState.finish_duel(int(duel.get("_winner")), int(duel.get("_turns")))
	duel.queue_free()
	var town_again: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(town_again)
	await get_tree().process_frame
	await get_tree().process_frame
	await _shot("06_back_in_town")
	print("CAPTURED %d frames" % _index)
	get_tree().quit(0)

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	_index += 1
	var image := get_viewport().get_texture().get_image()
	var path := "%s/%s.png" % [SHOT_DIR, name]
	var error := image.save_png(path)
	if error != OK:
		push_error("could not write " + path)
