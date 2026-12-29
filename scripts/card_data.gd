extends RefCounted
class_name CardData
## Where the duel finds its card data at runtime.
##
## Card data never travels inside an exported pack: the owner's rule is that
## cards.bin and the card scripts stay out of anything that gets passed on. So the
## duel looks for them outside the pack, in this order:
##
##   1. $OTN_CARD_DATA - a directory holding cards.bin and a scripts/ folder.
##      This is what a headless run uses.
##   2. A "carddata" folder beside the executable (or the project root when
##      running from the editor), same layout.
##   3. user://carddata, same layout.
##
## Nothing here reads or writes card contents; it only says where they are.

const CARDS_FILE := "cards.bin"
const SCRIPTS_DIR := "scripts"

static func resolve() -> Dictionary:
	var candidates: Array[String] = []
	var from_env := OS.get_environment("OTN_CARD_DATA")
	if not from_env.is_empty():
		candidates.append(from_env)
	candidates.append(_beside_executable())
	candidates.append(ProjectSettings.globalize_path("user://carddata"))
	for base in candidates:
		var result := _check(base)
		if bool(result.get("ok", false)):
			return result
	return {
		"ok": false,
		"cards_bin": "",
		"scripts_dir": "",
		"searched": candidates,
		"error": "No card data found. Put cards.bin and a scripts folder in a carddata folder beside the game, or set OTN_CARD_DATA.",
	}

static func _beside_executable() -> String:
	var exe_path := OS.get_executable_path()
	if exe_path.is_empty():
		return ProjectSettings.globalize_path("res://carddata")
	return exe_path.get_base_dir().path_join("carddata")

static func _check(base: String) -> Dictionary:
	if base.is_empty():
		return {"ok": false}
	var cards_path := base.path_join(CARDS_FILE)
	var scripts_path := base.path_join(SCRIPTS_DIR)
	if not FileAccess.file_exists(cards_path):
		return {"ok": false, "cards_bin": cards_path, "scripts_dir": scripts_path}
	if not DirAccess.dir_exists_absolute(scripts_path):
		return {"ok": false, "cards_bin": cards_path, "scripts_dir": scripts_path}
	for required in ["constant.lua", "utility.lua"]:
		if not FileAccess.file_exists(scripts_path.path_join(required)):
			return {"ok": false, "cards_bin": cards_path, "scripts_dir": scripts_path}
	return {"ok": true, "cards_bin": cards_path, "scripts_dir": scripts_path, "error": ""}
