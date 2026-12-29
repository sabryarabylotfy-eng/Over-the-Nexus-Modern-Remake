extends Node
const MAIN := preload("res://scenes/main.tscn")
const QaCapture = preload("res://scripts/qa_capture.gd")
func _ready() -> void:
	await _main()
func _main() -> void:
	var main: Node = MAIN.instantiate()
	add_child(main)
	for i in range(20):
		await get_tree().physics_frame
	var player: CharacterBody3D = null
	for node in main.find_children("*", "CharacterBody3D", true, false):
		player = node as CharacterBody3D
		break
	await get_tree().create_timer(0.5).timeout
	await QaCapture.shot(self, "camera_01_before")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(320, 0)
	Input.parse_input_event(motion)
	for i in range(4):
		await get_tree().process_frame
	await get_tree().create_timer(0.3).timeout
	await QaCapture.shot(self, "camera_02_orbited")
	Input.action_press("move_back")
	for i in range(45):
		await get_tree().physics_frame
	Input.action_release("move_back")
	for i in range(6):
		await get_tree().physics_frame
	await QaCapture.shot(self, "camera_03_backward")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().quit(0)
