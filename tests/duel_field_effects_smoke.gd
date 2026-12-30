extends SceneTree
## Headless checks for the effects wiring on the real field. Looks are not tested.
##
## The entry point is _initialize(), like the other tests in this repo. Claude's
## two tests entered through _init(), which runs before the SceneTree exists.

var failed := false

func check(ok: bool, what: String) -> void:
	if not ok:
		failed = true
		push_error(what)

func _initialize() -> void:
	call_deferred("_run")

func _finish() -> void:
	if not failed:
		print("DUEL FIELD EFFECTS TESTS PASSED")
	quit(1 if failed else 0)

func _run() -> void:
	var field = load("res://scenes/duel/duel_field.tscn").instantiate()
	field.set("deck_path", "user://tests/no_such_deck.json")
	root.add_child(field)
	await process_frame
	var effects: DuelEffects = field.get("_effects")
	check(effects != null, "The field has no effects layer.")
	if effects == null:
		return _finish()
	effects.fx.speed = 30.0

	# The board's shape is the owner's. #110 would have moved these four numbers
	# with no conflict marker at all.
	var constants: Dictionary = field.get_script().get_script_constant_map()
	check(constants.get("BOTTOM_Y") == 572.0, "BOTTOM_Y moved: %s" % str(constants.get("BOTTOM_Y")))
	check(constants.get("TOP_HALF") == 300.0, "TOP_HALF moved: %s" % str(constants.get("TOP_HALF")))
	check(constants.get("BOTTOM_HALF") == 428.0, "BOTTOM_HALF moved: %s" % str(constants.get("BOTTOM_HALF")))
	check(constants.get("CENTER_X") == 700.0, "CENTER_X moved: %s" % str(constants.get("CENTER_X")))

	# A dealt hand is not a duel event.
	check(effects.played.is_empty(), "Dealing the preview hand played %s." % str(effects.played))

	# A monster arriving in a zone is a summon.
	field.set_state({
		"player": {"lp": 4000, "hand": [26202165], "zones": {"monster0": {"id": 26202165}}},
		"rival": {"lp": 4000, "hand_count": 2},
	})
	await process_frame
	check(effects.played == ["summon"], "A monster placed did not summon: %s" % str(effects.played))
	check(effects.sounds == ["summon"], "The wrong sound for a small summon: %s" % str(effects.sounds))

	# The same state again is a poll that changed nothing.
	var seen := effects.played.size()
	field.set_state({
		"player": {"lp": 4000, "hand": [26202165], "zones": {"monster0": {"id": 26202165}}},
		"rival": {"lp": 4000, "hand_count": 2},
	})
	await process_frame
	check(effects.played.size() == seen, "An unchanged state played an effect: %s" % str(effects.played))

	# Life points falling and rising.
	field.set_state({
		"player": {"lp": 4000, "hand": [26202165], "zones": {"monster0": {"id": 26202165}}},
		"rival": {"lp": 1500, "hand_count": 2},
	})
	await process_frame
	check(effects.played.back() == "damage", "Rival life points fell without a damage effect: %s" % str(effects.played))
	check(effects.sounds.back() == "damage", "The wrong sound for damage: %s" % str(effects.sounds))
	field.set_state({
		"player": {"lp": 4000, "hand": [26202165], "zones": {"monster0": {"id": 26202165}}},
		"rival": {"lp": 2500, "hand_count": 2},
	})
	await process_frame
	check(effects.played.back() == "recover", "Rival life points rose without a recover effect: %s" % str(effects.played))

	# A declared attack, then the zone emptying.
	field.announce_attack("monster0", 1)
	await process_frame
	check(effects.played.back() == "attack", "announce_attack played no attack: %s" % str(effects.played))
	check(effects.sounds.back() == "attack", "The wrong sound for an attack: %s" % str(effects.sounds))
	field.set_state({
		"player": {"lp": 4000, "hand": [], "zones": {}},
		"rival": {"lp": 2500, "hand_count": 2},
	})
	await process_frame
	check(effects.played.back() == "destroy", "A zone emptied without a destroy effect: %s" % str(effects.played))

	# A big monster gets the bigger summon, if the pool has one.
	var big_atk: int = effects._atk(89631139)
	if big_atk >= 2500:
		field.set_state({
			"player": {"lp": 4000, "hand": [], "zones": {"monster1": {"id": 89631139}}},
			"rival": {"lp": 2500, "hand_count": 2},
		})
		await process_frame
		check(effects.sounds.back() == "big", "A %d ATK monster did not get the big summon: %s" % [big_atk, str(effects.sounds)])

	# A set card is placed quietly and a new hand clears the board quietly.
	field.set_state({
		"player": {"lp": 4000, "hand": [], "zones": {"monster1": {"id": 89631139}, "spell0": {"id": 55144522, "face_down": true}}},
		"rival": {"lp": 2500, "hand_count": 2},
	})
	await process_frame
	var before_set := effects.played.size()
	check(effects.played.back() == "destroy" or effects.played.back() == "summon", "Unexpected effect on a face-down set: %s" % str(effects.played))
	field.deal_preview()
	await process_frame
	check(effects.played.size() == before_set, "A new hand played duel effects: %s" % str(effects.played))

	# The layer takes no input, so it cannot eat a click meant for a card.
	check(effects.mouse_filter == Control.MOUSE_FILTER_IGNORE, "The effects layer takes mouse input.")
	check(effects.fx.mouse_filter == Control.MOUSE_FILTER_IGNORE, "The effects canvas takes mouse input.")

	# Let the queue drain and free the field, so a green run leaves no leak warning
	# behind: the CI step treats a warning in the log as a failure.
	effects.fx.speed = 60.0
	for i in 90:
		await process_frame
	field.free()
	await process_frame
	_finish()
