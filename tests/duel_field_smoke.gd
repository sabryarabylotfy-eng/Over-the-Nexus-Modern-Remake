extends SceneTree
## Headless checks for the duel field layout. Looks are not tested here.

func _initialize() -> void:
	call_deferred("_run")

const SHORT_DECK_SAVE := "user://tests/duel_field_short_saved_deck.json"

func _run() -> void:
	var field: Control = load("res://scenes/duel/duel_field.tscn").instantiate()
	field.set("deck_path", "user://tests/no_such_deck.json")
	root.add_child(field)
	await process_frame
	var cells: Dictionary = field.call("zone_cells")
	var used: Dictionary = {}
	for key in cells:
		used[cells[key]] = true
		for point in field.call("zone_quad", cells[key]):
			if not Rect2(0, 0, 1280, 720).has_point(point):
				return _fail("Zone %s is off screen." % key)
	# Logical sequence aliases add EMZ/Pendulum entries. The two EMZ pairs
	# are shared physical cells; Pendulum sequences occupy the outer S/T cells.
	if cells.size() != 38 or used.size() != 32:
		return _fail("Expected 38 logical zone entries on 32 physical cells, got %d and %d." % [cells.size(), used.size()])
	if field.get("state")["player"]["hand"].size() != 5:
		return _fail("The default preview hand does not have five cards.")

	# Draft decks shorter than five cards must use a valid legacy preview hand.
	var dir_error := DirAccess.make_dir_recursive_absolute(SHORT_DECK_SAVE.get_base_dir())
	if dir_error != OK:
		return _fail("Could not create the short-deck fixture directory.")
	var saved := FileAccess.open(SHORT_DECK_SAVE, FileAccess.WRITE)
	if saved == null:
		return _fail("Could not create the short-deck fixture.")
	saved.store_string("{\"main\":[1,2,3],\"extra\":[],\"side\":[]}")
	var write_ok := saved.get_error() == OK
	saved.close()
	if not write_ok:
		return _fail("Could not write the short-deck fixture.")
	var short_field: Control = load("res://scenes/duel/duel_field.tscn").instantiate()
	short_field.set("deck_path", SHORT_DECK_SAVE)
	root.add_child(short_field)
	await process_frame
	if short_field.get("state")["player"]["hand"].size() != 5:
		return _fail("A saved draft with fewer than five Main Deck cards did not use the fallback preview.")
	DirAccess.remove_absolute(SHORT_DECK_SAVE)
	var layer: Control = field.get("_cards_layer")
	var before := layer.get_child_count()
	var next: Dictionary = field.get("state").duplicate(true)
	next["player"]["zones"] = {"monster2": {"id": next["player"]["hand"][0], "defense": true}, "nowhere": {"id": 1}}
	field.call("set_state", next)
	if layer.get_child_count() != before + 1:
		return _fail("A zone card was not placed exactly once.")

	# Missing or malformed LP is unknown, never a fabricated zero value.
	var unknown_lp_state := {
		"player": {"hand": [], "zones": {}, "deck": 0, "extra": 0},
		"rival": {"hand_count": 0, "zones": {}, "deck": 0, "extra": 0},
	}
	field.call("set_state", unknown_lp_state)
	var player_lp: Label = field.get("_player_lp")
	var rival_lp: Label = field.get("_rival_lp")
	if player_lp.text != "YOU  — LP" or rival_lp.text != "RIVAL  — LP":
		return _fail("Missing LP was displayed as a number instead of unknown.")
	var malformed_lp_state: Dictionary = unknown_lp_state.duplicate(true)
	malformed_lp_state["player"]["lp"] = "4000"
	malformed_lp_state["rival"]["lp"] = -1
	field.call("set_state", malformed_lp_state)
	if player_lp.text != "YOU  — LP" or rival_lp.text != "RIVAL  — LP":
		return _fail("Malformed or negative LP was not kept unknown.")

	# Fault-injection evidence on the prior exact test tree: forcing positive LP
	# to unknown fails the positive assertion; coercing float LP to int fails the
	# float assertion. Both mutations were observed to exit 1 in Pally's report.
	# Keep this contract visible beside the regressions so future edits preserve it.
	# A valid positive integer remains visible; a float is not silently coerced.
	var positive_lp_state: Dictionary = unknown_lp_state.duplicate(true)
	positive_lp_state["player"]["lp"] = 4000
	positive_lp_state["rival"]["lp"] = 4000
	field.call("set_state", positive_lp_state)
	if player_lp.text != "YOU  4000 LP" or rival_lp.text != "RIVAL  4000 LP":
		return _fail("A valid positive integer LP value was not displayed.")
	var float_lp_state: Dictionary = unknown_lp_state.duplicate(true)
	float_lp_state["player"]["lp"] = 4000.0
	float_lp_state["rival"]["lp"] = 4000.0
	field.call("set_state", float_lp_state)
	if player_lp.text != "YOU  — LP" or rival_lp.text != "RIVAL  — LP":
		return _fail("A floating-point LP value was coerced instead of kept unknown.")

	var zero_lp_state: Dictionary = unknown_lp_state.duplicate(true)
	zero_lp_state["player"]["lp"] = 0
	zero_lp_state["rival"]["lp"] = 0
	field.call("set_state", zero_lp_state)
	if player_lp.text != "YOU  0 LP" or rival_lp.text != "RIVAL  0 LP":
		return _fail("An explicit zero LP value was not displayed as zero.")
	print("DUEL FIELD TESTS PASSED")
	quit(0)

func _fail(message: String) -> void:
	push_error("DUEL FIELD TEST FAILED: " + message)
	quit(1)
