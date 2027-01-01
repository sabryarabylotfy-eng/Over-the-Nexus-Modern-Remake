class_name DuelDecks
extends RefCounted
## The two decks a duel is played with, and the rules that decide whether they may
## be played at all.
##
## The player's deck is the player's own, and it must pass DeckModel: 40 to 60
## Main Deck cards, no unknown cards, no tokens, no more than three copies.
##
## The opponent's deck is the original game's, taken as the legacy data gives it.
## By the owner's decision of 2027-01-01 the 40-card minimum applies to the
## player's deck only: the opponent's deck is not padded, topped up or
## substituted, because a padded deck is no longer the opponent the original game
## dealt. Most of the legacy decks are shorter than 40 once their empty slots are
## skipped, and that is the point of the decision.
##
## What still applies to the opponent's deck is structure. A zero in the legacy
## data is an empty slot, not a card, so it is skipped. Every real card in the
## deck must exist in the card set this build ships. A deck that names a card the
## build does not have is refused with the card named, never silently trimmed.

const SAVED_DECK_PATH := "user://decks/my_deck.json"
const PLAYER_DECK_SAVED := "saved"
const EMPTY_SLOT := 0

static func _refuse(reason: String) -> Dictionary:
	return {
		"ok": false,
		"error": reason,
		"cards": [],
		"source": "",
		"deck_name": "",
		"main_size": 0,
	}

## DeckModel validates against a card table. The library owns the table; this is
## the one accessor it exposes, so the player's deck is checked against the same
## cards the duel will use rather than against an empty table.
static func _card_table(library: Object) -> Dictionary:
	if library == null or not library.has_method("cards"):
		return {}
	var table: Variant = library.call("cards")
	return table if typeof(table) == TYPE_DICTIONARY else {}

static func _known(library: Object, card_id: int) -> bool:
	if card_id <= 0 or library == null:
		return false
	if not library.has_method("has_card"):
		return false
	return bool(library.call("has_card", card_id))

## The player's deck: the deck editor's file when it is playable, otherwise the
## first legacy deck that satisfies the player's own rules, so a player who has
## not built a deck can still duel.
static func player_deck(deck_path: String = SAVED_DECK_PATH, library: Object = null) -> Dictionary:
	var model := DeckModel.new(_card_table(library))
	if model.load_from(deck_path) == OK:
		var problems := model.problems()
		if problems.is_empty():
			var cards: Array[int] = []
			for card_id in model.sections.get("main", []):
				cards.append(int(card_id))
			for card_id in model.sections.get("extra", []):
				cards.append(int(card_id))
			return {
				"ok": true,
				"error": "",
				"cards": cards,
				"source": "your saved deck",
				"deck_name": "",
				"main_size": model.sections.get("main", []).size(),
			}
	if library == null or not library.has_method("deck_names"):
		return _refuse("No playable deck is available: your saved deck is missing or invalid and no card data is loaded.")
	for deck_name in library.call("deck_names"):
		var candidate := legacy_player_deck(String(deck_name), library)
		if bool(candidate.get("ok", false)):
			return candidate
	return _refuse("No playable deck is available: your saved deck is missing or invalid, and no legacy deck meets the 40-card minimum.")

## A legacy deck used as the player's, which is held to the player's rules.
static func legacy_player_deck(deck_name: String, library: Object) -> Dictionary:
	if deck_name.strip_edges().is_empty():
		return _refuse("No deck was named for the player, so the duel was not started.")
	var deck: Dictionary = _legacy_deck(deck_name, library)
	if deck.is_empty():
		return _refuse("The player deck '%s' is not in this build, so the duel was not started." % deck_name)
	var raw_main: Array = deck.get("main", [])
	# The player's rule is on the deck as the editor would see it: 40 to 60 Main
	# Deck cards. Empty slots are not cards, so a padded deck does not count them.
	var main_size := 0
	var cards: Array[int] = []
	for value in raw_main:
		var card_id := int(value)
		if card_id == EMPTY_SLOT:
			continue
		if not _known(library, card_id):
			return _refuse("The player deck '%s' names card %d, which this build's card set does not have, so the duel was not started." % [deck_name, card_id])
		cards.append(card_id)
		main_size += 1
	if main_size < DeckModel.MAIN_MINIMUM or main_size > DeckModel.LIMITS["main"]:
		return _refuse("The player deck '%s' has %d Main Deck cards; a player's deck needs %d to %d." % [deck_name, main_size, DeckModel.MAIN_MINIMUM, DeckModel.LIMITS["main"]])
	for value in deck.get("extra", []):
		var card_id := int(value)
		if card_id == EMPTY_SLOT:
			continue
		if not _known(library, card_id):
			return _refuse("The player deck '%s' names card %d, which this build's card set does not have, so the duel was not started." % [deck_name, card_id])
		cards.append(card_id)
	return {
		"ok": true,
		"error": "",
		"cards": cards,
		"source": "legacy deck " + deck_name,
		"deck_name": deck_name,
		"main_size": main_size,
	}

## The opponent's deck: the original's, unpadded and uncapped. Empty slots are
## skipped; a card the build does not have is a refusal, not a quiet removal.
static func opponent_deck(deck_name: String, library: Object) -> Dictionary:
	if deck_name.strip_edges().is_empty():
		return _refuse("This duel names no opponent deck, so it was not started.")
	var deck: Dictionary = _legacy_deck(deck_name, library)
	if deck.is_empty():
		return _refuse("The opponent deck '%s' is not in this build, so the duel was not started." % deck_name)
	var cards: Array[int] = []
	var main_size := 0
	for value in deck.get("main", []):
		var card_id := int(value)
		if card_id == EMPTY_SLOT:
			continue
		if not _known(library, card_id):
			return _refuse("The opponent deck '%s' names card %d, which this build's card set does not have, so the duel was not started." % [deck_name, card_id])
		cards.append(card_id)
		main_size += 1
	for value in deck.get("extra", []):
		var card_id := int(value)
		if card_id == EMPTY_SLOT:
			continue
		if not _known(library, card_id):
			return _refuse("The opponent deck '%s' names card %d, which this build's card set does not have, so the duel was not started." % [deck_name, card_id])
		cards.append(card_id)
	if main_size == 0:
		return _refuse("The opponent deck '%s' has no Main Deck cards, so the duel was not started." % deck_name)
	# Deliberately no minimum: see the note at the top of this file.
	return {
		"ok": true,
		"error": "",
		"cards": cards,
		"source": "legacy deck " + deck_name,
		"deck_name": deck_name,
		"main_size": main_size,
	}

static func _legacy_deck(deck_name: String, library: Object) -> Dictionary:
	if library == null or not library.has_method("get_deck"):
		return {}
	var deck: Variant = library.call("get_deck", deck_name)
	return deck if typeof(deck) == TYPE_DICTIONARY else {}

## Both decks for one duel record. The record is what ties the player's deck, the
## opponent's deck, the rules and the result together: `duel_id` is the key, and
## this is the only place the two lists are resolved from it.
static func pair_for(duel: Dictionary, library: Object, deck_path: String = SAVED_DECK_PATH) -> Dictionary:
	var player_kind := String(duel.get("player_deck", PLAYER_DECK_SAVED))
	var player: Dictionary
	if player_kind.is_empty() or player_kind == PLAYER_DECK_SAVED:
		player = player_deck(deck_path, library)
	else:
		player = legacy_player_deck(player_kind, library)
	if not bool(player.get("ok", false)):
		return {"ok": false, "error": String(player.get("error", "The player's deck could not be resolved."))}
	var opponent := opponent_deck(String(duel.get("opponent_deck", "")), library)
	if not bool(opponent.get("ok", false)):
		return {"ok": false, "error": String(opponent.get("error", "The opponent's deck could not be resolved."))}
	var player_cards: Array = player.get("cards", [])
	var opponent_cards: Array = opponent.get("cards", [])
	return {
		"ok": true,
		"error": "",
		"player": player_cards.duplicate(),
		"opponent": opponent_cards.duplicate(),
		"player_source": String(player.get("source", "")),
		"player_main_size": int(player.get("main_size", 0)),
		"opponent_deck": String(opponent.get("deck_name", "")),
		"opponent_main_size": int(opponent.get("main_size", 0)),
		"rules": String(duel.get("rules", "")),
	}

## A pair read back out of a save. The player's deck keeps the 40-to-60 rule; the
## opponent's only has to be a non-empty list of real card ids. Refusing here is
## what stops a save from dealing two decks the content never named.
static func validate_pair(stored: Variant) -> Dictionary:
	if typeof(stored) != TYPE_DICTIONARY:
		return {"ok": false, "error": "The saved duel carries no deck pair, so it was not restored."}
	var pair: Dictionary = stored
	var player := _sanitize_cards(pair.get("player", null))
	if player.is_empty():
		return {"ok": false, "error": "The saved duel's player deck is unusable, so it was not restored."}
	if player.size() < DeckModel.MAIN_MINIMUM:
		return {"ok": false, "error": "The saved duel's player deck has %d cards, under the %d a player's deck needs." % [player.size(), DeckModel.MAIN_MINIMUM]}
	if player.size() > DeckModel.LIMITS["main"] + DeckModel.LIMITS["extra"]:
		return {"ok": false, "error": "The saved duel's player deck is larger than a deck can be."}
	var opponent := _sanitize_cards(pair.get("opponent", null))
	if opponent.is_empty():
		return {"ok": false, "error": "The saved duel's opponent deck is unusable, so it was not restored."}
	return {
		"ok": true,
		"error": "",
		"player": player,
		"opponent": opponent,
		"player_source": "the saved duel",
		"player_main_size": player.size(),
		"opponent_deck": String(pair.get("opponent_deck", "")),
		"opponent_main_size": opponent.size(),
		"rules": String(pair.get("rules", "")),
	}

static func _sanitize_cards(value: Variant) -> Array[int]:
	var cards: Array[int] = []
	if typeof(value) != TYPE_ARRAY:
		return cards
	for entry in value:
		var kind := typeof(entry)
		if kind != TYPE_INT and kind != TYPE_FLOAT:
			return []
		var card_id := int(entry)
		if card_id <= 0 or float(card_id) != float(entry):
			return []
		cards.append(card_id)
	return cards
