extends SceneTree
## Headless checks for the duel field layout. Looks are not tested here.

func _initialize() -> void:
	call_deferred("_run")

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
	if cells.size() != 30 or used.size() != 30:
		return _fail("Expected 30 separate zones, got %d and %d." % [cells.size(), used.size()])
	if field.get("state")["player"]["hand"].size() != 5:
		return _fail("The preview hand does not have five cards.")
	var layer: Control = field.get("_cards_layer")
	var before := layer.get_child_count()
	var next: Dictionary = field.get("state").duplicate(true)
	next["player"]["zones"] = {"monster2": {"id": next["player"]["hand"][0], "defense": true}, "nowhere": {"id": 1}}
	field.call("set_state", next)
	if layer.get_child_count() != before + 1:
		return _fail("A zone card was not placed exactly once.")
	print("DUEL FIELD TESTS PASSED")
	quit(0)

func _fail(message: String) -> void:
	push_error("DUEL FIELD TEST FAILED: " + message)
	quit(1)
