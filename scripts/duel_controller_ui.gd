extends Control
## Renders DuelController.ui_state() and nothing else.
##
## Every button in this scene comes from an option id the controller produced
## for the prompt that is currently on screen. When the controller reports an
## unsupported prompt, an unrecognised message, a malformed prompt or a missing
## extension, this scene shows that state and offers no action buttons at all.

const Controller = preload("res://scripts/duel_controller.gd")

var controller: RefCounted = null

var _state_label: Label
var _message_label: Label
var _prompt_label: Label
var _options_box: VBoxContainer
var _actions_box: HBoxContainer

func _ready() -> void:
	_build_ui()
	render({})

func set_controller(value: RefCounted) -> void:
	controller = value
	if controller != null:
		render(controller.ui_state())
	else:
		render({})

func _build_ui() -> void:
	var margin := MarginContainer.new()
	margin.name = "Margin"
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	add_child(margin)

	var column := VBoxContainer.new()
	column.name = "Column"
	column.add_theme_constant_override("separation", 10)
	margin.add_child(column)

	var heading := Label.new()
	heading.text = "OVER THE NEXUS  |  ENGINE DUEL CONTROLLER"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 22)
	column.add_child(heading)

	_state_label = Label.new()
	_state_label.name = "StateLabel"
	_state_label.add_theme_font_size_override("font_size", 18)
	column.add_child(_state_label)

	_prompt_label = Label.new()
	_prompt_label.name = "PromptLabel"
	_prompt_label.add_theme_font_size_override("font_size", 15)
	column.add_child(_prompt_label)

	_options_box = VBoxContainer.new()
	_options_box.name = "OptionsBox"
	_options_box.add_theme_constant_override("separation", 6)
	_options_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_options_box)

	_message_label = Label.new()
	_message_label.name = "MessageLabel"
	_message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message_label.add_theme_font_size_override("font_size", 14)
	column.add_child(_message_label)

	_actions_box = HBoxContainer.new()
	_actions_box.name = "ActionsBox"
	_actions_box.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(_actions_box)

func render(view: Dictionary) -> void:
	if _state_label == null:
		return
	var state := str(view.get("state", "unavailable"))
	_state_label.text = "STATE: " + state.to_upper()
	_message_label.text = str(view.get("message", ""))

	if bool(view.get("awaiting_player_input", false)):
		_prompt_label.text = "%s prompt  |  player %d" % [str(view.get("prompt_kind", "")), int(view.get("player", -1))]
	else:
		_prompt_label.text = ""

	_clear_options()
	var options: Array = view.get("options", [])
	var expected_prompt_id := int(view.get("prompt_id", 0))
	if not bool(view.get("awaiting_player_input", false)) or expected_prompt_id <= 0:
		options = []
	for option in options:
		_add_option_button(option, expected_prompt_id)

func _add_option_button(option: Dictionary, expected_prompt_id: int) -> void:
	var button := Button.new()
	var entry: Dictionary = option.get("entry", {})
	var label := str(option.get("kind", "action"))
	if entry.has("label"):
		# A named value (a race, an attribute, a hand, a number) reads better
		# than its bit or index, and the controller has already decided which
		# names this prompt may show.
		label = str(entry["label"])
	if entry.has("code"):
		label += "  |  card %d" % int(entry["code"])
	if entry.has("counter"):
		label += "  |  %d counter(s)" % int(entry["counter"])
	if not entry.has("label") and int(option.get("index", 0)) > 0:
		label += "  |  #%d" % int(option["index"])
	button.text = label
	button.custom_minimum_size = Vector2(0, 40)
	button.set_meta("option_id", str(option.get("id", "")))
	button.set_meta("prompt_id", expected_prompt_id)
	button.pressed.connect(_on_option_pressed.bind(str(option.get("id", "")), expected_prompt_id))
	_options_box.add_child(button)

func _on_option_pressed(option_id: String, expected_prompt_id: int) -> void:
	if controller == null:
		return
	var result: Dictionary = controller.choose(option_id, expected_prompt_id)
	if not bool(result.get("ok", false)):
		_message_label.text = "The seat host refused this choice or the prompt is no longer current: " + str(result.get("error", "unknown error"))
	render(controller.ui_state())

func _clear_options() -> void:
	if _options_box == null:
		return
	for child in _options_box.get_children():
		_options_box.remove_child(child)
		child.queue_free()

func option_button_ids() -> Array[String]:
	var ids: Array[String] = []
	if _options_box == null:
		return ids
	for child in _options_box.get_children():
		if child is Button:
			ids.append(str(child.get_meta("option_id", "")))
	return ids

func option_button_prompt_ids() -> Array[int]:
	var ids: Array[int] = []
	if _options_box == null:
		return ids
	for child in _options_box.get_children():
		if child is Button:
			ids.append(int(child.get_meta("prompt_id", 0)))
	return ids
