extends Control
## The dialogue box: an angular cyan frame across the bottom of the screen, a
## gold-edged name plate that floats above its left end, a portrait slot that
## rides the panel's top edge, a circular tech emblem inside the panel, RTL body
## text that reveals character by character, a yellow advance triangle that
## breathes once the line is complete, and a hint bar under the panel.
##
## Nothing about a speaker lives in the scene. The host sets the speaker name,
## the portrait texture and the lines at runtime:
##
##     box.present("الراوي", ["line one", "line two"], portrait_texture)
##     box.show_line("a single line")
##     box.set_portrait(other_texture)   # or clear_portrait()
##
## The host owns advancement. `advance()` is here for hosts that want the box to
## track its own line index, and `closed` fires when the player presses cancel.

signal advanced(index: int)
signal finished
signal closed

## The reference frame is laid out against a 1280x720 screen; every measurement
## below is in those units and scaled to the control's actual size. In a
## right-to-left language the whole frame mirrors: the portrait and the name
## plate change sides, the body text starts from the right, and the hint bar
## swaps its two prompts and their keys.
const DESIGN := Vector2(1280.0, 720.0)

const RIM_CORE := Color(0.494, 0.910, 1.0)
const RIM := Color(0.157, 0.655, 1.0)
const RIM_DEEP := Color(0.039, 0.247, 0.545)
const FILL_TOP := Color(0.055, 0.110, 0.290, 0.88)
const FILL_BOTTOM := Color(0.020, 0.050, 0.165, 0.90)
const GOLD := Color(1.0, 0.824, 0.118)
const GOLD_DEEP := Color(0.647, 0.451, 0.063)
const TEXT_COLOR := Color(0.933, 0.961, 1.0)
const PLATE_FILL := Color(0.043, 0.086, 0.220, 0.96)
const HINT_FILL := Color(0.016, 0.043, 0.125, 0.94)
const BADGE_FILL := Color(0.035, 0.075, 0.180, 0.98)

@export var speaker_font: Font
@export var body_font: Font
@export var hint_font: Font
## Shown in the portrait slot until the host supplies a texture.
@export var placeholder_portrait: Texture2D
## How fast the body text reveals. 0 makes a line appear at once.
@export var chars_per_second := 55.0
## Close the box when the player presses cancel (Esc).
@export var close_on_cancel := true
## Hint-bar words. Empty means the localization catalog decides, which is what a
## host that does not override them gets; set_prompts() overrides them for good.
@export var advance_label := ""
@export var close_label := ""

var _lines: Array[String] = []
var _index: int = 0
var _reveal: float = 1.0
var _revealing: bool = false
var _pulse_t: float = 0.0
var _is_open: bool = false
## True while the interface language reads right to left.
var _rtl: bool = false
var _prompts_overridden: bool = false

var _portrait: TextureRect
var _speaker_label: Label
var _body: Label
var _key_a: Label
var _key_b: Label
var _hint_a: Label
var _hint_b: Label

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bind_nodes()
	_apply_fonts()
	resized.connect(_layout)
	refresh_locale()
	_layout()
	hide_box()

func _bind_nodes() -> void:
	_portrait = get_node_or_null("Portrait") as TextureRect
	_speaker_label = get_node_or_null("SpeakerName") as Label
	_body = get_node_or_null("BodyText") as Label
	_key_a = get_node_or_null("HintKeyAdvance") as Label
	_key_b = get_node_or_null("HintKeyClose") as Label
	_hint_a = get_node_or_null("HintAdvance") as Label
	_hint_b = get_node_or_null("HintClose") as Label

func _apply_fonts() -> void:
	if speaker_font != null and _speaker_label != null:
		_speaker_label.add_theme_font_override("font", speaker_font)
	if body_font != null and _body != null:
		_body.add_theme_font_override("font", body_font)
	if hint_font != null:
		for label in [_key_a, _key_b, _hint_a, _hint_b]:
			if label != null:
				label.add_theme_font_override("font", hint_font)
	if placeholder_portrait != null and _portrait != null and _portrait.texture == null:
		_portrait.texture = placeholder_portrait

func _process(delta: float) -> void:
	if not _is_open:
		return
	var redraw := false
	if _revealing and _body != null and chars_per_second > 0.0:
		var total := float(maxi(1, _body.text.length()))
		_reveal = minf(1.0, _reveal + delta * chars_per_second / total)
		_body.visible_ratio = _reveal
		if _reveal >= 1.0:
			_revealing = false
			_pulse_t = 0.0
		redraw = true
	if not _revealing:
		_pulse_t += delta
		redraw = true
	if redraw:
		queue_redraw()

# --- Public API -----------------------------------------------------------

func present(speaker: String, lines: Array, portrait: Texture2D = null) -> void:
	_lines.clear()
	for line in lines:
		_lines.append(String(line))
	_index = 0
	set_speaker(speaker)
	if portrait != null:
		set_portrait(portrait)
	show()
	_is_open = true
	if _lines.is_empty():
		show_line("")
	else:
		show_line(_lines[0])

func show_line(text: String) -> void:
	if _body == null:
		return
	_body.text = text
	_apply_direction(text)
	_reveal = 0.0
	_revealing = chars_per_second > 0.0 and not text.is_empty()
	if not _revealing:
		_reveal = 1.0
	_body.visible_ratio = _reveal
	_pulse_t = 0.0
	_refresh_prompts()
	queue_redraw()

func set_speaker(name: String) -> void:
	if _speaker_label != null:
		_speaker_label.text = name
		_apply_direction_to(_speaker_label, name)
		queue_redraw()

func set_portrait(texture: Texture2D) -> void:
	if _portrait == null:
		return
	_portrait.texture = texture
	_portrait.visible = texture != null

func clear_portrait() -> void:
	if _portrait != null:
		_portrait.visible = false

func set_prompts(advance_text: String, close_text: String) -> void:
	advance_label = advance_text
	close_label = close_text
	_prompts_overridden = true
	_refresh_prompts()
	_layout()


## Re-read the hint words and the reading direction from the interface language.
## The host calls this when Settings reports a language change; the box also does
## it once at startup.
func refresh_locale() -> void:
	_rtl = Settings.is_rtl()
	if not _prompts_overridden:
		advance_label = ContentRegistry.get_localized_text("ui.dialogue.advance")
		close_label = ContentRegistry.get_localized_text("ui.dialogue.close")
	_refresh_prompts()
	if _body != null:
		_apply_direction(_body.text)
	if _speaker_label != null:
		_apply_direction_to(_speaker_label, _speaker_label.text)
	_layout()

## Move to the next line. Returns true when the box has run out of lines and
## closed itself.
func advance() -> bool:
	if not _is_open:
		return true
	_index += 1
	if _index >= _lines.size():
		_is_open = false
		hide_box()
		finished.emit()
		return true
	show_line(_lines[_index])
	advanced.emit(_index)
	return false

## Finish the reveal immediately without moving to the next line.
func complete_reveal() -> void:
	_revealing = false
	_reveal = 1.0
	if _body != null:
		_body.visible_ratio = 1.0
	_pulse_t = 0.0
	queue_redraw()

## Show the current line as if the reveal had reached `ratio` (1 finishes it).
## Hosts and capture tools use this to freeze a frame mid-reveal.
func set_reveal(ratio: float) -> void:
	_reveal = clampf(ratio, 0.0, 1.0)
	_revealing = _reveal < 1.0
	if _body != null:
		_body.visible_ratio = _reveal
	if not _revealing:
		_pulse_t = 0.0
	queue_redraw()

func is_revealing() -> bool:
	return _revealing

func is_open() -> bool:
	return _is_open

func hide_box() -> void:
	_is_open = false
	_revealing = false
	visible = false

func dismiss() -> void:
	hide_box()
	closed.emit()

func speaker_label() -> Label:
	return _speaker_label

func body_label() -> Label:
	return _body

func _input(event: InputEvent) -> void:
	if not _is_open or not close_on_cancel:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		dismiss()

# --- Text direction -------------------------------------------------------

## A line that carries Arabic reads right to left, and so does every line while
## the interface language is Arabic - a Latin name inside an Arabic line belongs
## to a right-to-left paragraph. Everything else stays left aligned.
func _apply_direction(text: String) -> void:
	_apply_direction_to(_body, text)

func _apply_direction_to(label: Label, text: String) -> void:
	if label == null:
		return
	if _rtl or _has_arabic(text):
		label.text_direction = Control.TEXT_DIRECTION_RTL
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	else:
		label.text_direction = Control.TEXT_DIRECTION_LTR
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

func _has_arabic(text: String) -> bool:
	for i in text.length():
		var code := text.unicode_at(i)
		if code >= 0x0600 and code <= 0x06FF:
			return true
		if code >= 0x0750 and code <= 0x077F:
			return true
		if code >= 0xFB50 and code <= 0xFDFF:
			return true
		if code >= 0xFE70 and code <= 0xFEFF:
			return true
	return false

func _refresh_prompts() -> void:
	if _hint_a != null:
		_hint_a.text = advance_label
		_hint_a.text_direction = Settings.text_direction()
		_hint_a.horizontal_alignment = Settings.text_alignment()
	if _hint_b != null:
		_hint_b.text = close_label
		_hint_b.text_direction = Settings.text_direction()
		_hint_b.horizontal_alignment = Settings.text_alignment()

# --- Layout ---------------------------------------------------------------

func _scale() -> float:
	return minf(size.x / DESIGN.x, size.y / DESIGN.y)

func _metrics() -> Dictionary:
	var s := _scale()
	var panel_h := 162.0 * s
	var panel_bottom := size.y - 69.0 * s
	var panel := Rect2(Vector2(18.0 * s, panel_bottom - panel_h), Vector2(maxf(size.x - 36.0 * s, 10.0), panel_h))
	var plate_h := 63.0 * s
	var plate := Rect2(Vector2(panel.position.x + 146.0 * s, panel.position.y - 42.0 * s), Vector2(327.0 * s, plate_h))
	var hint_h := 40.0 * s
	var hint := Rect2(Vector2(55.0 * s, size.y - 60.0 * s), Vector2(maxf(size.x - 90.0 * s, 10.0), hint_h))
	var body := Rect2(
		Vector2(panel.position.x + 248.0 * s, panel.position.y + 18.0 * s),
		Vector2(maxf(panel.size.x - 248.0 * s - 104.0 * s, 10.0), panel_h - 28.0 * s)
	)
	var portrait_h := 330.0 * s
	var emblem_center := Vector2(panel.position.x + 96.0 * s, panel.position.y + 86.0 * s)
	var triangle_center := Vector2(panel.end.x - 58.0 * s, panel.position.y + 136.0 * s)
	var portrait := Rect2(Vector2(0.0, panel.position.y - portrait_h), Vector2(340.0 * s, portrait_h))
	if _rtl:
		# Mirror every part that is not centred on the panel: the plate, the body
		# column, the portrait and the two emblems change sides.
		plate = _mirror_rect(plate)
		body = _mirror_rect(body)
		portrait = _mirror_rect(portrait)
		emblem_center = Vector2(size.x - emblem_center.x, emblem_center.y)
		triangle_center = Vector2(size.x - triangle_center.x, triangle_center.y)
	return {
		"scale": s,
		"panel": panel,
		"plate": plate,
		"hint": hint,
		"body": body,
		"emblem_center": emblem_center,
		"emblem_radius": 74.0 * s,
		"triangle_center": triangle_center,
		"portrait": portrait,
	}

## The same rectangle, reflected across the control's vertical centre line.
func _mirror_rect(rect: Rect2) -> Rect2:
	return Rect2(Vector2(size.x - rect.end.x, rect.position.y), rect.size)

func _layout() -> void:
	if _body == null:
		return
	var m := _metrics()
	var s: float = m["scale"]
	var plate: Rect2 = m["plate"]
	var body: Rect2 = m["body"]
	var hint: Rect2 = m["hint"]
	var portrait: Rect2 = m["portrait"]

	if _portrait != null:
		_portrait.position = portrait.position
		_portrait.size = portrait.size

	_speaker_label.position = Vector2(plate.position.x + 40.0 * s, plate.position.y + 6.0 * s)
	_speaker_label.size = Vector2(plate.size.x - 80.0 * s, plate.size.y - 12.0 * s)
	_speaker_label.add_theme_font_size_override("font_size", int(round(30.0 * s)))
	_speaker_label.add_theme_color_override("font_color", GOLD)
	_speaker_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_speaker_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_body.position = body.position
	_body.size = body.size
	_body.add_theme_font_size_override("font_size", int(round(31.0 * s)))
	_body.add_theme_color_override("font_color", TEXT_COLOR)
	_body.add_theme_color_override("font_shadow_color", Color(0.0, 0.05, 0.15, 0.55))
	_body.add_theme_constant_override("shadow_offset_x", int(round(1.0 * s)))
	_body.add_theme_constant_override("shadow_offset_y", int(round(2.0 * s)))
	_body.add_theme_constant_override("line_spacing", int(round(6.0 * s)))
	_body.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	var badge_r := 14.0 * s
	var first_badge := Vector2(hint.position.x + 62.0 * s, hint.position.y + hint.size.y * 0.5)
	var divider_x := hint.position.x + 196.0 * s
	var second_badge := Vector2(hint.position.x + 240.0 * s, hint.position.y + hint.size.y * 0.5)
	var first_half := 0.0
	var second_half := badge_r * 0.7

	var advance_rect := Rect2(
		Vector2(first_badge.x + first_half + badge_r + 9.0 * s, hint.position.y),
		Vector2(maxf(divider_x - first_badge.x - first_half - badge_r - 22.0 * s, 10.0), hint.size.y)
	)
	var close_rect := Rect2(
		Vector2(second_badge.x + second_half + badge_r + 9.0 * s, hint.position.y),
		Vector2(maxf(hint.end.x - second_badge.x - second_half - badge_r - 18.0 * s, 10.0), hint.size.y)
	)
	if _rtl:
		first_badge.x = size.x - first_badge.x
		second_badge.x = size.x - second_badge.x
		advance_rect = _mirror_rect(advance_rect)
		close_rect = _mirror_rect(close_rect)
	_place_key(_key_a, first_badge, badge_r, s)
	_place_key(_key_b, second_badge, badge_r, s)
	_hint_a.position = advance_rect.position
	_hint_a.size = advance_rect.size
	_hint_a.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hint_b.position = close_rect.position
	_hint_b.size = close_rect.size
	_hint_b.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	for label in [_hint_a, _hint_b]:
		if label != null:
			label.add_theme_font_size_override("font_size", int(round(21.0 * s)))
			label.add_theme_color_override("font_color", TEXT_COLOR)
	queue_redraw()

func _place_key(label: Label, center: Vector2, radius: float, s: float) -> void:
	if label == null:
		return
	label.position = Vector2(center.x - radius * 2.0, center.y - radius)
	label.size = Vector2(radius * 4.0, radius * 2.0)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.text_direction = Control.TEXT_DIRECTION_LTR
	label.add_theme_font_size_override("font_size", int(round(15.0 * s)))
	label.add_theme_color_override("font_color", GOLD)

# --- Drawing --------------------------------------------------------------

func _draw() -> void:
	if not _is_open:
		return
	var m := _metrics()
	var s: float = m["scale"]
	_draw_portrait_fade(m["portrait"])
	_draw_panel(m["panel"], s)
	_draw_plate(m["plate"], s)
	_draw_hint_bar(m["hint"], s)
	_draw_emblem(m["emblem_center"], m["emblem_radius"], s)
	_draw_advance_triangle(m["triangle_center"], s)

## A portrait can be any texture the host sets, so the fade that sinks its feet
## into the panel is drawn here rather than baked into the placeholder art.
func _draw_portrait_fade(rect: Rect2) -> void:
	if _portrait == null or not _portrait.visible or rect.size.y <= 0.0:
		return
	var top := rect.position.y + rect.size.y * 0.70
	var fade := Color(0.02, 0.04, 0.10, 0.0)
	var solid := Color(0.02, 0.04, 0.10, 0.88)
	draw_polygon(
		PackedVector2Array([
			Vector2(rect.position.x, top),
			Vector2(rect.end.x, top),
			Vector2(rect.end.x, rect.end.y),
			Vector2(rect.position.x, rect.end.y),
		]),
		PackedColorArray([fade, fade, solid, solid])
	)

func _chamfer(rect: Rect2, cut: float) -> PackedVector2Array:
	var c := minf(cut, minf(rect.size.x, rect.size.y) * 0.45)
	var points := PackedVector2Array()
	points.append(Vector2(rect.position.x + c, rect.position.y))
	points.append(Vector2(rect.end.x - c, rect.position.y))
	points.append(Vector2(rect.end.x, rect.position.y + c))
	points.append(Vector2(rect.end.x, rect.end.y - c))
	points.append(Vector2(rect.end.x - c, rect.end.y))
	points.append(Vector2(rect.position.x + c, rect.end.y))
	points.append(Vector2(rect.position.x, rect.end.y - c))
	points.append(Vector2(rect.position.x, rect.position.y + c))
	return points

func _closed(points: PackedVector2Array) -> PackedVector2Array:
	var loop := points.duplicate()
	if loop.size() > 0:
		loop.append(loop[0])
	return loop

func _draw_panel(rect: Rect2, s: float) -> void:
	var cut := 26.0 * s
	var outer := _chamfer(rect, cut)
	# Soft halo: the frame in the reference glows against whatever is behind it.
	for step in 3:
		var width := (11.0 - step * 3.5) * s
		var alpha := 0.14 + 0.06 * step
		draw_polyline(_closed(outer), Color(RIM.r, RIM.g, RIM.b, alpha), width, true)
	# Fill, slightly lighter at the top like the reference's glass.
	var colors := PackedColorArray()
	for point in outer:
		var t := clampf((point.y - rect.position.y) / maxf(rect.size.y, 1.0), 0.0, 1.0)
		colors.append(FILL_TOP.lerp(FILL_BOTTOM, t))
	draw_polygon(outer, colors)
	# Inner rails: a deep blue line inset from the bright rim, then a faint one.
	draw_polyline(_closed(_chamfer(rect.grow(-5.0 * s), cut - 5.0 * s)), Color(RIM_DEEP.r, RIM_DEEP.g, RIM_DEEP.b, 0.95), 1.8 * s, true)
	draw_polyline(_closed(_chamfer(rect.grow(-10.0 * s), cut - 10.0 * s)), Color(RIM.r, RIM.g, RIM.b, 0.30), 1.0 * s, true)
	# Bright rim.
	draw_polyline(_closed(outer), RIM_CORE, 2.4 * s, true)
	# Bracket: the reference carries a bright vertical tab on the leading edge,
	# which is the left one until the interface reads right to left.
	var edge_x := (rect.end.x - 1.5 * s) if _rtl else (rect.position.x + 1.5 * s)
	var edge_in := (edge_x - 12.0 * s) if _rtl else (edge_x + 12.0 * s)
	draw_line(Vector2(edge_x, rect.position.y + 46.0 * s), Vector2(edge_x, rect.end.y - 46.0 * s), Color(RIM_CORE.r, RIM_CORE.g, RIM_CORE.b, 0.85), 3.0 * s, true)
	draw_line(Vector2(edge_in, rect.position.y + 22.0 * s), Vector2(edge_in, rect.position.y + 46.0 * s), Color(RIM.r, RIM.g, RIM.b, 0.7), 2.0 * s, true)
	# Stepped bars on the bottom edge near the trailing corner.
	var bars_end := (rect.position.x + 60.0 * s) if _rtl else (rect.end.x - 60.0 * s)
	var bars_dir := 1.0 if _rtl else -1.0
	for step in 2:
		var bar_w := (46.0 - step * 14.0) * s
		var bar_y := rect.end.y - (6.0 + step * 4.0) * s
		draw_line(
			Vector2(bars_end + bars_dir * bar_w, bar_y),
			Vector2(bars_end, bar_y),
			Color(RIM_CORE.r, RIM_CORE.g, RIM_CORE.b, 0.55 - 0.15 * step),
			2.0 * s,
			true
		)

func _draw_plate(rect: Rect2, s: float) -> void:
	var notch := 22.0 * s
	var mid := rect.position.y + rect.size.y * 0.5
	var plate := PackedVector2Array([
		Vector2(rect.position.x, mid),
		Vector2(rect.position.x + notch, rect.position.y),
		Vector2(rect.end.x - notch, rect.position.y),
		Vector2(rect.end.x, mid),
		Vector2(rect.end.x - notch, rect.end.y),
		Vector2(rect.position.x + notch, rect.end.y),
	])
	for step in 2:
		draw_polyline(_closed(plate), Color(GOLD.r, GOLD.g, GOLD.b, 0.14 + 0.08 * step), (9.0 - step * 3.0) * s, true)
	draw_polygon(plate, PackedColorArray([
		PLATE_FILL.lerp(Color(0.02, 0.05, 0.14, 0.98), 0.0),
		PLATE_FILL,
		PLATE_FILL,
		PLATE_FILL.lerp(Color(0.02, 0.05, 0.14, 0.98), 1.0),
		PLATE_FILL,
		PLATE_FILL,
	]))
	draw_polyline(_closed(plate), GOLD, 3.0 * s, true)
	var inner := PackedVector2Array()
	for point in plate:
		inner.append(rect.get_center() + (point - rect.get_center()) * 0.86)
	draw_polyline(_closed(inner), Color(GOLD_DEEP.r, GOLD_DEEP.g, GOLD_DEEP.b, 0.85), 1.2 * s, true)
	# Gold diamonds at both pointed ends, as in the reference.
	for center_x in [rect.position.x + notch + 12.0 * s, rect.end.x - notch - 12.0 * s]:
		var d := 7.0 * s
		var diamond := PackedVector2Array([
			Vector2(center_x, mid - d),
			Vector2(center_x + d, mid),
			Vector2(center_x, mid + d),
			Vector2(center_x - d, mid),
		])
		draw_polygon(diamond, PackedColorArray([GOLD, GOLD, GOLD, GOLD]))

func _draw_hint_bar(rect: Rect2, s: float) -> void:
	var outer := _chamfer(rect, 13.0 * s)
	for step in 2:
		draw_polyline(_closed(outer), Color(RIM.r, RIM.g, RIM.b, 0.10 + 0.06 * step), (8.0 - step * 3.0) * s, true)
	draw_polygon(outer, PackedColorArray([HINT_FILL, HINT_FILL, HINT_FILL, HINT_FILL, HINT_FILL, HINT_FILL, HINT_FILL, HINT_FILL]))
	draw_polyline(_closed(outer), Color(RIM_CORE.r, RIM_CORE.g, RIM_CORE.b, 0.9), 1.8 * s, true)
	draw_polyline(_closed(_chamfer(rect.grow(-4.0 * s), 10.0 * s)), Color(RIM_DEEP.r, RIM_DEEP.g, RIM_DEEP.b, 0.8), 1.0 * s, true)
	# Key badges and the divider between the two prompts.
	var badge_r := 14.0 * s
	var keys := [rect.position.x + 62.0 * s, rect.position.x + 240.0 * s]
	for index in keys.size():
		var center_x: float = keys[index]
		if _rtl:
			center_x = size.x - center_x
		var center := Vector2(center_x, rect.position.y + rect.size.y * 0.5)
		var half_w := 0.0 if index == 0 else badge_r * 0.7
		_draw_key_badge(center, badge_r, half_w, s)
	var divider_x := rect.position.x + 196.0 * s
	if _rtl:
		divider_x = size.x - divider_x
	draw_line(
		Vector2(divider_x, rect.position.y + 9.0 * s),
		Vector2(divider_x, rect.end.y - 9.0 * s),
		Color(TEXT_COLOR.r, TEXT_COLOR.g, TEXT_COLOR.b, 0.55),
		1.6 * s,
		true
	)

## One-character keys get a circle, longer ones a capsule, so "Esc" sits inside
## its badge the way "E" does.
func _draw_key_badge(center: Vector2, radius: float, half_width: float, s: float) -> void:
	var glow := Color(GOLD.r, GOLD.g, GOLD.b, 0.18)
	var left := center - Vector2(half_width, 0.0)
	var right := center + Vector2(half_width, 0.0)
	draw_circle(left, radius + 2.0 * s, glow)
	draw_circle(right, radius + 2.0 * s, glow)
	draw_rect(Rect2(left, Vector2(right.x - left.x, radius * 2.0 + 4.0 * s)).abs(), glow)
	draw_circle(left, radius, BADGE_FILL)
	draw_circle(right, radius, BADGE_FILL)
	draw_rect(Rect2(Vector2(left.x, center.y - radius), Vector2(right.x - left.x, radius * 2.0)), BADGE_FILL)
	draw_arc(left, radius, PI * 0.5, PI * 1.5, 24, GOLD, 2.4 * s, true)
	draw_arc(right, radius, -PI * 0.5, PI * 0.5, 24, GOLD, 2.4 * s, true)
	draw_line(Vector2(left.x, center.y - radius), Vector2(right.x, center.y - radius), GOLD, 2.4 * s, true)
	draw_line(Vector2(left.x, center.y + radius), Vector2(right.x, center.y + radius), GOLD, 2.4 * s, true)

func _draw_emblem(center: Vector2, radius: float, s: float) -> void:
	var glow := Color(RIM.r, RIM.g, RIM.b, 0.16)
	draw_circle(center, radius * 1.06, glow)
	draw_arc(center, radius, 0.0, TAU, 96, Color(RIM_CORE.r, RIM_CORE.g, RIM_CORE.b, 0.85), 2.2 * s, true)
	# Segmented outer ring.
	for segment in 12:
		var start := TAU * float(segment) / 12.0
		draw_arc(center, radius * 0.90, start, start + TAU / 12.0 * 0.62, 18, Color(RIM.r, RIM.g, RIM.b, 0.75), 5.0 * s, true)
	# Radial ticks.
	for tick in 16:
		var angle := TAU * float(tick) / 16.0
		var from := center + Vector2(cos(angle), sin(angle)) * radius * 0.80
		var to := center + Vector2(cos(angle), sin(angle)) * radius * 0.86
		draw_line(from, to, Color(RIM_CORE.r, RIM_CORE.g, RIM_CORE.b, 0.55), 1.6 * s, true)
	# Inner rings, broken into arcs so it reads as machinery.
	draw_arc(center, radius * 0.70, deg_to_rad(20.0), deg_to_rad(160.0), 48, Color(RIM.r, RIM.g, RIM.b, 0.65), 3.0 * s, true)
	draw_arc(center, radius * 0.70, deg_to_rad(200.0), deg_to_rad(340.0), 48, Color(RIM.r, RIM.g, RIM.b, 0.65), 3.0 * s, true)
	draw_arc(center, radius * 0.50, 0.0, TAU, 64, Color(RIM_CORE.r, RIM_CORE.g, RIM_CORE.b, 0.45), 1.4 * s, true)
	draw_arc(center, radius * 0.34, deg_to_rad(45.0), deg_to_rad(225.0), 32, Color(RIM.r, RIM.g, RIM.b, 0.6), 4.0 * s, true)
	draw_circle(center, radius * 0.17, Color(RIM_CORE.r, RIM_CORE.g, RIM_CORE.b, 0.55))
	draw_circle(center, radius * 0.09, Color(0.75, 0.95, 1.0, 0.9))

func _draw_advance_triangle(center: Vector2, s: float) -> void:
	if _revealing:
		return
	var breathe := 0.5 + 0.5 * sin(_pulse_t * 3.2)
	var alpha := 0.78 + 0.22 * breathe
	var scale := 0.94 + 0.08 * breathe
	var half_w := 17.0 * s * scale
	var half_h := 11.0 * s * scale
	var points := PackedVector2Array([
		center + Vector2(-half_w, -half_h),
		center + Vector2(half_w, -half_h),
		center + Vector2(0.0, half_h),
	])
	draw_circle(center + Vector2(0.0, -2.0 * s), 22.0 * s * scale, Color(GOLD.r, GOLD.g, GOLD.b, 0.18 * alpha))
	draw_colored_polygon(points, Color(GOLD.r, GOLD.g, GOLD.b, alpha))
	draw_polyline(_closed(points), Color(1.0, 0.95, 0.6, alpha), 1.2 * s, true)
