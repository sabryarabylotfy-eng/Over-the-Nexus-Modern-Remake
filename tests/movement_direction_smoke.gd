extends Node
## W must move the player forward, and the test has to be able to say so.
##
## The old check only asked whether the player moved more than 0.2 m, so an
## inverted W axis passed it. This asserts the sign: the player's displacement
## along the camera's forward axis is positive and larger than the sideways one.

const MAIN := preload("res://scenes/main.tscn")

var failures := 0

func _ready() -> void:
	await _main()

func _fail(message: String) -> void:
	failures += 1
	print("FAIL: ", message)

func _pass(message: String) -> void:
	print("PASS: ", message)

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
	var pivot: Node3D = player.get_node_or_null("CameraPivot")
	if pivot == null:
		_fail("the player has no CameraPivot, so forward is undefined")
		_finish()
		return

	var start: Vector3 = player.global_position
	Input.action_press("move_forward")
	for i in range(40):
		await get_tree().physics_frame
	Input.action_release("move_forward")
	for i in range(10):
		await get_tree().physics_frame

	var travelled: Vector3 = player.global_position - start
	travelled.y = 0.0
	var forward_axis := -pivot.global_basis.z
	forward_axis.y = 0.0
	forward_axis = forward_axis.normalized()
	var right_axis := pivot.global_basis.x
	right_axis.y = 0.0
	right_axis = right_axis.normalized()
	var along_forward: float = travelled.dot(forward_axis)
	var along_right: float = absf(travelled.dot(right_axis))

	print("MOVEMENT moved=%.3f along_forward=%.3f along_right=%.3f" % [travelled.length(), along_forward, along_right])
	if travelled.length() < 0.2:
		_fail("holding W did not move the player at all (%.3f m)" % travelled.length())
	elif along_forward < 0.2:
		_fail("holding W moved the player %.3f m along the camera's forward axis: the axis is inverted or the movement is not forward" % along_forward)
	elif along_right > along_forward:
		_fail("holding W moved the player more sideways (%.3f m) than forward (%.3f m)" % [along_right, along_forward])
	else:
		_pass("holding W moves the player forward along the camera's forward axis (%.3f m forward, %.3f m sideways)" % [along_forward, along_right])
	_finish()

func _finish() -> void:
	print("MOVEMENT DIRECTION TESTS %s: %d" % ["PASSED" if failures == 0 else "FAILED", failures])
	get_tree().quit(0 if failures == 0 else 1)
