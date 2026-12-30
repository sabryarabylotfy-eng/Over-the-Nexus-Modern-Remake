class_name Arena
extends RefCounted
## One place a duel can happen: a plate to stand the board on, and the tuning
## that plate needs.
##
## An arena is data, not code. Each one is a folder under assets/arenas/ holding
## an arena.json and, optionally, a plate image. Dropping a new folder in there
## adds an arena; nothing in duel_field.gd has to change and no name has to be
## registered in a list, because the folder is the registration.
##
## Everything that varies between places lives in that json: the colour behind
## the plate, the tint laid over it, where its horizon sits, how strongly the
## board's light rays read, and the plate itself. A second arena that needs its
## own horizon or its own tint changes its own json, not the field.
##
## A folder with a json but no image still works: it draws the sky colour and
## the tint, which is what a placeholder arena is for.

const FOLDER := "res://assets/arenas"

var id := ""
var label := ""
## Flat colour behind the plate, and the fallback when there is no plate.
var sky := Color("070b1a")
## Laid over the plate to push it back behind the board. Alpha 0 means none.
var tint := Color(0, 0, 0, 0)
## Where this plate's horizon sits, as a fraction of its own height.
var horizon := 0.42
## How strongly the board's perspective rays read over this plate.
var ray_alpha := 0.10
var plate: Texture2D = null

## Every arena in the folder, keyed by the name its json gives itself.
static func load_all(folder := FOLDER) -> Dictionary:
	var found := {}
	var dir := DirAccess.open(folder)
	if dir == null:
		return found
	dir.list_dir_begin()
	var entry := dir.get_next()
	while entry != "":
		if dir.current_is_dir() and not entry.begins_with("."):
			var arena := load_one(folder.path_join(entry))
			if arena != null:
				found[arena.id] = arena
		entry = dir.get_next()
	dir.list_dir_end()
	return found

## One arena from one folder, or null when the folder holds no arena.json.
static func load_one(folder: String) -> Arena:
	var data_path := folder.path_join("arena.json")
	if not FileAccess.file_exists(data_path):
		return null
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(data_path))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("Arena %s has a json that is not an object; skipped." % folder)
		return null
	var data: Dictionary = parsed
	var arena := Arena.new()
	arena.id = str(data.get("id", folder.get_file()))
	arena.label = str(data.get("label", arena.id))
	arena.sky = Color(str(data.get("sky", "070b1a")))
	arena.tint = Color(str(data.get("tint", "00000000")))
	arena.horizon = clampf(float(data.get("horizon", 0.42)), 0.0, 1.0)
	arena.ray_alpha = clampf(float(data.get("ray_alpha", 0.10)), 0.0, 1.0)
	var plate_name := str(data.get("plate", "plate.png"))
	if plate_name != "":
		var plate_path := folder.path_join(plate_name)
		if ResourceLoader.exists(plate_path):
			arena.plate = load(plate_path)
	return arena
