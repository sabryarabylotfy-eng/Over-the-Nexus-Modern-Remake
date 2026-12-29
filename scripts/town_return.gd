extends Node
const QaCapture = preload("res://scripts/qa_capture.gd")
## Handles coming back from the garage duel.
##
## The quest completes here, not at the garage, so the durable record of the
## duel is the completed quest: SaveManager checkpoints on quest completion, and
## a lost duel leaves the quest active so it can be fought again.

func _ready() -> void:
	var smoke := OS.get_environment("OTN_LOOP_SMOKE") == "1"
	if LoopState.last_duel_finished:
		_finish_pending_quest()
		if smoke:
			_report_smoke_result.call_deferred()
		return
	if smoke:
		_run_smoke_loop.call_deferred()

func _finish_pending_quest() -> void:
	var quest_id := LoopState.take_pending_quest()
	if quest_id.is_empty():
		return
	if LoopState.last_duel_winner == 0:
		if not QuestManager.is_quest_completed(quest_id):
			QuestManager.complete_quest(quest_id)
		return
	# A lost duel leaves the quest active so it can be fought again.
	QuestManager.active_quest_id = quest_id
	QuestManager._refresh_hud()

# ---- QA hooks, used only when OTN_LOOP_SMOKE=1 -----------------------------

func _run_smoke_loop() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	# Talk to the resident the way a player does, so the quest text comes from the
	# content registry and the dialogue box is the real one.
	var npc := get_tree().current_scene.find_child("TestNPC", true, false)
	if npc != null:
		npc.player_nearby = true
		var event := InputEventAction.new()
		event.action = "interact"
		event.pressed = true
		npc._unhandled_input(event)
	if not QuestManager.is_quest_active("quest.find_the_garage"):
		var quest: Dictionary = ContentRegistry.get_quest("quest.find_the_garage")
		QuestManager.start_quest(
			"quest.find_the_garage",
			ContentRegistry.get_localized_text(String(quest.get("title_key", ""))),
			ContentRegistry.get_localized_text(String(quest.get("objective_key", "")))
		)
	await get_tree().create_timer(0.6).timeout
	await QaCapture.shot(self, "qa_01_town_quest")
	LoopState.begin_duel("quest.find_the_garage")
	get_tree().change_scene_to_file("res://scenes/duel/duel_engine.tscn")

func _report_smoke_result() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var completed := QuestManager.is_quest_completed("quest.find_the_garage")
	var saved := SaveManager.has_save("main")
	# Printed before any await, for the same reason as the duel's result line: a
	# capture path must not be able to hold the answer back.
	var capture := QaCapture.skip_reason()
	print("QA_LOOP_RESULT completed=%d save=%d capture=%s" % [
		int(completed), int(saved), capture if capture != "" else "shot"])
	await QaCapture.shot(self, "qa_03_town_after")
	# Let the frame settle before tearing the renderer down; quitting straight out
	# of a frame_post_draw await left the GLES3 driver with live buffers.
	await get_tree().create_timer(0.25).timeout
	get_tree().quit(0 if completed and saved else 3)
