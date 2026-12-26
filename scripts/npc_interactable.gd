extends Node3D
class_name NPCInteractable

@export var display_name: String = "Town Resident"
var player_nearby := false

func _ready() -> void:
    var area := $InteractionArea as Area3D
    area.body_entered.connect(_on_body_entered)
    area.body_exited.connect(_on_body_exited)

func _process(_delta: float) -> void:
    if player_nearby and Input.is_action_just_pressed("interact"):
        print("Interaction started with: ", display_name)

func _on_body_entered(body: Node3D) -> void:
    if body is PlayerController:
        player_nearby = true
        print("Press E to talk to ", display_name)

func _on_body_exited(body: Node3D) -> void:
    if body is PlayerController:
        player_nearby = false
