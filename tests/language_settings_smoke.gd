extends SceneTree
## Interface language tests.
##
## What is being proved: a fresh install opens in English, the settings panel on
## the title screen switches the game to Arabic, the choice survives a restart,
## and the interface turns right to left instead of only swapping words. The
## catalogs have to stay in step, because a key missing from one language is a
## line that reads in the other.

const TITLE_SCENE := "res://scenes/menu/title_screen.tscn"
const DIALOGUE_BOX_SCENE := "res://scenes/ui/dialogue_box.tscn"
const PAUSE_SCRIPT := "res://scripts/pause_menu.gd"
const TEST_DIRECTORY := "user://language_test"
const TEST_CONFIG := "user://language_test/settings.cfg"
const ENGLISH_CATALOG := "res://data/localization/en.json"
const ARABIC_CATALOG := "res://data/localization/ar.json"

var _failed := false
var _settings: Node
var _registry: Node

func _initialize() -> void:
	call_deferred("_run")

func _fail(reason: String) -> void:
	_failed = true
	push_error("LANGUAGE SETTINGS TEST FAILED: " + reason)
	print("RESULT: language settings failed - " + reason)
	quit(1)

func _check(condition: bool, reason: String) -> bool:
	if condition:
		return true
	_fail(reason)
	return false

func _run() -> void:
	_settings = root.get_node_or_null("Settings")
	_registry = root.get_node_or_null("ContentRegistry")
	if _settings == null or _registry == null:
		_fail("Settings or ContentRegistry autoload is missing")
		return
	# This test reads and writes its own settings file so it can neither pick up
	# the player's language nor leave one behind.
	_clear_test_settings()
	_settings.set("config_path_override", TEST_CONFIG)
	_settings.call("set_language", "en")

	# The stored choice is read while the registry is still starting up, so the
	# language list has to survive the registry having nothing to say yet.
	var saved_catalogs: Dictionary = _registry.get("_catalogs")
	_registry.set("_catalogs", {})
	var shipped: Array = _settings.call("available_languages")
	_registry.set("_catalogs", saved_catalogs)
	if not _check(shipped == ["en", "ar"], "the shipped languages were not found before the catalogs loaded: %s" % str(shipped)):
		return
	print("PASS: both languages are known before the registry loads its catalogs")

	# ---------------------------------------------------------- fresh install
	_check(String(_settings.get("language")) == "en", "a fresh install did not start in English")
	_check(String(_registry.get("locale")) == "en", "ContentRegistry did not resolve English")
	_check(String(_registry.call("get_localized_text", "ui.menu.new_game")) == "New Game", "the English catalog did not resolve the menu label")
	print("PASS: a fresh install starts in English")

	# ------------------------------------------------------------- catalog parity
	var english := _read_catalog(ENGLISH_CATALOG)
	var arabic := _read_catalog(ARABIC_CATALOG)
	if not _check(not english.is_empty() and not arabic.is_empty(), "a localization catalog is missing or empty"):
		return
	for key in english:
		if not _check(arabic.has(key), "the Arabic catalog is missing '%s'" % key):
			return
		if not _check(not String(arabic[key]).strip_edges().is_empty(), "the Arabic catalog has an empty value for '%s'" % key):
			return
	for key in arabic:
		if not _check(english.has(key), "the Arabic catalog has a key English does not: '%s'" % key):
			return
	print("PASS: both catalogs carry the same %d keys" % english.size())

	# ------------------------------------------------------------ title screen
	var screen: Control = await _open_title()
	var menu: Control = screen.get_node_or_null("MainMenu")
	var panel: Control = screen.get_node_or_null("SettingsPanel")
	if not _check(menu != null and panel != null, "the title screen has no menu or no settings panel"):
		return
	if not _check(String(menu.call("item_label", "new_game")) == "New Game", "the menu does not read English"):
		return
	if not _check(not bool(menu.call("is_rtl_layout")), "the menu mirrored itself in English"):
		return
	print("PASS: the menu opens in English and is laid out left to right")

	# ----------------------------------------------------------- the settings panel
	screen.call("_on_menu_action", "settings")
	await process_frame
	await process_frame
	if not _check(bool(panel.call("is_open")), "the Settings action did not open the settings panel"):
		return
	var languages: Array = panel.call("available_languages")
	if not _check(languages == ["en", "ar"], "the settings panel offers %s, not both languages" % str(languages)):
		return
	if not _check(String(panel.call("selected_language")) == "en", "the settings panel did not preselect the language in use"):
		return
	if not _check(not _row_label(panel, "en").is_empty(), "the English row has no name on it"):
		return
	if not _check(_row_label(panel, "ar") == "العربية", "the Arabic row is not named العربية"):
		return
	print("PASS: the settings panel offers English and العربية")

	panel.call("select_row", "ar")
	panel.call("apply_selected")
	await process_frame
	await process_frame
	if not _check(String(_settings.get("language")) == "ar", "choosing العربية did not switch the language"):
		return
	if not _check(String(_registry.call("get_localized_text", "ui.menu.new_game")) == "بدء اللعبة", "the Arabic catalog did not resolve the menu label"):
		return
	if not _check(_has_arabic(String(menu.call("item_label", "new_game"))), "the menu label did not turn Arabic"):
		return
	if not _check(bool(menu.call("is_rtl_layout")), "the menu did not mirror for Arabic"):
		return
	var arrow: TextureRect = menu.get("_arrow")
	if not _check(arrow != null and arrow.flip_h, "the selection arrow did not flip for Arabic"):
		return
	var box: VBoxContainer = menu.get("_box")
	if not _check(box != null and box.position.x > menu.size.x * 0.5, "the menu column did not move to the right side"):
		return
	if not _check(bool(panel.call("is_open")), "switching the language closed the settings panel"):
		return
	if not _check(_has_arabic(_settings_title(panel)), "the open settings panel did not redraw in Arabic"):
		return
	print("PASS: choosing العربية switches the interface and mirrors the menu")

	# A panel that is already open has to redraw in the new language rather than
	# staying in the one it was opened in.
	panel.call("close")
	screen.call("_on_menu_action", "duel_log")
	await process_frame
	if not _check(_has_arabic(_panel_body(screen)), "the Duel Log panel did not open in Arabic"):
		return
	_settings.call("set_language", "en")
	await process_frame
	if not _check(_panel_body(screen).find("not built") >= 0, "the open panel did not redraw in English"):
		return
	if not _check(not _has_arabic(_panel_body(screen)), "the open panel kept Arabic words in English"):
		return
	screen.call("_close_panel")
	_settings.call("set_language", "ar")
	await process_frame
	print("PASS: an open panel redraws in the language the player switches to")

	# ------------------------------------------------------------- persistence
	var stored := ConfigFile.new()
	if not _check(stored.load(TEST_CONFIG) == OK, "the language choice was not written to the settings file"):
		return
	if not _check(String(stored.get_value("display", "language", "")) == "ar", "the settings file did not record Arabic"):
		return
	# A restart: the registry forgets the language, the stored choice puts it back.
	_registry.call("set_locale", "en")
	_settings.call("load_settings")
	if not _check(String(_settings.get("language")) == "ar", "the stored choice did not survive a reload"):
		return
	if not _check(String(_registry.get("locale")) == "ar", "a reload did not re-apply the stored language"):
		return
	print("PASS: the choice is written down and a restart opens in Arabic")

	# --------------------------------------------------------------- story text
	var greeting_key := "dialogue.crash_town_resident.greeting"
	if not _check(_has_arabic(String(_registry.call("get_localized_text", greeting_key))), "the story line has no Arabic"):
		return
	if not _check(String(english[greeting_key]) == "Rough times out here. The roads around Crash Town are not what they used to be.", "the English story line changed"):
		return
	print("PASS: the story content is translated and the English line is untouched")

	# ------------------------------------------------------------- dialogue box
	var box_node: Control = load(DIALOGUE_BOX_SCENE).instantiate()
	root.add_child(box_node)
	await process_frame
	await process_frame
	var hint_advance: Label = box_node.get_node_or_null("HintAdvance")
	var hint_close: Label = box_node.get_node_or_null("HintClose")
	if not _check(hint_advance != null and hint_close != null, "the dialogue box has no hint bar"):
		return
	if not _check(hint_advance.text == "متابعة" and hint_close.text == "إغلاق", "the dialogue hint bar did not turn Arabic"):
		return
	box_node.call("present", "ساكن المدينة", ["مرحباً"])
	await process_frame
	var body: Label = box_node.call("body_label")
	if not _check(body.text_direction == Control.TEXT_DIRECTION_RTL, "an Arabic line did not read right to left"):
		return
	box_node.queue_free()
	await process_frame
	print("PASS: the dialogue box follows the language")

	# -------------------------------------------------------------- pause menu
	var pause: CanvasLayer = load(PAUSE_SCRIPT).new()
	root.add_child(pause)
	await process_frame
	var button_texts := _button_texts(pause)
	if not _check(button_texts.has("متابعة"), "the pause menu did not turn Arabic: %s" % str(button_texts)):
		return
	pause.queue_free()
	await process_frame
	print("PASS: the pause menu follows the language")

	# ------------------------------------------------------------- back to English
	_settings.call("set_language", "en")
	await process_frame
	if not _check(_has_arabic(String(menu.call("item_label", "new_game"))) == false, "the menu stayed Arabic after switching back"):
		return
	if not _check(not bool(menu.call("is_rtl_layout")), "the menu stayed mirrored after switching back"):
		return
	await _close(screen)

	# ------------------------------------------------------------ refused values
	if not _check(_settings.call("set_language", "fr") == false, "a language this build does not ship was accepted"):
		return
	if not _check(String(_settings.get("language")) == "en", "a refused language changed the interface"):
		return
	# A missing file is a fresh install, not a broken one.
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_CONFIG))
	_settings.call("load_settings")
	if not _check(String(_settings.get("language")) == "en", "a missing settings file did not fall back to English"):
		return
	# A file naming a language this build does not ship is treated the same way.
	var bogus := ConfigFile.new()
	bogus.set_value("display", "language", "fr")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TEST_DIRECTORY))
	bogus.save(TEST_CONFIG)
	_settings.call("load_settings")
	if not _check(String(_settings.get("language")) == "en", "a stored language this build does not ship was accepted"):
		return
	print("PASS: an unknown language is refused and an absent setting falls back to English")

	_clear_test_settings()
	print("LANGUAGE SETTINGS TESTS PASSED: English is the default, العربية is chosen from the settings panel, the choice persists across a restart, and the interface mirrors for right-to-left rather than only swapping words.")
	await process_frame
	quit(0)


func _open_title() -> Control:
	var screen: Control = load(TITLE_SCENE).instantiate()
	root.add_child(screen)
	current_scene = screen
	await process_frame
	await process_frame
	return screen


func _close(screen: Control) -> void:
	if screen != null and is_instance_valid(screen):
		screen.queue_free()
		current_scene = null
	await process_frame
	await process_frame


func _settings_title(panel: Control) -> String:
	var label: Label = panel.get("_title")
	return label.text if label != null else ""


func _panel_body(screen: Control) -> String:
	var label: Label = screen.get("_panel_body")
	return label.text if label != null else ""


func _row_label(panel: Control, code: String) -> String:
	for row in panel.get("_rows"):
		if String(row.get_meta("code")) == code:
			var label: Label = row.get_meta("label")
			return label.text
	return ""


func _button_texts(pause: CanvasLayer) -> Array:
	var texts := []
	for button in pause.get("_buttons"):
		texts.append(String(button.text))
	return texts


func _read_catalog(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}


func _has_arabic(text: String) -> bool:
	for i in text.length():
		var code := text.unicode_at(i)
		if code >= 0x0600 and code <= 0x06FF:
			return true
		if code >= 0xFB50 and code <= 0xFEFF:
			return true
	return false


func _clear_test_settings() -> void:
	var path := ProjectSettings.globalize_path(TEST_CONFIG)
	if FileAccess.file_exists(TEST_CONFIG):
		DirAccess.remove_absolute(path)
	var directory := ProjectSettings.globalize_path(TEST_DIRECTORY)
	if DirAccess.dir_exists_absolute(directory):
		DirAccess.remove_absolute(directory)
