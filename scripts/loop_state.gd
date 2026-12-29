extends Node
## Carries the loop's state across a scene change.
##
## Crash Town sends the player to the garage with a quest to finish; the duel
## scene finishes it and hands back the result. Nothing else lives here, and it
## is never written to disk - the durable record is the save file.

var pending_quest_id: String = ""
var last_duel_winner: int = -1
var last_duel_turns: int = 0
var last_duel_finished: bool = false

func begin_duel(quest_id: String) -> void:
	pending_quest_id = quest_id
	last_duel_winner = -1
	last_duel_turns = 0
	last_duel_finished = false

func finish_duel(winner: int, turns: int) -> void:
	last_duel_winner = winner
	last_duel_turns = turns
	last_duel_finished = true

func take_pending_quest() -> String:
	var quest_id := pending_quest_id
	pending_quest_id = ""
	return quest_id

func reset() -> void:
	pending_quest_id = ""
	last_duel_winner = -1
	last_duel_turns = 0
	last_duel_finished = false
