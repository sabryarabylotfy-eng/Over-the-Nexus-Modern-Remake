extends CanvasLayer
## Lightweight dialogue UI shared by world NPCs.

## Emitted whenever a dialogue stops being open. `completed` is true only when
## the player read it to the end; a dialogue closed from outside (a quest
## completion, a scene restart) reports false, so a caller that was waiting for
## the player to finish does not act on someone else's close.
signal dialogue_closed(completed: bool)

const COLOR_PANEL := Color("#07152b")
const COLOR_PANEL_INNER := Color("#0b2040")
const COLOR_CYAN := Color("#18a8ff")
const COLOR_CYAN_SOFT := Color("#65caff")
const COLOR_GOLD := Color("#ffc52e")
const COLOR_TEXT := Color("#f3f7ff")
const COLOR_MUTED := Color("#9db8d8")

var dialogue_open: bool = false
var _lines: Array[String] = []
var _line_index: int = 0

var _panel: PanelContainer
var _speaker_label: Label
var _body_label: Label
var _continue_label: Label
var _prompt_panel: PanelContainer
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

	# Interaction hint: a compact blue glass badge above the dialogue panel.
	_prompt_panel = PanelContainer.new()
	_prompt_panel.name = "InteractionPrompt"
	_prompt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_prompt_panel.offset_left = -132
	_prompt_panel.offset_top = 26
	_prompt_panel.offset_right = 132
	_prompt_panel.offset_bottom = 76
	_prompt_panel.add_theme_stylebox_override("panel", _make_panel_style(
		Color(0.025, 0.075, 0.15, 0.96), COLOR_CYAN, 2, 9, 12
	))
	_prompt_panel.visible = false
	root.add_child(_prompt_panel)

	var prompt_margin := MarginContainer.new()
	prompt_margin.add_theme_constant_override("margin_left", 15)
	prompt_margin.add_theme_constant_override("margin_right", 15)
	prompt_margin.add_theme_constant_override("margin_top", 5)
	prompt_margin.add_theme_constant_override("margin_bottom", 5)
	_prompt_panel.add_child(prompt_margin)

	_prompt_label = Label.new()
	_prompt_label.text = "E   تحدث"
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_prompt_label.add_theme_font_size_override("font_size", 21)
	_prompt_label.add_theme_color_override("font_color", COLOR_TEXT)
	_prompt_margin_add(prompt_margin, _prompt_label)

	# Main dialogue window: deep navy glass, cyan frame, and a gold accent.
	_panel = PanelContainer.new()
	_panel.name = "DialoguePanel"
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_panel.anchor_top = 0.70
	_panel.anchor_bottom = 0.975
	_panel.offset_left = 58
	_panel.offset_right = -58
	_panel.add_theme_stylebox_override("panel", _make_panel_style(
		Color(0.018, 0.045, 0.095, 0.97), COLOR_CYAN, 2, 12, 22
	))
	_panel.visible = false
	root.add_child(_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 25)
	margin.add_theme_constant_override("margin_right", 25)
	margin.add_theme_constant_override("margin_top", 15)
	margin.add_theme_constant_override("margin_bottom", 13)
	_panel.add_child(margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 9)
	margin.add_child(column)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	column.add_child(header)

	_speaker_label = Label.new()
	_speaker_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_speaker_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_speaker_label.add_theme_font_size_override("font_size", 27)
	_speaker_label.add_theme_color_override("font_color", COLOR_GOLD)
	_speaker_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.75))
	_speaker_label.add_theme_constant_override("outline_size", 3)
	header.add_child(_speaker_label)

	var dialogue_tag := Label.new()
	dialogue_tag.text = "حوار"
	dialogue_tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	dialogue_tag.add_theme_font_size_override("font_size", 16)
	dialogue_tag.add_theme_color_override("font_color", COLOR_CYAN_SOFT)
	header.add_child(dialogue_tag)

	var accent := ColorRect.new()
	accent.custom_minimum_size = Vector2(0, 2)
	accent.color = Color(0.08, 0.55, 0.95, 0.9)
	accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(accent)

	_body_label = Label.new()
	_body_label.name = "DialogueText"
	_body_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body_label.custom_minimum_size = Vector2(0, 82)
	_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_body_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_body_label.add_theme_font_size_override("font_size", 23)
	_body_label.add_theme_color_override("font_color", COLOR_TEXT)
	_body_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.65))
	_body_label.add_theme_constant_override("shadow_offset_x", 1)
	_body_label.add_theme_constant_override("shadow_offset_y", 2)
	column.add_child(_body_label)

	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_END
	column.add_child(footer)

	_continue_label = Label.new()
	_continue_label.text = "E   متابعة"
	_continue_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_continue_label.add_theme_font_size_override("font_size", 17)
	_continue_label.add_theme_color_override("font_color", COLOR_GOLD)
	footer.add_child(_continue_label)

func _prompt_margin_add(parent: MarginContainer, child: Control) -> void:
	parent.add_child(child)

func _make_panel_style(
	background: Color,
	border: Color,
	border_width: int,
	corner_radius: int,
	shadow_size: int
) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.set_border_width_all(border_width)
	style.border_color = border
	style.set_corner_radius_all(corner_radius)
	style.shadow_color = Color(0.0, 0.35, 0.85, 0.28)
	style.shadow_size = shadow_size
	style.shadow_offset = Vector2(0, 5)
	style.anti_aliasing = true
	return style

func set_prompt(is_visible: bool) -> void:
	if not dialogue_open:
		_prompt_panel.visible = is_visible

func show_dialogue(speaker: String, dialogue_lines: Array[String]) -> void:
	if dialogue_lines.is_empty():
		return
	# Copy, so close_dialogue() never clears the NPC's own lines.
	_lines = dialogue_lines.duplicate()
	_line_index = 0
	dialogue_open = true
	_prompt_panel.visible = false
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
	_prompt_panel.visible = false
	if was_open:
		dialogue_closed.emit(false)

func _show_current_line() -> void:
	_body_label.text = _lines[_line_index]
	_continue_label.text = "E   متابعة" if _line_index < _lines.size() - 1 else "E   إغلاق"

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
