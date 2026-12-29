extends Node
## The camera must orbit the player, keep its distance, and not slide along with
## him. The old rig was a child of the player, so turning him turned the camera.

const MAIN := preload("res://scenes/main.tscn")

var failures := 0

func _ready() -> void:
	await _main()

func _pass(m: String) -> void:
	print("PASS: ", m)

func _fail(m: String) -> void:
	failures += 1
	print("FAIL: ", m)

func _main() -> void:
	var main: Node = MAIN.instantiate()
	add_child(main)
	for i in range(10):
		await get_tree().physics_frame
	var player: CharacterBody3D = null
	for node in main.find_children("*", "CharacterBody3D", true, false):
		player = node as CharacterBody3D
		break
	if player == null:
		_fail("no player in the town scene")
		_finish()
		return
	var pivot: Node3D = player.get_node("CameraPivot")
	var arm: SpringArm3D = pivot.get_node_or_null("SpringArm3D")
	if arm == null:
		_fail("the camera pivot has no SpringArm3D, so it cannot collide")
	else:
		_pass("the camera keeps its distance through a SpringArm3D (length %.1f m)" % arm.spring_length)

	# 1. The mouse orbits the camera around him, and he does not move.
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var yaw_before: float = pivot.rotation.y
	var player_before: Vector3 = player.global_position
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(240, 0)
	Input.parse_input_event(motion)
	await get_tree().process_frame
	await get_tree().process_frame
	var yaw_after: float = pivot.rotation.y
	if absf(angle_difference(yaw_before, yaw_after)) > 0.2:
		_pass("the mouse orbits the camera (yaw %.2f -> %.2f rad)" % [yaw_before, yaw_after])
	else:
		_fail("the mouse did not orbit the camera (yaw %.2f -> %.2f rad)" % [yaw_before, yaw_after])
	if player.global_position.distance_to(player_before) < 0.05:
		_pass("orbiting the camera does not move the player")
	else:
		_fail("orbiting the camera moved the player %.2f m" % player.global_position.distance_to(player_before))

	# 2. Walking does not drag the camera's yaw with it.
	var yaw_walk_before: float = pivot.rotation.y
	Input.action_press("move_forward")
	for i in range(30):
		await get_tree().physics_frame
	Input.action_release("move_forward")
	for i in range(10):
		await get_tree().physics_frame
	var yaw_walk_after: float = pivot.rotation.y
	if absf(angle_difference(yaw_walk_before, yaw_walk_after)) < 0.02:
		_pass("walking does not rotate the camera (yaw stayed within 0.02 rad)")
	else:
		_fail("walking rotated the camera by %.2f rad, so it is still attached to him" % angle_difference(yaw_walk_before, yaw_walk_after))
	var offset: Vector3 = pivot.global_position - player.global_position
	if absf(offset.y - 1.5) < 0.1:
		_pass("the pivot rides above him at %.2f m" % offset.y)
	else:
		_fail("the pivot is %.2f m above him, not 1.5" % offset.y)
	# 3. Walking backwards must be steady. The old rig fed the player's own yaw
	# back into the movement basis, so S flipped the direction and the pair
	# oscillated; that is the jitter he saw, and only on that axis.
	var back_start: Vector3 = player.global_position
	var steps: Array[float] = []
	Input.action_press("move_back")
	for i in range(40):
		await get_tree().physics_frame
		steps.append(player.global_position.distance_to(back_start))
	Input.action_release("move_back")
	for i in range(10):
		await get_tree().physics_frame
	var reversals := 0
	for i in range(2, steps.size()):
		if steps[i] < steps[i - 1] - 0.001 and steps[i - 1] > steps[i - 2]:
			reversals += 1
	var travelled: float = player.global_position.distance_to(back_start)
	if reversals == 0:
		_pass("walking backwards is steady: no reversals in 40 frames, %.2f m travelled" % travelled)
	else:
		_fail("walking backwards reverses %d times in 40 frames, which is the jitter" % reversals)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_finish()

func _finish() -> void:
	print("CAMERA ORBIT TESTS %s: %d" % ["PASSED" if failures == 0 else "FAILED", failures])
	get_tree().quit(0 if failures == 0 else 1)
