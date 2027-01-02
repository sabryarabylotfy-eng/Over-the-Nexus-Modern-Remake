extends Control
## Entry screen: hosts the main menu and decides what each action does.
##
## The menu owns its layout, art and input; it emits menu_action(id) and keeps no
## game state. This host answers those actions: New Game starts a fresh run in
## Crash Town, Continue loads the saved game (and is disabled when no save
## exists), Duel Log and About open an honest panel, Settings opens the language
## panel, and Quit exits.
##
## Every word on this screen comes from the localization catalog in the language
## the player chose, and the panels lay themselves out right to left for Arabic.

const TOWN_SCENE := "res://scenes/main.tscn"
const ARABIC_BOLD := "res://assets/fonts/Tajawal-Bold.ttf"
const ARABIC_MEDIUM := "res://assets/fonts/Tajawal-Medium.ttf"
const SETTINGS_PANEL := preload("res://scripts/menu/settings_panel.gd")
const SAVE_SLOT := "main"

@onready var _menu: Control = $MainMenu

var _overlay: Control
var _panel: PanelContainer
var _panel_title: Label
var _panel_body: Label
var _panel_hint: Label
var _panel_open := false
## The catalog keys behind the panel on screen, so a language switch can redraw
## it in place instead of leaving a panel in the language it was opened in.
var _panel_title_key := ""
var _panel_body_key := ""
var _panel_args: Array = []
var _settings_panel: Control


func _ready() -> void:
	# The town HUD is an autoload, so it exists on this screen too; hide it before
	# anything is drawn, or its controls hint lands on the menu's A/B badges.
	QuestManager.set_hud_enabled(false)
	_menu.menu_action.connect(_on_menu_action)
	_build_panel()
	_build_settings_panel()
	Settings.language_changed.connect(_on_language_changed)
	_refresh_continue()
	_apply_language()


func _refresh_continue() -> void:
	var save_manager := get_node_or_null("/root/SaveManager")
	var has_save := save_manager != null and bool(save_manager.call("has_save", SAVE_SLOT))
	_menu.call("set_item_disabled", "continue", not has_save)


func _on_menu_action(id: String) -> void:
	match id:
		"new_game":
			_start_new_game()
		"continue":
			_continue_game()
		"duel_log":
			_show_panel("ui.panel.duel_log.title", "ui.panel.duel_log.body")
		"settings":
			_settings_panel.call("open")
		"about":
			_show_panel("ui.panel.about.title", "ui.panel.about.body")
		"quit":
			get_tree().quit()
		_:
			_show_panel("ui.panel.unknown.title", "ui.panel.unknown.body", [id])


func _start_new_game() -> void:
	var quest_manager := get_node_or_null("/root/QuestManager")
	if quest_manager != null and quest_manager.has_method("reset"):
		quest_manager.call("reset")
	var loop := get_node_or_null("/root/CrashTownLoop")
	if loop != null and loop.has_method("reset_state"):
		loop.call("reset_state")
	# Drop anything SaveManager read at boot so the old run cannot leak into the
	# new one; the save file itself is only replaced by the next checkpoint.
	var save_manager := get_node_or_null("/root/SaveManager")
	if save_manager != null and save_manager.has_method("take_loaded_state"):
		save_manager.call("take_loaded_state")
	_enter_town()


func _continue_game() -> void:
	var save_manager := get_node_or_null("/root/SaveManager")
	if save_manager == null or not bool(save_manager.call("has_save", SAVE_SLOT)):
		_refresh_continue()
		return
	var load_error: int = int(save_manager.call("load_game", SAVE_SLOT))
	if load_error != OK:
		_show_panel(
			"ui.panel.continue.title",
			"ui.panel.continue.body",
			[String(save_manager.get("last_error"))]
		)
		return
	var loaded: Dictionary = save_manager.call("take_loaded_state")
	var loop := get_node_or_null("/root/CrashTownLoop")
	if loop != null and not loaded.is_empty():
		loop.call("restore_state", loaded)
	_enter_town()


func _enter_town() -> void:
	QuestManager.set_hud_enabled(true)
	get_tree().change_scene_to_file(TOWN_SCENE)


# ------------------------------------------------------------------ panels

func _build_panel() -> void:
	_overlay = Control.new()
	_overlay.name = "PanelOverlay"
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay.visible = false
	add_child(_overlay)

	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.02, 0.05, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(center)

	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(620, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.045, 0.09, 0.19, 0.97)
	style.border_color = Color(0.98, 0.76, 0.27)
	style.set_border_width_all(2)
	style.set_corner_radius_all(14)
	style.content_margin_left = 34
	style.content_margin_right = 34
	style.content_margin_top = 26
	style.content_margin_bottom = 24
	style.shadow_color = Color(0.02, 0.08, 0.2, 0.6)
	style.shadow_size = 12
	_panel.add_theme_stylebox_override("panel", style)
	center.add_child(_panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 16)
	_panel.add_child(column)

	_panel_title = Label.new()
	_panel_title.add_theme_font_override("font", _font(ARABIC_BOLD))
	_panel_title.add_theme_font_size_override("font_size", 32)
	_panel_title.add_theme_color_override("font_color", Color(0.98, 0.80, 0.34))
	column.add_child(_panel_title)

	_panel_body = Label.new()
	_panel_body.add_theme_font_override("font", _font(ARABIC_MEDIUM))
	_panel_body.add_theme_font_size_override("font_size", 23)
	_panel_body.add_theme_color_override("font_color", Color(0.92, 0.95, 0.98))
	_panel_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_panel_body)

	_panel_hint = Label.new()
	_panel_hint.add_theme_font_override("font", _font(ARABIC_MEDIUM))
	_panel_hint.add_theme_font_size_override("font_size", 18)
	_panel_hint.add_theme_color_override("font_color", Color(0.62, 0.74, 0.88))
	column.add_child(_panel_hint)


func _build_settings_panel() -> void:
	_settings_panel = SETTINGS_PANEL.new()
	_settings_panel.name = "SettingsPanel"
	add_child(_settings_panel)
	_settings_panel.language_chosen.connect(_on_language_chosen)


func _on_language_chosen(code: String) -> void:
	# Settings writes the choice down and reports it back; every screen, this one
	# included, redraws from that one signal.
	Settings.set_language(code)


func _on_language_changed(_language: String) -> void:
	_apply_language()


func _apply_language() -> void:
	if _panel_hint != null:
		_panel_hint.text = ContentRegistry.get_localized_text("ui.panel.close_hint")
		_panel_hint.text_direction = Settings.text_direction()
		_panel_hint.horizontal_alignment = Settings.text_alignment()
	for label in [_panel_title, _panel_body]:
		label.text_direction = Settings.text_direction()
		label.horizontal_alignment = Settings.text_alignment()
	if _panel_open:
		_refresh_panel_text()


func _show_panel(title_key: String, body_key: String, args: Array = []) -> void:
	_panel_title_key = title_key
	_panel_body_key = body_key
	_panel_args = args
	_refresh_panel_text()
	_overlay.visible = true
	_panel_open = true


func _refresh_panel_text() -> void:
	_panel_title.text = ContentRegistry.get_localized_text(_panel_title_key)
	var body := ContentRegistry.get_localized_text(_panel_body_key)
	if not _panel_args.is_empty() and body.contains("%s"):
		body = body % _panel_args[0]
	_panel_body.text = body


func _close_panel() -> void:
	_overlay.visible = false
	_panel_open = false


func _input(event: InputEvent) -> void:
	# The settings panel owns the keyboard while it is open, and it marks what it
	# handles; this host must not close it as if it were a text panel.
	if _settings_panel != null and bool(_settings_panel.call("is_open")):
		return
	if not _panel_open:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		_close_panel()


func _font(path: String) -> FontFile:
	return load(path) as FontFile
