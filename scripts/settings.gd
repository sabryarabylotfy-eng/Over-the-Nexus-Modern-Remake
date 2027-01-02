extends Node
## Player settings that survive a restart and belong to no save slot.
##
## The interface language is the setting this build has. English is what a fresh
## install starts in; the player switches to Arabic from the title screen's
## settings panel. The choice lives in user://settings.cfg rather than in a save
## slot, so starting a new game or deleting the save does not change it.
##
## This node owns the choice and its persistence. The text itself comes from the
## catalogs ContentRegistry already loads, and every screen listens to
## language_changed so one switch re-reads the whole interface.

signal language_changed(language: String)

const CONFIG_PATH := "user://settings.cfg"
const SECTION := "display"
const LANGUAGE_KEY := "language"
const DEFAULT_LANGUAGE := "en"
## Languages written right to left. The interface mirrors its layout for these.
const RTL_LANGUAGES := ["ar"]
const LOCALIZATION_DIRECTORY := "res://data/localization"

## Where the choice is written. A test points this at its own file so it cannot
## read the player's setting or leave one behind.
var config_path_override: String = ""

## The language in use. Always one this build ships a catalog for.
var language: String = DEFAULT_LANGUAGE
## Why the last write failed, when one did. The choice still applies for this
## session; only the next launch would miss it.
var last_error: String = ""

func _ready() -> void:
	load_settings()

## Read the stored choice. A missing file, an unreadable one, or a language this
## build does not ship all fall back to English instead of to a blank interface.
func load_settings() -> String:
	language = DEFAULT_LANGUAGE
	var config := ConfigFile.new()
	if config.load(_config_path()) == OK:
		var stored: Variant = config.get_value(SECTION, LANGUAGE_KEY, DEFAULT_LANGUAGE)
		if typeof(stored) == TYPE_STRING and is_supported_language(String(stored)):
			language = String(stored)
	_apply()
	return language

## Switch the language, apply it and write it down. Returns false for a language
## this build does not ship, so a caller cannot put the game into one.
func set_language(code: String) -> bool:
	if not is_supported_language(code):
		return false
	if language == code:
		return true
	language = code
	_apply()
	save_settings()
	language_changed.emit(language)
	return true

func save_settings() -> Error:
	last_error = ""
	var path := _config_path()
	# ConfigFile writes a file, it does not make the folder it lives in.
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var config := ConfigFile.new()
	config.set_value(SECTION, LANGUAGE_KEY, language)
	var error := config.save(path)
	if error != OK:
		last_error = "Could not write the language setting: %s" % error_string(error)
		push_warning(last_error)
	return error

func is_supported_language(code: String) -> bool:
	return available_languages().has(code)

## The languages the game can show, taken from the catalogs that actually loaded.
##
## This is asked before the registry has loaded its catalogs: Settings is the
## first autoload, and it has to decide whether the stored choice is a language
## this build ships while the registry is still starting up. So when the registry
## has nothing to say, the catalog files on disk answer instead - a language is
## shipped when its file is there - and the stored choice is not thrown away on
## every launch.
func available_languages() -> Array[String]:
	var result: Array[String] = []
	var registry := get_node_or_null("/root/ContentRegistry")
	if registry != null and registry.has_method("available_locales"):
		for code in registry.call("available_locales"):
			result.append(String(code))
	if result.is_empty():
		result = _shipped_languages()
	if result.is_empty():
		result.append(DEFAULT_LANGUAGE)
	return result


func _shipped_languages() -> Array[String]:
	var codes: Array[String] = []
	var directory := DirAccess.open(LOCALIZATION_DIRECTORY)
	if directory == null:
		return codes
	for file_name in directory.get_files():
		if file_name.ends_with(".json"):
			codes.append(file_name.trim_suffix(".json"))
	codes.sort()
	# English is the source catalog, so it leads the list the settings panel shows.
	if codes.has(DEFAULT_LANGUAGE):
		codes.erase(DEFAULT_LANGUAGE)
		codes.insert(0, DEFAULT_LANGUAGE)
	return codes

## True when the interface reads right to left.
func is_rtl() -> bool:
	return RTL_LANGUAGES.has(language)

## The text direction every label in this language uses.
func text_direction() -> Control.TextDirection:
	return Control.TEXT_DIRECTION_RTL if is_rtl() else Control.TEXT_DIRECTION_LTR

## The horizontal alignment text starts from in this language.
func text_alignment() -> HorizontalAlignment:
	return HORIZONTAL_ALIGNMENT_RIGHT if is_rtl() else HORIZONTAL_ALIGNMENT_LEFT

func _apply() -> void:
	var registry := get_node_or_null("/root/ContentRegistry")
	if registry != null and registry.has_method("set_locale"):
		registry.call("set_locale", language)

func _config_path() -> String:
	return config_path_override if not config_path_override.is_empty() else CONFIG_PATH
