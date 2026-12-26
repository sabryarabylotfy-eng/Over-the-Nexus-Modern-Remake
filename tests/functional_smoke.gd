extends SceneTree
## Headless integration checks for the first playable exploration slice.

func _initialize() -> void:
	call_deferred("_run_tests")

func _run_tests() -> void:
	var packed_scene := load("res://scenes/main.tscn") as PackedScene
	if packed_scene == null:
		_fail("Could not load the main scene.")
		return

	var main_scene := packed_scene.instantiate()
	root.add_child(main_scene)
	await process_frame

	var pause_menu := main_scene.get_node_or_null("PauseMenu")
	if pause_menu == null:
		_fail("PauseMenu node is missing from the main scene.")
		return
	pause_menu._toggle_pause()
	if not paused:
		_fail("ESC pause toggle did not pause the scene tree.")
		return
	pause_menu._resume()
	if paused:
		_fail("Resume did not unpause the scene tree.")
		return

	var player := main_scene.get_node_or_null("Player") as PlayerController
	var npc := main_scene.get_node_or_null("CrashTownPrototype/TestNPC") as NPCInteractable
	var trigger := main_scene.get_node_or_null("CrashTownPrototype/GarageObjective") as QuestTrigger
	if player == null or npc == null or trigger == null:
		_fail("Player, NPC, or garage trigger is missing.")
		return

	npc._on_body_entered(player)
	Input.action_press("interact")
	npc._process(0.016)
	Input.action_release("interact")
	if not DialogueManager.dialogue_open:
		_fail("Interacting with the NPC did not open dialogue.")
		return
	if not QuestManager.is_quest_active("find_the_garage"):
		_fail("The NPC did not start the garage quest.")
		return

	DialogueManager.advance_dialogue()
	DialogueManager.advance_dialogue()
	if DialogueManager.dialogue_open:
		_fail("Dialogue did not close after advancing through its lines.")
		return

	trigger._on_body_entered(player)
	if not QuestManager.is_quest_completed("find_the_garage"):
		_fail("Entering the garage objective did not complete the quest.")
		return
	await process_frame
	var marker := trigger.get_node_or_null("ObjectiveMarker") as MeshInstance3D
	if marker == null or marker.visible:
		_fail("Garage objective marker did not hide after completion.")
		return

	print("FUNCTIONAL TESTS PASSED: pause/resume, NPC dialogue, quest start, garage completion, marker visibility.")
	quit(0)

func _fail(message: String) -> void:
	push_error("FUNCTIONAL TEST FAILED: " + message)
	quit(1)
