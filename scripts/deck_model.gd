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
			if section != "side" and is_extra(_cards[id]) != (section == "extra"):
				found.append("%s is in the wrong deck." % _cards[id]["name"])
			var key := _name_key(id)
			if not seen.has(key) and copies(id) > MAX_COPIES:
				found.append("Too many copies of %s." % _cards[id]["name"])
			seen[key] = true
	return found

func save_to(path: String) -> Error:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(sections))
	file.close()
	return DirAccess.rename_absolute(path + ".tmp", path)

func load_from(path: String) -> Error:
	if not FileAccess.file_exists(path):
		return ERR_FILE_NOT_FOUND
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		return ERR_FILE_CORRUPT
	for section in SECTIONS:
		if not parsed.get(section) is Array:
			return ERR_FILE_CORRUPT
	load_deck(parsed)
	return OK
