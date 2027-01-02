extends CanvasLayer
## Lightweight dialogue UI shared by world NPCs.

## Emitted whenever a dialogue stops being open. `completed` is true only when
## the player read it to the end; a dialogue closed from outside (a quest
## completion, a scene restart) reports false, so a caller that was waiting for
## the player to finish does not act on someone else's close.
signal dialogue_closed(completed: bool)

const DIALOGUE_BOX_SCENE := preload("res://scenes/ui/dialogue_box.tscn")

const COLOR_CYAN := Color("#18a8ff")
const COLOR_CYAN_SOFT := Color("#65caff")
const COLOR_GOLD := Color("#ffc52e")
const COLOR_TEXT := Color("#f3f7ff")

var dialogue_open: bool = false
var _lines: Array[String] = []
var _line_index: int = 0

var _dialogue_box
var _speaker_label: Label
var _body_label: Label
var _prompt_panel: PanelContainer
var _prompt_label: Label

func _ready() -> void:
	layer = 20
	_build_ui()
	QuestManager.quest_completed.connect(_on_quest_completed)
	Settings.language_changed.connect(_on_language_changed)
	_apply_language()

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
	_prompt_label.text = ""
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_prompt_label.add_theme_font_size_override("font_size", 21)
	_prompt_label.add_theme_color_override("font_color", COLOR_TEXT)
	_prompt_margin_add(prompt_margin, _prompt_label)

	# The panel is a scene of its own (scenes/ui/dialogue_box.tscn): the angular
	# cyan frame, the gold name plate, the portrait slot, the tech emblem, the
	# right-to-left body text with its character-by-character reveal, the
	# breathing advance triangle and the hint bar all live there. This node owns
	# the dialogue state and drives that scene; it does not draw the panel.
	_dialogue_box = DIALOGUE_BOX_SCENE.instantiate()
	root.add_child(_dialogue_box)
	_dialogue_box.closed.connect(_on_box_closed)
	_speaker_label = _dialogue_box.speaker_label()
	_body_label = _dialogue_box.body_label()

func _prompt_margin_add(parent: MarginContainer, child: Control) -> void:
	parent.add_child(child)

## The interaction prompt is a player-facing word, so it follows the interface
## language like every other label.
func _apply_language() -> void:
	if _prompt_label != null:
		_prompt_label.text = ContentRegistry.get_localized_text("ui.hud.talk")
		_prompt_label.text_direction = Settings.text_direction()


func _on_language_changed(_language: String) -> void:
	_apply_language()
	if _dialogue_box != null and _dialogue_box.has_method("refresh_locale"):
		_dialogue_box.call("refresh_locale")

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

## `portrait` is optional: the box shows its own neutral placeholder when the
## caller has no art yet, so a speaker can be added before its portrait exists.
func show_dialogue(speaker: String, dialogue_lines: Array[String], portrait: Texture2D = null) -> void:
	if dialogue_lines.is_empty():
		return
	# Copy, so close_dialogue() never clears the NPC's own lines.
	_lines = dialogue_lines.duplicate()
	_line_index = 0
	dialogue_open = true
	_prompt_panel.visible = false
	_dialogue_box.present(speaker, _lines, portrait)
	_speaker_label.text = speaker
	_set_controls_hint_visible(false)

func _on_quest_completed(_quest_id: String) -> void:
	close_dialogue()

func close_dialogue() -> void:
	var was_open := dialogue_open
	dialogue_open = false
	_lines.clear()
	_line_index = 0
	if _dialogue_box != null:
		_dialogue_box.hide_box()
	_prompt_panel.visible = false
	_set_controls_hint_visible(true)
	if was_open:
		dialogue_closed.emit(false)

func _show_current_line() -> void:
	_dialogue_box.show_line(_lines[_line_index])

func _on_box_closed() -> void:
	close_dialogue()

## The movement hint sits exactly where the dialogue's hint bar does, and WASD
## does not move the player while a dialogue is open, so it yields to the box.
func _set_controls_hint_visible(is_visible: bool) -> void:
	var tree := get_tree()
	if tree == null:
		return
	var hint := tree.root.find_child("ControlsHint", true, false)
	if hint is CanvasItem:
		(hint as CanvasItem).visible = is_visible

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
		_dialogue_box.hide_box()
		dialogue_closed.emit(true)
		return
	_show_current_line()
