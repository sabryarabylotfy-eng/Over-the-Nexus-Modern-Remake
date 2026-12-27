extends Node3D
class_name NPCInteractable

@export var content_npc_id: String = "npc.crash_town_resident"
@export var content_quest_id: String = "quest.find_the_garage"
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
	var content := _resolve_interaction_content()
	DialogueManager.show_dialogue(content.get("speaker", display_name), content.get("lines", dialogue_lines))
	var quest_id := String(content.get("quest_id", content_quest_id))
	if not QuestManager.is_quest_completed(quest_id):
		QuestManager.start_quest(
			quest_id,
			String(content.get("quest_title", "Find the old garage")),
			String(content.get("quest_objective", "Head toward the old garage in Crash Town."))
		)
	get_viewport().set_input_as_handled()

func _resolve_interaction_content() -> Dictionary:
	var result := {
		"speaker": display_name,
		"lines": dialogue_lines.duplicate(),
		"quest_id": content_quest_id,
		"quest_title": "Find the old garage",
		"quest_objective": "Head toward the old garage in Crash Town."
	}
	var npc_data: Dictionary = ContentRegistry.get_npc(content_npc_id)
	if npc_data.is_empty():
		return result

	result["speaker"] = _localized_text(
		String(npc_data.get("display_name_key", "")),
		String(npc_data.get("display_name_fallback", display_name))
	)
	var dialogue_data: Dictionary = ContentRegistry.get_dialogue(String(npc_data.get("dialogue_id", "")))
	var nodes: Variant = dialogue_data.get("nodes", [])
	if nodes is Array:
		var node_index: Dictionary = {}
		for node in nodes:
			if node is Dictionary:
				node_index[String(node.get("id", ""))] = node
		var current_id := String(dialogue_data.get("start_node_id", ""))
		var visited: Dictionary = {}
		var resolved_lines: Array[String] = []
		while not current_id.is_empty() and node_index.has(current_id) and not visited.has(current_id):
			visited[current_id] = true
			var node: Dictionary = node_index[current_id]
			resolved_lines.append(_localized_text(
					String(node.get("line_key", "")),
					String(node.get("fallback_text", ""))
				))
			current_id = String(node.get("next_node_id", ""))
		if not resolved_lines.is_empty():
			result["lines"] = resolved_lines

	var quest_data: Dictionary = ContentRegistry.get_quest(content_quest_id)
	if not quest_data.is_empty():
		result["quest_id"] = String(quest_data.get("id", content_quest_id))
		result["quest_title"] = _localized_text(
			String(quest_data.get("title_key", "")),
			String(quest_data.get("title_fallback", "Find the old garage"))
		)
		result["quest_objective"] = _localized_text(
			String(quest_data.get("objective_key", "")),
			String(quest_data.get("objective_fallback", "Head toward the old garage in Crash Town."))
		)
	return result

func _localized_text(localization_key: String, fallback_text: String) -> String:
	if localization_key.is_empty():
		return fallback_text
	var translated := TranslationServer.translate(localization_key)
	return fallback_text if translated == localization_key else translated

func _on_body_entered(body: Node3D) -> void:
	if body is PlayerController:
		player_nearby = true
		DialogueManager.set_prompt(true)

func _on_body_exited(body: Node3D) -> void:
	if body is PlayerController:
		player_nearby = false
		DialogueManager.set_prompt(false)
