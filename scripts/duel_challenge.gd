extends RefCounted
class_name DuelChallenge
## A duel challenge as data, plus the check that has to pass before it starts.
##
## A challenge names an opponent, the deck each seat brings, a seed, the quest
## it belongs to and what happens on a win or a loss. It is resolved from a
## record, not built in code, so a mission author adds a duel by adding a
## record.
##
## The check that matters is the deck one: a duel whose deck holds a card the
## card source does not know cannot finish, and the failure has to say which
## challenge, which deck and which card, or the person reading it has to go
## hunting. Every refusal here names all three.

const REQUIRED_FIELDS := [
	"challenge_id",
	"opponent_id",
	"opponent_deck",
	"player_deck",
	"seed",
	"quest_id",
	"return_spawn",
]

## Both decks are validated against the same card source. The source only has
## to answer `has_card(passcode: int) -> bool`; the deck library answers it for
## the legacy pool, and a test can answer it for a handful of cards.
const DECK_SIDES := ["main", "extra"]

static func validate_record(record: Variant) -> Dictionary:
	if typeof(record) != TYPE_DICTIONARY:
		return _failure("the challenge record is not a dictionary")
	var typed: Dictionary = record
	for field in REQUIRED_FIELDS:
		if not typed.has(field):
			return _failure("the challenge record has no " + field)
		if field == "seed":
			if typeof(typed[field]) != TYPE_INT:
				return _failure("challenge " + str(typed.get("challenge_id", "?")) + ": seed is not a whole number")
			continue
		if typeof(typed[field]) != TYPE_STRING or str(typed[field]).is_empty():
			return _failure("challenge " + str(typed.get("challenge_id", "?")) + ": " + field + " is not a non-empty string")
	var hooks: Variant = typed.get("on_win", {})
	if typeof(hooks) != TYPE_DICTIONARY:
		return _failure("challenge " + str(typed["challenge_id"]) + ": on_win is not a dictionary")
	var loss_hooks: Variant = typed.get("on_loss", {})
	if typeof(loss_hooks) != TYPE_DICTIONARY:
		return _failure("challenge " + str(typed["challenge_id"]) + ": on_loss is not a dictionary")
	return {"ok": true, "error": ""}

## Resolves a record into the shape a driver is started with, after proving both
## decks can be played. `decks` answers `get_deck(name) -> Dictionary` with main,
## extra and side arrays; `cards` answers `has_card(passcode) -> bool`.
static func resolve(record: Variant, decks: Object, cards: Object) -> Dictionary:
	var checked: Dictionary = validate_record(record)
	if not bool(checked.get("ok", false)):
		return checked
	var typed: Dictionary = record
	var challenge_id := str(typed["challenge_id"])

	var opponent: Dictionary = _resolve_deck(challenge_id, "opponent", str(typed["opponent_deck"]), decks, cards)
	if not bool(opponent.get("ok", false)):
		return opponent
	var player: Dictionary = _resolve_deck(challenge_id, "player", str(typed["player_deck"]), decks, cards)
	if not bool(player.get("ok", false)):
		return player

	return {
		"ok": true,
		"error": "",
		"challenge": {
			"challenge_id": challenge_id,
			"opponent_id": str(typed["opponent_id"]),
			"quest_id": str(typed["quest_id"]),
			"return_spawn": str(typed["return_spawn"]),
			"seed": int(typed["seed"]),
			"opponent_deck_name": str(typed["opponent_deck"]),
			"player_deck_name": str(typed["player_deck"]),
			"opponent_deck": opponent["deck"],
			"player_deck": player["deck"],
			"on_win": typed.get("on_win", {}).duplicate(true),
			"on_loss": typed.get("on_loss", {}).duplicate(true),
		},
	}

static func _resolve_deck(challenge_id: String, side: String, deck_name: String, decks: Object, cards: Object) -> Dictionary:
	if decks == null or not decks.has_method("get_deck"):
		return _failure("challenge " + challenge_id + ": no deck library was supplied")
	var deck: Dictionary = decks.call("get_deck", deck_name)
	if deck.is_empty():
		return _failure("challenge " + challenge_id + ": the " + side + " deck '" + deck_name + "' is not in the deck library")
	if cards == null or not cards.has_method("has_card"):
		return _failure("challenge " + challenge_id + ": no card source was supplied")

	var playable := {}
	for deck_side in DECK_SIDES:
		var entries: Variant = deck.get(deck_side, [])
		if typeof(entries) != TYPE_ARRAY:
			return _failure("challenge " + challenge_id + ": the " + side + " deck '" + deck_name + "' has no readable " + deck_side + " list")
		var resolved: Array = []
		for entry in entries:
			if typeof(entry) != TYPE_INT:
				return _failure("challenge " + challenge_id + ": " + side + " deck '" + deck_name + "' has a " + deck_side + " entry that is not a card passcode")
			var passcode := int(entry)
			if passcode <= 0:
				# Zero slots are legacy padding, not cards.
				continue
			if not bool(cards.call("has_card", passcode)):
				return _failure("challenge " + challenge_id + ": " + side + " deck '" + deck_name + "' card " + str(passcode) + " (" + deck_side + ") is not in the card source, so the duel could not finish")
			resolved.append(passcode)
		playable[deck_side] = resolved

	if playable.get("main", []).is_empty():
		return _failure("challenge " + challenge_id + ": the " + side + " deck '" + deck_name + "' has no main deck cards")
	return {"ok": true, "error": "", "deck": playable}

static func _failure(reason: String) -> Dictionary:
	return {"ok": false, "error": reason}
