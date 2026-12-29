extends SceneTree
## Headless checks for the card-first duel presentation prototype.

func _initialize() -> void:
	call_deferred("_run_tests")

func _run_tests() -> void:
	var catalog := CardCatalog.new()
	if not catalog.load_catalog():
		_fail("Card identity catalog did not load.")
		return
	var packed_scene := load("res://scenes/duel/duel_prototype.tscn") as PackedScene
	if packed_scene == null:
		_fail("Could not load the duel prototype scene.")
		return
	var duel := packed_scene.instantiate()
	root.add_child(duel)
	await process_frame

	if duel.get("phase_index") != 0:
		_fail("Duel did not start in the Draw Phase.")
		return
	duel.call("_on_next_phase")
	duel.call("_on_next_phase")
	if duel.get("phase_index") != 2:
		_fail("Phase navigation did not reach Main 1.")
		return

	duel.call("_on_card_selected", catalog.get_card("63977008"))
	duel.call("_on_normal_summon")
	if not duel.get("normal_summon_used"):
		_fail("Demo summon did not consume the once-per-turn allowance.")
		return
	var player_monster_label: Label = duel.get("_player_monster_label")
	if player_monster_label == null or not player_monster_label.text.contains("JUNK SYNCHRON"):
		_fail("Selected Junk Synchron identity was not shown in the presentation slot.")
		return

	duel.call("_on_normal_summon")
	if not duel.get("normal_summon_used"):
		_fail("A second demo summon unexpectedly reset the allowance.")
		return
	duel.call("_on_ace_summon")
	var ace_overlay: ColorRect = duel.get("_ace_overlay")
	if ace_overlay == null or not ace_overlay.visible:
		_fail("Ace presentation did not open.")
		return
	ace_overlay.visible = false
	duel.call("_on_ace_summon")
	if ace_overlay.visible:
		_fail("Ace presentation was available more than once.")
		return

	var phase_label: Label = duel.get("_phase_label")
	if phase_label == null or not phase_label.text.begins_with("TURN 1 "):
		_fail("Turn counter did not start at 1.")
		return
	var status_label: Label = duel.get("_status_label")
	for expected_turn in [2, 3]:
		# END is the last phase, so one more step starts the next turn.
		while duel.get("phase_index") != 5:
			duel.call("_on_next_phase")
		duel.call("_on_next_phase")
		if not phase_label.text.begins_with("TURN %d " % expected_turn):
			_fail("Turn counter did not advance to %d: %s" % [expected_turn, phase_label.text])
			return
		if not status_label.text.begins_with("Turn %d begins." % expected_turn):
			_fail("Turn message did not match turn %d: %s" % [expected_turn, status_label.text])
			return

	print("DUEL PROTOTYPE TESTS PASSED: catalog-backed card selection, phase flow, demo summon limit and Ace presentation.")
	quit(0)

func _fail(message: String) -> void:
	push_error("DUEL PROTOTYPE TEST FAILED: " + message)
	quit(1)
