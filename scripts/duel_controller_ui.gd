extends Control
## Renders DuelController.ui_state() and nothing else.
##
## Every button in this scene comes from an option id the controller produced
## for the prompt that is currently on screen. When the controller reports an
## unsupported prompt, an unrecognised message, a malformed prompt or a missing
## extension, this scene shows that state and offers no action buttons at all.

const Controller = preload("res://scripts/duel_controller.gd")
const SeatRouter = preload("res://scripts/duel_seat_router.gd")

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
	var prompt_value: Variant = view.get("prompt", {"player": view.get("player", -1)})
	var prompt: Dictionary = prompt_value if typeof(prompt_value) == TYPE_DICTIONARY else {}
	var human_prompt := SeatRouter.is_human_prompt(prompt)
	var opponent_prompt := SeatRouter.is_opponent_prompt(prompt)
	if opponent_prompt and state == Controller.STATE_AWAITING_CHOICE:
		_message_label.text = "Opponent seat 1 must answer this prompt. The AI opponent is not connected yet; no response was submitted."
	elif bool(view.get("awaiting_player_input", false)) and not human_prompt:
		_message_label.text = "The engine prompt has no valid owner seat. Input is blocked."

	if state == Controller.STATE_AWAITING_CHOICE:
		_prompt_label.text = "%s prompt  |  player %d" % [str(view.get("prompt_kind", "")), int(view.get("player", -1))]
	else:
		_prompt_label.text = ""

	_clear_options()
	var options: Array = view.get("options", [])
	if not bool(view.get("awaiting_player_input", false)) or not human_prompt:
		options = []
	for option in options:
		_add_option_button(option)

func _add_option_button(option: Dictionary) -> void:
	var button := Button.new()
	var entry: Dictionary = option.get("entry", {})
	var label := str(option.get("kind", "action"))
	if entry.has("code"):
		label += "  |  card %d" % int(entry["code"])
	if int(option.get("index", 0)) > 0:
		label += "  |  #%d" % int(option["index"])
	button.text = label
	button.custom_minimum_size = Vector2(0, 40)
	button.set_meta("option_id", str(option.get("id", "")))
	button.pressed.connect(_on_option_pressed.bind(str(option.get("id", ""))))
	_options_box.add_child(button)

func _on_option_pressed(option_id: String) -> void:
	if controller == null:
		return
	var current_view: Dictionary = controller.ui_state()
	var prompt_value: Variant = current_view.get("prompt", {"player": current_view.get("player", -1)})
	var prompt: Dictionary = prompt_value if typeof(prompt_value) == TYPE_DICTIONARY else {}
	if not SeatRouter.is_human_prompt(prompt):
		return
	var result: Dictionary = controller.choose(option_id)
	var rejected_message := ""
	if not bool(result.get("ok", false)):
		rejected_message = "The engine did not accept that choice: " + str(result.get("error", "unknown error"))
	render(controller.ui_state())
	if not rejected_message.is_empty():
		# render() refreshes the controller's canonical state; apply the
		# rejection feedback afterwards so it is not immediately overwritten.
		_message_label.text = rejected_message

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
