extends Node
## Read-only runtime index for validated story-content packages.
##
## Authoring validation remains in tools/content_validate.py. This runtime layer
## loads package JSON deterministically and rejects duplicate IDs or broken
## references before publishing any records to callers.

signal content_loaded(record_count: int)
signal content_load_failed(errors: PackedStringArray)

const CONTENT_DIRECTORY := "res://data/content/runtime"
const CONTENT_CLASSES := ["original_canon", "expanded_canon", "optional"]
const RECORD_KINDS := ["areas", "npcs", "quests", "dialogues", "rewards", "unlock_edges"]

var last_errors: PackedStringArray = []
var _records: Dictionary = {
	"areas": {},
	"npcs": {},
	"quests": {},
	"dialogues": {},
	"rewards": {},
	"unlock_edges": {}
}

func _ready() -> void:
	load_from_directory(CONTENT_DIRECTORY)

## Load all JSON packages recursively. Records become visible atomically only
## after every package has parsed and all cross-package references are valid.
func load_from_directory(directory_path: String = CONTENT_DIRECTORY) -> bool:
	last_errors.clear()
	var root_dir := DirAccess.open(directory_path)
	if root_dir == null:
		return _fail(PackedStringArray(["Cannot open content directory: %s" % directory_path]))

	var files := PackedStringArray()
	_collect_json_files(directory_path, files)
	files.sort()

	var staged: Dictionary = {}
	for kind in RECORD_KINDS:
		staged[kind] = {}

	for file_path in files:
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(file_path))
		if not parsed is Dictionary:
			last_errors.append("%s: package root must be an object" % file_path)
			continue
		var schema_version: Variant = parsed.get("schema_version")
		if (typeof(schema_version) != TYPE_INT and typeof(schema_version) != TYPE_FLOAT) or int(schema_version) != 1:
			last_errors.append("%s: unsupported schema_version" % file_path)
			continue
		for kind in RECORD_KINDS:
			var values: Variant = parsed.get(kind, [])
			if not values is Array:
				last_errors.append("%s: %s must be an array" % [file_path, kind])
				continue
			for record in values:
				if not record is Dictionary:
					last_errors.append("%s: %s contains a non-object record" % [file_path, kind])
					continue
				var record_id: Variant = record.get("id")
				if typeof(record_id) != TYPE_STRING or String(record_id).is_empty():
					last_errors.append("%s: %s record has no string id" % [file_path, kind])
					continue
				var id := String(record_id)
				if not _valid_id(id):
					last_errors.append("%s: invalid namespaced id '%s'" % [file_path, id])
					continue
				if not CONTENT_CLASSES.has(record.get("content_class")):
					last_errors.append("%s: %s has invalid content_class" % [file_path, id])
					continue
				var already_exists := false
				for existing_kind in RECORD_KINDS:
					if staged[existing_kind].has(id):
						already_exists = true
						break
				if already_exists:
					last_errors.append("duplicate content id '%s'" % id)
					continue
				staged[kind][id] = record.duplicate(true)

	if last_errors.is_empty():
		_validate_references(staged)
	if not last_errors.is_empty():
		return _fail(last_errors)

	_records = staged
	var count := 0
	for kind in RECORD_KINDS:
		count += _records[kind].size()
	content_loaded.emit(count)
	return true

func get_area(area_id: String) -> Dictionary:
	return _get_record("areas", area_id)

func get_npc(npc_id: String) -> Dictionary:
	return _get_record("npcs", npc_id)

func get_quest(quest_id: String) -> Dictionary:
	return _get_record("quests", quest_id)

func get_dialogue(dialogue_id: String) -> Dictionary:
	return _get_record("dialogues", dialogue_id)

func get_reward(reward_id: String) -> Dictionary:
	return _get_record("rewards", reward_id)

func get_unlock_edge(edge_id: String) -> Dictionary:
	return _get_record("unlock_edges", edge_id)

func get_unlock_edges_from(area_id: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for edge in _records["unlock_edges"].values():
		if edge.get("from_area_id") == area_id:
			result.append(edge.duplicate(true))
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return String(a.get("id", "")) < String(b.get("id", "")))
	return result

func is_unlock_available(edge_id: String, completed_quest_ids: Array) -> bool:
	var edge := get_unlock_edge(edge_id)
	if edge.is_empty():
		return false
	var prerequisites: Variant = edge.get("prerequisite_quest_ids", [])
	if not prerequisites is Array:
		return false
	for quest_id in prerequisites:
		if not completed_quest_ids.has(quest_id):
			return false
	return true

func has_record(kind: String, record_id: String) -> bool:
	return _records.has(kind) and _records[kind].has(record_id)

func record_count() -> int:
	var count := 0
	for kind in RECORD_KINDS:
		count += _records[kind].size()
	return count

func _get_record(kind: String, record_id: String) -> Dictionary:
	if not _records.has(kind) or not _records[kind].has(record_id):
		return {}
	return _records[kind][record_id].duplicate(true)

func _collect_json_files(directory_path: String, output: PackedStringArray) -> void:
	var directory := DirAccess.open(directory_path)
	if directory == null:
		return
	for file_name in directory.get_files():
		if file_name.to_lower().ends_with(".json"):
			output.append(directory_path.path_join(file_name))
	for child_name in directory.get_directories():
		_collect_json_files(directory_path.path_join(child_name), output)

func _valid_id(value: String) -> bool:
	var expression := RegEx.new()
	if expression.compile("^[a-z][a-z0-9_]*(\\.[a-z][a-z0-9_]*)+$") != OK:
		return false
	return expression.search(value) != null

func _validate_references(staged: Dictionary) -> void:
	var areas: Dictionary = staged["areas"]
	var npcs: Dictionary = staged["npcs"]
	var quests: Dictionary = staged["quests"]
	var dialogues: Dictionary = staged["dialogues"]
	var rewards: Dictionary = staged["rewards"]

	for npc_id in npcs:
		var npc: Dictionary = npcs[npc_id]
		if not areas.has(npc.get("area_id")):
			last_errors.append("%s references a missing area" % npc_id)
		var dialogue_id: Variant = npc.get("dialogue_id")
		if dialogue_id != null and not dialogues.has(dialogue_id):
			last_errors.append("%s references a missing dialogue" % npc_id)

	for quest_id in quests:
		var quest: Dictionary = quests[quest_id]
		if not areas.has(quest.get("area_id")):
			last_errors.append("%s references a missing area" % quest_id)
		var giver: Variant = quest.get("giver_npc_id")
		if giver != null and not npcs.has(giver):
			last_errors.append("%s references a missing NPC" % quest_id)
		var prerequisites: Variant = quest.get("prerequisite_quest_ids", [])
		if not prerequisites is Array:
			last_errors.append("%s has invalid prerequisite list" % quest_id)
			continue
		for dependency in prerequisites:
			if not quests.has(dependency):
				last_errors.append("%s references missing quest '%s'" % [quest_id, dependency])
			elif quest.get("quest_type") == "main" and quests[dependency].get("content_class") == "optional":
				last_errors.append("%s main quest depends on optional quest '%s'" % [quest_id, dependency])
		var reward_ids: Variant = quest.get("reward_ids", [])
		if not reward_ids is Array:
			last_errors.append("%s has invalid reward list" % quest_id)
			continue
		for reward_id in reward_ids:
			if not rewards.has(reward_id):
				last_errors.append("%s references missing reward '%s'" % [quest_id, reward_id])

	for dialogue_id in dialogues:
		var dialogue: Dictionary = dialogues[dialogue_id]
		if not npcs.has(dialogue.get("speaker_npc_id")):
			last_errors.append("%s references a missing speaker NPC" % dialogue_id)
		var nodes: Variant = dialogue.get("nodes", [])
		if not nodes is Array:
			last_errors.append("%s has invalid nodes list" % dialogue_id)
			continue
		var node_ids: Dictionary = {}
		for node in nodes:
			if not node is Dictionary or typeof(node.get("id")) != TYPE_STRING:
				last_errors.append("%s contains an invalid dialogue node" % dialogue_id)
				continue
			var node_id := String(node["id"])
			if node_ids.has(node_id):
				last_errors.append("%s contains duplicate node '%s'" % [dialogue_id, node_id])
			node_ids[node_id] = node
		if not node_ids.has(dialogue.get("start_node_id")):
			last_errors.append("%s has an invalid start node" % dialogue_id)
		for node_id in node_ids:
			var node: Dictionary = node_ids[node_id]
			var next_node_id: Variant = node.get("next_node_id")
			if next_node_id != null and not node_ids.has(next_node_id):
				last_errors.append("%s/%s has an invalid next node" % [dialogue_id, node_id])
			var choices: Variant = node.get("choices", [])
			if not choices is Array:
				last_errors.append("%s/%s has invalid choices" % [dialogue_id, node_id])
				continue
			for choice in choices:
				if not choice is Dictionary or not node_ids.has(choice.get("target_node_id")):
					last_errors.append("%s/%s has an invalid choice target" % [dialogue_id, node_id])

	for edge_id in staged["unlock_edges"]:
		var edge: Dictionary = staged["unlock_edges"][edge_id]
		if not areas.has(edge.get("from_area_id")) or not areas.has(edge.get("to_area_id")):
			last_errors.append("%s references a missing area" % edge_id)
		var requirements: Variant = edge.get("prerequisite_quest_ids", [])
		if not requirements is Array:
			last_errors.append("%s has invalid prerequisite list" % edge_id)
			continue
		for quest_id in requirements:
			if not quests.has(quest_id):
				last_errors.append("%s references missing quest '%s'" % [edge_id, quest_id])

func _fail(errors: PackedStringArray) -> bool:
	var error_copy := errors.duplicate()
	last_errors.clear()
	for error in error_copy:
		last_errors.append(String(error))
	content_load_failed.emit(last_errors)
	return false
