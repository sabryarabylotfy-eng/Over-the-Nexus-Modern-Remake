extends Node
## Local, offline save storage for durable story progression.
##
## Only completed quest IDs are persisted in this first slice. Active dialogue,
## active objectives, player position, and other scene state remain transient so
## Restart Demo keeps its established "reload this scene, retain progress" rule.

signal save_written(slot_name: String)
signal save_deleted(slot_name: String)

const SAVE_DIRECTORY := "user://saves"
const DEFAULT_SLOT := "main"
const SAVE_SCHEMA_VERSION := 2
## Schema 1 stored completed quests only. Schema 2 adds the duel that closed a
## quest, so a reload can be checked against the result and not only the flag.
const SAVE_SCHEMA_MIN := 1
const LEGACY_QUEST_ID_ALIASES := {"find_the_garage": "quest.find_the_garage"}
const SLOT_PATTERN := "^[A-Za-z0-9_-]{1,32}$"

var last_error: String = ""
## One entry per duel that closed a quest: quest id, winner seat, both life
## totals and the step count, so a reload can be compared with what happened.
var duel_results: Array[Dictionary] = []
## Integration tests can disable automatic checkpoints without disabling
## explicit save_game() calls to isolated test slots.
var automatic_saves_enabled: bool = true

func _ready() -> void:
	if not QuestManager.quest_completed.is_connected(_on_quest_completed):
		QuestManager.quest_completed.connect(_on_quest_completed)
	call_deferred("_load_default_slot_on_boot")

func _load_default_slot_on_boot() -> void:
	# A missing first-run save is normal and must not produce an error dialog.
	if has_save(DEFAULT_SLOT):
		load_game(DEFAULT_SLOT)

func save_game(slot_name: String = DEFAULT_SLOT) -> Error:
	last_error = ""
	if not _is_valid_slot(slot_name):
		return _set_error(ERR_INVALID_PARAMETER, "Invalid save slot name.")

	var directory_error := DirAccess.make_dir_recursive_absolute(
		ProjectSettings.globalize_path(SAVE_DIRECTORY)
	)
	if directory_error != OK:
		return _set_error(directory_error, "Could not create the save directory.")

	var config := ConfigFile.new()
	config.set_value("meta", "schema_version", SAVE_SCHEMA_VERSION)
	config.set_value("meta", "saved_at_unix", int(Time.get_unix_time_from_system()))
	config.set_value("progress", "completed_quest_ids", QuestManager.completed_quest_ids.duplicate())
	config.set_value("progress", "duel_results", duel_results.duplicate(true))

	var save_error := config.save(_slot_path(slot_name))
	if save_error != OK:
		return _set_error(save_error, "Could not write save slot '%s'." % slot_name)

	save_written.emit(slot_name)
	return OK

func load_game(slot_name: String = DEFAULT_SLOT) -> Error:
	last_error = ""
	if not _is_valid_slot(slot_name):
		return _set_error(ERR_INVALID_PARAMETER, "Invalid save slot name.")

	var config := ConfigFile.new()
	var load_error := config.load(_slot_path(slot_name))
	if load_error != OK:
		return _set_error(load_error, "Could not read save slot '%s'." % slot_name)

	var version: Variant = config.get_value("meta", "schema_version", -1)
	if typeof(version) != TYPE_INT or int(version) < SAVE_SCHEMA_MIN or int(version) > SAVE_SCHEMA_VERSION:
		return _set_error(ERR_FILE_UNRECOGNIZED, "Unsupported save schema version.")

	var stored_ids: Variant = config.get_value("progress", "completed_quest_ids", [])
	if typeof(stored_ids) != TYPE_ARRAY:
		return _set_error(ERR_FILE_CORRUPT, "Completed quest data is not a list.")

	var restored_ids: Array[String] = []
	for value in stored_ids:
		if typeof(value) != TYPE_STRING:
			return _set_error(ERR_FILE_CORRUPT, "A saved quest ID is not text.")
		var stored_quest_id := String(value).strip_edges()
		var quest_id := String(LEGACY_QUEST_ID_ALIASES.get(stored_quest_id, stored_quest_id))
		if not quest_id.is_empty() and not restored_ids.has(quest_id):
			restored_ids.append(quest_id)

	# The duel that closed each quest, so a reload can be checked against the
	# result rather than only against the completion flag.
	var stored_duels: Variant = config.get_value("progress", "duel_results", [])
	if typeof(stored_duels) != TYPE_ARRAY:
		return _set_error(ERR_FILE_CORRUPT, "Duel result data is not a list.")
	var restored_duels: Array[Dictionary] = []
	for value in stored_duels:
		if typeof(value) != TYPE_DICTIONARY:
			return _set_error(ERR_FILE_CORRUPT, "A saved duel result is not a dictionary.")
		restored_duels.append((value as Dictionary).duplicate(true))

	# Restore only durable progress. Scene-local state is intentionally untouched.
	duel_results.clear()
	for entry in restored_duels:
		duel_results.append(entry)
	QuestManager.completed_quest_ids.clear()
	for quest_id in restored_ids:
		QuestManager.completed_quest_ids.append(quest_id)
	QuestManager._refresh_hud()
	return OK

func has_save(slot_name: String = DEFAULT_SLOT) -> bool:
	return _is_valid_slot(slot_name) and FileAccess.file_exists(_slot_path(slot_name))

func delete_save(slot_name: String = DEFAULT_SLOT) -> Error:
	last_error = ""
	if not _is_valid_slot(slot_name):
		return _set_error(ERR_INVALID_PARAMETER, "Invalid save slot name.")
	if not has_save(slot_name):
		return ERR_FILE_NOT_FOUND

	var remove_error := DirAccess.remove_absolute(ProjectSettings.globalize_path(_slot_path(slot_name)))
	if remove_error != OK:
		return _set_error(remove_error, "Could not delete save slot '%s'." % slot_name)

	save_deleted.emit(slot_name)
	return OK

func get_save_slots() -> PackedStringArray:
	var slots := PackedStringArray()
	if not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(SAVE_DIRECTORY)):
		return slots
	for file_name in DirAccess.get_files_at(SAVE_DIRECTORY):
		if file_name.ends_with(".cfg"):
			var slot_name := file_name.trim_suffix(".cfg")
			if _is_valid_slot(slot_name):
				slots.append(slot_name)
	slots.sort()
	return slots

func _on_quest_completed(_quest_id: String) -> void:
	# Quest completion is the first durable progression checkpoint.
	if automatic_saves_enabled:
		save_game(DEFAULT_SLOT)

func _is_valid_slot(slot_name: String) -> bool:
	if slot_name.is_empty() or slot_name.length() > 32:
		return false
	var matcher := RegEx.new()
	if matcher.compile(SLOT_PATTERN) != OK:
		return false
	return matcher.search(slot_name) != null

func _slot_path(slot_name: String) -> String:
	return "%s/%s.cfg" % [SAVE_DIRECTORY, slot_name]

func _set_error(error_code: Error, message: String) -> Error:
	last_error = message
	push_warning(message)
	return error_code
