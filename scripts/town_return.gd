extends Node
## Handles coming back from the garage duel.
##
## The quest completes here, not at the garage, so the durable record of the
## duel is the completed quest: SaveManager checkpoints on quest completion, and
## a lost duel leaves the quest active so it can be fought again.

func _ready() -> void:
	if not LoopState.last_duel_finished:
		return
	var quest_id := LoopState.take_pending_quest()
	if quest_id.is_empty():
		return
	if LoopState.last_duel_winner == 0:
		if not QuestManager.is_quest_completed(quest_id):
			QuestManager.complete_quest(quest_id)
	else:
		QuestManager.active_quest_id = quest_id
		QuestManager.active_quest_title = QuestManager.active_quest_title
		QuestManager._refresh_hud()
