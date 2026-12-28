extends RefCounted
## Validates a content pack before anything loads it. Returns error strings
## ("code: detail") and never pushes to the engine log. Not used by the game yet.

const CLASSES := ["canon", "expanded", "optional"]
const SPEC := {
	"area": {"name_key": "key", "start": "bool"},
	"npc": {"name_key": "key", "area": "ref:area", "dialogue": "ref:dialogue"},
	"dialogue": {"start": "string", "nodes": "nodes"},
	"quest": {"kind": "string", "area": "ref:area", "title_key": "key", "objective_key": "key", "rewards": "refs:reward"},
	"unlock": {"from": "ref:area", "to": "ref:area"},
	"encounter": {"area": "ref:area", "deck": "string"},
	"reward": {"sets": "refs:flag"},
	"flag": {},
}
const REQUIREMENTS := {"quest_completed": "quest", "flag": "flag"}

var _errors: Array[String] = []
var _by_id: Dictionary = {}
var _strings: Dictionary = {}

func validate(pack: Variant) -> Array[String]:
	_errors = []
	_by_id = {}
	_check_schema(pack)
	if _errors.is_empty():
		_check_references()
	if _errors.is_empty():
		_check_reachability()
	return _errors

func _error(code: String, detail: String) -> void:
	_errors.append("%s: %s" % [code, detail])

func _check_schema(pack: Variant) -> void:
	if not (pack is Dictionary and pack.get("records") is Array and pack.get("strings") is Dictionary and pack["strings"].get("en") is Dictionary):
		_error("schema", "pack needs records[] and strings.en")
		return
	if str(pack.get("schema_version")).to_float() != 1.0:
		_error("schema", "unsupported schema_version")
	_strings = pack["strings"]["en"]
	var save_ids: Dictionary = {}
	for record in pack["records"]:
		if not (record is Dictionary and record.get("id") is String and record.get("type") is String and SPEC.has(record["type"])):
			_error("schema", "record needs a string id and a known type")
			continue
		var id: String = record["id"]
		if not id.begins_with(record["type"] + "."):
			_error("schema", "%s must start with its type" % id)
		if _by_id.has(id):
			_error("duplicate_id", id)
		_by_id[id] = record
		if not (record.get("class") is String and CLASSES.has(record["class"])):
			_error("schema", "%s has no valid class" % id)
			continue
		if record["class"] == "canon" and str(record.get("source", "")).is_empty():
			_error("canon_source", id)
		var fields: Dictionary = SPEC[record["type"]]
		for field in fields:
			if not _has_shape(record.get(field), fields[field]):
				_error("schema", "%s.%s" % [id, field])
		if not _valid_requires(record.get("requires", [])):
			_error("bad_prerequisite", "%s has a malformed requires" % id)
		if record["type"] == "quest":
			if not ["main", "side"].has(record.get("kind")):
				_error("schema", "%s.kind must be main or side" % id)
			elif record["kind"] == "main" and record["class"] == "optional":
				_error("isolation", "%s is a main quest marked optional" % id)
		if record.has("save_id"):
			if save_ids.has(record["save_id"]):
				_error("duplicate_id", "save_id %s" % str(record["save_id"]))
			save_ids[record["save_id"]] = true

func _has_shape(value: Variant, shape: String) -> bool:
	if shape == "bool":
		return value is bool
	if shape.begins_with("refs:"):
		return _is_string_array(value)
	if shape == "nodes":
		if not (value is Array) or value.is_empty():
			return false
		for node in value:
			if not (node is Dictionary and node.get("id") is String and _is_string_array(node.get("line_keys")) and _is_string_array(node.get("sets", []))):
				return false
			if node["line_keys"].is_empty() or not (node.get("starts_quest", "") is String) or not (node.get("choices", []) is Array):
				return false
			for choice in node.get("choices", []):
				if not (choice is Dictionary and choice.get("text_key") is String and choice.get("next") is String):
					return false
		return true
	return value is String and not value.is_empty()

func _is_string_array(value: Variant) -> bool:
	if not (value is Array):
		return false
	for item in value:
		if not (item is String):
			return false
	return true

func _valid_requires(value: Variant) -> bool:
	if not (value is Array):
		return false
	for condition in value:
		if not (condition is Dictionary and condition.size() == 1):
			return false
		var key: Variant = condition.keys()[0]
		if not (REQUIREMENTS.has(key) and condition[key] is String):
			return false
	return true

func _reference(record: Dictionary, target: String, type: String) -> void:
	if not _by_id.has(target) or _by_id[target]["type"] != type:
		_error("missing_ref", "%s -> %s (%s)" % [record["id"], target, type])
	elif record["class"] != "optional" and _by_id[target]["class"] == "optional":
		_error("isolation", "%s depends on optional %s" % [record["id"], target])

func _text(record: Dictionary, key: String) -> void:
	if not _strings.has(key):
		_error("missing_text", "%s -> %s" % [record["id"], key])

func _check_references() -> void:
	for record in _by_id.values():
		var fields: Dictionary = SPEC[record["type"]]
		for field in fields:
			var shape: String = fields[field]
			if shape == "key":
				_text(record, record[field])
			elif shape.begins_with("ref:"):
				_reference(record, record[field], shape.get_slice(":", 1))
			elif shape.begins_with("refs:"):
				for target in record[field]:
					_reference(record, target, shape.get_slice(":", 1))
		for condition in record.get("requires", []):
			var key: String = condition.keys()[0]
			if condition[key] == record["id"]:
				_error("bad_prerequisite", "%s requires itself" % record["id"])
			_reference(record, condition[key], REQUIREMENTS[key])
		if record["type"] == "dialogue":
			_check_dialogue(record)

func _check_dialogue(record: Dictionary) -> void:
	var nodes: Dictionary = {}
	for node in record["nodes"]:
		if nodes.has(node["id"]):
			_error("duplicate_id", "%s node %s" % [record["id"], node["id"]])
		nodes[node["id"]] = true
	if not nodes.has(record["start"]):
		_error("missing_ref", "%s start node" % record["id"])
	for node in record["nodes"]:
		for line_key in node["line_keys"]:
			_text(record, line_key)
		for flag in node.get("sets", []):
			_reference(record, flag, "flag")
		if node.has("starts_quest"):
			_reference(record, node["starts_quest"], "quest")
		for choice in node.get("choices", []):
			_text(record, choice["text_key"])
			if not nodes.has(choice["next"]):
				_error("missing_ref", "%s choice -> %s" % [record["id"], choice["next"]])

## Core content must be completable with all optional content removed.
func _check_reachability() -> void:
	var everything := _reach(true)
	var core := _reach(false)
	for record in _by_id.values():
		if ["quest", "unlock", "npc", "encounter"].has(record["type"]) and not everything.has(record["id"]):
			_error("unreachable", record["id"])
		if record["type"] == "quest" and record["kind"] == "main" and not core.has(record["id"]):
			_error("unreachable_required", record["id"])

func _met(record: Dictionary, reached: Dictionary) -> bool:
	for condition in record.get("requires", []):
		if not reached.has(condition.values()[0]):
			return false
	return true

func _mark(reached: Dictionary, id: String) -> bool:
	if reached.has(id):
		return false
	reached[id] = true
	return true

func _reach(with_optional: bool) -> Dictionary:
	var reached: Dictionary = {}
	for record in _by_id.values():
		if record["type"] == "area" and record["start"] and (with_optional or record["class"] != "optional"):
			reached[record["id"]] = true
	var changed := true
	while changed:
		changed = false
		for record in _by_id.values():
			if not with_optional and record["class"] == "optional":
				continue
			var place: String = record.get("area", record.get("from", ""))
			if not reached.has(place) or not _met(record, reached):
				continue
			if _mark(reached, record["id"]):
				changed = true
			if record["type"] == "unlock" and _mark(reached, record["to"]):
				changed = true
			if record["type"] == "quest":
				for reward_id in record["rewards"]:
					if _met(_by_id[reward_id], reached):
						for flag in _by_id[reward_id]["sets"]:
							if _mark(reached, flag):
								changed = true
			if record["type"] == "npc" and _met(_by_id[record["dialogue"]], reached):
				if _walk(_by_id[record["dialogue"]], reached):
					changed = true
	return reached

## Marks the flags set by every node reachable from the dialogue's start.
func _walk(dialogue: Dictionary, reached: Dictionary) -> bool:
	var nodes: Dictionary = {}
	for node in dialogue["nodes"]:
		nodes[node["id"]] = node
	var pending: Array = [dialogue["start"]]
	var seen: Dictionary = {}
	var changed := false
	while not pending.is_empty():
		var node_id: String = pending.pop_back()
		if seen.has(node_id):
			continue
		seen[node_id] = true
		for flag in nodes[node_id].get("sets", []):
			if _mark(reached, flag):
				changed = true
		for choice in nodes[node_id].get("choices", []):
			pending.append(choice["next"])
	return changed
