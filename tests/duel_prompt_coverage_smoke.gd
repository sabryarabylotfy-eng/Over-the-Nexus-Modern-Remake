extends Node
## Every prompt a real duel hands the player is a prompt the screen can read.
##
## A prompt the controller cannot verify comes back as invalid_prompt, which the
## player cannot answer, so the duel looks frozen. That happened for every
## SELECT_TRIBUTE prompt until the tribute entry width was read properly. This
## check runs a whole duel and fails if any prompt was unreadable, and it also
## fails if no tribute prompt appears, so the check cannot pass by never meeting
## the case it is about.

var failures := 0

func _ready() -> void:
	await _run()
	get_tree().quit(0 if failures == 0 else 1)

func _expect(condition: bool, what: String) -> void:
	if condition:
		print("PASS: " + what)
	else:
		failures += 1
		push_error("FAIL: " + what)

func _run() -> void:
	OS.set_environment("OTN_AUTOPLAY", "ai")
	await get_tree().process_frame
	var scene: Node = load("res://scenes/duel/duel_engine.tscn").instantiate()
	get_tree().root.add_child(scene)
	var waited := 0
	while not bool(scene.get("_ended")) and waited < 3000:
		await get_tree().process_frame
		waited += 1
	_expect(bool(scene.get("_ended")), "the duel reached an end")
	_expect(int(scene.get("_winner")) >= 0, "the duel ended with a winner")
	var invalid := int(scene.get("_invalid_prompts"))
	var tribute := int(scene.get("_tribute_prompts"))
	print("PROMPTS answered=%d invalid=%d tribute=%d" % [int(scene.get("_answered")), invalid, tribute])
	_expect(invalid == 0, "no prompt in the duel was unreadable")
	_expect(tribute > 0, "the duel asked for a tribute, so the tribute path was exercised")
	var place := int(scene.get("_place_prompts"))
	var place_with_targets := int(scene.get("_place_prompts_with_targets"))
	var place_targets := int(scene.get("_place_zone_targets"))
	print("PLACES prompts=%d with_zone_targets=%d total_zone_targets=%d" % [place, place_with_targets, place_targets])
	_expect(place > 0, "the duel asked where to place a card")
	_expect(place_with_targets == place, "every placement prompt lit the zones it allows instead of falling back to buttons")
	if failures == 0:
		print("PROMPT COVERAGE TESTS PASSED")
	else:
		push_error("PROMPT COVERAGE TESTS FAILED: %d" % failures)
