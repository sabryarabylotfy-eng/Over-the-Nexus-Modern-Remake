class_name DuelMat
extends RefCounted
## The mat the cards are played on: the board's surface, its frame, its zones and
## how strongly they read.
##
## A mat is data, not code. Each one is a folder under assets/mats/ holding a
## mat.json. Dropping a folder in there adds a mat; nothing in duel_field.gd has
## to change, because the folder is the registration.
##
## What a mat does NOT own is geometry. The trapezoid, the row bands, the column
## count and the zone quads stay with the field, and that is deliberate: the
## effect anchors - a bolt's start, a ring's landing, the rival strike point -
## are derived from those quads, and so are the cards' shear and their hit boxes.
## A mat that could move a quad could silently move every effect in the duel. So
## a mat changes what the board looks like and never where anything is, which is
## also why any mat renders with cards correctly placed on it.
##
## The seat colours are not here either: cyan for the player and red for the
## rival is what the board means, not what it is decorated with.

const FOLDER := "res://assets/mats"

var id := ""
var label := ""
## The slab's fill, its bright edge, and the hairline just inside that edge.
var surface := Color("0b2530")
var surface_edge := Color("9fe8f5")
var surface_inner := Color("275763")
## A zone's fill, and the faint lip drawn inside its frame.
var zone_fill := Color("0d2f3a")
var zone_inner := Color(1, 1, 1, 0.06)
## How strongly a zone's frame takes its seat colour, and how strongly its glyph does.
var zone_outline_alpha := 0.55
var glyph_alpha := 0.85

## What the field falls back to when no mat folder is found, so a missing asset
## folder never leaves a blank board.
static func fallback() -> DuelMat:
	return DuelMat.new()

static func load_all(folder := FOLDER) -> Dictionary:
	var found := {}
	var dir := DirAccess.open(folder)
	if dir == null:
		return found
	dir.list_dir_begin()
	var entry := dir.get_next()
	while entry != "":
		if dir.current_is_dir() and not entry.begins_with("."):
			var one := load_one(folder.path_join(entry))
			if one != null:
				found[one.id] = one
		entry = dir.get_next()
	dir.list_dir_end()
	return found

static func load_one(folder: String) -> DuelMat:
	var data_path := folder.path_join("mat.json")
	if not FileAccess.file_exists(data_path):
		return null
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(data_path))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("Mat %s has a json that is not an object; skipped." % folder)
		return null
	var data: Dictionary = parsed
	var mat := DuelMat.new()
	mat.id = str(data.get("id", folder.get_file()))
	mat.label = str(data.get("label", mat.id))
	mat.surface = Color(str(data.get("surface", mat.surface.to_html(false))))
	mat.surface_edge = Color(str(data.get("surface_edge", mat.surface_edge.to_html(false))))
	mat.surface_inner = Color(str(data.get("surface_inner", mat.surface_inner.to_html(false))))
	mat.zone_fill = Color(str(data.get("zone_fill", mat.zone_fill.to_html(false))))
	mat.zone_inner = Color(str(data.get("zone_inner", mat.zone_inner.to_html(false))))
	mat.zone_outline_alpha = clampf(float(data.get("zone_outline_alpha", mat.zone_outline_alpha)), 0.0, 1.0)
	mat.glyph_alpha = clampf(float(data.get("glyph_alpha", mat.glyph_alpha)), 0.0, 1.0)
	return mat
