extends RefCounted
class_name CardCatalog
## Loads the curated card identity manifest. Card rules and stats must come from
## the matching local CDB/ocgcore, never from this presentation-only index.

const DEFAULT_CATALOG_PATH := "res://data/cards/yusei_starter_pool.json"
const LEGACY_POOL_PATH := "res://data/legacy/card_pool.json"
const SUPPORTED_FORMAT_VERSION := 1
const VALID_ZONES := ["main", "extra"]

var _entries: Array[Dictionary] = []
var _entries_by_id: Dictionary = {}

func load_catalog(path: String = DEFAULT_CATALOG_PATH) -> bool:
	_entries.clear()
	_entries_by_id.clear()
	if not FileAccess.file_exists(path):
		push_error("CardCatalog: manifest not found: " + path)
		return false
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("CardCatalog: could not open manifest: " + path)
		return false
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary:
		push_error("CardCatalog: manifest root must be a JSON object.")
		return false
	var document: Dictionary = parsed
	if int(document.get("format_version", -1)) != SUPPORTED_FORMAT_VERSION:
		push_error("CardCatalog: unsupported manifest format version.")
		return false
	var legacy_cards := _load_legacy_pool()
	if legacy_cards.is_empty():
		return false
	var raw_cards: Variant = document.get("cards", null)
	if not raw_cards is Array or raw_cards.is_empty():
		push_error("CardCatalog: cards must be a non-empty array.")
		return false
	for raw_entry in raw_cards:
		if not raw_entry is Dictionary:
			return _reject("CardCatalog: every card entry must be an object.")
		var entry: Dictionary = raw_entry
		var id := str(entry.get("id", ""))
		var card_name := str(entry.get("name", "")).strip_edges()
		var zone := str(entry.get("zone", ""))
		if not id.is_valid_int() or id.length() < 1 or id.length() > 9:
			return _reject("CardCatalog: invalid card passcode: " + id)
		if card_name.is_empty():
			return _reject("CardCatalog: card name is required for ID " + id)
		if not legacy_cards.has(id):
			return _reject("CardCatalog: card ID is not present in the legacy card pool: " + id)
		if String(legacy_cards[id].get("name", "")) != card_name:
			return _reject("CardCatalog: card name does not match legacy pool for ID " + id)
		if zone not in VALID_ZONES:
			return _reject("CardCatalog: invalid zone for card ID " + id)
		if _entries_by_id.has(id):
			return _reject("CardCatalog: duplicate card ID " + id)
		if bool(entry.get("script_expected", false)) and str(entry.get("script_path", "")).is_empty():
			return _reject("CardCatalog: expected script path missing for card ID " + id)
		var normalized: Dictionary = entry.duplicate(true)
		normalized["id"] = id
		normalized["name"] = card_name
		_entries.append(normalized)
		_entries_by_id[id] = normalized
	return true

func get_cards(zone: String = "") -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for entry in _entries:
		if zone.is_empty() or str(entry.get("zone", "")) == zone:
			result.append(entry.duplicate(true))
	return result

func get_card(card_id: String) -> Dictionary:
	if not _entries_by_id.has(card_id):
		return {}
	var entry: Dictionary = _entries_by_id[card_id]
	return entry.duplicate(true)

func contains_card(card_id: String) -> bool:
	return _entries_by_id.has(card_id)

func get_card_count() -> int:
	return _entries.size()

func _reject(message: String) -> bool:
	push_error(message)
	_entries.clear()
	_entries_by_id.clear()
	return false

func _load_legacy_pool() -> Dictionary:
	if not FileAccess.file_exists(LEGACY_POOL_PATH):
		push_error("CardCatalog: legacy card pool manifest is missing.")
		return {}
	var file := FileAccess.open(LEGACY_POOL_PATH, FileAccess.READ)
	if file == null:
		push_error("CardCatalog: could not open legacy card pool manifest.")
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Array:
		push_error("CardCatalog: legacy card pool root must be an array.")
		return {}
	var result: Dictionary = {}
	for entry_index in range(parsed.size()):
		var raw_entry: Variant = parsed[entry_index]
		if not raw_entry is Dictionary:
			push_error("CardCatalog: legacy pool entry %d is not an object." % entry_index)
			return {}
		var entry: Dictionary = raw_entry
		var raw_id: Variant = entry.get("id", null)
		if typeof(raw_id) not in [TYPE_INT, TYPE_FLOAT]:
			push_error("CardCatalog: legacy pool entry %d has a non-numeric ID." % entry_index)
			return {}
		var numeric_id := int(raw_id)
		if numeric_id <= 0 or float(raw_id) != float(numeric_id):
			push_error("CardCatalog: legacy pool entry %d has a non-integer ID." % entry_index)
			return {}
		var id := str(numeric_id)
		var card_name := str(entry.get("name", "")).strip_edges()
		if card_name.is_empty() or result.has(id):
			push_error("CardCatalog: legacy pool entry %d has an empty name or duplicate ID %s." % [entry_index, id])
			return {}
		result[id] = entry.duplicate(true)
	return result
