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
var _status: Label
var _overlay: Control
var _character_world: Node3D

static func unlocked_ids(completed: Array) -> PackedStringArray:
	var ids := PackedStringArray()
	for item in CAST:
		var gate := String(item.quest)
		if gate.is_empty() or completed.has(gate):
			ids.append(String(item.id))
	return ids

static func active_id(completed: Array) -> String:
	var active := "yusei"
	for item in CAST:
		var gate := String(item.quest)
		if not gate.is_empty() and completed.has(gate):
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
	_build_backdrop()
	_build_logo()
	_build_buttons()
	_build_footer()
	# SaveManager and CrashTownLoop restore the campaign through deferred startup
	# callbacks. Build the roster only after those callbacks have had a frame.
	call_deferred("_finish_startup")

func _finish_startup() -> void:
	await get_tree().process_frame
	_build_character()
	_refresh_state()
	_buttons["new"].grab_focus()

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
	shade.color = Color(0.015,0.035,0.075,0.13)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)

func _build_logo() -> void:
	var logo := VBoxContainer.new()
	logo.name = "GameLogo"
	logo.position = Vector2(72,18)
	logo.size = Vector2(520,210)
	logo.add_theme_constant_override("separation",-5)
	add_child(logo)
	var brand := Label.new()
	brand.text = "5D’S  YU-GI-OH!"
	brand.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	brand.add_theme_font_size_override("font_size",46)
	brand.add_theme_color_override("font_color",Color("#f5d28a"))
	brand.add_theme_color_override("font_outline_color",Color("#140b18"))
	brand.add_theme_constant_override("outline_size",7)
	logo.add_child(brand)
	var title := Label.new()
	title.text = "OVER THE NEXUS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size",48)
	title.add_theme_color_override("font_color",Color("#dceeff"))
	title.add_theme_color_override("font_outline_color",Color("#061c42"))
	title.add_theme_constant_override("outline_size",8)
	logo.add_child(title)
	var subtitle := Label.new()
	subtitle.text = "MODERN REMAKE"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size",29)
	subtitle.add_theme_color_override("font_color",Color("#3bd5ff"))
	subtitle.add_theme_color_override("font_outline_color",Color("#073b78"))
	subtitle.add_theme_constant_override("outline_size",4)
	logo.add_child(subtitle)

func _build_buttons() -> void:
	var stack := VBoxContainer.new()
	stack.name = "MainMenuButtons"
	stack.position = Vector2(122,300)
	stack.size = Vector2(355,345)
	stack.add_theme_constant_override("separation",7)
	add_child(stack)
	_add_button(stack,"new","❯❯     بدء اللعبة",true,_new_game)
	_add_button(stack,"continue","▣     متابعة اللعبة",false,_continue_game)
	_add_button(stack,"history","⚔     سجل المبارزات",false,open_duel_history)
	_add_button(stack,"settings","⚙     إعدادات اللعبة",false,_settings)
	_add_button(stack,"about","ⓘ     حول اللعبة",false,_about)
	_add_button(stack,"exit","⇥     خروج",false,func(): get_tree().quit())

func _add_button(parent: VBoxContainer, key: String, caption: String, primary: bool, action: Callable) -> void:
	var button := Button.new()
	button.name = "Menu_" + key
	button.text = caption
	button.custom_minimum_size = Vector2(355,52)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_ALL
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.add_theme_font_size_override("font_size",25)
	button.add_theme_color_override("font_color",Color("#f3f8ff"))
	button.add_theme_color_override("font_hover_color",Color.WHITE)
	var blue := _button_style(Color("#061c3d"),Color("#00a9ff"),2)
	var gold := _button_style(Color("#3a2400"),Color("#ffbd19"),4)
	button.add_theme_stylebox_override("normal",gold if primary else blue)
	button.add_theme_stylebox_override("hover",gold)
	button.add_theme_stylebox_override("pressed",gold)
	button.add_theme_stylebox_override("focus",gold)
	button.pressed.connect(action)
	parent.add_child(button)
	_buttons[key] = button

func _build_character() -> void:
	var container := SubViewportContainer.new()
	container.name = "CharacterPreview"
	container.position = Vector2(770,105)
	container.size = Vector2(500,590)
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(container)
	var viewport := SubViewport.new()
	viewport.name = "CharacterViewport"
	viewport.size = Vector2i(800,900)
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	container.add_child(viewport)
	_character_world = Node3D.new()
	_character_world.name = "CharacterWorld"
	viewport.add_child(_character_world)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0,0,0,0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#d7e4ff")
	env.ambient_light_energy = 0.9
	var we := WorldEnvironment.new()
	we.environment = env
	_character_world.add_child(we)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-35,-28,0)
	light.light_energy = 1.3
	_character_world.add_child(light)
	var camera := Camera3D.new()
	camera.position = Vector3(0,2.05,8.2)
	camera.fov = 38
	camera.look_at(Vector3(0,0.95,0),Vector3.UP)
	camera.current = true
	_character_world.add_child(camera)
	_refresh_character()

func _refresh_character() -> void:
	if _character_world == null:
		return
	for child in _character_world.get_children():
		if child is AnimeCharacter:
			child.queue_free()
	var completed: Array = QuestManager.completed_quest_ids.duplicate()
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
			actor.scale = Vector3.ONE * 1.62
			actor.position = Vector3.ZERO
		else:
			actor.scale = Vector3.ONE * 0.78
			var side := -1.45 if supporting_index % 2 == 0 else 1.45
			actor.position = Vector3(side, 0, -1.05 - 0.25 * supporting_index)
			supporting_index += 1
		_character_world.add_child(actor)

func _build_footer() -> void:
	var bar := ColorRect.new()
	bar.name = "FooterBar"
	bar.position = Vector2(0,680)
	bar.size = Vector2(1280,40)
	bar.color = Color(0.015,0.025,0.06,0.78)
	add_child(bar)
	var controls := Label.new()
	controls.text = "🅰  تأكيد     🅱  عودة"
	controls.position = Vector2(48,683)
	controls.size = Vector2(340,30)
	controls.add_theme_font_size_override("font_size",19)
	controls.add_theme_color_override("font_color",Color.WHITE)
	add_child(controls)
	var tagline := Label.new()
	tagline.text = "Return to the Duel...\nand the journey continues..."
	tagline.position = Vector2(890,635)
	tagline.size = Vector2(360,58)
	tagline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tagline.add_theme_font_size_override("font_size",19)
	tagline.add_theme_color_override("font_color",Color.WHITE)
	tagline.add_theme_color_override("font_outline_color",Color("#10131c"))
	tagline.add_theme_constant_override("outline_size",5)
	add_child(tagline)

func _refresh_state() -> void:
	var button: Button = _buttons.get("continue")
	if button: button.disabled = not SaveManager.has_save()

func _new_game() -> void:
	if SaveManager.has_save() or not QuestManager.completed_quest_ids.is_empty():
		var dialog := ConfirmationDialog.new()
		dialog.title = "بدء لعبة جديدة؟"
		dialog.dialog_text = "سيتم استبدال الحفظ الحالي. هل تريد المتابعة؟"
		dialog.confirmed.connect(_start_new_game)
		add_child(dialog)
		dialog.popup_centered(Vector2i(460,180))
	else:
		_start_new_game()

func _start_new_game() -> void:
	if SaveManager.has_save() and SaveManager.delete_save() != OK:
		return
	QuestManager.reset()
	CrashTownLoop.reset_campaign_state()
	_change_scene(GAME_SCENE)

func _continue_game() -> void:
	if not SaveManager.has_save(): return
	if SaveManager.load_game() != OK: return
	CrashTownLoop.restore_state(SaveManager.take_loaded_state())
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
	var history: Array = CrashTownLoop.duel_history.duplicate(true)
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
	if event.is_action_pressed("ui_cancel") and _overlay != null and is_instance_valid(_overlay):
		_overlay.queue_free()
		_overlay = null
		get_viewport().set_input_as_handled()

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

func _button_style(fill: Color, border: Color, width: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(width)
	style.set_corner_radius_all(11)
	style.content_margin_left = 12
	style.content_margin_right = 12
	return style
