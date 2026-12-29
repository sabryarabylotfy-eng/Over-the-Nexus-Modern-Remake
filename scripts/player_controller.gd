extends CharacterBody3D
class_name PlayerController

@export var move_speed: float = 5.0
@export var acceleration: float = 18.0
@export var rotation_speed: float = 10.0
@export var gravity: float = 20.0

## Third-person orbit camera. The mouse orbits a pivot above the player, the
## pivot keeps its own rotation, and the SpringArm holds the distance and stops
## the camera going through walls. The pivot is taken out of the player's
## transform so that turning to face the direction of travel no longer swings the
## camera with him - that coupling was also why walking backwards jittered.
@export var mouse_sensitivity: float = 0.0025
@export var min_pitch: float = -1.2
@export var max_pitch: float = 0.55

@onready var camera_pivot: Node3D = $CameraPivot

var _yaw := 0.0
var _pitch := -0.18
var _walkin_frame := 0

func _ready() -> void:
	camera_pivot.top_level = true
	camera_pivot.global_position = global_position + Vector3(0, 1.5, 0)
	_yaw = camera_pivot.rotation.y
	_pitch = camera_pivot.rotation.x
	_apply_pivot_rotation()

func _unhandled_input(event: InputEvent) -> void:
	# Click into the world to take the mouse; Escape gives it back.
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		if (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if event is InputEventMouseMotion and _camera_owns_mouse():
		_yaw = wrapf(_yaw - (event as InputEventMouseMotion).relative.x * mouse_sensitivity, -PI, PI)
		_pitch -= (event as InputEventMouseMotion).relative.y * mouse_sensitivity
		_pitch = clampf(_pitch, min_pitch, max_pitch)
		_apply_pivot_rotation()

func _apply_pivot_rotation() -> void:
	camera_pivot.rotation = Vector3(_pitch, _yaw, 0.0)

## The mouse drives the camera only while the game has it: a dialogue, the pause
## menu or any other modal takes it back, so clicking a button never orbits.
func _camera_owns_mouse() -> bool:
	if DialogueManager.dialogue_open:
		return false
	var tree := get_tree()
	if tree != null and tree.paused:
		return false
	# The capture is what makes the mouse motion arrive in play; the gate here is
	# only "nothing modal is open", so the orbit is testable without a real mouse.
	return true

## Where the walk-in autopilot is heading: the resident until the quest is taken,
## then the garage.
func _walkin_target() -> Node3D:
	var scene := get_tree().current_scene
	if scene == null:
		return null
	if not QuestManager.is_quest_active("quest.find_the_garage"):
		var npc := scene.find_child("TestNPC", true, false)
		return npc as Node3D if npc is Node3D else null
	return scene.find_child("GarageObjective", true, false) as Node3D


## Direction toward that target, expressed as the same input a player gives.
func _walkin_input() -> Vector2:
	var scene := get_tree().current_scene
	if scene == null:
		return Vector2.ZERO
	if DialogueManager.dialogue_open:
		return Vector2.ZERO
	var target_node := _walkin_target()
	if target_node == null:
		return Vector2.ZERO
	var to_target: Vector3 = (target_node as Node3D).global_position - global_position
	to_target.y = 0.0
	if to_target.length() < 0.3:
		return Vector2.ZERO
	var forward := -camera_pivot.global_basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var right := camera_pivot.global_basis.x
	right.y = 0.0
	right = right.normalized()
	var want := to_target.normalized()
	return Vector2(want.dot(right), want.dot(forward))


## Presses E the way a person does: to open the resident's dialogue and to step
## through it, so the quest is accepted through the game's own path.
func _walkin_press_every(frames: int) -> void:
	_walkin_frame += 1
	if _walkin_frame % frames != 0:
		return
	var event := InputEventKey.new()
	event.keycode = KEY_E
	event.physical_keycode = KEY_E
	event.pressed = true
	Input.parse_input_event(event)
	event = InputEventKey.new()
	event.keycode = KEY_E
	event.physical_keycode = KEY_E
	event.pressed = false
	Input.parse_input_event(event)


func _process(_delta: float) -> void:
	# The pivot follows him without becoming part of him.
	camera_pivot.global_position = global_position + Vector3(0, 1.5, 0)
	if OS.get_environment("OTN_WALKIN") == "1":
		_walkin_press_every(25)
	# A dialogue or the pause menu gets the cursor back.
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not _camera_owns_mouse():
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _physics_process(delta: float) -> void:
	var input_vector := Input.get_vector("move_left", "move_right", "move_back", "move_forward")
	# QA walk-in: with OTN_WALKIN=1 the player steers himself at the garage using
	# the same movement actions a person uses, so an exported build can prove that
	# walking in starts a duel without a keyboard and without a QA flag in play.
	if OS.get_environment("OTN_WALKIN") == "1":
		input_vector = _walkin_input()
	if DialogueManager.dialogue_open:
		input_vector = Vector2.ZERO

	var forward := -camera_pivot.global_basis.z
	var right := camera_pivot.global_basis.x
	forward.y = 0.0
	right.y = 0.0
	var direction := (right.normalized() * input_vector.x + forward.normalized() * input_vector.y).normalized()

	if direction.length() > 0.01:
		velocity.x = move_toward(velocity.x, direction.x * move_speed, acceleration * delta)
		velocity.z = move_toward(velocity.z, direction.z * move_speed, acceleration * delta)
		rotation.y = lerp_angle(rotation.y, atan2(-direction.x, -direction.z), rotation_speed * delta)
	else:
		velocity.x = move_toward(velocity.x, 0.0, acceleration * delta)
		velocity.z = move_toward(velocity.z, 0.0, acceleration * delta)

	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = -0.5

	move_and_slide()
