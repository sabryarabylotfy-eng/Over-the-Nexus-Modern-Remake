extends CanvasLayer
## Simple pause, restart, and quit controls for the exploration demo.
##
## Every word here is a catalog key, so the panel speaks the interface language
## the player chose; the Arabic face is used when that language needs it.

const ARABIC_MEDIUM := "res://assets/fonts/Tajawal-Medium.ttf"

var _overlay: ColorRect
var _resume_button: Button
var _heading: Label
var _hint: Label
var _buttons: Array = []
## [button, catalog key] for every entry, so one language switch relabels them all.
var _button_keys: Array = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 30
	_build_ui()
	Settings.language_changed.connect(_on_language_changed)
	_apply_language()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		_toggle_pause()
		get_viewport().set_input_as_handled()


func _build_ui() -> void:
	_overlay = ColorRect.new()
	_overlay.name = "PauseOverlay"
	_overlay.color = Color(0.015, 0.025, 0.045, 0.82)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.visible = false
	add_child(_overlay)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(380, 0)
	center.add_child(panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	panel.add_child(column)

	_heading = Label.new()
	_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_heading.add_theme_font_size_override("font_size", 30)
	column.add_child(_heading)

	_resume_button = _make_button("ui.pause.resume")
	_resume_button.pressed.connect(_resume)
	column.add_child(_resume_button)

	var restart_button := _make_button("ui.pause.restart")
	restart_button.pressed.connect(_restart)
	column.add_child(restart_button)

	var deck_button := _make_button("ui.pause.deck_editor")
	deck_button.pressed.connect(_open.bind("res://scenes/deck/deck_editor.tscn"))
	column.add_child(deck_button)

	var field_button := _make_button("ui.pause.field_preview")
	field_button.pressed.connect(_open.bind("res://scenes/duel/duel_field.tscn"))
	column.add_child(field_button)

	var quit_button := _make_button("ui.pause.quit")
	quit_button.pressed.connect(_quit)
	column.add_child(quit_button)

	_hint = Label.new()
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_font_size_override("font_size", 13)
	column.add_child(_hint)


func _make_button(label_key: String) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(0, 46)
	button.focus_mode = Control.FOCUS_ALL
	_buttons.append(button)
	_button_keys.append(label_key)
	return button


## Re-read the words and the font from the interface language.
func _apply_language() -> void:
	var font: FontFile = load(ARABIC_MEDIUM) as FontFile if Settings.is_rtl() else null
	_heading.text = ContentRegistry.get_localized_text("ui.pause.title")
	_heading.text_direction = Settings.text_direction()
	_hint.text = ContentRegistry.get_localized_text("ui.pause.hint")
	_hint.text_direction = Settings.text_direction()
	for i in _buttons.size():
		var button: Button = _buttons[i]
		button.text = ContentRegistry.get_localized_text(String(_button_keys[i]))
		if font != null:
			button.add_theme_font_override("font", font)
		else:
			button.remove_theme_font_override("font")
	for label in [_heading, _hint]:
		if font != null:
			label.add_theme_font_override("font", font)
		else:
			label.remove_theme_font_override("font")


func _on_language_changed(_language: String) -> void:
	_apply_language()


func _toggle_pause() -> void:
	if get_tree().paused:
		_resume()
	else:
		_overlay.visible = true
		get_tree().paused = true
		_resume_button.grab_focus()


func _resume() -> void:
	_overlay.visible = false
	get_tree().paused = false


func _restart() -> void:
	# Autoloads survive scene reloads, so story/quest progress is retained.
	# Only transient scene state is reset by rebuilding the current scene.
	get_tree().paused = false
	DialogueManager.close_dialogue()
	QuestManager.dismiss_completion_notice()
	get_tree().reload_current_scene()


func _open(scene_path: String) -> void:
	get_tree().paused = false
	DialogueManager.close_dialogue()
	get_tree().change_scene_to_file(scene_path)


func _quit() -> void:
	get_tree().paused = false
	get_tree().quit()
