class_name LegacyDeckLibrary
extends RefCounted
## Offline, read-only access to the legacy card pool and decks.
## It checks structure only. It says nothing about duel legality.
## Problems are returned to the caller, never pushed to the engine log.

const POOL_PATH := "res://data/legacy/card_pool.json"
const DECKS_PATH := "res://data/legacy/decks.json"
const SECTIONS: Array[String] = ["main", "extra", "side"]

var last_error := ""
var _loaded := false
var _cards: Dictionary = {}
var _decks: Dictionary = {}

## Loads both files once. Later calls keep the data already loaded.
func load_from_files(pool_path: String = POOL_PATH, decks_path: String = DECKS_PATH) -> bool:
	if _loaded:
		return true
	var pool: Variant = _read_json(pool_path)
	if pool == null:
		return false
	var decks: Variant = _read_json(decks_path)
	if decks == null:
		return false
	return load_data(pool, decks)

## Same as load_from_files, for already parsed data. All or nothing.
func load_data(pool: Variant, decks: Variant) -> bool:
	if _loaded:
		return true
	last_error = ""
	if typeof(pool) != TYPE_ARRAY:
		return _reject("card pool must be an array")
	if typeof(decks) != TYPE_DICTIONARY:
		return _reject("decks must be an object")
	var cards: Dictionary = {}
	for card in pool:
		if typeof(card) != TYPE_DICTIONARY or not card.has("id") or not card.has("name"):
			return _reject("every card needs an id and a name")
		if not _is_whole_number(card["id"]) or int(card["id"]) == 0:
			return _reject("invalid card id: %s" % str(card["id"]))
		var id := int(card["id"])
		if cards.has(id):
			return _reject("duplicate card id: %d" % id)
		cards[id] = card.duplicate(true)
	for deck_name in decks:
		var deck: Variant = decks[deck_name]
		if typeof(deck) != TYPE_DICTIONARY:
			return _reject("deck %s must be an object" % str(deck_name))
		for section in SECTIONS:
			if not deck.has(section) or typeof(deck[section]) != TYPE_ARRAY:
				return _reject("deck %s needs a %s array" % [str(deck_name), section])
	_cards = cards
	_decks = decks.duplicate(true)
	_loaded = true
	return true

func is_loaded() -> bool:
	return _loaded

func card_count() -> int:
	return _cards.size()

func deck_count() -> int:
	return _decks.size()

func has_card(passcode: int) -> bool:
	return _cards.has(passcode)

## A copy of the card entry, or an empty dictionary if unknown.
func get_card(passcode: int) -> Dictionary:
	if not _cards.has(passcode):
		return {}
	return _cards[passcode].duplicate(true)

## Deck names in a stable, sorted order.
func deck_names() -> Array[String]:
	var names: Array[String] = []
	for key in _decks:
		names.append(str(key))
	names.sort()
	return names

## A copy of the deck exactly as stored, or an empty dictionary if unknown.
func get_deck(deck_name: String) -> Dictionary:
	if not _decks.has(deck_name):
		return {}
	return _decks[deck_name].duplicate(true)

## The whole card table, read-only, for callers that validate a deck against the
## same cards a duel will use: DuelDecks hands it to DeckModel so a deck is
## checked against real cards rather than against an empty table. Callers read
## it and never write to it.
func cards() -> Dictionary:
	return _cards

## Structural report for one deck, or an empty dictionary if unknown.
## Zero is an empty placeholder. Different passcodes are never merged.
func validate_deck(deck_name: String) -> Dictionary:
	if not _decks.has(deck_name):
		return {}
	var report := {
		"deck": deck_name,
		"sections": {},
		"invalid_entries": [],
		"missing": [],
		"duplicates": {},
	}
	var copies: Dictionary = {}
	for section in SECTIONS:
		var entries: Array = _decks[deck_name][section]
		var card_total := 0
		var zero_slots: Array[int] = []
		for index in entries.size():
			var value: Variant = entries[index]
			if not _is_whole_number(value):
				report["invalid_entries"].append({"section": section, "index": index, "value": value})
				continue
			var passcode := int(value)
			if passcode == 0:
				zero_slots.append(index)
				continue
			card_total += 1
			copies[passcode] = copies.get(passcode, 0) + 1
			if not _cards.has(passcode):
				report["missing"].append({"section": section, "index": index, "passcode": passcode})
		report["sections"][section] = {
			"slots": entries.size(),
			"cards": card_total,
			"zero_slots": zero_slots,
		}
	for passcode in copies:
		if copies[passcode] > 1:
			report["duplicates"][passcode] = copies[passcode]
	report["all_resolved"] = report["invalid_entries"].is_empty() and report["missing"].is_empty()
	return report

## Reports for every deck, in deck_names() order.
func validate_all() -> Array[Dictionary]:
	var reports: Array[Dictionary] = []
	for deck_name in deck_names():
		reports.append(validate_deck(deck_name))
	return reports

func _read_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		_reject("missing file: %s" % path)
		return null
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or json.data == null:
		_reject("invalid JSON: %s" % path)
		return null
	return json.data

func _is_whole_number(value: Variant) -> bool:
	if typeof(value) == TYPE_INT:
		return value >= 0
	if typeof(value) == TYPE_FLOAT:
		return value >= 0.0 and value == floorf(value)
	return false

func _reject(message: String) -> bool:
	last_error = message
	return false
