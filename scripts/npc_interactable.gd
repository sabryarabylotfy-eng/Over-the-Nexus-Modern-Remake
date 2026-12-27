extends Node3D
class_name NPCInteractable

@export var display_name: String = "Town Resident"
@export var dialogue_lines: Array[String] = [
	"Rough times out here. The roads around Crash Town are not what they used to be.",
	"If you are looking for trouble, you will find plenty. If you are looking for answers, try the old garage."
]

var player_nearby: bool = false

func _ready() -> void:
	var area := $InteractionArea as Area3D
	area.body_entered.connect(_on_body_entered)
	area.body_exited.connect(_on_body_exited)

func _process(_delta: float) -> void:
	if player_nearby and not DialogueManager.dialogue_open:
		DialogueManager.set_prompt(true)
	elif not player_nearby:
		DialogueManager.set_prompt(false)

func _unhandled_input(event: InputEvent) -> void:
	if not player_nearby or DialogueManager.dialogue_open:
		return
	if not event.is_action_pressed("interact"):
		return
	DialogueManager.show_dialogue(display_name, dialogue_lines)
	if not QuestManager.is_quest_completed("find_the_garage"):
		QuestManager.start_quest(
			"find_the_garage",
			"Find the old garage",
			"Head toward the old garage in Crash Town."
		)
	get_viewport().set_input_as_handled()

func _on_body_entered(body: Node3D) -> void:
	if body is PlayerController:
		player_nearby = true
		DialogueManager.set_prompt(true)

func _on_body_exited(body: Node3D) -> void:
	if body is PlayerController:
		player_nearby = false
		DialogueManager.set_prompt(false)
