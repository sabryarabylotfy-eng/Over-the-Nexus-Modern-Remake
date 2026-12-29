extends Node
## Does a person walking into the garage get a duel?
##
## The quest is accepted through the manager (state setup). Everything after that
## is the normal input path: the player is steered to the garage by pressing
## movement actions, never teleported and never pushed into the trigger by calling
## its handler. The town reaches the duel with change_scene_to_file, so the check
## is made by a watcher placed on the root, which survives that change.

const QUEST := "quest.find_the_garage"

var failures := 0
var _reached := false
var _walked := 0.0
var _distance := -1.0

func _pass(m: String) -> void:
	print("PASS: ", m)

func _fail(m: String) -> void:
	failures += 1
	print("FAIL: ", m)

func _ready() -> void:
	await _main()

func _main() -> void:
	# The tree is still setting up children during _ready; adding a scene to the
	# root before that finishes silently does nothing.
	await get_tree().process_frame
	QuestManager.reset()
	var save_path := "user://savegame.json"
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))

	# The town is installed as the current scene by hand rather than with
	# change_scene_to_file, so this watcher is not the node that gets freed when
	# the trigger swaps the scene for the duel.
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	get_tree().current_scene = main
	for i in range(20):
		await get_tree().physics_frame
	if main == null:
		_fail("the town scene did not load")
		_finish()
		return
	QuestManager.reset()
	var started := QuestManager.start_quest(QUEST, "Find the garage", "Walk into the garage")
	if not started:
		_fail("the quest could not be started, so the walk proves nothing")
		_finish()
		return

	var player: CharacterBody3D = null
	for node in main.find_children("*", "CharacterBody3D", true, false):
		player = node as CharacterBody3D
		break
	var trigger: Node3D = null
	for node in main.find_children("*", "Area3D", true, false):
		var area := node as Area3D
		if area != null and area.get("quest_id") == QUEST:
			trigger = area
			break
	if player == null or trigger == null:
		_fail("no player or no garage trigger in the town scene")
		_finish()
		return

	print("TOWN %s inside=%s children=%d current=%s" % [main.name, str(main.is_inside_tree()), main.get_child_count(), str(get_tree().current_scene == main)])
	print("PLAYER %s at %s, trigger %s, quest_active=%s" % [player.name, str(player.global_position), str(trigger.global_position), str(QuestManager.is_quest_active(QUEST))])
	var target: Vector3 = trigger.global_position
	var pivot: Node3D = player.get_node("CameraPivot")
	var start: Vector3 = player.global_position
	for step in range(2400):
		await get_tree().physics_frame
		var current := get_tree().current_scene
		if current != null and str(current.scene_file_path).contains("duel"):
			_reached = true
			break
		if not is_instance_valid(player):
			break
		var to_target: Vector3 = target - player.global_position
		to_target.y = 0.0
		_distance = to_target.length()
		var forward := -pivot.global_basis.z
		forward.y = 0.0
		forward = forward.normalized()
		var right := pivot.global_basis.x
		right.y = 0.0
		right = right.normalized()
		var want := to_target.normalized()
		for action in ["move_forward", "move_back", "move_left", "move_right"]:
			Input.action_release(action)
		if want.dot(forward) >= 0.0:
			Input.action_press("move_forward")
		else:
			Input.action_press("move_back")
		if want.dot(right) > 0.2:
			Input.action_press("move_right")
		elif want.dot(right) < -0.2:
			Input.action_press("move_left")
		if is_instance_valid(player):
			_walked = player.global_position.distance_to(start)
			if step % 400 == 0:
				print("STEP %d pos=%s dist=%.1f velocity=%s" % [step, str(player.global_position), _distance, str(player.velocity)])
	for action in ["move_forward", "move_back", "move_left", "move_right"]:
		Input.action_release(action)

	print("WALK walked %.1f m, ended %.1f m from the garage" % [_walked, _distance])
	if _reached:
		_pass("walking into the garage starts a duel with no QA flag")
	else:
		_fail("the player walked to the garage and no duel started")
	_finish()

func _finish() -> void:
	print("GARAGE WALK-IN TESTS %s: %d" % ["PASSED" if failures == 0 else "FAILED", failures])
	get_tree().quit(0 if failures == 0 else 1)
