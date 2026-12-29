extends RefCounted
class_name DuelLoopPolicy
## Decides a duel's moves from the controller's legal option ids alone.
##
## It never looks at a prompt layout or a response encoding: the controller says
## what is legal, this picks one. The aim is a duel that ends by itself - press
## an attack while there is one, summon while the turn is young, and end the turn
## once the turn has gone on long enough that another action would only loop.

## One turn's worth of actions. The seat driver's policy summons for at most 200
## idle commands before ending the turn; the same idea, smaller, because here the
## cost of a long turn is a stalled duel rather than a slow one.
const ACTIONS_PER_TURN := 40

var _actions_this_turn := 0
## A rejected action comes back as the same prompt with the same options. Rather
## than repeat it, the policy moves on after the second refusal.
var _cards_toggled := 0
var _last_id := ""
var _repeats := 0
const REPEAT_LIMIT := 2

func reset() -> void:
	_actions_this_turn = 0
	_last_id = ""
	_repeats = 0

func _remember(id: String) -> String:
	if id == _last_id:
		_repeats += 1
	else:
		_last_id = id
		_repeats = 0
	return id

func pick(ids: Array) -> String:
	return _remember(_decide(ids))

func _decide(ids: Array) -> String:
	if ids.is_empty():
		return ""
	if _repeats >= REPEAT_LIMIT:
		for advance in ["to_end", "to_main2", "pass", "cancel"]:
			for id in ids:
				if String(id).split(":")[-1] == advance and String(id) != _last_id:
					return String(id)
		for id in ids:
			if String(id) != _last_id:
				return String(id)
	var by_suffix := {}
	for id in ids:
		by_suffix[String(id).split(":")[-1]] = String(id)
	# An offer to cancel is always taken: it is the way out of a state the
	# policy has no opinion about.
	# Cancelling a selection the engine keeps asking for is a loop, not an exit:
	# the core re-asks with a new prompt id every time. Cancel only when there is
	# nothing to choose.
	var card_ids: Array[String] = []
	for id in ids:
		if String(id).begins_with("select_card:") and String(id) != "select_card:submit" and String(id) != "select_card:cancel":
			card_ids.append(String(id))
	if by_suffix.has("cancel") and card_ids.is_empty():
		return by_suffix["cancel"]
	if by_suffix.has("pass"):
		return by_suffix["pass"]
	if by_suffix.has("no"):
		return by_suffix["no"]
	if by_suffix.has("submit"):
		# Submitting an empty selection is legal and the engine simply asks again:
		# that is a loop, not a move. Take cards first, then submit.
		var cards: Array[String] = card_ids
		if not cards.is_empty() and _cards_toggled < 2:
			_cards_toggled += 1
			return cards[mini(_cards_toggled - 1, cards.size() - 1)]
		_cards_toggled = 0
		return by_suffix["submit"]
	if _actions_this_turn >= ACTIONS_PER_TURN:
		for terminal in ["to_end", "to_main2"]:
			if by_suffix.has(terminal):
				_actions_this_turn = 0
				return by_suffix[terminal]
	if by_suffix.has("attack"):
		# Try the last attack the engine offers: the first entry is often a
		# monster that cannot be beaten, and a duel that keeps attacking it never
		# ends. Vary the index when the same attack keeps coming back.
		var attacks: Array[String] = []
		for id in ids:
			if String(id).begins_with("battle:attack"):
				attacks.append(String(id))
		if not attacks.is_empty():
			_actions_this_turn += 1
			var pick_index := (_repeats + attacks.size() - 1) % attacks.size()
			return attacks[pick_index]
	for action in ["summon", "set_monster", "set_spell_trap", "activate", "reposition", "select"]:
		if by_suffix.has(action):
			_actions_this_turn += 1
			return by_suffix[action]
	for advance in ["to_battle", "to_main2", "to_end"]:
		if by_suffix.has(advance):
			if advance == "to_end":
				_actions_this_turn = 0
			return by_suffix[advance]
	_actions_this_turn += 1
	return String(ids[0])
