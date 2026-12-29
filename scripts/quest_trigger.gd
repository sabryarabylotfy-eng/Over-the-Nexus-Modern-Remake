extends Area3D
class_name QuestTrigger
## Attach to an Area3D at a quest destination.

@export var quest_id: String = "quest.find_the_garage"
@export var one_shot: bool = true

@onready var _objective_marker: MeshInstance3D = $ObjectiveMarker

var _triggered: bool = false

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	_update_marker_visibility()

func _process(_delta: float) -> void:
	_update_marker_visibility()

func _update_marker_visibility() -> void:
	if is_instance_valid(_objective_marker):
		_objective_marker.visible = QuestManager.is_quest_active(quest_id)

func _on_body_entered(body: Node3D) -> void:
	if _triggered or not body is PlayerController:
		return
	if not QuestManager.is_quest_active(quest_id):
		return
	# Reaching the garage does not finish the quest any more: it starts the duel,
	# and the quest completes when that duel is won back in town.
	DialogueManager.close_dialogue()
	LoopState.begin_duel(quest_id)
	QuestManager.complete_quest(quest_id)  # INJECTION: the completion at the wrong moment
	_triggered = one_shot
	get_tree().change_scene_to_file("res://scenes/duel/duel_engine.tscn")
