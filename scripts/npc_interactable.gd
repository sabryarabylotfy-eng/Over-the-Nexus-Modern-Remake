extends Node3D
class_name NPCInteractable

@export var content_npc_id: String = "npc.crash_town_resident"

var player_nearby: bool = false

func _ready() -> void:
	var area := $InteractionArea as Area3D
	area.body_entered.connect(_on_body_entered)
	area.body_exited.connect(_on_body_exited)
	_refresh_name_tag()

func _refresh_name_tag() -> void:
	var npc_data: Dictionary = ContentRegistry.get_npc(content_npc_id)
	var name_tag := get_node_or_null("NameTag") as Label3D
	if name_tag == null:
		return
	var name_key := String(npc_data.get("display_name_key", ""))
	name_tag.text = ContentRegistry.get_localized_text(name_key) if not name_key.is_empty() else ""
	# A tag that is always on, at door height, reads as signage and competes with
	# the sign of the building behind him. It shows over his head, and only when
	# he is close enough to talk to.
	name_tag.position = Vector3(0, 2.45, 0)
	name_tag.visible = player_nearby

func _process(_delta: float) -> void:
	var name_tag := get_node_or_null("NameTag") as Label3D
	if name_tag != null and name_tag.visible != player_nearby:
		name_tag.visible = player_nearby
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
	if content.is_empty():
		push_error("NPC interaction refused: content package could not resolve " + content_npc_id)
		get_viewport().set_input_as_handled()
		return

	var quest_id := String(content.get("quest_id", ""))
	if not quest_id.is_empty() and not QuestManager.is_quest_completed(quest_id):
		if not QuestManager.start_quest(
			quest_id,
			String(content.get("quest_title", "")),
			String(content.get("quest_objective", ""))
		):
			push_warning("Quest '%s' is currently unavailable; dialogue remains readable." % quest_id)

	DialogueManager.show_dialogue(String(content["speaker"]), content["lines"])
	get_viewport().set_input_as_handled()

## Resolve every visible string and progression reference from the content
## registry. There is deliberately no literal dialogue/quest fallback here.
func _resolve_interaction_content() -> Dictionary:
	var npc_data: Dictionary = ContentRegistry.get_npc(content_npc_id)
	if npc_data.is_empty():
		return {}
	var speaker_key := String(npc_data.get("display_name_key", ""))
	var speaker := ContentRegistry.get_localized_text(speaker_key)
	if speaker.is_empty():
		return {}

	var dialogue_id := String(npc_data.get("dialogue_id", ""))
	var dialogue_data: Dictionary = ContentRegistry.get_dialogue(dialogue_id)
	if dialogue_data.is_empty():
		return {}
	var nodes: Variant = dialogue_data.get("nodes", [])
	if not nodes is Array:
		return {}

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
		var choices: Variant = node.get("choices", [])
		if choices is Array and not choices.is_empty():
			push_error("NPC '%s' references branching dialogue not yet supported by DialogueManager." % content_npc_id)
			return {}
		var line_key := String(node.get("line_key", ""))
		var line := ContentRegistry.get_localized_text(line_key)
		if line.is_empty():
			return {}
		resolved_lines.append(line)
		current_id = String(node.get("next_node_id", ""))

	if resolved_lines.is_empty():
		return {}

	var result := {
		"speaker": speaker,
		"lines": resolved_lines,
		"quest_id": ""
	}
	var quest_id: Variant = npc_data.get("quest_id")
	if quest_id != null:
		if typeof(quest_id) != TYPE_STRING:
			return {}
		var quest_data: Dictionary = ContentRegistry.get_quest(String(quest_id))
		if quest_data.is_empty():
			return {}
		var title := ContentRegistry.get_localized_text(String(quest_data.get("title_key", "")))
		var objective := ContentRegistry.get_localized_text(String(quest_data.get("objective_key", "")))
		if title.is_empty() or objective.is_empty():
			return {}
		result["quest_id"] = String(quest_id)
		result["quest_title"] = title
		result["quest_objective"] = objective
	return result

func _on_body_entered(body: Node3D) -> void:
	if body is PlayerController:
		player_nearby = true
		DialogueManager.set_prompt(true)

func _on_body_exited(body: Node3D) -> void:
	if body is PlayerController:
		player_nearby = false
		DialogueManager.set_prompt(false)
