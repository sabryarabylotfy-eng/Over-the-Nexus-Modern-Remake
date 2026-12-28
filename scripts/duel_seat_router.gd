extends RefCounted
class_name DuelSeatRouter
## Fixed ownership policy for the offline 1v1 duel.
## Engine seat 0 always belongs to the human; seat 1 always belongs to the opponent.
## The engine's coin toss chooses turn order, never seat ownership.

const HUMAN_SEAT := 0
const OPPONENT_SEAT := 1
const OWNER_HUMAN := "human"
const OWNER_OPPONENT := "opponent"
const OWNER_INVALID := "invalid"

static func is_valid_seat(player_id: Variant) -> bool:
	if typeof(player_id) != TYPE_INT:
		return false
	return player_id == HUMAN_SEAT or player_id == OPPONENT_SEAT

static func owner_for_seat(player_id: Variant) -> String:
	if not is_valid_seat(player_id):
		return OWNER_INVALID
	if player_id == HUMAN_SEAT:
		return OWNER_HUMAN
	if player_id == OPPONENT_SEAT:
		return OWNER_OPPONENT
	return OWNER_INVALID

static func is_human_prompt(prompt: Dictionary) -> bool:
	if not prompt.has("player") or typeof(prompt["player"]) != TYPE_INT:
		return false
	return owner_for_seat(int(prompt["player"])) == OWNER_HUMAN

static func is_opponent_prompt(prompt: Dictionary) -> bool:
	if not prompt.has("player") or typeof(prompt["player"]) != TYPE_INT:
		return false
	return owner_for_seat(int(prompt["player"])) == OWNER_OPPONENT
