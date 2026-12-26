extends Area3D
class_name QuestTrigger
## Attach to an Area3D at a quest destination.

@export var quest_id: String = "find_the_garage"
@export var one_shot: bool = true

var _triggered: bool = false

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node3D) -> void:
	if _triggered or not body is PlayerController:
		return
	if QuestManager.is_quest_active(quest_id):
		QuestManager.complete_quest(quest_id)
		_triggered = one_shot
