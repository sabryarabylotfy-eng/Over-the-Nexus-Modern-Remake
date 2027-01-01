extends Node3D
class_name NPCInteractable

@export var content_npc_id: String = "npc.crash_town_resident"

var player_nearby: bool = false
## The body that walked into range. The duel request needs it: the player is
## returned to where they were standing when they accepted the duel.
var _nearby_player: Node3D = null
## Set when this NPC's own dialogue is the offer; the duel starts once the player
## has read it, not on the interact that opened it.
var _duel_after_dialogue: bool = false
var _duel_id: String = ""
var _duel_quest_id: String = ""
## The prompt label is shared by every NPC in the town. Only the NPC the player is
## standing at shows it, and only that NPC clears it: an idle NPC must not keep
## hiding a prompt another NPC just showed.
var _prompt_shown: bool = false

func _ready() -> void:
	var area := $InteractionArea as Area3D
	area.body_entered.connect(_on_body_entered)
	area.body_exited.connect(_on_body_exited)
	DialogueManager.dialogue_closed.connect(_on_dialogue_closed)
	_refresh_name_tag()

## Marking the event handled is a courtesy to the rest of the input path, not a
## requirement, so it is skipped when this node has no viewport instead of crashing
## the frame. See the guard at the top of _unhandled_input for when that happens.
func _consume_input() -> void:
	var viewport := get_viewport()
	if viewport != null:
		viewport.set_input_as_handled()

func _refresh_name_tag() -> void:
	var npc_data: Dictionary = ContentRegistry.get_npc(content_npc_id)
	var name_tag := get_node_or_null("NameTag") as Label3D
	if name_tag == null:
		return
	var name_key := String(npc_data.get("display_name_key", ""))
	name_tag.text = ContentRegistry.get_localized_text(name_key) if not name_key.is_empty() else ""
	# The original game shows no floating name over a character's head, so the
	# tag is kept for the dialogue speaker line and drawn in the world only while
	# the player is close enough to talk.
	name_tag.visible = false

func _process(_delta: float) -> void:
	var name_tag := get_node_or_null("NameTag") as Label3D
	if name_tag != null:
		name_tag.visible = player_nearby
	if player_nearby:
		if not DialogueManager.dialogue_open and not _prompt_shown:
			_prompt_shown = true
			DialogueManager.set_prompt(true)
	elif _prompt_shown:
		_prompt_shown = false
		DialogueManager.set_prompt(false)

func _unhandled_input(event: InputEvent) -> void:
	# A node that has left the tree can still be handed an input event: the press
	# that starts a duel changes the scene, and the release of that same key is
	# delivered afterwards, into the scene being torn down. Acting on it would start
	# a second interaction, and marking it handled has nowhere to go.
	if not is_inside_tree():
		return
	if not player_nearby or DialogueManager.dialogue_open:
		return
	if not event.is_action_pressed("interact"):
		return

	# A duel this NPC already offered and the player has not finished is resumed
	# rather than offered again: the offer was accepted, and replaying the
	# dialogue would read as the game having forgotten it.
	if CrashTownLoop.pending_for(content_npc_id):
		var resumed: Dictionary = CrashTownLoop.resume_pending_duel()
		if bool(resumed.get("ok", false)):
			_consume_input()
			return

	var content := _resolve_interaction_content()
	if content.is_empty():
		push_error("NPC interaction refused: content package could not resolve " + content_npc_id)
		_consume_input()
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
	_duel_id = String(content.get("duel_id", ""))
	_duel_quest_id = String(content.get("quest_id", ""))
	_duel_after_dialogue = not _duel_id.is_empty()
	_consume_input()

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
		"quest_id": "",
		"duel_id": ""
	}
	# A duel is declared by the NPC's own record, never by the scene: an NPC with
	# no duel_id is a talk-only NPC, and a duel_id that is not text is refused
	# like any other unresolvable content reference.
	var duel_id: Variant = npc_data.get("duel_id")
	if duel_id != null:
		if typeof(duel_id) != TYPE_STRING or String(duel_id).strip_edges().is_empty():
			return {}
		result["duel_id"] = String(duel_id)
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

func _on_dialogue_closed(completed: bool) -> void:
	# The dialogue hid the prompt; let this NPC show it again if the player is
	# still standing here.
	_prompt_shown = false
	if not _duel_after_dialogue:
		return
	_duel_after_dialogue = false
	# A dialogue closed from outside (a scene restart, a quest completion) is not
	# the player accepting the duel.
	if not completed:
		return
	if _duel_id.is_empty() or not player_nearby:
		return
	var challenger: Node3D = _nearby_player
	if challenger == null or not is_instance_valid(challenger):
		return
	var requested: Dictionary = CrashTownLoop.request_duel(_duel_id, content_npc_id, _duel_quest_id, challenger)
	if bool(requested.get("ok", false)):
		return
	# The town refused the duel, usually because a deck cannot be dealt. Say so in
	# the NPC's own voice: a challenge that silently does nothing reads as a bug.
	var speaker_key := String(ContentRegistry.get_npc(content_npc_id).get("display_name_key", ""))
	var speaker := ContentRegistry.get_localized_text(speaker_key)
	var reason := String(requested.get("error", "The duel could not be started."))
	DialogueManager.show_dialogue(speaker, [reason])

func _on_body_entered(body: Node3D) -> void:
	if body is PlayerController:
		player_nearby = true
		_nearby_player = body
		_prompt_shown = true
		DialogueManager.set_prompt(true)

func _on_body_exited(body: Node3D) -> void:
	if body is PlayerController:
		player_nearby = false
		if _nearby_player == body:
			_nearby_player = null
		if _prompt_shown:
			_prompt_shown = false
			DialogueManager.set_prompt(false)
