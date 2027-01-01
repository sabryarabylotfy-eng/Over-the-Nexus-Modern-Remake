extends SceneTree
## The two decks a duel is dealt, without the engine.
##
## The owner's decision of 2027-01-01 keeps the 40-card minimum on the player's
## deck only: the opponent plays the original game's deck as it is, unpadded and
## uncapped. This suite checks the rules that decision leaves in place - every
## card must exist, nothing is added or substituted, and a duel whose decks cannot
## be dealt is refused in town with a reason - and the asymmetry itself: a 25-card
## opponent deck is accepted while a 39-card player deck is refused.
##
## Run: godot --headless --path . --script res://tests/crash_town_duel_decks_smoke.gd

const DUEL_ID := "duel.crash_town_challenger"
const NPC_ID := "npc.crash_town_duelist"
const QUEST_ID := "quest.crash_town_first_duel"
const OPPONENT_DECK := "rpg002_0_rd"
const TEMP_DIR := "user://tests/duel_decks"
const ISOLATED_SAVES := "user://saves/test_duel_decks"

var failures := 0

## A library stand-in: one deck with a card the build does not have, and no other.
class FakeLibrary:
	extends RefCounted
	var deck: Dictionary = {}
	func load_from_files() -> bool:
		return true
	func is_loaded() -> bool:
		return true
	func last_error() -> String:
		return ""
	func has_card(passcode: int) -> bool:
		return passcode == 46986414
	func get_card(_passcode: int) -> Dictionary:
		return {}
	func deck_names() -> Array[String]:
		return ["fake_deck"]
	func get_deck(deck_name: String) -> Dictionary:
		return deck.duplicate(true) if deck_name == "fake_deck" else {}
	func cards() -> Dictionary:
		return {}

## A library with no decks at all: what the player's deck resolves to when their
## own deck is invalid and there is nothing to fall back to.
class EmptyLibrary:
	extends RefCounted
	func load_from_files() -> bool:
		return true
	func is_loaded() -> bool:
		return true
	func last_error() -> String:
		return ""
	func has_card(_passcode: int) -> bool:
		return true
	func get_card(_passcode: int) -> Dictionary:
		return {}
	func deck_names() -> Array[String]:
		return []
	func get_deck(_deck_name: String) -> Dictionary:
		return {}
	func cards() -> Dictionary:
		return {}

func _initialize() -> void:
	call_deferred("_run")

func _fail(reason: String) -> void:
	push_error("DUEL DECKS TEST FAILED: " + reason)
	print("RESULT: duel decks failed - " + reason)
	quit(1)

func _check(condition: bool, label: String) -> void:
	if condition:
		print("PASS: " + label)
		return
	failures += 1
	print("FAIL: " + label)

func _sorted(cards: Array) -> Array:
	var copy: Array = []
	for card_id in cards:
		copy.append(int(card_id))
	copy.sort()
	return copy

## The deck as the legacy data holds it, with its empty slots skipped. The
## resolved opponent deck has to be exactly this: nothing added, nothing dropped.
func _expected_opponent_cards(deck: Dictionary) -> Array:
	var expected: Array = []
	for section in ["main", "extra"]:
		for value in deck.get(section, []):
			if int(value) != 0:
				expected.append(int(value))
	return _sorted(expected)

func _write_deck(file_name: String, main_cards: Array) -> String:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TEMP_DIR))
	var path := "%s/%s" % [TEMP_DIR, file_name]
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return ""
	file.store_string(JSON.stringify({"main": main_cards, "extra": [], "side": []}))
	file.close()
	return path

func _run() -> void:
	var library := LegacyDeckLibrary.new()
	if not library.load_from_files():
		_fail("the legacy card data did not load: " + library.last_error)
		return

	# ---- the content record names both decks ---------------------------------
	var registry: Node = root.get_node_or_null("ContentRegistry")
	if registry == null:
		_fail("ContentRegistry is missing")
		return
	var duel: Dictionary = registry.call("get_duel", DUEL_ID)
	_check(not duel.is_empty(), "the challenger's duel record exists")
	_check(String(duel.get("opponent_deck", "")) == OPPONENT_DECK, "the duel names its opponent deck (%s)" % String(duel.get("opponent_deck", "")))
	_check(String(duel.get("player_deck", "")) == "saved", "the duel plays the player's own deck")
	_check(String(duel.get("rules", "")).strip_edges() != "", "the duel names its rules")

	# ---- the opponent's deck is the original's, unpadded ----------------------
	var opponent := DuelDecks.opponent_deck(OPPONENT_DECK, library)
	_check(bool(opponent.get("ok", false)), "the opponent deck resolves: %s" % String(opponent.get("error", "")))
	var legacy: Dictionary = library.get_deck(OPPONENT_DECK)
	var expected := _expected_opponent_cards(legacy)
	_check(_sorted(opponent.get("cards", [])) == expected, "the opponent deck is the original's cards exactly, empty slots skipped, nothing added")
	_check(int(opponent.get("main_size", 0)) == 29, "the opponent's Main Deck has the original's 29 cards (got %d)" % int(opponent.get("main_size", 0)))
	_check(int(opponent.get("main_size", 0)) < DeckModel.MAIN_MINIMUM, "the opponent's deck is under the player's 40-card minimum, and is accepted")

	# ---- the player keeps the 40-card minimum ---------------------------------
	# Fixtures for the player's deck come from a deck with 40 Main Deck cards: the
	# challenger's own deck is 33 and could never make one. Only Main Deck cards go
	# in, so the fixture is a legal player deck rather than a mixed pile.
	var player_pool: Array = []
	for value in library.get_deck("default_jf").get("main", []):
		if int(value) != 0:
			player_pool.append(int(value))
	_check(player_pool.size() >= 40, "the player fixture deck has at least 40 Main Deck cards (%d)" % player_pool.size())
	var thirty_nine: Array = player_pool.slice(0, 39)
	var short_path := _write_deck("player_39.json", thirty_nine)
	# With card data present, a saved deck that fails the rules falls back to a
	# legacy deck that passes them - the behaviour the field has always had - and
	# the pair says which deck is actually being played.
	var short_deck := DuelDecks.player_deck(short_path, library)
	_check(bool(short_deck.get("ok", false)), "a 39-card saved deck falls back to a playable legacy deck")
	_check(String(short_deck.get("source", "")).begins_with("legacy deck "), "the fallback says which deck it is playing (%s)" % String(short_deck.get("source", "")))
	# With nothing to fall back to, the short deck is refused and the reason names
	# the minimum rather than a vague failure.
	var short_only := DuelDecks.player_deck(short_path, EmptyLibrary.new())
	_check(not bool(short_only.get("ok", false)), "a 39-card player deck with no fallback is refused")
	_check(String(short_only.get("error", "")).find("40") >= 0, "the refusal for a short player deck names the minimum")
	var forty: Array = player_pool.slice(0, 40)
	var full_path := _write_deck("player_40.json", forty)
	var full_deck := DuelDecks.player_deck(full_path, library)
	_check(bool(full_deck.get("ok", false)), "a 40-card player deck is accepted: %s" % String(full_deck.get("error", "")))
	# The player's own deck is played, not silently swapped for a legacy one. Before
	# this change DeckModel was built with no card table, so problems() called every
	# card unknown and this branch was never taken.
	_check(String(full_deck.get("source", "")) == "your saved deck", "a valid saved deck is the deck that is played, not a fallback (%s)" % String(full_deck.get("source", "")))

	# ---- structural refusals, with the reason named ---------------------------
	var unknown := DuelDecks.opponent_deck("no_such_deck", library)
	_check(not bool(unknown.get("ok", false)), "a deck this build does not have is refused")
	_check(String(unknown.get("error", "")).find("no_such_deck") >= 0, "the refusal names the missing deck")
	var fake := FakeLibrary.new()
	fake.deck = {"main": [46986414, 999999999, 0], "extra": [], "side": []}
	var bad_card := DuelDecks.opponent_deck("fake_deck", fake)
	_check(not bool(bad_card.get("ok", false)), "an opponent deck naming a card the build does not have is refused")
	_check(String(bad_card.get("error", "")).find("999999999") >= 0, "the refusal names the card it could not resolve")
	var pair_with_unknown := DuelDecks.pair_for({"player_deck": "saved", "opponent_deck": "no_such_deck", "rules": "ocg_standard"}, library, full_path)
	_check(not bool(pair_with_unknown.get("ok", false)), "a duel whose opponent deck is missing is refused before it starts")

	# ---- the pair a save carries is validated --------------------------------
	var pair := DuelDecks.pair_for({"player_deck": "saved", "opponent_deck": OPPONENT_DECK, "rules": "ocg_standard"}, library, full_path)
	_check(bool(pair.get("ok", false)), "the pair resolves for the challenger: %s" % String(pair.get("error", "")))
	_check(_sorted(pair.get("player", [])) != _sorted(pair.get("opponent", [])), "the two decks are not the same list")
	var restored := DuelDecks.validate_pair({"player": pair.get("player", []), "opponent": pair.get("opponent", []), "opponent_deck": OPPONENT_DECK, "rules": "ocg_standard"})
	_check(bool(restored.get("ok", false)), "a recorded pair validates on the way back in")
	var short_pair := DuelDecks.validate_pair({"player": thirty_nine, "opponent": pair.get("opponent", [])})
	_check(not bool(short_pair.get("ok", false)), "a recorded pair with a 39-card player deck is refused")
	_check(String(short_pair.get("error", "")).find("40") >= 0, "the refusal for a recorded short pair names the minimum")

	# ---- the loop records the pair it promised -------------------------------
	var loop: Node = root.get_node_or_null("CrashTownLoop")
	var save_manager: Node = root.get_node_or_null("SaveManager")
	if loop == null or save_manager == null:
		_fail("CrashTownLoop or SaveManager is missing")
		return
	save_manager.set("save_directory_override", ISOLATED_SAVES)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ISOLATED_SAVES))
	var resolved: Dictionary = loop.call("_resolve_duel_pair", DUEL_ID)
	_check(bool(resolved.get("ok", false)), "the loop resolves the pair from the duel record: %s" % String(resolved.get("error", "")))
	_check(int(resolved.get("opponent_main_size", 0)) == 29, "the loop's opponent deck is the original's 29 cards")
	loop.set("pending_duel", {
		"duel_id": DUEL_ID, "npc_id": NPC_ID, "quest_id": QUEST_ID, "seed": 4242,
		"return_position": [0.0, 0.15, 0.0], "return_rotation_y": 0.0,
		"decks": {
			"player": (resolved.get("player", []) as Array).duplicate(),
			"opponent": (resolved.get("opponent", []) as Array).duplicate(),
			"opponent_deck": String(resolved.get("opponent_deck", "")),
			"rules": String(resolved.get("rules", "")),
		},
	})
	var exported: Dictionary = loop.call("export_state")
	var exported_pending: Dictionary = (exported.get("duel", {}) as Dictionary).get("pending", {})
	_check(not (exported_pending.get("decks", {}) as Dictionary).is_empty(), "the pending duel carries its resolved pair into the save")
	var restored_pending: Dictionary = loop.call("restore_state", exported)
	_check(not (loop.get("pending_duel") as Dictionary).is_empty(), "a save with a resolved pair restores: %s" % String(restored_pending.get("error", "")))
	_check(int(((loop.get("pending_duel") as Dictionary).get("decks", {}) as Dictionary).get("opponent", []).size()) == expected.size(), "the restored pair keeps both decks")
	var tampered := exported.duplicate(true)
	tampered["duel"]["pending"]["decks"]["player"] = thirty_nine
	var refused: Dictionary = loop.call("restore_state", tampered)
	_check((loop.get("pending_duel") as Dictionary).is_empty(), "a save whose pair holds a short player deck is refused")
	_check(String(refused.get("error", "")).find("40") >= 0, "the refusal names the 40-card minimum")

	# ---- the result records which opponent was played ------------------------
	loop.set("pending_duel", {
		"duel_id": DUEL_ID, "npc_id": NPC_ID, "quest_id": QUEST_ID, "seed": 4242,
		"return_position": [0.0, 0.15, 0.0], "return_rotation_y": 0.0,
		"decks": {"player": [], "opponent": [], "opponent_deck": OPPONENT_DECK, "rules": "ocg_standard"},
	})
	var recorded: Dictionary = loop.call("resolve_duel", "loss")
	_check(bool(recorded.get("ok", false)), "the result is recorded: %s" % String(recorded.get("error", "")))
	var last: Dictionary = loop.get("last_result")
	_check(String(last.get("opponent_deck", "")) == OPPONENT_DECK, "the result names the opponent deck that was played")
	_check(String(last.get("rules", "")) == "ocg_standard", "the result names the rules it was played under")

	save_manager.set("save_directory_override", "")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("%s/main.cfg" % ISOLATED_SAVES))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ISOLATED_SAVES))
	DirAccess.remove_absolute(ProjectSettings.globalize_path("%s/player_39.json" % TEMP_DIR))
	DirAccess.remove_absolute(ProjectSettings.globalize_path("%s/player_40.json" % TEMP_DIR))
	if failures > 0:
		_fail("%d check(s) failed" % failures)
		return
	print("DUEL DECKS TESTS PASSED: the opponent plays the original's deck unpadded and under the player's 40-card minimum, the player's deck keeps that minimum, a deck naming a card or a name this build does not have is refused with the reason, the resolved pair travels in the save and is validated on the way back, and the result names the opponent deck and the rules.")
	quit(0)
