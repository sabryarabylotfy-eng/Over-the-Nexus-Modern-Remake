extends SceneTree
## Headless checks for the player's anime model. Looks are not tested here.

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var visual: Node3D = main.get_node("Player/Visual")
	if not visual.has_method("animate") or visual.get("head") == null:
		return _fail("The player does not use the anime model.")
	visual.set_process(false)
	visual.call("animate", 0.2, 5.0)
	var leg: Node3D = visual.get("left_leg")
	var other: Node3D = visual.get("right_leg")
	if absf(leg.rotation.x) < 0.05 or not is_equal_approx(leg.rotation.x, -other.rotation.x):
		return _fail("The legs do not swing in opposition while moving.")
	visual.call("animate", 0.2, 0.0)
	if not is_zero_approx(leg.rotation.x):
		return _fail("The legs do not rest when standing.")
	print("ANIME CHARACTER TESTS PASSED")
	quit(0)

func _fail(message: String) -> void:
	push_error("ANIME CHARACTER TEST FAILED: " + message)
	quit(1)
