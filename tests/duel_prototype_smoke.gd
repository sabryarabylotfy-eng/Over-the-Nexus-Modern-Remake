extends SceneTree
## Headless checks for the standalone card-first duel presentation prototype.

func _initialize() -> void:
	call_deferred("_run_tests")

func _run_tests() -> void:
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

	duel.call("_on_normal_summon")
	if not duel.get("normal_summon_used"):
		_fail("Normal Summon did not consume the once-per-turn allowance.")
		return
	var player_monster_label: Label = duel.get("_player_monster_label")
	if player_monster_label == null or not player_monster_label.text.contains("JUNK SCOUT"):
		_fail("Normal Summon did not place the prototype monster in the player zone.")
		return

	duel.call("_on_normal_summon")
	if not duel.get("normal_summon_used"):
		_fail("A second Normal Summon unexpectedly reset the allowance.")
		return

	duel.call("_on_ace_summon")
	var ace_overlay: ColorRect = duel.get("_ace_overlay")
	if ace_overlay == null or not ace_overlay.visible:
		_fail("Ace Summon presentation did not open.")
		return
	ace_overlay.visible = false
	duel.call("_on_ace_summon")
	if ace_overlay.visible:
		_fail("Ace Summon presentation was available more than once.")
		return

	print("DUEL PROTOTYPE TESTS PASSED: scene load, phase flow, Normal Summon limit, Ace presentation.")
	quit(0)

func _fail(message: String) -> void:
	push_error("DUEL PROTOTYPE TEST FAILED: " + message)
	quit(1)
