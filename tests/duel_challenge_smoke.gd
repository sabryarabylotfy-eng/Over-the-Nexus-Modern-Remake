extends SceneTree
## Tests the challenge record and the deck check that has to pass before a duel
## starts. The failure messages are the point: each one names the challenge, the
## deck and the card, so a broken mission record can be fixed without hunting.

const Challenge = preload("res://scripts/duel_challenge.gd")

class FakeDecks:
	extends RefCounted
	var decks := {}

	func get_deck(name: String) -> Dictionary:
		return decks.get(name, {})

class FakeCards:
	extends RefCounted
	var known := {}

	func has_card(passcode: int) -> bool:
		return known.has(passcode)

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _expect(condition: bool, description: String) -> void:
	if condition:
		print("PASS: " + description)
	else:
		failures += 1
		push_error("FAIL: " + description)

func _record() -> Dictionary:
	return {
		"challenge_id": "crash_town_garage_01",
		"opponent_id": "npc_garage_keeper",
		"opponent_deck": "Garage Keeper",
		"player_deck": "Starter Deck",
		"seed": 11,
		"quest_id": "quest_crash_town_garage",
		"return_spawn": "spawn_crash_town_garage_door",
		"on_win": {"complete_quest": "quest_crash_town_garage"},
		"on_loss": {"keep_quest_open": true},
	}

func _decks() -> FakeDecks:
	var decks := FakeDecks.new()
	decks.decks = {
		"Starter Deck": {"main": [46986414, 55144522, 89631139], "extra": [], "side": []},
		"Garage Keeper": {"main": [26202165, 54652250], "extra": [], "side": []},
	}
	return decks

func _cards(codes: Array) -> FakeCards:
	var cards := FakeCards.new()
	for code in codes:
		cards.known[int(code)] = true
	return cards

func _run() -> void:
	_test_a_complete_record_resolves()
	_test_a_missing_field_is_named()
	_test_a_missing_card_names_challenge_deck_and_card()
	_test_an_unknown_deck_is_named()
	_test_padding_zero_slots_are_not_cards()
	_test_an_empty_main_deck_is_refused()
	_test_a_bad_seed_is_refused()
	_test_hooks_are_carried_through()
	print("----")
	if failures == 0:
		print("DUEL CHALLENGE TESTS PASSED")
	else:
		print("DUEL CHALLENGE TESTS FAILED: %d failure(s)" % failures)
	print("EXIT=" + str(1 if failures > 0 else 0))
	quit(1 if failures > 0 else 0)

func _test_a_complete_record_resolves() -> void:
	var result: Dictionary = Challenge.resolve(_record(), _decks(), _cards([46986414, 55144522, 89631139, 26202165, 54652250]))
	_expect(bool(result.get("ok", false)), "a complete challenge record resolves")
	if not bool(result.get("ok", false)):
		return
	var challenge: Dictionary = result["challenge"]
	_expect(challenge["challenge_id"] == "crash_town_garage_01", "the resolved challenge keeps its id")
	_expect(challenge["seed"] == 11, "the resolved challenge keeps its seed")
	_expect(challenge["opponent_deck"]["main"].size() == 2, "the opponent's main deck is resolved to passcodes")
	_expect(challenge["player_deck"]["main"].size() == 3, "the player's main deck is resolved to passcodes")

func _test_a_missing_field_is_named() -> void:
	var record := _record()
	record.erase("seed")
	var result: Dictionary = Challenge.resolve(record, _decks(), _cards([46986414]))
	_expect(not bool(result.get("ok", true)), "a record without a seed is refused")
	_expect(str(result.get("error", "")).contains("seed"), "the refusal names the missing field")

func _test_a_missing_card_names_challenge_deck_and_card() -> void:
	# The player's deck holds 89631139 and the card source does not know it.
	var result: Dictionary = Challenge.resolve(_record(), _decks(), _cards([46986414, 55144522, 26202165, 54652250]))
	_expect(not bool(result.get("ok", true)), "a deck holding an unknown card is refused")
	var error := str(result.get("error", ""))
	_expect(error.contains("crash_town_garage_01"), "the refusal names the challenge")
	_expect(error.contains("Starter Deck"), "the refusal names the deck")
	_expect(error.contains("89631139"), "the refusal names the card")
	_expect(error.contains("player"), "the refusal names which seat's deck it was")

func _test_an_unknown_deck_is_named() -> void:
	var record := _record()
	record["opponent_deck"] = "Deck That Does Not Exist"
	var result: Dictionary = Challenge.resolve(record, _decks(), _cards([46986414]))
	_expect(not bool(result.get("ok", true)), "an unknown deck is refused")
	var error := str(result.get("error", ""))
	_expect(error.contains("Deck That Does Not Exist"), "the refusal names the deck")
	_expect(error.contains("crash_town_garage_01"), "the refusal names the challenge")

func _test_padding_zero_slots_are_not_cards() -> void:
	var decks := _decks()
	decks.decks["Starter Deck"] = {"main": [46986414, 0, 0], "extra": [], "side": []}
	var result: Dictionary = Challenge.resolve(_record(), decks, _cards([46986414, 26202165, 54652250]))
	_expect(bool(result.get("ok", false)), "legacy zero padding is not treated as a card")
	if bool(result.get("ok", false)):
		_expect(result["challenge"]["player_deck"]["main"].size() == 1, "zero padding is dropped from the resolved deck")

func _test_an_empty_main_deck_is_refused() -> void:
	var decks := _decks()
	decks.decks["Starter Deck"] = {"main": [], "extra": [], "side": []}
	# The opponent's deck must be playable, or the opponent is refused first and
	# this test would never reach the empty player deck.
	var result: Dictionary = Challenge.resolve(_record(), decks, _cards([46986414, 26202165, 54652250]))
	_expect(not bool(result.get("ok", true)), "a deck with no main cards is refused")
	_expect(str(result.get("error", "")).contains("no main deck"), "the refusal says the main deck is empty")

func _test_a_bad_seed_is_refused() -> void:
	var record := _record()
	record["seed"] = "eleven"
	var result: Dictionary = Challenge.resolve(record, _decks(), _cards([46986414]))
	_expect(not bool(result.get("ok", true)), "a seed that is not a number is refused")

func _test_hooks_are_carried_through() -> void:
	var result: Dictionary = Challenge.resolve(_record(), _decks(), _cards([46986414, 55144522, 89631139, 26202165, 54652250]))
	_expect(bool(result.get("ok", false)), "the record with hooks resolves")
	if bool(result.get("ok", false)):
		_expect(result["challenge"]["on_win"].get("complete_quest", "") == "quest_crash_town_garage", "the win hook survives resolution")
		_expect(result["challenge"]["on_loss"].get("keep_quest_open", false), "the loss hook survives resolution")
