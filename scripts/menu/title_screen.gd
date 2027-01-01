extends Control
## Entry screen: hosts the main menu and decides what each action does.
##
## The menu owns its layout, art and input; it emits menu_action(id) and keeps no
## game state. This host answers those actions: New Game starts a fresh run in
## Crash Town, Continue loads the saved game (and is disabled when no save
## exists), Duel Log, Settings and About open an honest panel, and Quit exits.

const TOWN_SCENE := "res://scenes/main.tscn"
const ARABIC_BOLD := "res://assets/fonts/Tajawal-Bold.ttf"
const ARABIC_MEDIUM := "res://assets/fonts/Tajawal-Medium.ttf"
const SAVE_SLOT := "main"

const ABOUT_AR := "نسخة غير رسمية من صنع المعجبين، مستوحاة من Yu-Gi-Oh! 5D's: Over the Nexus."
const ABOUT_EN := "Over the Nexus - Modern Remake\nGodot 4.8 · Offline · PC"

@onready var _menu: Control = $MainMenu

var _overlay: Control
var _panel: PanelContainer
var _panel_title: Label
var _panel_body: Label
var _panel_note: Label
var _panel_open := false


func _ready() -> void:
	_menu.menu_action.connect(_on_menu_action)
	_build_panel()
	_refresh_continue()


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
			_show_panel("سجل المبارزات", "سجل المبارزات غير مبني بعد في هذا الإصدار.", "Duel history is not built in this version yet.")
		"settings":
			_show_panel("إعدادات اللعبة", "شاشة الإعدادات غير مبنية بعد في هذا الإصدار.", "Settings are not built in this version yet.")
		"about":
			_show_panel("حول اللعبة", ABOUT_AR, ABOUT_EN)
		"quit":
			get_tree().quit()
		_:
			_show_panel("إجراء غير معروف", "هذا الإجراء غير معروف.", "Unknown menu action: %s" % id)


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
		_show_panel("متابعة اللعبة", "تعذر تحميل الحفظ.", "The save could not be loaded: %s" % String(save_manager.get("last_error")))
		return
	var loaded: Dictionary = save_manager.call("take_loaded_state")
	var loop := get_node_or_null("/root/CrashTownLoop")
	if loop != null and not loaded.is_empty():
		loop.call("restore_state", loaded)
	_enter_town()


func _enter_town() -> void:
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
	_panel_title.text_direction = Control.TEXT_DIRECTION_RTL
	_panel_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	column.add_child(_panel_title)

	_panel_body = Label.new()
	_panel_body.add_theme_font_override("font", _font(ARABIC_MEDIUM))
	_panel_body.add_theme_font_size_override("font_size", 23)
	_panel_body.add_theme_color_override("font_color", Color(0.92, 0.95, 0.98))
	_panel_body.text_direction = Control.TEXT_DIRECTION_RTL
	_panel_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_panel_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_panel_body)

	_panel_note = Label.new()
	_panel_note.add_theme_font_override("font", _font(ARABIC_MEDIUM))
	_panel_note.add_theme_font_size_override("font_size", 20)
	_panel_note.add_theme_color_override("font_color", Color(0.78, 0.86, 0.96))
	_panel_note.text_direction = Control.TEXT_DIRECTION_LTR
	_panel_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_panel_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_panel_note)

	var hint := Label.new()
	hint.text = "اضغط A أو B أو ESC للإغلاق"
	hint.add_theme_font_override("font", _font(ARABIC_MEDIUM))
	hint.add_theme_font_size_override("font_size", 18)
	hint.add_theme_color_override("font_color", Color(0.62, 0.74, 0.88))
	hint.text_direction = Control.TEXT_DIRECTION_RTL
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	column.add_child(hint)


func _show_panel(title: String, body: String, note: String) -> void:
	_panel_title.text = title
	_panel_body.text = body
	_panel_note.text = note
	_panel_note.visible = not note.is_empty()
	_overlay.visible = true
	_panel_open = true


func _close_panel() -> void:
	_overlay.visible = false
	_panel_open = false


func _input(event: InputEvent) -> void:
	if not _panel_open:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		_close_panel()


func _font(path: String) -> FontFile:
	return load(path) as FontFile
