extends Control

const GAME_SCENE := "res://scenes/main.tscn"
const CHARACTER_SCRIPT := preload("res://scripts/anime_character.gd")
const BACKGROUND := preload("res://assets/menu/crash_town_menu_background.svg")
const MAX_HISTORY := 100
const CAST := [
	{"id":"yusei","name":"YUSEI FUDO","quest":"","jacket":Color("#234f83"),"accent":Color("#d84b35"),"hair":Color("#17243b"),"eyes":Color("#4d83c8")},
	{"id":"jack","name":"JACK ATLAS","quest":"quest.story.jack_atlas_encounter","jacket":Color("#e6e4ed"),"accent":Color("#6e5a9c"),"hair":Color("#e8d59a"),"eyes":Color("#9a79c8")},
	{"id":"aki","name":"AKIZA IZINSKI","quest":"quest.story.akiza_izinski_encounter","jacket":Color("#8d3048"),"accent":Color("#d8b5c6"),"hair":Color("#8b3156"),"eyes":Color("#7b5c9a")},
	{"id":"crow","name":"CROW HOGAN","quest":"quest.story.crow_hogan_encounter","jacket":Color("#343d4d"),"accent":Color("#cf6b36"),"hair":Color("#e1a044"),"eyes":Color("#5c83a2")}
]

var _buttons: Dictionary = {}
var _selected := 0
var _status: Label
var _overlay: Control
var _character_world: Node3D
var _ui_root: Control
var _pulse_tween: Tween
var _button_keys: Array[String] = []

static func unlocked_ids(completed: Array) -> PackedStringArray:
	var ids := PackedStringArray()
	for item in CAST:
		var gate := String(item.quest)
		if gate.is_empty() or completed.has(gate):
			ids.append(String(item.id))
	return ids

static func active_id(completed: Array) -> String:
	var active := "yusei"
	# Preserve the player's actual completion order; the most recently completed
	# story milestone, not the fixed roster order, becomes the lead.
	for completed_id in completed:
		for item in CAST:
			if not String(item.quest).is_empty() and String(item.quest) == String(completed_id):
				active = String(item.id)
	return active

static func history_summary(history: Array) -> Dictionary:
	var result := {"total":0,"wins":0,"losses":0,"draws":0,"unfinished":0}
	for entry in history:
		if not entry is Dictionary: continue
		result.total += 1
		match String(entry.get("outcome","unfinished")):
			"win": result.wins += 1
			"loss": result.losses += 1
			"draw": result.draws += 1
			_: result.unfinished += 1
	return result

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var quest_manager := get_node_or_null("/root/QuestManager")
	if quest_manager != null:
		quest_manager.visible = false
	_build_backdrop()
	_build_ui_root()
	_build_logo()
	_build_location_sign()
	_build_buttons()
	_build_character()
	_build_footer()
	_refresh_state()
	_apply_selection()
	resized.connect(_apply_layout)
	_apply_layout()
	_buttons["new"].grab_focus()

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and is_node_ready():
		_apply_layout()

func _build_ui_root() -> void:
	_ui_root = Control.new()
	_ui_root.name = "MenuDesignCanvas"
	_ui_root.size = Vector2(1280, 720)
	_ui_root.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_ui_root)

func _apply_layout() -> void:
	if not is_instance_valid(_ui_root):
		return
	var viewport_size := get_viewport_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return
	var factor := minf(viewport_size.x / 1280.0, viewport_size.y / 720.0)
	_ui_root.scale = Vector2.ONE * factor
	_ui_root.position = (viewport_size - Vector2(1280, 720) * factor) * 0.5
func _build_backdrop() -> void:
	var bg := TextureRect.new()
	bg.name = "CrashTownBackdrop"
	bg.texture = BACKGROUND
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var shade := ColorRect.new()
	shade.name = "MenuReadabilityShade"
	shade.color = Color(0.015, 0.045, 0.12, 0.12)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
func _build_logo() -> void:
	var logo := VBoxContainer.new()
	logo.name = "GameLogo"
	logo.position = Vector2(70, 8)
	logo.size = Vector2(510, 220)
	logo.add_theme_constant_override("separation", -5)
	_ui_root.add_child(logo)
	logo.add_child(_logo_label("5D’S  YU-GI-OH!", 47, Color("#f5d28a"), Color("#140b18"), 7))
	logo.add_child(_logo_label("OVER THE NEXUS", 48, Color("#dceeff"), Color("#061c42"), 8))
	logo.add_child(_logo_label("MODERN REMAKE", 30, Color("#3bd5ff"), Color("#073b78"), 5))

func _logo_label(value: String, font_size: int, color: Color, outline: Color, outline_size: int) -> Label:
	var label := Label.new()
	label.text = value
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", outline)
	label.add_theme_constant_override("outline_size", outline_size)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
func _build_location_sign() -> void:
	# The SVG sign's text element is not consistently rasterized by every
	# renderer, so keep its lettering as native UI above the sign artwork.
	var sign_label := Label.new()
	sign_label.name = "CrashTownSignLabel"
	sign_label.text = "CRASH TOWN"
	sign_label.position = Vector2(565, 315)
	sign_label.size = Vector2(300, 55)
	sign_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sign_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sign_label.add_theme_font_size_override("font_size", 34)
	sign_label.add_theme_color_override("font_color", Color("#f4e5d2"))
	sign_label.add_theme_color_override("font_outline_color", Color("#4b2b1c"))
	sign_label.add_theme_constant_override("outline_size", 5)
	sign_label.rotation = -0.025
	sign_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_root.add_child(sign_label)

func _build_buttons() -> void:
	var stack := VBoxContainer.new()
	stack.name = "MainMenuButtons"
	stack.position = Vector2(122, 300)
	stack.size = Vector2(360, 352)
	stack.add_theme_constant_override("separation", 8)
	_ui_root.add_child(stack)
	_add_button(stack, "new", "❯❯", "بدء اللعبة", _new_game)
	_add_button(stack, "continue", "▣", "متابعة اللعبة", _continue_game)
	_add_button(stack, "history", "⚔", "سجل المبارزات", open_duel_history)
	_add_button(stack, "settings", "⚙", "إعدادات اللعبة", _settings)
	_add_button(stack, "about", "ⓘ", "حول اللعبة", _about)
	_add_button(stack, "exit", "⇥", "خروج", func(): get_tree().quit())

func _add_button(parent: VBoxContainer, key: String, glyph: String, caption: String, action: Callable) -> void:
	var row := PanelContainer.new()
	row.name = "Menu_" + key
	row.custom_minimum_size = Vector2(360, 52)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.focus_mode = Control.FOCUS_ALL
	row.mouse_filter = Control.MOUSE_FILTER_STOP
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 17)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_top", 2)
	margin.add_theme_constant_override("margin_bottom", 2)
	row.add_child(margin)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 13)
	margin.add_child(line)
	var icon_label := Label.new()
	icon_label.name = "Icon"
	icon_label.text = glyph
	icon_label.custom_minimum_size = Vector2(38, 36)
	icon_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	icon_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	icon_label.add_theme_font_size_override("font_size", 27)
	icon_label.add_theme_color_override("font_color", Color("#e8f5ff"))
	icon_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(icon_label)
	var label := Label.new()
	label.name = "ArabicLabel"
	label.text = caption
	label.text_direction = Control.TEXT_DIRECTION_RTL
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override("font_size", 25)
	label.add_theme_color_override("font_color", Color("#f0f6ff"))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(label)
	row.set_meta("icon", icon_label)
	row.set_meta("label", label)
	row.set_meta("action", action)
	row.gui_input.connect(_on_row_gui_input.bind(key))
	row.mouse_entered.connect(_on_row_hover.bind(key))
	row.focus_entered.connect(_on_row_hover.bind(key))
	parent.add_child(row)
	_buttons[key] = row
	_button_keys.append(key)
func _build_character() -> void:
	var container := SubViewportContainer.new()
	container.name = "CharacterPreview"
	container.position = Vector2(760, 80)
	container.size = Vector2(520, 585)
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_root.add_child(container)
	var viewport := SubViewport.new()
	viewport.name = "CharacterViewport"
	viewport.size = Vector2i(800, 900)
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	container.add_child(viewport)
	_character_world = Node3D.new()
	_character_world.name = "CharacterWorld"
	viewport.add_child(_character_world)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#d7e4ff")
	env.ambient_light_energy = 0.9
	var world_environment := WorldEnvironment.new()
	world_environment.environment = env
	_character_world.add_child(world_environment)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-35, -28, 0)
	light.light_energy = 1.3
	_character_world.add_child(light)
	var camera := Camera3D.new()
	camera.position = Vector3(0, 2.15, 10.0)
	camera.fov = 38
	_character_world.add_child(camera)
	camera.look_at(Vector3(0, 1.0, 0), Vector3.UP)
	camera.current = true
	_refresh_character()
func _refresh_character() -> void:
	if _character_world == null:
		return
	for child in _character_world.get_children():
		if child is AnimeCharacter:
			child.queue_free()
	var quest_manager := get_node_or_null("/root/QuestManager")
	var completed: Array = quest_manager.completed_quest_ids.duplicate() if quest_manager != null else []
	var selected := active_id(completed)
	var unlocked := unlocked_ids(completed)
	var supporting_index := 0
	for item in CAST:
		var character_id := String(item.id)
		if not unlocked.has(character_id):
			continue
		var is_lead := character_id == selected
		var actor := CHARACTER_SCRIPT.new() as Node3D
		actor.name = ("Lead_" if is_lead else "Ally_") + character_id
		actor.set("jacket_color", item.jacket)
		actor.set("accent_color", item.accent)
		actor.set("hair_color", item.hair)
		actor.set("eye_color", item.eyes)
		actor.set("trim_color", Color("#e8e3d3"))
		actor.set("pants_color", Color("#202638"))
		actor.set("skin_color", Color("#efc7ad"))
		actor.set("metal_color", Color("#f2c14e"))
		actor.set("tip_color", item.accent)
		if is_lead:
			actor.scale = Vector3.ONE * 2.35
			actor.position = Vector3.ZERO
		else:
			actor.scale = Vector3.ONE * 0.88
			var side := -1.45 if supporting_index % 2 == 0 else 1.45
			actor.position = Vector3(side, 0, -1.05 - 0.25 * supporting_index)
			supporting_index += 1
		_character_world.add_child(actor)

func _build_footer() -> void:
	var bar := ColorRect.new()
	bar.name = "FooterBar"
	bar.position = Vector2(0, 656)
	bar.size = Vector2(1280, 64)
	bar.color = Color(0.015, 0.035, 0.075, 0.82)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_root.add_child(bar)
	var top_line := ColorRect.new()
	top_line.color = Color(0.04, 0.45, 1.0, 0.9)
	top_line.size = Vector2(1280, 2)
	top_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(top_line)
	var controls := HBoxContainer.new()
	controls.name = "ControllerHints"
	controls.position = Vector2(48, 665)
	controls.size = Vector2(340, 40)
	controls.add_theme_constant_override("separation", 8)
	_ui_root.add_child(controls)
	controls.add_child(_controller_badge("A", Color("#48d52e")))
	controls.add_child(_footer_label("تأكيد"))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(18, 1)
	controls.add_child(gap)
	controls.add_child(_controller_badge("B", Color("#e52f3a")))
	controls.add_child(_footer_label("عودة"))
	var tagline := Label.new()
	tagline.name = "MenuTagline"
	tagline.text = "Return to the Duel...\nand the journey continues..."
	tagline.position = Vector2(865, 628)
	tagline.size = Vector2(375, 58)
	tagline.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tagline.add_theme_font_size_override("font_size", 21)
	tagline.add_theme_color_override("font_color", Color.WHITE)
	tagline.add_theme_color_override("font_outline_color", Color("#10131c"))
	tagline.add_theme_constant_override("outline_size", 5)
	tagline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_root.add_child(tagline)

func _controller_badge(letter: String, fill: Color) -> Control:
	var badge := PanelContainer.new()
	badge.custom_minimum_size = Vector2(34, 34)
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(17)
	style.set_border_width_all(2)
	style.border_color = fill.lightened(0.22)
	badge.add_theme_stylebox_override("panel", style)
	var label := Label.new()
	label.text = letter
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 21)
	label.add_theme_color_override("font_color", Color.WHITE)
	badge.add_child(label)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return badge

func _footer_label(value: String) -> Label:
	var label := Label.new()
	label.text = value
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", Color.WHITE)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
func _refresh_state() -> void:
	var save_manager := get_node_or_null("/root/SaveManager")
	var available := save_manager != null and bool(save_manager.call("has_save"))
	var row := _buttons.get("continue") as PanelContainer
	if row != null:
		row.modulate = Color.WHITE if available else Color(0.65, 0.72, 0.82, 0.72)
func _new_game() -> void:
	var save_manager := get_node_or_null("/root/SaveManager")
	var quest_manager := get_node_or_null("/root/QuestManager")
	var has_save := save_manager != null and bool(save_manager.call("has_save"))
	var has_progress := quest_manager != null and not (quest_manager.get("completed_quest_ids") as Array).is_empty()
	if has_save or has_progress:
		var dialog := ConfirmationDialog.new()
		dialog.title = "بدء لعبة جديدة؟"
		dialog.dialog_text = "سيتم استبدال الحفظ الحالي. هل تريد المتابعة؟"
		dialog.confirmed.connect(_start_new_game)
		add_child(dialog)
		dialog.popup_centered(Vector2i(460,180))
	else:
		_start_new_game()

func _start_new_game() -> void:
	var save_manager := get_node_or_null("/root/SaveManager")
	var quest_manager := get_node_or_null("/root/QuestManager")
	var town_loop := get_node_or_null("/root/CrashTownLoop")
	if save_manager != null and bool(save_manager.call("has_save")) and int(save_manager.call("delete_save")) != OK:
		return
	if quest_manager != null:
		quest_manager.call("reset")
	if town_loop != null:
		town_loop.call("reset_campaign_state")
	if quest_manager != null:
		quest_manager.visible = true
	_change_scene(GAME_SCENE)

func _continue_game() -> void:
	var save_manager := get_node_or_null("/root/SaveManager")
	var town_loop := get_node_or_null("/root/CrashTownLoop")
	var quest_manager := get_node_or_null("/root/QuestManager")
	if save_manager == null or not bool(save_manager.call("has_save")):
		return
	if int(save_manager.call("load_game")) != OK:
		return
	if town_loop != null:
		town_loop.call("restore_state", save_manager.call("take_loaded_state"))
	if quest_manager != null:
		quest_manager.visible = true
	_change_scene(GAME_SCENE)

func _settings() -> void:
	var mode := DisplayServer.window_get_mode()
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if mode == DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN)

func _about() -> void:
	var dialog := AcceptDialog.new()
	dialog.title = "حول اللعبة"
	dialog.dialog_text = "Over the Nexus — Modern Remake\nإعادة بناء جماهيرية شخصية تعمل محليًا."
	add_child(dialog)
	dialog.popup_centered()

func open_duel_history() -> void:
	if _overlay != null and is_instance_valid(_overlay): _overlay.queue_free()
	_overlay = Control.new()
	_overlay.name = "DuelHistoryOverlay"
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_overlay)
	var shade := ColorRect.new()
	shade.color = Color(0.005,0.015,0.035,0.88)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(shade)
	var panel := PanelContainer.new()
	panel.name = "HistoryPanel"
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.position = Vector2(-360,-270)
	panel.size = Vector2(720,540)
	panel.add_theme_stylebox_override("panel",_panel_style(Color("#07172e"),Color("#e0a83c")))
	_overlay.add_child(panel)
	var content := VBoxContainer.new()
	content.name = "HistoryContent"
	content.add_theme_constant_override("separation",12)
	panel.add_child(content)
	var title := Label.new()
	title.text = "سجل المبارزات"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size",30)
	title.add_theme_color_override("font_color",Color("#f2c14e"))
	content.add_child(title)
	var town_loop := get_node_or_null("/root/CrashTownLoop")
	var stored_history: Variant = town_loop.get("duel_history") if town_loop != null else []
	var history: Array = (stored_history as Array).duplicate(true) if typeof(stored_history) == TYPE_ARRAY else []
	var summary := history_summary(history)
	var stats := Label.new()
	stats.name = "HistoryStats"
	stats.text = "الإجمالي %d     فوز %d     خسارة %d     تعادل %d" % [summary.total,summary.wins,summary.losses,summary.draws]
	stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stats.add_theme_font_size_override("font_size",16)
	stats.add_theme_color_override("font_color",Color("#c6ddf6"))
	content.add_child(stats)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	if history.is_empty():
		var empty := Label.new()
		empty.text = "لا توجد مبارزات مسجلة حتى الآن"
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		list.add_child(empty)
	else:
		history.reverse()
		for entry in history:
			var line := Label.new()
			line.text = "%s     —     %s" % [String(entry.get("opponent_deck",entry.get("duel_id","مبارزة"))),String(entry.get("outcome","unfinished")).to_upper()]
			line.add_theme_font_size_override("font_size",17)
			list.add_child(line)
	var close := Button.new()
	close.text = "عودة"
	close.custom_minimum_size = Vector2(0,44)
	close.pressed.connect(func(): _overlay.queue_free(); _overlay = null)
	content.add_child(close)
	close.grab_focus()

func _unhandled_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	if _overlay != null and is_instance_valid(_overlay):
		if event.is_action_pressed("ui_cancel"):
			_overlay.queue_free()
			_overlay = null
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_down"):
		_selected = (_selected + 1) % _button_keys.size()
		_apply_selection()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_up"):
		_selected = (_selected - 1 + _button_keys.size()) % _button_keys.size()
		_apply_selection()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_accept"):
		var row := _buttons[_button_keys[_selected]] as PanelContainer
		var action: Callable = row.get_meta("action")
		action.call()
		get_viewport().set_input_as_handled()

func _apply_selection() -> void:
	for index in _button_keys.size():
		var key := _button_keys[index]
		var row := _buttons[key] as PanelContainer
		var selected := index == _selected
		row.add_theme_stylebox_override("panel", _button_style(selected))
		var label := row.get_meta("label") as Label
		label.add_theme_font_size_override("font_size", 26 if selected else 25)
		label.add_theme_color_override("font_color", Color(1.0, 0.84, 0.25) if selected else Color(0.94, 0.97, 1.0))
		var icon := row.get_meta("icon") as Label
		icon.add_theme_color_override("font_color", Color(1.0, 0.84, 0.25) if selected else Color("#e8f5ff"))
	if _pulse_tween:
		_pulse_tween.kill()
	if _button_keys.is_empty():
		return
	var selected_row := _buttons[_button_keys[_selected]] as PanelContainer
	selected_row.self_modulate = Color.WHITE
	_pulse_tween = create_tween().set_loops()
	_pulse_tween.tween_property(selected_row, "self_modulate", Color(1.08, 1.05, 0.98), 0.95).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_pulse_tween.tween_property(selected_row, "self_modulate", Color.WHITE, 0.95).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _on_row_hover(key: String) -> void:
	var index := _button_keys.find(key)
	if index >= 0 and index != _selected:
		_selected = index
		_apply_selection()

func _on_row_gui_input(event: InputEvent, key: String) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var index := _button_keys.find(key)
		if index >= 0:
			_selected = index
			_apply_selection()
			var action: Callable = (_buttons[key] as PanelContainer).get_meta("action")
			action.call()
func _change_scene(path: String) -> void:
	var error := get_tree().change_scene_to_file(path)
	if error != OK:
		push_warning("Could not change scene to " + path)

func _panel_style(fill: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_border_width_all(2)
	style.border_color = border
	style.set_corner_radius_all(10)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 14
	style.content_margin_bottom = 14
	return style

func _button_style(selected: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.set_corner_radius_all(10)
	style.set_border_width_all(3 if selected else 2)
	style.content_margin_left = 5
	style.content_margin_right = 5
	if selected:
		style.bg_color = Color(0.20, 0.105, 0.015, 0.96)
		style.border_color = Color(1.0, 0.72, 0.06)
		style.shadow_color = Color(1.0, 0.62, 0.02, 0.62)
		style.shadow_size = 10
	else:
		style.bg_color = Color(0.015, 0.075, 0.17, 0.94)
		style.border_color = Color(0.02, 0.55, 1.0)
		style.shadow_color = Color(0.0, 0.42, 1.0, 0.42)
		style.shadow_size = 5
	return style
