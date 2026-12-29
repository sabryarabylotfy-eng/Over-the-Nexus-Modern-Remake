class_name DeckModel
extends RefCounted
## One editable deck and the size/copy limits. No banlist and no duel legality.

const SECTIONS: Array[String] = ["main", "extra", "side"]
const LIMITS := {"main": 60, "extra": 15, "side": 15}
const MAIN_MINIMUM := 40
const MAX_COPIES := 3
const TYPE_MONSTER := 0x1
const TYPE_SPELL := 0x2
const TYPE_TRAP := 0x4
const TYPE_TOKEN := 0x4000
## Fusion, Synchro, Xyz and Link live in the Extra Deck.
const EXTRA_MASK := 0x40 | 0x2000 | 0x800000 | 0x4000000

var sections: Dictionary = {"main": [], "extra": [], "side": []}
var _cards: Dictionary = {}

func _init(cards: Dictionary = {}) -> void:
	_cards = cards

static func is_extra(card: Dictionary) -> bool:
	return (int(card.get("type", 0)) & EXTRA_MASK) != 0

## Alternate artworks share the copy limit of the card they alias.
func _name_key(id: int) -> int:
	var alias := int(_cards.get(id, {}).get("alias", 0))
	return alias if alias != 0 else id

func copies(id: int) -> int:
	var total := 0
	for section in SECTIONS:
		for other in sections[section]:
			if _name_key(other) == _name_key(id):
				total += 1
	return total

## Adds to Main or Extra by card type, or to Side. Returns "" or the reason.
func add(id: int, to_side: bool = false) -> String:
	if not _cards.has(id):
		return "Unknown card."
	var card: Dictionary = _cards[id]
	if (int(card.get("type", 0)) & TYPE_TOKEN) != 0:
		return "Tokens cannot go in a deck."
	var section := "side" if to_side else ("extra" if is_extra(card) else "main")
	if sections[section].size() >= LIMITS[section]:
		return "The %s Deck is full (%d)." % [section.capitalize(), LIMITS[section]]
	if copies(id) >= MAX_COPIES:
		return "Only %d copies of a card are allowed." % MAX_COPIES
	sections[section].append(id)
	return ""

func remove(section: String, index: int) -> bool:
	if not sections.has(section) or index < 0 or index >= sections[section].size():
		return false
	sections[section].remove_at(index)
	return true

func clear() -> void:
	for section in SECTIONS:
		sections[section].clear()

## Copies a stored deck as it is (empty zero slots skipped). problems() reports it.
func load_deck(deck: Dictionary) -> void:
	clear()
	for section in SECTIONS:
		for value in deck.get(section, []):
			if int(value) > 0:
				sections[section].append(int(value))

func problems() -> Array[String]:
	var found: Array[String] = []
	if sections["main"].size() < MAIN_MINIMUM:
		found.append("Main Deck needs at least %d cards." % MAIN_MINIMUM)
	for section in SECTIONS:
		if sections[section].size() > LIMITS[section]:
			found.append("%s Deck is over %d cards." % [section.capitalize(), LIMITS[section]])
	var seen: Dictionary = {}
	for section in SECTIONS:
		for id in sections[section]:
			if not _cards.has(id):
				found.append("Unknown card %d." % id)
				continue
			var card: Dictionary = _cards[id]
			if (int(card.get("type", 0)) & TYPE_TOKEN) != 0:
				found.append("Tokens cannot go in a deck.")
				continue
			if section != "side" and is_extra(card) != (section == "extra"):
				found.append("%s is in the wrong deck." % card["name"])
			var key := _name_key(id)
			if not seen.has(key) and copies(id) > MAX_COPIES:
				found.append("Too many copies of %s." % card["name"])
			seen[key] = true
	return found

func save_to(path: String) -> Error:
	var directory_error := DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if directory_error != OK:
		return directory_error
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(sections))
	var write_error := file.get_error()
	file.close()
	if write_error != OK:
		DirAccess.remove_absolute(path + ".tmp")
		return write_error
	return DirAccess.rename_absolute(path + ".tmp", path)

func load_from(path: String) -> Error:
	if not FileAccess.file_exists(path):
		return ERR_FILE_NOT_FOUND
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return FileAccess.get_open_error()
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not parsed is Dictionary:
		return ERR_FILE_CORRUPT

	# Validate the entire document before replacing the current deck. This keeps
	# an existing in-memory deck intact when a save is truncated or malformed.
	var normalized: Dictionary = {}
	for section in SECTIONS:
		var values: Variant = parsed.get(section)
		if not values is Array:
			return ERR_FILE_CORRUPT
		var ids: Array[int] = []
		for value in values:
			var value_type := typeof(value)
			if value_type != TYPE_INT and value_type != TYPE_FLOAT:
				return ERR_FILE_CORRUPT
			var numeric_id := float(value)
			if not is_finite(numeric_id) or numeric_id < 0.0 or floor(numeric_id) != numeric_id:
				return ERR_FILE_CORRUPT
			ids.append(int(numeric_id))
		normalized[section] = ids

	load_deck(normalized)
	return OK
