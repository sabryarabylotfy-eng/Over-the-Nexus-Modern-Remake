extends Node
## Local, offline save storage for durable story progression.
##
## Schema 2 persists completed quest IDs, where the player was standing, and the
## Crash Town duel the player accepted and has not finished. Active dialogue and
## active objectives stay transient so Restart Demo keeps its established
## "reload this scene, retain progress" rule; a position and a pending duel are
## not transient scene state, they are what a reload has to give back.
##
## Schema 1 files still load: they carry quest progress only and restore no
## position and no duel.

signal save_written(slot_name: String)
signal save_deleted(slot_name: String)

const SAVE_DIRECTORY := "user://saves"
const DEFAULT_SLOT := "main"
const SAVE_SCHEMA_VERSION := 2
## A schema 1 file holds quest progress only. It is read, not rejected, so a save
## made before the town loop existed keeps the progress it recorded.
const LEGACY_SCHEMA_VERSION := 1
const LEGACY_QUEST_ID_ALIASES := {"find_the_garage": "quest.find_the_garage"}
const SLOT_PATTERN := "^[A-Za-z0-9_-]{1,32}$"

var last_error: String = ""
## What the last load read for the town and the duel loop, for CrashTownLoop to
## adopt. Taken once, so a scene reload cannot re-apply an old position.
var loaded_state: Dictionary = {}
## Integration tests can disable automatic checkpoints without disabling
## explicit save_game() calls to isolated test slots.
var automatic_saves_enabled: bool = true
## A caller that is about to write the save itself can suspend the automatic
## checkpoints it would otherwise trigger, so one state change produces one
## write. A nested write that lands while the caller's own write fails would
## leave the disk and memory disagreeing about the same moment.
var _automatic_saves_suspended: int = 0
## Where saves are written. Tests point this at their own directory so a save
## already on the machine cannot reach them and a test run cannot leave one
## behind in the player's slot. Empty means the real directory.
var save_directory_override: String = ""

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
		ProjectSettings.globalize_path(_save_directory())
	)
	if directory_error != OK:
		return _set_error(directory_error, "Could not create the save directory.")

	var config := ConfigFile.new()
	config.set_value("meta", "schema_version", SAVE_SCHEMA_VERSION)
	config.set_value("meta", "saved_at_unix", int(Time.get_unix_time_from_system()))
	config.set_value("progress", "completed_quest_ids", QuestManager.completed_quest_ids.duplicate())
	var loop := _loop()
	if loop != null and loop.has_method("export_state"):
		var exported: Dictionary = loop.call("export_state")
		var town: Variant = exported.get("town", {})
		if typeof(town) == TYPE_DICTIONARY and not (town as Dictionary).is_empty():
			config.set_value("town", "position", town.get("position", []))
			config.set_value("town", "rotation_y", float(town.get("rotation_y", 0.0)))
		var duel: Variant = exported.get("duel", {})
		if typeof(duel) == TYPE_DICTIONARY:
			config.set_value("duel", "pending", duel.get("pending", {}))
			config.set_value("duel", "results", duel.get("results", {}))
			config.set_value("duel", "last_result", duel.get("last_result", {}))
			config.set_value("duel", "history", duel.get("history", []))

	var save_error := _write_slot_atomically(config, slot_name)
	if save_error != OK:
		return save_error

	save_written.emit(slot_name)
	return OK

## Writes the slot through a temporary file in the same directory and renames it
## over the real one.
##
## Writing into the live file cannot promise anything: a write that stops halfway
## leaves a truncated save where a good one used to be, and the next boot then has
## neither the old save nor the new. A rename inside one directory is atomic, so
## the slot is either the previous good save or the completed new one, and a
## failed write costs the attempt rather than the save.
func _write_slot_atomically(config: ConfigFile, slot_name: String) -> Error:
	var target_path := _slot_path(slot_name)
	# The temporary name carries the process id, so two processes saving the same
	# slot at once do not share a file: each writes its own and renames it, and the
	# last rename wins instead of one writer deleting the other's half-written temp.
	# A single writer is unaffected - same directory, same write, same read-back,
	# same rename. A temp left by a process that died before its rename is inert:
	# it never ends in .cfg, so get_save_slots does not list it and no boot reads it.
	var temp_path := "%s.%d.tmp" % [target_path, OS.get_process_id()]
	# Our own leftover from a write that died in this process is not a save.
	if FileAccess.file_exists(temp_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temp_path))
	var save_error := config.save(temp_path)
	if save_error != OK:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temp_path))
		return _set_error(save_error, "Could not write save slot '%s'." % slot_name)
	# Read the temporary file back before it is allowed to become the save: a
	# short or malformed write is caught here, while the previous save is still
	# the one on disk, instead of on the next boot.
	var check := ConfigFile.new()
	var read_error := check.load(temp_path)
	if read_error != OK or not check.has_section("meta") or not check.has_section("progress"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temp_path))
		return _set_error(ERR_FILE_CORRUPT, "The save for slot '%s' did not survive being written, so the previous save was kept." % slot_name)
	var rename_error := DirAccess.rename_absolute(
		ProjectSettings.globalize_path(temp_path),
		ProjectSettings.globalize_path(target_path)
	)
	if rename_error != OK:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temp_path))
		return _set_error(rename_error, "Could not replace save slot '%s'." % slot_name)
	return OK

## Suspend the automatic checkpoints a state change would trigger, so the caller
## can write the save itself exactly once. Pair every call with a resume.
func suspend_automatic_saves() -> void:
	_automatic_saves_suspended += 1

func resume_automatic_saves() -> void:
	_automatic_saves_suspended = maxi(0, _automatic_saves_suspended - 1)

func automatic_saves_suspended() -> bool:
	return _automatic_saves_suspended > 0

func load_game(slot_name: String = DEFAULT_SLOT) -> Error:
	last_error = ""
	loaded_state = {}
	if not _is_valid_slot(slot_name):
		return _set_error(ERR_INVALID_PARAMETER, "Invalid save slot name.")

	var config := ConfigFile.new()
	var load_error := config.load(_slot_path(slot_name))
	if load_error != OK:
		return _set_error(load_error, "Could not read save slot '%s'." % slot_name)

	var version: Variant = config.get_value("meta", "schema_version", -1)
	if typeof(version) != TYPE_INT or (int(version) != SAVE_SCHEMA_VERSION and int(version) != LEGACY_SCHEMA_VERSION):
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

	# Nothing is applied yet: every section is validated first, and the whole load
	# is applied once at the end. A file that fails one check must leave the game
	# exactly as it was, which it did not do when quest progress was written
	# before the position and duel sections had been read.

	# Schema 2 sections. A schema 1 file has neither, and restores neither.
	var town: Dictionary = {}
	if config.has_section("town"):
		var position: Variant = config.get_value("town", "position", [])
		if typeof(position) != TYPE_ARRAY or (position as Array).size() != 3:
			return _set_error(ERR_FILE_CORRUPT, "The saved position is not a three-number vector.")
		for value in position:
			if typeof(value) != TYPE_FLOAT and typeof(value) != TYPE_INT:
				return _set_error(ERR_FILE_CORRUPT, "The saved position is not a three-number vector.")
		var rotation_value: Variant = config.get_value("town", "rotation_y", 0.0)
		if typeof(rotation_value) != TYPE_FLOAT and typeof(rotation_value) != TYPE_INT:
			return _set_error(ERR_FILE_CORRUPT, "The saved facing is not a number.")
		town = {
			"position": [(position as Array)[0], (position as Array)[1], (position as Array)[2]],
			"rotation_y": float(rotation_value),
		}

	var duel: Dictionary = {}
	for section_key in ["pending", "results", "last_result"]:
		var stored: Variant = config.get_value("duel", section_key, {})
		if typeof(stored) != TYPE_DICTIONARY:
			return _set_error(ERR_FILE_CORRUPT, "The saved duel section '%s' is not a dictionary." % section_key)
		if not (stored as Dictionary).is_empty():
			duel[section_key] = (stored as Dictionary).duplicate(true)

	var stored_history: Variant = config.get_value("duel", "history", [])
	if typeof(stored_history) != TYPE_ARRAY or (stored_history as Array).size() > 100:
		return _set_error(ERR_FILE_CORRUPT, "The saved duel history is malformed or too large.")
	if not (stored_history as Array).is_empty():
		duel["history"] = (stored_history as Array).duplicate(true)

	# Every section has been validated, so the load can be applied as one step.
	# Restore only durable progress. Scene-local state is intentionally untouched.
	QuestManager.completed_quest_ids.clear()
	for quest_id in restored_ids:
		QuestManager.completed_quest_ids.append(quest_id)
	QuestManager._refresh_hud()

	loaded_state = {}
	if not town.is_empty() or not duel.is_empty():
		loaded_state = {"town": town, "duel": duel}
	return OK

## What the last load read for the town and the duel loop. Taken once: a scene
## reload must not re-apply a position the player has since walked away from.
func take_loaded_state() -> Dictionary:
	var state := loaded_state
	loaded_state = {}
	return state

func _loop() -> Node:
	return get_node_or_null("/root/CrashTownLoop")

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
	if not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(_save_directory())):
		return slots
	for file_name in DirAccess.get_files_at(_save_directory()):
		if file_name.ends_with(".cfg"):
			var slot_name := file_name.trim_suffix(".cfg")
			if _is_valid_slot(slot_name):
				slots.append(slot_name)
	slots.sort()
	return slots

func _on_quest_completed(_quest_id: String) -> void:
	# Quest completion is the first durable progression checkpoint, unless the
	# caller is already writing the save that records it.
	if automatic_saves_enabled and not automatic_saves_suspended():
		save_game(DEFAULT_SLOT)

func _is_valid_slot(slot_name: String) -> bool:
	if slot_name.is_empty() or slot_name.length() > 32:
		return false
	var matcher := RegEx.new()
	if matcher.compile(SLOT_PATTERN) != OK:
		return false
	return matcher.search(slot_name) != null

func _save_directory() -> String:
	return save_directory_override if not save_directory_override.is_empty() else SAVE_DIRECTORY

func _slot_path(slot_name: String) -> String:
	return "%s/%s.cfg" % [_save_directory(), slot_name]

func _set_error(error_code: Error, message: String) -> Error:
	last_error = message
	push_warning(message)
	return error_code
