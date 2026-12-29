extends CanvasLayer
## Simple pause, restart, and quit controls for the exploration demo.

var _overlay: ColorRect
var _resume_button: Button

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 30
	_build_ui()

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

	var heading := Label.new()
	heading.text = "PAUSED"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 30)
	column.add_child(heading)

	_resume_button = _make_button("Resume")
	_resume_button.pressed.connect(_resume)
	column.add_child(_resume_button)

	var restart_button := _make_button("Restart Demo (fresh)")
	restart_button.pressed.connect(_restart)
	column.add_child(restart_button)

	var quit_button := _make_button("Quit Game")
	quit_button.pressed.connect(_quit)
	column.add_child(quit_button)

	var hint := Label.new()
	hint.text = "Press ESC to resume"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 13)
	column.add_child(hint)

func _make_button(label_text: String) -> Button:
	var button := Button.new()
	button.text = label_text
	button.custom_minimum_size = Vector2(0, 46)
	button.focus_mode = Control.FOCUS_ALL
	return button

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

## A fresh start: the save is deleted and the quest state cleared, so the demo
## plays the same way on the second launch as on the first. Before this, a quest
## completed once stayed completed, and walking into the garage on the next run
## finished a quest that was already finished and started no duel.
func _restart() -> void:
	get_tree().paused = false
	DialogueManager.close_dialogue()
	QuestManager.dismiss_completion_notice()
	reset_progress()
	get_tree().reload_current_scene()

## Everything a fresh start means, in one place, so a test can pin it without
## reloading the scene out from under itself.
func reset_progress() -> void:
	SaveManager.delete_save()
	QuestManager.reset()
	LoopState.reset()

func _quit() -> void:
	get_tree().paused = false
	get_tree().quit()
