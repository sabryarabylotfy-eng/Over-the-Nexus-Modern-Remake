extends Node
## Read-only runtime index for validated story-content packages.
## Runtime validation mirrors tools/content_validate.py and localization is
## resolved from the catalogs in data/localization; scenes contain no story prose.
##
## English is the source of truth: every content key has to resolve in en.json,
## and a language the player picks from the settings screen only has to cover
## that catalog. A key missing from the selected catalog falls back to English,
## so a partial translation shows English words rather than a blank line.

signal content_loaded(record_count: int)
signal content_load_failed(errors: PackedStringArray)
## Emitted when the interface language changes, so every screen that shows text
## can re-read its strings and its text direction.
signal locale_changed(locale: String)

const CONTENT_DIRECTORY := "res://data/content/runtime"
const LOCALIZATION_DIRECTORY := "res://data/localization"
## The catalog every content key must resolve in.
const SOURCE_LOCALE := "en"
## The languages this build ships, in the order the settings screen offers them.
const LOCALES := ["en", "ar"]
const DEFAULT_LOCALE := "en"
const CONTENT_CLASSES := ["original_canon", "expanded_canon", "optional"]
const QUEST_TYPES := ["main", "side"]
const REWARD_TYPES := ["story_flag", "item", "currency", "cosmetic", "deck"]
const RECORD_KINDS := ["areas", "npcs", "quests", "dialogues", "rewards", "unlock_edges", "duels"]

var last_errors: PackedStringArray = []
## The interface language in use. Settings owns the player's choice; this node
## only resolves text against it.
var locale: String = DEFAULT_LOCALE
## locale code -> {key: text}
var _catalogs: Dictionary = {}
var _records: Dictionary = {
	"areas": {},
	"npcs": {},
	"quests": {},
	"dialogues": {},
	"rewards": {},
	"unlock_edges": {},
	"duels": {}
}

func _ready() -> void:
	if not load_from_directory(CONTENT_DIRECTORY):
		push_error("ContentRegistry failed to load runtime content: " + "; ".join(last_errors))
		return
	_adopt_settings_locale()

## The player's language is stored by Settings, which cannot apply it before the
## catalogs exist. Adopting it here is what makes a restart open in the language
## the player chose.
func _adopt_settings_locale() -> void:
	var settings := get_node_or_null("/root/Settings")
	if settings == null:
		return
	var stored: Variant = settings.get("language")
	if typeof(stored) == TYPE_STRING and not String(stored).is_empty():
		set_locale(String(stored))

## Load localization and all JSON packages atomically. Empty or invalid
## directories fail loudly; previously loaded records remain untouched.
func load_from_directory(directory_path: String = CONTENT_DIRECTORY) -> bool:
	last_errors.clear()
	if not _load_catalogs():
		return _fail(last_errors)

	if DirAccess.open(directory_path) == null:
		return _fail(PackedStringArray(["Cannot open content directory: %s" % directory_path]))

	var files := PackedStringArray()
	_collect_json_files(directory_path, files)
	files.sort()
	if files.is_empty():
		return _fail(PackedStringArray(["No content packages found in directory: %s" % directory_path]))

	var staged: Dictionary = {}
	for kind in RECORD_KINDS:
		staged[kind] = {}

	for file_path in files:
		var file := FileAccess.open(file_path, FileAccess.READ)
		if file == null:
			last_errors.append("%s: could not open package" % file_path)
			continue
		var parsed: Variant = JSON.parse_string(file.get_as_text())
		if not parsed is Dictionary:
			last_errors.append("%s: package root must be an object" % file_path)
			continue
		var schema_version: Variant = parsed.get("schema_version")
		if typeof(schema_version) not in [TYPE_INT, TYPE_FLOAT] or float(schema_version) != 1.0:
			last_errors.append("%s: schema_version must be integer 1" % file_path)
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
				var content_class: Variant = record.get("content_class")
				if typeof(content_class) != TYPE_STRING or not CONTENT_CLASSES.has(content_class):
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

## Resolve a key against the selected language, then against English. A key no
## catalog carries resolves to an empty string, which callers treat as missing
## content rather than as a blank line on screen.
func get_localized_text(localization_key: String) -> String:
	var value: Variant = _catalog(locale).get(localization_key, null)
	if typeof(value) == TYPE_STRING:
		return String(value)
	value = _catalog(SOURCE_LOCALE).get(localization_key, null)
	return String(value) if typeof(value) == TYPE_STRING else ""

func has_localization_key(localization_key: String) -> bool:
	return _catalog(locale).has(localization_key) or _catalog(SOURCE_LOCALE).has(localization_key)

## The languages whose catalogs loaded, in shipped order. The settings screen
## offers exactly these, so a language with no catalog can never be chosen.
func available_locales() -> PackedStringArray:
	var codes := PackedStringArray()
	for code in LOCALES:
		if _catalogs.has(code):
			codes.append(String(code))
	return codes

## Switch the language. Returns false for a language this build does not ship,
## so a settings file naming one cannot leave the game without text.
func set_locale(code: String) -> bool:
	if not _catalogs.has(code):
		return false
	if locale == code:
		return true
	locale = code
	locale_changed.emit(locale)
	return true

func _catalog(code: String) -> Dictionary:
	var catalog: Variant = _catalogs.get(code, {})
	return catalog if catalog is Dictionary else {}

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

## A duel record: which deck the player brings, which deck the opponent brings,
## and the rules the two are played under. The duel id is what ties the two decks
## to the pending duel and to its recorded result.
func get_duel(duel_id: String) -> Dictionary:
	return _get_record("duels", duel_id)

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
		if typeof(quest_id) != TYPE_STRING or not completed_quest_ids.has(quest_id):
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

## Load every shipped catalog. English has to be there; a missing translation is
## not an error, because the source catalog already covers every key.
func _load_catalogs() -> bool:
	var staged: Dictionary = {}
	for code in LOCALES:
		var path := "%s/%s.json" % [LOCALIZATION_DIRECTORY, code]
		if not FileAccess.file_exists(path):
			if code == SOURCE_LOCALE:
				last_errors.append("Cannot open localization catalog: %s" % path)
				return false
			continue
		var catalog: Dictionary = {}
		if not _read_catalog(path, catalog):
			return false
		staged[code] = catalog
	if not staged.has(SOURCE_LOCALE):
		last_errors.append("Cannot open localization catalog: %s/%s.json" % [LOCALIZATION_DIRECTORY, SOURCE_LOCALE])
		return false
	_catalogs = staged
	if not _catalogs.has(locale):
		locale = DEFAULT_LOCALE
	return true

func _read_catalog(path: String, into: Dictionary) -> bool:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		last_errors.append("Cannot open localization catalog: %s" % path)
		return false
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary or parsed.is_empty():
		last_errors.append("%s: localization root must be a non-empty object" % path)
		return false
	for key in parsed:
		var value: Variant = parsed[key]
		if typeof(key) != TYPE_STRING or String(key).is_empty() or typeof(value) != TYPE_STRING or String(value).is_empty():
			last_errors.append("%s: localization entries require non-empty string keys and values" % path)
			return false
		into[String(key)] = String(value)
	return true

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

func _require_localization(owner_id: String, key: Variant, field_name: String) -> void:
	if typeof(key) != TYPE_STRING or String(key).is_empty():
		last_errors.append("%s is missing %s" % [owner_id, field_name])
	elif not _catalog(SOURCE_LOCALE).has(String(key)):
		last_errors.append("%s references missing localization key '%s'" % [owner_id, key])

func _validate_references(staged: Dictionary) -> void:
	var areas: Dictionary = staged["areas"]
	var npcs: Dictionary = staged["npcs"]
	var quests: Dictionary = staged["quests"]
	var dialogues: Dictionary = staged["dialogues"]
	var rewards: Dictionary = staged["rewards"]
	var quest_graph: Dictionary = {}
	var adjacency: Dictionary = {}

	for area_id in areas:
		var area: Dictionary = areas[area_id]
		_require_localization(area_id, area.get("display_name_key"), "display_name_key")
		for flag in ["is_start_area", "required_for_main_story"]:
			if area.has(flag) and typeof(area[flag]) != TYPE_BOOL:
				last_errors.append("%s has invalid boolean %s" % [area_id, flag])

	for npc_id in npcs:
		var npc: Dictionary = npcs[npc_id]
		var area_id: Variant = npc.get("area_id")
		if typeof(area_id) != TYPE_STRING or not areas.has(area_id):
			last_errors.append("%s references a missing area" % npc_id)
		_require_localization(npc_id, npc.get("display_name_key"), "display_name_key")
		var dialogue_id: Variant = npc.get("dialogue_id")
		if typeof(dialogue_id) != TYPE_STRING or not dialogues.has(dialogue_id):
			last_errors.append("%s references a missing dialogue" % npc_id)
		var quest_id: Variant = npc.get("quest_id")
		if quest_id != null and (typeof(quest_id) != TYPE_STRING or not quests.has(quest_id)):
			last_errors.append("%s references a missing quest" % npc_id)
		var duel_id: Variant = npc.get("duel_id")
		if duel_id != null and (typeof(duel_id) != TYPE_STRING or not staged["duels"].has(duel_id)):
			last_errors.append("%s references a missing duel" % npc_id)

	for reward_id in rewards:
		var reward: Dictionary = rewards[reward_id]
		var reward_type: Variant = reward.get("reward_type")
		if typeof(reward_type) != TYPE_STRING or not REWARD_TYPES.has(reward_type):
			last_errors.append("%s has invalid reward_type" % reward_id)
		_require_localization(reward_id, reward.get("label_key"), "label_key")

	for duel_id in staged["duels"]:
		var duel: Dictionary = staged["duels"][duel_id]
		var duel_area: Variant = duel.get("area_id")
		if duel_area != null and (typeof(duel_area) != TYPE_STRING or not areas.has(duel_area)):
			last_errors.append("%s references a missing area" % duel_id)
		# The two deck names and the rules are the whole of a duel record. A record
		# that leaves one empty would resolve to a duel nobody can play, so it is
		# refused at load rather than at the moment a player accepts the challenge.
		for field in ["player_deck", "opponent_deck", "rules"]:
			var field_value: Variant = duel.get(field)
			if typeof(field_value) != TYPE_STRING or String(field_value).strip_edges().is_empty():
				last_errors.append("%s needs a non-empty %s" % [duel_id, field])

	for quest_id in quests:
		var quest: Dictionary = quests[quest_id]
		var quest_type: Variant = quest.get("quest_type")
		if typeof(quest_type) != TYPE_STRING or not QUEST_TYPES.has(quest_type):
			last_errors.append("%s has invalid quest_type" % quest_id)
		var area_id: Variant = quest.get("area_id")
		if typeof(area_id) != TYPE_STRING or not areas.has(area_id):
			last_errors.append("%s references a missing area" % quest_id)
		var giver: Variant = quest.get("giver_npc_id")
		if giver != null and (typeof(giver) != TYPE_STRING or not npcs.has(giver)):
			last_errors.append("%s references a missing NPC" % quest_id)
		_require_localization(quest_id, quest.get("title_key"), "title_key")
		_require_localization(quest_id, quest.get("objective_key"), "objective_key")
		for optional_key in ["completion_title_key", "completion_text_key"]:
			if quest.has(optional_key):
				_require_localization(quest_id, quest.get(optional_key), optional_key)

		var prerequisites: Variant = quest.get("prerequisite_quest_ids", [])
		if not prerequisites is Array:
			last_errors.append("%s has invalid prerequisite list" % quest_id)
			prerequisites = []
		quest_graph[quest_id] = []
		for dependency in prerequisites:
			if typeof(dependency) != TYPE_STRING or not quests.has(dependency):
				last_errors.append("%s references missing quest '%s'" % [quest_id, dependency])
				continue
			quest_graph[quest_id].append(dependency)
			if quest_type == "main" and quests[dependency].get("content_class") == "optional":
				last_errors.append("%s main quest depends on optional quest '%s'" % [quest_id, dependency])

		var reward_ids: Variant = quest.get("reward_ids", [])
		if not reward_ids is Array:
			last_errors.append("%s has invalid reward list" % quest_id)
			reward_ids = []
		for reward_id in reward_ids:
			if typeof(reward_id) != TYPE_STRING or not rewards.has(reward_id):
				last_errors.append("%s references missing reward '%s'" % [quest_id, reward_id])

	for dialogue_id in dialogues:
		var dialogue: Dictionary = dialogues[dialogue_id]
		var speaker: Variant = dialogue.get("speaker_npc_id")
		if typeof(speaker) != TYPE_STRING or not npcs.has(speaker):
			last_errors.append("%s references a missing speaker NPC" % dialogue_id)
		var nodes: Variant = dialogue.get("nodes", [])
		if not nodes is Array:
			last_errors.append("%s has invalid nodes list" % dialogue_id)
			continue
		var node_ids: Dictionary = {}
		for node in nodes:
			if not node is Dictionary or typeof(node.get("id")) != TYPE_STRING or String(node.get("id", "")).is_empty():
				last_errors.append("%s contains an invalid dialogue node" % dialogue_id)
				continue
			var node_id := String(node["id"])
			if node_ids.has(node_id):
				last_errors.append("%s contains duplicate node '%s'" % [dialogue_id, node_id])
				continue
			node_ids[node_id] = node
		var start_node: Variant = dialogue.get("start_node_id")
		if typeof(start_node) != TYPE_STRING or not node_ids.has(start_node):
			last_errors.append("%s has an invalid start node" % dialogue_id)
		for node_id in node_ids:
			var node: Dictionary = node_ids[node_id]
			_require_localization("%s/%s" % [dialogue_id, node_id], node.get("line_key"), "line_key")
			var next_node_id: Variant = node.get("next_node_id")
			if next_node_id != null and (typeof(next_node_id) != TYPE_STRING or not node_ids.has(next_node_id)):
				last_errors.append("%s/%s has an invalid next node" % [dialogue_id, node_id])
			var choices: Variant = node.get("choices", [])
			if not choices is Array:
				last_errors.append("%s/%s has invalid choices" % [dialogue_id, node_id])
				continue
			var choice_ids: Dictionary = {}
			for choice in choices:
				if not choice is Dictionary:
					last_errors.append("%s/%s contains a non-object choice" % [dialogue_id, node_id])
					continue
				var choice_id: Variant = choice.get("id")
				if typeof(choice_id) != TYPE_STRING or String(choice_id).is_empty():
					last_errors.append("%s/%s contains a choice without a string id" % [dialogue_id, node_id])
				elif choice_ids.has(choice_id):
					last_errors.append("%s/%s contains duplicate choice id '%s'" % [dialogue_id, node_id, choice_id])
				else:
					choice_ids[choice_id] = true
				var target: Variant = choice.get("target_node_id")
				if typeof(target) != TYPE_STRING or not node_ids.has(target):
					last_errors.append("%s/%s has an invalid choice target" % [dialogue_id, node_id])
				_require_localization("%s/%s" % [dialogue_id, node_id], choice.get("label_key"), "choice label_key")

	for edge_id in staged["unlock_edges"]:
		var edge: Dictionary = staged["unlock_edges"][edge_id]
		var source_area: Variant = edge.get("from_area_id")
		var target_area: Variant = edge.get("to_area_id")
		if typeof(source_area) != TYPE_STRING or not areas.has(source_area):
			last_errors.append("%s references a missing source area" % edge_id)
		if typeof(target_area) != TYPE_STRING or not areas.has(target_area):
			last_errors.append("%s references a missing destination area" % edge_id)
		var requirements: Variant = edge.get("prerequisite_quest_ids", [])
		if not requirements is Array:
			last_errors.append("%s has invalid prerequisite list" % edge_id)
			requirements = []
		for quest_id in requirements:
			if typeof(quest_id) != TYPE_STRING or not quests.has(quest_id):
				last_errors.append("%s references missing quest '%s'" % [edge_id, quest_id])
			elif typeof(target_area) == TYPE_STRING and areas.has(target_area) and areas[target_area].get("required_for_main_story", false) and edge.get("content_class") != "optional" and quests[quest_id].get("content_class") == "optional":
				last_errors.append("%s required story edge depends on optional quest '%s'" % [edge_id, quest_id])
		if typeof(target_area) == TYPE_STRING and areas.has(target_area):
			if areas[target_area].get("required_for_main_story", false) and edge.get("content_class") == "optional":
				last_errors.append("%s optional edge cannot lead into required story area '%s'" % [edge_id, target_area])
		if typeof(source_area) == TYPE_STRING and areas.has(source_area) and typeof(target_area) == TYPE_STRING and areas.has(target_area) and edge.get("content_class") != "optional":
			if not adjacency.has(source_area):
				adjacency[source_area] = []
			adjacency[source_area].append(target_area)

	var visiting: Dictionary = {}
	var visited: Dictionary = {}
	for quest_id in quests:
		_visit_quest(quest_id, quest_graph, quests, visiting, visited)

	var start_areas: Array[String] = []
	var required_areas: Array[String] = []
	for area_id in areas:
		if areas[area_id].get("is_start_area", false):
			start_areas.append(area_id)
		if areas[area_id].get("required_for_main_story", false):
			required_areas.append(area_id)
	if not required_areas.is_empty() and start_areas.is_empty():
		last_errors.append("required story areas exist but no start area is declared")
	var reachable: Dictionary = {}
	var queue: Array = start_areas.duplicate()
	for area_id in start_areas:
		reachable[area_id] = true
	while not queue.is_empty():
		var current_area := String(queue.pop_front())
		for next_area in adjacency.get(current_area, []):
			if not reachable.has(next_area):
				reachable[next_area] = true
				queue.append(next_area)
	for area_id in required_areas:
		if not reachable.has(area_id):
			last_errors.append("required story area '%s' is unreachable without optional content" % area_id)

func _visit_quest(quest_id: String, quest_graph: Dictionary, quests: Dictionary, visiting: Dictionary, visited: Dictionary) -> void:
	if visiting.has(quest_id):
		last_errors.append("quest prerequisite cycle includes '%s'" % quest_id)
		return
	if visited.has(quest_id):
		return
	visiting[quest_id] = true
	for dependency in quest_graph.get(quest_id, []):
		if quests.has(dependency):
			_visit_quest(String(dependency), quest_graph, quests, visiting, visited)
	visiting.erase(quest_id)
	visited[quest_id] = true

func _fail(errors: PackedStringArray) -> bool:
	var error_copy := errors.duplicate()
	last_errors.clear()
	for error in error_copy:
		last_errors.append(String(error))
	content_load_failed.emit(last_errors)
	return false
