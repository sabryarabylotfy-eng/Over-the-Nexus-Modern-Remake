extends SceneTree
## Headless tests for LegacyDeckLibrary.

const Library := preload("res://scripts/legacy_deck_library.gd")
const FACTS_PATH := "res://data/legacy/pool_facts.json"

var failures := 0

func _initialize() -> void:
	_test_synthetic()
	_test_bad_data()
	_test_real_data()
	if failures == 0:
		print("LEGACY DECK LIBRARY TESTS PASSED")
		quit(0)
	else:
		print("LEGACY DECK LIBRARY TESTS FAILED: %d" % failures)
		quit(1)

func _test_synthetic() -> void:
	var pool := [{"id": 10, "name": "A"}, {"id": 11, "name": "A"}]
	var decks := {
		"b": {"main": [10, 0, 10, 11, 99, "x", -1, 1.5], "extra": [], "side": [0]},
		"a": {"main": [], "extra": [], "side": []},
	}
	var library := Library.new()
	_check(library.load_data(pool, decks), "synthetic data loads")
	var expected_names: Array[String] = ["a", "b"]
	_check(library.deck_names() == expected_names, "deck names are sorted")
	_check(library.has_card(10) and library.has_card(11), "same name keeps two passcodes")
	_check(library.get_card(99).is_empty(), "unknown card is empty")
	_check(library.get_deck("nope").is_empty(), "unknown deck is empty")

	var report: Dictionary = library.validate_deck("b")
	_check(report["sections"]["main"]["slots"] == 8, "no entry is dropped")
	_check(report["sections"]["main"]["cards"] == 4, "main card count")
	_check(report["sections"]["main"]["zero_slots"] == [1], "zero slot position")
	_check(report["sections"]["side"]["zero_slots"] == [0], "side zero slot")
	_check(report["missing"].size() == 1 and report["missing"][0]["passcode"] == 99, "missing passcode")
	_check(report["invalid_entries"].size() == 3, "invalid entries")
	_check(report["duplicates"] == {10: 2}, "duplicates are per passcode")
	_check(not report["all_resolved"], "broken deck is not resolved")

	var deck_copy: Dictionary = library.get_deck("b")
	deck_copy["main"].clear()
	var card_copy: Dictionary = library.get_card(10)
	card_copy["name"] = "changed"
	decks["b"]["main"].clear()
	pool[0]["name"] = "changed"
	_check(library.get_deck("b")["main"].size() == 8, "decks are defensive copies")
	_check(library.get_card(10)["name"] == "A", "cards are defensive copies")

func _test_bad_data() -> void:
	var card := {"id": 1, "name": "A"}
	var cases := [
		[{}, {}],
		[[], []],
		[[{"name": "A"}], {}],
		[[{"id": 0, "name": "A"}], {}],
		[[{"id": "1", "name": "A"}], {}],
		[[card, card], {}],
		[[card], {"d": []}],
		[[card], {"d": {"main": [], "extra": []}}],
		[[card], {"d": {"main": 1, "extra": [], "side": []}}],
	]
	for entry in cases:
		var library := Library.new()
		var ok: bool = library.load_data(entry[0], entry[1])
		_check(not ok and not library.is_loaded() and not library.last_error.is_empty(), "rejects %s" % str(entry))
	var missing := Library.new()
	_check(not missing.load_from_files("res://no_such_file.json"), "rejects a missing file")

func _test_real_data() -> void:
	var library := Library.new()
	if not library.load_from_files():
		_check(false, "real data loads: " + library.last_error)
		return
	var source: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Library.DECKS_PATH))
	var facts: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FACTS_PATH))["facts"]
	_check(library.card_count() == int(facts["total_ids"]["value"]), "card count")
	_check(library.deck_count() == int(facts["decks"]["value"]), "deck count")

	var cards := 0
	var zeros := 0
	var unresolved: Array[String] = []
	var changed: Array[String] = []
	for report in library.validate_all():
		var deck_name: String = report["deck"]
		if not report["all_resolved"]:
			unresolved.append(deck_name)
		if library.get_deck(deck_name) != source[deck_name]:
			changed.append(deck_name)
		for section in Library.SECTIONS:
			cards += report["sections"][section]["cards"]
			zeros += report["sections"][section]["zero_slots"].size()
	_check(unresolved.is_empty(), "all decks resolve, failing: %s" % str(unresolved.slice(0, 5)))
	_check(changed.is_empty(), "decks match the source, changed: %s" % str(changed.slice(0, 5)))
	_check(cards == int(facts["deck_real_copies"]["value"]), "real card copies")
	_check(zeros == int(facts["zero_slots"]["value"]), "zero slots preserved")

func _check(condition: bool, what: String) -> void:
	if condition:
		print("  ok   " + what)
	else:
		failures += 1
		printerr("  FAIL " + what)
