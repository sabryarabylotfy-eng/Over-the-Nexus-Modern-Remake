extends CanvasLayer
## Lightweight dialogue UI shared by world NPCs.

## Emitted whenever a dialogue stops being open. `completed` is true only when
## the player read it to the end; a dialogue closed from outside (a quest
## completion, a scene restart) reports false, so a caller that was waiting for
## the player to finish does not act on someone else's close.
signal dialogue_closed(completed: bool)

var dialogue_open: bool = false
var _lines: Array[String] = []
var _line_index: int = 0

var _panel: PanelContainer
var _speaker_label: Label
var _body_label: Label
var _continue_label: Label
var _prompt_label: Label

func _ready() -> void:
	layer = 20
	_build_ui()
	QuestManager.quest_completed.connect(_on_quest_completed)

func _build_ui() -> void:
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	_prompt_label = Label.new()
	_prompt_label.text = "E  TALK"
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.add_theme_font_size_override("font_size", 22)
	_prompt_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_prompt_label.offset_left = -130
	_prompt_label.offset_top = 28
	_prompt_label.offset_right = 130
	_prompt_label.offset_bottom = 66
	_prompt_label.visible = false
	root.add_child(_prompt_label)

	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_panel.anchor_top = 0.73
	_panel.anchor_bottom = 0.97
	_panel.offset_left = 70
	_panel.offset_right = -70
	_panel.visible = false
	root.add_child(_panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	_panel.add_child(column)

	_speaker_label = Label.new()
	_speaker_label.add_theme_font_size_override("font_size", 24)
	column.add_child(_speaker_label)

	_body_label = Label.new()
	_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_label.custom_minimum_size = Vector2(0, 72)
	_body_label.add_theme_font_size_override("font_size", 20)
	column.add_child(_body_label)

	_continue_label = Label.new()
	_continue_label.text = "E  CONTINUE"
	_continue_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_continue_label.add_theme_font_size_override("font_size", 14)
	column.add_child(_continue_label)

func set_prompt(is_visible: bool) -> void:
	if not dialogue_open:
		_prompt_label.visible = is_visible

func show_dialogue(speaker: String, dialogue_lines: Array[String]) -> void:
	if dialogue_lines.is_empty():
		return
	# Copy, so close_dialogue() never clears the NPC's own lines.
	_lines = dialogue_lines.duplicate()
	_line_index = 0
	dialogue_open = true
	_prompt_label.visible = false
	_panel.visible = true
	_speaker_label.text = speaker
	_show_current_line()

func _on_quest_completed(_quest_id: String) -> void:
	close_dialogue()

func close_dialogue() -> void:
	var was_open := dialogue_open
	dialogue_open = false
	_lines.clear()
	_line_index = 0
	_panel.visible = false
	_prompt_label.visible = false
	if was_open:
		dialogue_closed.emit(false)

func _show_current_line() -> void:
	_body_label.text = _lines[_line_index]
	_continue_label.text = "E  CONTINUE" if _line_index < _lines.size() - 1 else "E  CLOSE"

func _unhandled_input(event: InputEvent) -> void:
	if dialogue_open and event.is_action_pressed("interact"):
		advance_dialogue()
		get_viewport().set_input_as_handled()

func advance_dialogue() -> void:
	if not dialogue_open:
		return
	_line_index += 1
	if _line_index >= _lines.size():
		dialogue_open = false
		_panel.visible = false
		dialogue_closed.emit(true)
		return
	_show_current_line()
