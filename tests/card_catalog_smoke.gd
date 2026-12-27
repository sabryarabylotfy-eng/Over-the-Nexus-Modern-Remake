extends SceneTree
## Headless checks for the card identity manifest and duel presentation prototype.

func _initialize() -> void:
	call_deferred("_run_tests")

func _run_tests() -> void:
	var catalog := CardCatalog.new()
	if not catalog.load_catalog():
		_fail("Card identity manifest did not load.")
		return
	if catalog.get_card_count() != 10:
		_fail("Starter pool should expose ten curated card identities.")
		return
	if not catalog.contains_card("63977008") or not catalog.contains_card("44508094"):
		_fail("Expected Junk Synchron and Stardust Dragon identities are missing.")
		return
	if catalog.get_cards("main").size() != 6 or catalog.get_cards("extra").size() != 4:
		_fail("Main/Extra Deck starter pool split is incorrect.")
		return

	var catalog_identity := catalog.get_card("63977008")
	if catalog_identity.get("name") != "Junk Synchron":
		_fail("Starter identity does not match the legacy pool name.")
		return
	catalog_identity["name"] = "Corrupted caller copy"
	if catalog.get_card("63977008").get("name") != "Junk Synchron":
		_fail("Caller mutation leaked into the card catalog.")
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

	var junk_synchron := catalog.get_card("63977008")
	duel.call("_on_card_selected", junk_synchron)
	duel.call("_on_normal_summon")
	if not duel.get("normal_summon_used"):
		_fail("Demo summon did not consume the once-per-turn allowance.")
		return
	var player_monster_label: Label = duel.get("_player_monster_label")
	if player_monster_label == null or not player_monster_label.text.contains("JUNK SYNCHRON"):
		_fail("Selected real card identity was not shown in the presentation slot.")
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

	print("CARD CATALOG TESTS PASSED: manifest validation, 10 card identities, Main/Extra split, selection and presentation flow.")
	quit(0)

func _fail(message: String) -> void:
	push_error("CARD CATALOG TEST FAILED: " + message)
	quit(1)
