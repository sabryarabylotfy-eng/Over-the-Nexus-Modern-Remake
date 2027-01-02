extends Control
## Main menu — layout and art direction follow the owner's reference (2027-01-01).
## Owns no game state: emits menu_action(id) and the host decides what to do.
##
## No player-facing text lives in this file: every label is a catalog key, so the
## menu follows the interface language. When that language reads right to left
## the whole column mirrors — the block moves to the right edge, the icons change
## sides, the arrow points the other way and the shade follows the block — rather
## than only swapping the words.

signal menu_action(id: String)

const ARABIC_BOLD := "res://assets/fonts/Tajawal-Bold.ttf"
const ARABIC_MEDIUM := "res://assets/fonts/Tajawal-Medium.ttf"
const LATIN_ITALIC := "res://assets/fonts/Exo2-Italic.ttf"
const ASSETS := "res://assets/menu/"
const BADGE := preload("res://scripts/menu/menu_badge.gd")

const ITEMS := [
	{"id": "new_game", "label_key": "ui.menu.new_game", "icon": "play.png"},
	{"id": "continue", "label_key": "ui.menu.continue", "icon": "save.png"},
	{"id": "duel_log", "label_key": "ui.menu.duel_log", "icon": "duel.png"},
	{"id": "settings", "label_key": "ui.menu.settings", "icon": "gear.png"},
	{"id": "about", "label_key": "ui.menu.about", "icon": "info.png"},
	{"id": "quit", "label_key": "ui.menu.quit", "icon": "exit.png"},
]

## Two-line lines shown bottom right; the pair changes every few seconds.
const TAGLINES := [
	["ui.menu.tagline.1a", "ui.menu.tagline.1b"],
	["ui.menu.tagline.2a", "ui.menu.tagline.2b"],
	["ui.menu.tagline.3a", "ui.menu.tagline.3b"],
	["ui.menu.tagline.4a", "ui.menu.tagline.4b"],
]

const MENU_X := 112.0
const MENU_Y := 262.0
const ROW_W := 520.0
const ROW_H := 56.0
const ROW_GAP := 11.0
const TAGLINE_SECONDS := 4.0
const FOOTER_W := 520.0

var _selected := 0
var _rows: Array = []
var _box: VBoxContainer
var _arrow: TextureRect
var _tag1: Label
var _tag2: Label
var _tag_index := 0
var _tag_timer: Timer
var _bg: TextureRect
var _shade: TextureRect
var _shade_texture: GradientTexture2D
var _footer: HBoxContainer
var _footer_bar: ColorRect
var _confirm_group: HBoxContainer
var _confirm_badge: Control
var _confirm_label: Label
var _back_group: HBoxContainer
var _back_badge: Control
var _back_label: Label
var _sfx_move: AudioStreamPlayer
var _sfx_accept: AudioStreamPlayer
var _sfx_back: AudioStreamPlayer
var _arrow_tween: Tween
var _pulse_tween: Tween
var _disabled: Dictionary = {}
## True while the interface reads right to left.
var _rtl := false


func _ready() -> void:
	theme = Theme.new()
	_build_background()
	_build_logo()
	_build_menu()
	_build_footer()
	_setup_audio()
	_setup_bg_motion()
	Settings.language_changed.connect(_on_language_changed)
	resized.connect(_on_resized)
	_apply_language()


func _build_background() -> void:
	var bg := TextureRect.new()
	bg.texture = load(ASSETS + "menu_bg.png")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	_bg = bg

	var g := Gradient.new()
	g.set_color(0, Color(0.02, 0.08, 0.18, 0.62))
	g.set_color(1, Color(0.02, 0.08, 0.18, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0.0, 0.0)
	gt.fill_to = Vector2(1.0, 0.0)
	gt.width = 256
	gt.height = 16
	var shade := TextureRect.new()
	shade.texture = gt
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.anchor_left = 0.0
	shade.anchor_right = 0.0
	shade.anchor_top = 0.0
	shade.anchor_bottom = 1.0
	shade.offset_right = 760.0
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	_shade = shade
	_shade_texture = gt


func _build_logo() -> void:
	var logo := TextureRect.new()
	logo.texture = load(ASSETS + "logo_5ds.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	logo.offset_left = 70.0
	logo.offset_top = 14.0
	logo.offset_right = 500.0
	logo.offset_bottom = 209.0
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(logo)

	# The logo lockup is the owner's art with its own lettering, so it stays where
	# it is in both languages; only the interface around it mirrors.
	var subtitle := Label.new()
	subtitle.text = "Modern Remake"
	subtitle.add_theme_font_override("font", _latin_italic(32))
	subtitle.add_theme_font_size_override("font_size", 32)
	subtitle.add_theme_color_override("font_color", Color(0.59, 0.84, 1.0))
	subtitle.add_theme_color_override("font_outline_color", Color(0.03, 0.09, 0.22))
	subtitle.add_theme_constant_override("outline_size", 6)
	subtitle.position = Vector2(126, 214)
	subtitle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(subtitle)


func _build_menu() -> void:
	var box := VBoxContainer.new()
	box.position = Vector2(MENU_X, MENU_Y)
	box.custom_minimum_size = Vector2(ROW_W, 0)
	box.size = Vector2(ROW_W, ITEMS.size() * ROW_H + (ITEMS.size() - 1) * ROW_GAP)
	box.add_theme_constant_override("separation", int(ROW_GAP))
	add_child(box)
	_box = box
	for i in ITEMS.size():
		var row := _make_row(i, ITEMS[i])
		box.add_child(row)
		_rows.append(row)
	_arrow = TextureRect.new()
	_arrow.texture = load(ASSETS + "chevron.png")
	_arrow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_arrow.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_arrow.size = Vector2(46, 46)
	_arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_arrow)


func _make_row(index: int, item: Dictionary) -> PanelContainer:
	var row := PanelContainer.new()
	row.custom_minimum_size = Vector2(ROW_W, ROW_H)
	row.mouse_filter = Control.MOUSE_FILTER_STOP
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 20)
	pad.add_theme_constant_override("margin_right", 26)
	pad.add_theme_constant_override("margin_top", 4)
	pad.add_theme_constant_override("margin_bottom", 4)
	row.add_child(pad)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	pad.add_child(h)
	var icon := TextureRect.new()
	icon.texture = load(ASSETS + item["icon"])
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(30, 30)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(icon)
	var label := Label.new()
	label.text = ""
	label.add_theme_font_override("font", _arabic_medium(26))
	label.add_theme_font_size_override("font_size", 26)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(label)
	row.gui_input.connect(_on_row_gui_input.bind(index))
	row.mouse_entered.connect(_on_row_hover.bind(index))
	row.set_meta("icon", icon)
	row.set_meta("label", label)
	row.set_meta("box", h)
	return row


func _build_footer() -> void:
	var bar := ColorRect.new()
	bar.color = Color(0.02, 0.05, 0.10, 0.78)
	bar.anchor_left = 0.0
	bar.anchor_right = 1.0
	bar.anchor_top = 1.0
	bar.anchor_bottom = 1.0
	bar.offset_top = -64.0
	bar.offset_bottom = 0.0
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bar)
	_footer_bar = bar

	var hint := HBoxContainer.new()
	hint.anchor_left = 0.0
	hint.anchor_top = 1.0
	hint.anchor_bottom = 1.0
	hint.offset_left = 40.0
	hint.offset_top = -50.0
	hint.offset_bottom = -14.0
	hint.add_theme_constant_override("separation", 12)
	add_child(hint)
	_footer = hint

	_confirm_group = HBoxContainer.new()
	_confirm_group.add_theme_constant_override("separation", 12)
	_confirm_badge = _pad_button("A", Color(0.27, 0.78, 0.45), Color(0.03, 0.06, 0.12))
	_confirm_group.add_child(_confirm_badge)
	_confirm_label = _hint_label("")
	_confirm_group.add_child(_confirm_label)
	hint.add_child(_confirm_group)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(24, 0)
	hint.add_child(spacer)

	_back_group = HBoxContainer.new()
	_back_group.add_theme_constant_override("separation", 12)
	_back_badge = _pad_button("B", Color(0.86, 0.27, 0.27), Color(1, 1, 1))
	_back_group.add_child(_back_badge)
	_back_label = _hint_label("")
	_back_group.add_child(_back_label)
	hint.add_child(_back_group)

	_tag1 = _tagline_label()
	add_child(_tag1)
	_tag2 = _tagline_label()
	add_child(_tag2)
	_apply_tagline(0)

	_tag_timer = Timer.new()
	_tag_timer.wait_time = TAGLINE_SECONDS
	_tag_timer.autostart = true
	_tag_timer.timeout.connect(_on_tag_timer)
	add_child(_tag_timer)


func _tagline_label() -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", _latin_italic(22))
	l.add_theme_font_size_override("font_size", 22)
	l.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
	l.add_theme_color_override("font_outline_color", Color(0.03, 0.06, 0.12))
	l.add_theme_constant_override("outline_size", 6)
	l.anchor_left = 1.0
	l.anchor_right = 1.0
	l.anchor_top = 1.0
	l.anchor_bottom = 1.0
	l.offset_left = -420.0
	l.offset_right = -44.0
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return l


func _apply_tagline(index: int) -> void:
	_tag_index = index % TAGLINES.size()
	_tag1.text = ContentRegistry.get_localized_text(String(TAGLINES[_tag_index][0]))
	_tag2.text = ContentRegistry.get_localized_text(String(TAGLINES[_tag_index][1]))
	_tag1.offset_top = -58.0
	_tag1.offset_bottom = -32.0
	_tag2.offset_top = -32.0
	_tag2.offset_bottom = -4.0
	# The Latin tagline is the owner's italic; Arabic needs the Arabic face, and
	# the pair moves to the other bottom corner so it never sits under the hints.
	for l in [_tag1, _tag2]:
		l.add_theme_font_override("font", _arabic_medium(24) if _rtl else _latin_italic(22))
		l.add_theme_font_size_override("font_size", 24 if _rtl else 22)
		l.anchor_left = 0.0 if _rtl else 1.0
		l.anchor_right = 0.0 if _rtl else 1.0
		l.offset_left = 44.0 if _rtl else -420.0
		l.offset_right = 420.0 if _rtl else -44.0
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if _rtl else HORIZONTAL_ALIGNMENT_RIGHT
		l.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(l, "modulate:a", 1.0, 0.35)


func _on_tag_timer() -> void:
	_apply_tagline(_tag_index + 1)


func _hint_label(text: String) -> Label:
	var t := Label.new()
	t.text = text
	t.add_theme_font_override("font", _arabic_medium(25))
	t.add_theme_font_size_override("font_size", 25)
	t.add_theme_color_override("font_color", Color(0.93, 0.95, 0.97))
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return t


func _pad_button(letter: String, fill: Color, fg: Color) -> Control:
	var b := Control.new()
	b.set_script(BADGE)
	b.letter = letter
	b.fill_color = fill
	b.text_color = fg
	b.badge_font = _font(ARABIC_BOLD)
	b.font_size = 22
	b.custom_minimum_size = Vector2(36, 36)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


func _setup_audio() -> void:
	_sfx_move = _make_player("res://assets/menu/sfx/move.wav")
	_sfx_accept = _make_player("res://assets/menu/sfx/accept.wav")
	_sfx_back = _make_player("res://assets/menu/sfx/back.wav")


func _make_player(path: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = load(path)
	p.volume_db = -6.0
	add_child(p)
	return p


func _play(player: AudioStreamPlayer) -> void:
	if player and player.stream:
		player.play()


func _setup_bg_motion() -> void:
	var tw := create_tween().set_loops()
	tw.tween_property(_bg, "scale", Vector2(1.045, 1.045), 14.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(_bg, "scale", Vector2(1.0, 1.0), 14.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


# ------------------------------------------------------------------ language

## Re-read every string, then re-place everything whose side depends on the
## reading direction.
func _apply_language() -> void:
	_rtl = Settings.is_rtl()
	for i in ITEMS.size():
		var row: PanelContainer = _rows[i]
		var label: Label = row.get_meta("label")
		label.text = ContentRegistry.get_localized_text(String(ITEMS[i]["label_key"]))
		_apply_text_direction(label)
		var icon: TextureRect = row.get_meta("icon")
		var box: HBoxContainer = row.get_meta("box")
		box.move_child(icon, 1 if _rtl else 0)
	_confirm_label.text = ContentRegistry.get_localized_text("ui.menu.confirm")
	_back_label.text = ContentRegistry.get_localized_text("ui.menu.back")
	for label in [_confirm_label, _back_label]:
		_apply_text_direction(label)
	_confirm_group.move_child(_confirm_badge, 1 if _rtl else 0)
	_back_group.move_child(_back_badge, 1 if _rtl else 0)
	_footer.move_child(_back_group if _rtl else _confirm_group, 0)
	_apply_tagline(_tag_index)
	_apply_mirror()
	_apply_selection()


func _apply_text_direction(label: Label) -> void:
	label.text_direction = Settings.text_direction()
	label.horizontal_alignment = Settings.text_alignment()


## Mirror the column, the arrow, the shade and the footer. The menu is laid out
## from the left for a left-to-right language and from the right edge for a
## right-to-left one, which is what makes the switch a flip and not a swap.
func _apply_mirror() -> void:
	var origin := _menu_origin_x()
	_box.position = Vector2(origin, MENU_Y)
	_arrow.flip_h = _rtl
	if _rtl:
		_shade.anchor_left = 1.0
		_shade.anchor_right = 1.0
		_shade.offset_left = -760.0
		_shade.offset_right = 0.0
		_shade_texture.fill_from = Vector2(1.0, 0.0)
		_shade_texture.fill_to = Vector2(0.0, 0.0)
		_footer.anchor_left = 1.0
		_footer.anchor_right = 1.0
		_footer.offset_left = -40.0 - FOOTER_W
		_footer.offset_right = -40.0
	else:
		_shade.anchor_left = 0.0
		_shade.anchor_right = 0.0
		_shade.offset_left = 0.0
		_shade.offset_right = 760.0
		_shade_texture.fill_from = Vector2(0.0, 0.0)
		_shade_texture.fill_to = Vector2(1.0, 0.0)
		_footer.anchor_left = 0.0
		_footer.anchor_right = 0.0
		_footer.offset_left = 40.0
		_footer.offset_right = 40.0 + FOOTER_W


func _menu_origin_x() -> float:
	return (size.x - MENU_X - ROW_W) if _rtl else MENU_X


func _on_language_changed(_language: String) -> void:
	_apply_language()


func _on_resized() -> void:
	_apply_mirror()
	_apply_selection()


# ------------------------------------------------------------------ selection

func _apply_selection() -> void:
	for i in _rows.size():
		var row: PanelContainer = _rows[i]
		var off := is_item_disabled(String(ITEMS[i]["id"]))
		var sel := i == _selected and not off
		row.add_theme_stylebox_override("panel", _row_style(sel, off))
		var label: Label = row.get_meta("label")
		label.add_theme_font_override("font", _arabic_bold(27) if sel else _arabic_medium(26))
		label.add_theme_font_size_override("font_size", 27 if sel else 26)
		if off:
			label.add_theme_color_override("font_color", Color(0.52, 0.58, 0.68))
		else:
			label.add_theme_color_override("font_color", Color(0.06, 0.06, 0.07) if sel else Color(0.93, 0.95, 0.97))
		var icon: TextureRect = row.get_meta("icon")
		if off:
			icon.modulate = Color(1, 1, 1, 0.28)
		else:
			icon.modulate = Color(0.08, 0.07, 0.05) if sel else Color(1, 1, 1, 0.92)
		if not sel:
			row.self_modulate = Color(1, 1, 1)
	if _arrow:
		var origin := _menu_origin_x()
		var arrow_x := (origin + ROW_W + 12.0) if _rtl else (origin - 58.0)
		var target := Vector2(arrow_x, MENU_Y + _selected * (ROW_H + ROW_GAP) + (ROW_H - 46.0) * 0.5)
		if _arrow_tween:
			_arrow_tween.kill()
		_arrow_tween = create_tween().set_parallel(true)
		_arrow_tween.tween_property(_arrow, "position", target, 0.14).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_arrow.scale = Vector2(1.18, 1.18)
		_arrow.pivot_offset = _arrow.size * 0.5
		_arrow_tween.tween_property(_arrow, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_arrow.rotation = -0.18
		_arrow_tween.tween_property(_arrow, "rotation", 0.0, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if _pulse_tween:
		_pulse_tween.kill()
		_pulse_tween = null
	var sel_row: PanelContainer = _rows[_selected]
	sel_row.self_modulate = Color(1, 1, 1)
	if not is_item_disabled(String(ITEMS[_selected]["id"])):
		_pulse_tween = create_tween().set_loops()
		_pulse_tween.tween_property(sel_row, "self_modulate", Color(1.08, 1.08, 1.02), 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_pulse_tween.tween_property(sel_row, "self_modulate", Color(1, 1, 1), 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _row_style(sel: bool, off := false) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(13)
	sb.set_border_width_all(2)
	if off:
		sb.bg_color = Color(0.06, 0.09, 0.15, 0.88)
		sb.border_color = Color(0.26, 0.32, 0.42)
		sb.shadow_size = 0
		return sb
	if sel:
		sb.bg_color = Color(0.98, 0.76, 0.27)
		sb.border_color = Color(1.0, 0.93, 0.67)
		sb.shadow_color = Color(1.0, 0.72, 0.2, 0.55)
		sb.shadow_size = 9
	else:
		sb.bg_color = Color(0.055, 0.13, 0.27)
		sb.border_color = Color(0.37, 0.70, 1.0)
		sb.shadow_color = Color(0.16, 0.5, 1.0, 0.45)
		sb.shadow_size = 5
	return sb


func _on_row_hover(index: int) -> void:
	if is_item_disabled(String(ITEMS[index]["id"])):
		return
	if index != _selected:
		_selected = index
		_apply_selection()
		_play(_sfx_move)


func _on_row_gui_input(event: InputEvent, index: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if is_item_disabled(String(ITEMS[index]["id"])):
			return
		_selected = index
		_apply_selection()
		_activate()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	if event.is_action("ui_down"):
		_step(1)
		accept_event()
	elif event.is_action("ui_up"):
		_step(-1)
		accept_event()
	elif event.is_action("ui_cancel"):
		_play(_sfx_back)
		accept_event()
	elif event.is_action("ui_accept"):
		_activate()
		accept_event()


func _activate() -> void:
	var id: String = ITEMS[_selected]["id"]
	if is_item_disabled(id):
		_play(_sfx_back)
		return
	_play(_sfx_accept)
	menu_action.emit(id)


## Moves the cursor to the next selectable row, skipping disabled ones.
func _step(direction: int) -> void:
	var count := ITEMS.size()
	var index := _selected
	for _i in range(count):
		index = (index + direction + count) % count
		if not is_item_disabled(String(ITEMS[index]["id"])):
			break
	if index != _selected:
		_selected = index
		_apply_selection()
		_play(_sfx_move)


## A disabled row stays visible but dimmed and cannot be activated.
func set_item_disabled(id: String, disabled: bool) -> void:
	_disabled[id] = disabled
	_apply_selection()


func is_item_disabled(id: String) -> bool:
	return bool(_disabled.get(id, false))


func select(index: int) -> void:
	_selected = clampi(index, 0, ITEMS.size() - 1)
	_apply_selection()


func next_tagline() -> void:
	_apply_tagline(_tag_index + 1)


## The label the player reads on a row, for tests and capture tools.
func item_label(id: String) -> String:
	for i in ITEMS.size():
		if String(ITEMS[i]["id"]) == id:
			var label: Label = _rows[i].get_meta("label")
			return label.text
	return ""


func is_rtl_layout() -> bool:
	return _rtl


func _font(path: String) -> FontFile:
	var f := load(path)
	return f as FontFile


func _arabic_bold(size: int) -> Font:
	return _sized(_font(ARABIC_BOLD), size)


func _arabic_medium(size: int) -> Font:
	return _sized(_font(ARABIC_MEDIUM), size)


func _latin_bold(size: int) -> Font:
	return _sized(_font(ARABIC_BOLD), size)


func _latin_italic(size: int) -> Font:
	return _sized(_font(LATIN_ITALIC), size)


func _sized(f: FontFile, size: int) -> Font:
	if f == null:
		return ThemeDB.fallback_font
	var fv := FontVariation.new()
	fv.base_font = f
	fv.variation_embolden = 0.0
	return fv
