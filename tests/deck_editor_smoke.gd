extends SceneTree
## Headless checks for the deck limits and the editor scene.

const SAVE := "user://tests/deck_editor_smoke.json"

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	DirAccess.remove_absolute(SAVE)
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

	var editor: Control = load("res://scenes/deck/deck_editor.tscn").instantiate()
	editor.set("save_path", SAVE)
	root.add_child(editor)
	await process_frame
	if editor.get("results").is_empty():
		return _fail("The card list is empty.")
	var first := int(editor.get("results")[0]["id"])
	editor.call("inspect", editor.get("results")[0])
	editor.call("add_card", first, true)
	editor.call("save_deck")
	var reloaded := DeckModel.new()
	if reloaded.load_from(SAVE) != OK or reloaded.sections["side"] != [first]:
		return _fail("The saved deck did not reload.")
	editor.call("remove_card", "side", 0)
	if not editor.get("model").sections["side"].is_empty():
		return _fail("Removing a card did nothing.")
	DirAccess.remove_absolute(SAVE)
	print("DECK EDITOR TESTS PASSED")
	quit(0)

func _fail(message: String) -> void:
	push_error("DECK EDITOR TEST FAILED: " + message)
	quit(1)
