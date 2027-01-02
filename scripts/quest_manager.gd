extends CanvasLayer
## Small first-slice quest state and objective HUD.

signal quest_completed(quest_id: String)

var active_quest_id: String = ""
var active_quest_title: String = ""
var active_objective: String = ""
var completed_quest_ids: Array[String] = []

const ARABIC_MEDIUM := "res://assets/fonts/Tajawal-Medium.ttf"

var _objective_panel: PanelContainer
var _title_label: Label
var _objective_label: Label
var _controls_hint: Label
var _completion_notice_generation: int = 0

## The HUD belongs to the town. The title screen, and anything else that is not
## the town, hides the layer so its controls hint cannot draw over the menu's own
## badges - they share the bottom-left corner. The town turns it back on when it
## opens, and the language path keeps working either way because _apply_language
## only rewrites the text, never the visibility.
func set_hud_enabled(on: bool) -> void:
	visible = on


func _ready() -> void:
	layer = 15
	_build_hud()
	Settings.language_changed.connect(_on_language_changed)
	_apply_language()

func _build_hud() -> void:
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	_objective_panel = PanelContainer.new()
	_objective_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_objective_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_objective_panel.offset_left = 24
	_objective_panel.offset_top = 24
	_objective_panel.offset_right = 360
	_objective_panel.offset_bottom = 112
	_objective_panel.visible = false
	root.add_child(_objective_panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	_objective_panel.add_child(column)

	_title_label = Label.new()
	_title_label.add_theme_font_size_override("font_size", 18)
	column.add_child(_title_label)

	_objective_label = Label.new()
	_objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_objective_label.add_theme_font_size_override("font_size", 15)
	column.add_child(_objective_label)

	var controls_hint := Label.new()
	controls_hint.name = "ControlsHint"
	controls_hint.text = ""
	controls_hint.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	controls_hint.offset_left = 24
	controls_hint.offset_top = -42
	controls_hint.offset_right = 440
	controls_hint.offset_bottom = -14
	controls_hint.add_theme_font_size_override("font_size", 14)
	# Direction A is bright daylight, so the hint needs an ink outline to stay
	# readable over the sand and the road.
	controls_hint.add_theme_color_override("font_outline_color", Color(0.06, 0.06, 0.08, 0.9))
	controls_hint.add_theme_constant_override("outline_size", 4)
	controls_hint.modulate = Color(0.97, 0.97, 1.0, 1.0)
	root.add_child(controls_hint)
	_controls_hint = controls_hint


## The movement hint and the objective panel are read by the player, so both
## follow the interface language: the words come from the catalog and the hint
## moves to the corner the language starts from.
func _apply_language() -> void:
	if _controls_hint == null:
		return
	_controls_hint.text = ContentRegistry.get_localized_text("ui.hud.controls")
	_controls_hint.text_direction = Settings.text_direction()
	_controls_hint.horizontal_alignment = Settings.text_alignment()
	if Settings.is_rtl():
		_controls_hint.add_theme_font_override("font", load(ARABIC_MEDIUM))
		_controls_hint.anchor_left = 1.0
		_controls_hint.anchor_right = 1.0
		_controls_hint.offset_left = -440.0
		_controls_hint.offset_right = -24.0
	else:
		_controls_hint.remove_theme_font_override("font")
		_controls_hint.anchor_left = 0.0
		_controls_hint.anchor_right = 0.0
		_controls_hint.offset_left = 24.0
		_controls_hint.offset_right = 440.0
	_title_label.text_direction = Settings.text_direction()
	_title_label.horizontal_alignment = Settings.text_alignment()
	_objective_label.text_direction = Settings.text_direction()
	_objective_label.horizontal_alignment = Settings.text_alignment()
	if Settings.is_rtl():
		_title_label.add_theme_font_override("font", load(ARABIC_MEDIUM))
		_objective_label.add_theme_font_override("font", load(ARABIC_MEDIUM))
	else:
		_title_label.remove_theme_font_override("font")
		_objective_label.remove_theme_font_override("font")


func _on_language_changed(_language: String) -> void:
	_apply_language()

func can_start_quest(quest_id: String) -> bool:
	if quest_id.is_empty() or completed_quest_ids.has(quest_id):
		return false
	if not active_quest_id.is_empty() and active_quest_id != quest_id:
		return false

	# Content-backed quests must wait for every declared prerequisite. Unknown
	# IDs retain the legacy prototype behavior used by transient UI tests.
	var quest_data: Dictionary = ContentRegistry.get_quest(quest_id)
	if quest_data.is_empty():
		return true
	var prerequisites: Variant = quest_data.get("prerequisite_quest_ids", [])
	if not prerequisites is Array:
		return false
	for prerequisite in prerequisites:
		if typeof(prerequisite) != TYPE_STRING or not completed_quest_ids.has(prerequisite):
			return false
	return true

func start_quest(quest_id: String, title: String, objective: String) -> bool:
	if not can_start_quest(quest_id):
		return false
	if active_quest_id == quest_id:
		return true
	active_quest_id = quest_id
	active_quest_title = title
	active_objective = objective
	_refresh_hud()
	return true

func complete_quest(quest_id: String) -> void:
	if active_quest_id != quest_id or quest_id.is_empty():
		return
	completed_quest_ids.append(quest_id)
	var quest_data: Dictionary = ContentRegistry.get_quest(quest_id)
	var completion_title_key := String(quest_data.get("completion_title_key", ""))
	var completion_text_key := String(quest_data.get("completion_text_key", ""))
	var completion_title := ContentRegistry.get_localized_text(completion_title_key) if not completion_title_key.is_empty() else ""
	var completion_text := ContentRegistry.get_localized_text(completion_text_key) if not completion_text_key.is_empty() else ""
	active_quest_id = ""
	active_quest_title = completion_title if not completion_title.is_empty() else ContentRegistry.get_localized_text("quest.generic.completion_title")
	active_objective = completion_text if not completion_text.is_empty() else ContentRegistry.get_localized_text("quest.generic.completion_text")
	_completion_notice_generation += 1
	var notice_generation := _completion_notice_generation
	_refresh_hud()
	quest_completed.emit(quest_id)
	_hide_completion_notice_after_delay(notice_generation)

func _hide_completion_notice_after_delay(notice_generation: int) -> void:
	await get_tree().create_timer(4.0).timeout
	if notice_generation != _completion_notice_generation or not active_quest_id.is_empty():
		return
	active_quest_title = ""
	active_objective = ""
	_refresh_hud()

func dismiss_completion_notice() -> void:
	# Invalidate the pending timer and clear only the transient completion toast.
	_completion_notice_generation += 1
	if active_quest_id.is_empty():
		active_quest_title = ""
		active_objective = ""
		_refresh_hud()

func reset() -> void:
	_completion_notice_generation += 1
	active_quest_id = ""
	active_quest_title = ""
	active_objective = ""
	completed_quest_ids.clear()
	_refresh_hud()

func is_quest_active(quest_id: String) -> bool:
	return active_quest_id == quest_id

## Everything a failed save has to put back. Completing a quest changes what the
## HUD says as well as what is recorded, so rolling back only the completed list
## would leave the town showing a win the save never kept.
func snapshot_progress() -> Dictionary:
	return {
		"active_quest_id": active_quest_id,
		"active_quest_title": active_quest_title,
		"active_objective": active_objective,
		"completed_quest_ids": completed_quest_ids.duplicate(),
		"completion_notice_generation": _completion_notice_generation,
	}

func restore_progress(state: Dictionary) -> void:
	active_quest_id = String(state.get("active_quest_id", ""))
	active_quest_title = String(state.get("active_quest_title", ""))
	active_objective = String(state.get("active_objective", ""))
	var completed: Variant = state.get("completed_quest_ids", [])
	completed_quest_ids.clear()
	if typeof(completed) == TYPE_ARRAY:
		for quest_id in completed:
			if typeof(quest_id) == TYPE_STRING:
				completed_quest_ids.append(String(quest_id))
	_completion_notice_generation = int(state.get("completion_notice_generation", _completion_notice_generation))
	_refresh_hud()

func is_quest_completed(quest_id: String) -> bool:
	return completed_quest_ids.has(quest_id)

func _refresh_hud() -> void:
	_objective_panel.visible = not active_quest_id.is_empty() or not active_quest_title.is_empty()
	_title_label.text = active_quest_title
	_objective_label.text = active_objective
