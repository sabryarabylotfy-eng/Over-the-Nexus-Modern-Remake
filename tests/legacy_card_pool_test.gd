extends SceneTree
## Asserts that the committed legacy card pool manifest still matches the
## numbers it was built from, and that every card the legacy decks use resolves
## against it. It counts what is in the files; it does not consult the legacy
## repository, which stays read-only and out of this project.

const POOL_PATH := "res://data/legacy/card_pool.json"
const DECKS_PATH := "res://data/legacy/decks.json"
const FACTS_PATH := "res://data/legacy/pool_facts.json"
const UNRESOLVED_PATH := "res://docs/LEGACY_CARD_POOL_UNRESOLVED.md"

var failures := 0

func _initialize() -> void:
	var pool: Variant = _load_json(POOL_PATH)
	var decks: Variant = _load_json(DECKS_PATH)
	var facts: Variant = _load_json(FACTS_PATH)
	if pool == null or decks == null or facts == null:
		_fail("could not load one of the legacy data files")
		_finish()
		return
	if typeof(pool) != TYPE_ARRAY or typeof(decks) != TYPE_DICTIONARY:
		_fail("legacy data has an unexpected shape")
		_finish()
		return

	var expected: Dictionary = {}
	for key in facts["facts"]:
		expected[key] = facts["facts"][key]["value"]

	# --- the pool ---
	_check(pool.size(), expected["total_ids"], "pool ids")

	var ids := {}
	var names := {}
	var with_script := 0
	for card in pool:
		var id: int = card["id"]
		if ids.has(id):
			_fail("duplicate id in the manifest: %d" % id)
		ids[id] = true
		names[card["name"]] = true
		if card["has_script"]:
			with_script += 1
	_check(names.size(), expected["distinct_names"], "distinct names")
	_check(with_script, expected["with_script"], "cards with a script")
	_check(pool.size() - with_script, expected["without_script"], "cards without a script")

	# --- the decks ---
	_check(decks.size(), expected["decks"], "decks")

	var entries := 0
	var real_copies := 0
	var zero_slots := 0
	var used := {}
	var unresolved := {}
	for stem in decks:
		var deck: Dictionary = decks[stem]
		for part in ["main", "extra", "side"]:
			for raw in deck[part]:
				entries += 1
				var id := int(raw)
				if id == 0:
					zero_slots += 1
					continue
				real_copies += 1
				used[id] = true
				if not ids.has(id):
					unresolved[id] = true
	_check(entries, expected["deck_entries"], "deck entries including empty slots")
	_check(real_copies, expected["deck_real_copies"], "real card copies across decks")
	_check(zero_slots, expected["zero_slots"], "empty slots (id 0)")
	_check(used.size(), expected["deck_distinct_ids"], "distinct ids used by decks")
	_check(ids.size() - used.size(), expected["pool_ids_in_no_deck"], "pool ids used by no deck")

	if unresolved.is_empty():
		_pass("every non-zero deck id resolves in the manifest")
	else:
		var listed := []
		for id in unresolved:
			listed.append(id)
		listed.sort()
		_fail("%d deck ids do not resolve in the manifest, first few: %s" % [listed.size(), str(listed.slice(0, 10))])

	# --- the three ambiguities stay unresolved on purpose ---
	if _decisions_recorded(facts):
		_pass("the three open decisions are recorded")
	else:
		_fail("the open decisions are not recorded")

	_finish()

func _decisions_recorded(facts: Dictionary) -> bool:
	if not facts.has("manifest_notes"):
		return false
	var notes: Dictionary = facts["manifest_notes"]
	if not (notes.has("zeros_kept") and notes.has("aliases_not_merged")):
		return false
	# The third decision, the ROM id conversion, is written out rather than
	# encoded in the facts file.
	return FileAccess.file_exists(UNRESOLVED_PATH)

func _load_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		_fail("missing file: %s" % path)
		return null
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed == null:
		_fail("invalid JSON: %s" % path)
	return parsed

func _check(actual: int, expected: int, what: String) -> void:
	if actual == expected:
		_pass("%s: %d" % [what, actual])
	else:
		_fail("%s: expected %d, got %d" % [what, expected, actual])

func _pass(message: String) -> void:
	print("  ok   " + message)

func _fail(message: String) -> void:
	failures += 1
	printerr("  FAIL " + message)

func _finish() -> void:
	print("")
	if failures == 0:
		print("LEGACY CARD POOL TESTS PASSED")
		quit(0)
	else:
		print("LEGACY CARD POOL TESTS FAILED: %d" % failures)
		quit(1)
