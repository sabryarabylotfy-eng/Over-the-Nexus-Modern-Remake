extends SceneTree
## Headless checks for deck limits, saved-data validation and the editor scene.

const SAVE := "user://tests/deck_editor_smoke.json"
const TOKEN_SAVE := "user://tests/deck_editor_token.json"
const BAD_SAVE := "user://tests/deck_editor_malformed.json"
const FRACTION_SAVE := "user://tests/deck_editor_fraction.json"

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	DirAccess.remove_absolute(SAVE)
	DirAccess.remove_absolute(TOKEN_SAVE)
	DirAccess.remove_absolute(BAD_SAVE)
	DirAccess.remove_absolute(FRACTION_SAVE)
	var cards := {
		1: {"id": 1, "name": "A", "type": 1, "alias": 0},
		2: {"id": 2, "name": "A alt art", "type": 1, "alias": 1},
		3: {"id": 3, "name": "Fusion", "type": 0x41, "alias": 0},
		4: {"id": 4, "name": "Token", "type": 0x4001, "alias": 0},
	}
	var model := DeckModel.new(cards)
	for id in [1, 1, 2]:
		if not model.add(id).is_empty():
			return _fail("A legal copy was refused.")
	if model.add(1).is_empty() or model.add(2, true).is_empty():
		return _fail("A fourth copy was accepted.")
	if not model.add(3).is_empty() or model.sections["extra"] != [3]:
		return _fail("A Fusion monster did not go to the Extra Deck.")
	if model.add(4).is_empty() or model.add(99).is_empty():
		return _fail("A token or unknown card was accepted.")
	if model.problems().is_empty():
		return _fail("A short Main Deck was not reported.")

	# A saved/imported deck must not bypass the token restriction.
	if not _write(TOKEN_SAVE, '{"main":[4],"extra":[],"side":[]}'):
		return _fail("Could not create the token-deck fixture.")
	var token_model := DeckModel.new(cards)
	var token_load_error := token_model.load_from(TOKEN_SAVE)
	if token_load_error != OK:
		return _fail("A structurally valid token-deck fixture did not load: " + error_string(token_load_error))
	if not token_model.problems().has("Tokens cannot go in a deck."):
		return _fail("A Token loaded from disk was not reported as illegal.")

	# A malformed file must not replace a valid in-memory deck.
	var protected_model := DeckModel.new(cards)
	protected_model.load_deck({"main": [1], "extra": [], "side": []})
	var before := protected_model.sections.duplicate(true)
	if not _write(BAD_SAVE, '{"main":[1,"not-an-id"],"extra":[],"side":[]}'):
		return _fail("Could not create the malformed-deck fixture.")
	if protected_model.load_from(BAD_SAVE) != ERR_FILE_CORRUPT:
		return _fail("A non-integer card ID was accepted from disk.")
	if protected_model.sections != before:
		return _fail("A failed load replaced the previous in-memory deck.")
	if not _write(FRACTION_SAVE, '{"main":[1.5],"extra":[],"side":[]}'):
		return _fail("Could not create the fractional-ID fixture.")
	if protected_model.load_from(FRACTION_SAVE) != ERR_FILE_CORRUPT:
		return _fail("A fractional card ID was accepted from disk.")
	if protected_model.sections != before:
		return _fail("A fractional-ID load replaced the previous in-memory deck.")

	var editor: Control = load("res://scenes/deck/deck_editor.tscn").instantiate()
	editor.set("save_path", SAVE)
	root.add_child(editor)
	await process_frame
	if editor.get("results").is_empty():
		return _fail("The card list is empty.")
	var first_card: Dictionary = {}
	for card in editor.get("results"):
		if int(card.get("type", 0)) & DeckModel.TYPE_MONSTER:
			first_card = card
			break
	if first_card.is_empty():
		return _fail("The card list has no Monster to exercise the live copy count.")
	var first := int(first_card["id"])
	editor.call("inspect", first_card)
	editor.call("add_card", first, true)
	if editor.get("_info").text.find("In deck: 1") == -1:
		return _fail("The selected card copy count did not update after adding.")
	editor.call("save_deck")
	var reloaded := DeckModel.new()
	if reloaded.load_from(SAVE) != OK or reloaded.sections["side"] != [first]:
		return _fail("The saved deck did not reload.")
	if reloaded.save_to(SAVE) != OK:
		return _fail("Saving over an existing deck file failed.")
	editor.call("remove_card", "side", 0)
	if not editor.get("model").sections["side"].is_empty():
		return _fail("Removing a card did nothing.")
	if editor.get("_info").text.find("In deck: 0") == -1:
		return _fail("The selected card copy count did not update after removing.")

	DirAccess.remove_absolute(SAVE)
	DirAccess.remove_absolute(TOKEN_SAVE)
	DirAccess.remove_absolute(BAD_SAVE)
	DirAccess.remove_absolute(FRACTION_SAVE)
	print("DECK EDITOR TESTS PASSED")
	quit(0)

func _write(path: String, content: String) -> bool:
	var directory_error := DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if directory_error != OK:
		return false
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(content)
	var result := file.get_error() == OK
	file.close()
	return result

func _fail(message: String) -> void:
	push_error("DECK EDITOR TEST FAILED: " + message)
	quit(1)
