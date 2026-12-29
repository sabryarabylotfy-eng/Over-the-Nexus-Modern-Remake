class_name CardFace
extends Control
## A card drawn in code: the anatomy a player reads, not a coloured block.
##
## Name bar at the top, an art window under it, the level or rank of a monster
## along the top of the art, a type line under the art, and ATK/DEF in the bottom
## corner. Type colour still fills the card, because type colour is the one thing
## a player reads at a glance from across the board.
##
## A placed card draws no frame around itself. The card's own fill is its edge;
## an outline on top of a card on the field is one more line the eye has to
## discard, and the owner asked for it gone. The back is a design of its own, in
## a colour that is not any zone's colour, so a set card never reads as an empty
## zone.
##
## A card in defence lies sideways: the body is drawn rotated and the text is not,
## because numbers that read sideways are a defect rather than a consequence of
## defence.
##
## The art is a local image when the player imported one. When there is none the
## window shows a muted panel with a small mark, which reads as art that has not
## loaded rather than as a broken card.

signal picked(card: Dictionary)
signal alternate(card: Dictionary)
signal hovered(card: Dictionary)

const IMAGE_DIR := "res://assets/local_legacy/cards/"
const BACK_FILL := Color("1a2340")
const BACK_PATTERN := Color("c9a24a")
const PLACEHOLDER_FILL := Color(0, 0, 0, 0.30)
const PLACEHOLDER_MARK := Color(1, 1, 1, 0.22)
static var _textures: Dictionary = {}

var card: Dictionary = {}
var face_down := false
var defense := false

func _init(data: Dictionary = {}, is_hidden: bool = false, card_size := Vector2(62, 90)) -> void:
	card = data
	face_down = is_hidden
	custom_minimum_size = card_size
	size = card_size
	mouse_entered.connect(func() -> void:
		if not face_down and not card.is_empty():
			hovered.emit(card))

func set_card(data: Dictionary) -> void:
	card = data
	queue_redraw()

func set_defense(value: bool) -> void:
	defense = value
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and not card.is_empty():
		if event.button_index == MOUSE_BUTTON_LEFT:
			picked.emit(card)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			alternate.emit(card)

static func frame_color(data: Dictionary) -> Color:
	var type := int(data.get("type", 0))
	if type & DeckModel.TYPE_SPELL: return Color("1f8a78")
	if type & DeckModel.TYPE_TRAP: return Color("a0457f")
	if type & 0x2000: return Color("d9d9e2")
	if type & 0x800000: return Color("2b2b33")
	if type & 0x40: return Color("7a4fa8")
	if type & 0x80: return Color("4466b0")
	if type & 0x20: return Color("c0702e")
	return Color("c9a24a")

static func _texture(id: int) -> Texture2D:
	if not _textures.has(id):
		var path := IMAGE_DIR + "%d.jpg" % id
		var image: Image = Image.load_from_file(ProjectSettings.globalize_path(path)) if FileAccess.file_exists(path) else null
		_textures[id] = ImageTexture.create_from_image(image) if image != null else null
	return _textures[id]

func _draw() -> void:
	if face_down:
		_draw_back(Rect2(Vector2.ZERO, size), 0.0)
		return
	if card.is_empty():
		return
	# A defence card is drawn as a card lying on its side; the text is drawn
	# upright afterwards, over the same area, so nothing has to be read sideways.
	var body := Rect2(Vector2.ZERO, size)
	if defense:
		_draw_face_body(body, PI / 2.0)
	else:
		_draw_face_body(body, 0.0)
	_draw_face_text(body)

## The card's shape and colour: fill, art window, and nothing stroked around the
## outside. `turn` rotates the body about the control's centre for defence.
func _draw_face_body(rect: Rect2, turn: float) -> void:
	var frame := frame_color(card)
	if turn != 0.0:
		draw_set_transform(rect.get_center(), turn, Vector2.ONE)
		rect = Rect2(-Vector2(rect.size.y, rect.size.x) / 2.0, Vector2(rect.size.y, rect.size.x))
	draw_rect(rect, frame)
	var pad := clampf(rect.size.x * 0.055, 1.5, 12.0)
	var name_h := clampf(rect.size.y * 0.135, 8.0, 34.0)
	var art := Rect2(
		rect.position + Vector2(pad, pad + name_h + pad * 0.5),
		Vector2(rect.size.x - pad * 2.0, rect.size.y * 0.42))
	draw_rect(Rect2(rect.position + Vector2(pad, pad), Vector2(rect.size.x - pad * 2.0, name_h)), Color(0, 0, 0, 0.35))
	draw_rect(art, Color(0, 0, 0, 0.25))
	var texture := _texture(int(card.get("id", 0)))
	if texture != null:
		draw_texture_rect(texture, art, false)
	else:
		# Art that has not loaded, not a hole: a muted panel with a small mark.
		draw_rect(art, PLACEHOLDER_FILL)
		var centre := art.get_center()
		var r := minf(art.size.x, art.size.y) * 0.22
		var mark := PackedVector2Array([
			centre + Vector2(0, -r), centre + Vector2(r, 0),
			centre + Vector2(0, r), centre + Vector2(-r, 0), centre + Vector2(0, -r)])
		draw_polyline(mark, PLACEHOLDER_MARK, maxf(1.0, rect.size.x * 0.012), true)
	if turn != 0.0:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

## Everything a player reads, drawn upright in the control's own rect.
func _draw_face_text(rect: Rect2) -> void:
	var font := get_theme_default_font()
	var frame := frame_color(card)
	var ink := Color.BLACK if frame.get_luminance() > 0.55 else Color.WHITE
	var pad := clampf(rect.size.x * 0.055, 1.5, 12.0)
	var name_h := clampf(rect.size.y * 0.135, 8.0, 34.0)
	var name_size := clampi(int(minf(name_h * 0.80, rect.size.x * 0.135)), 7, 26)
	var name := str(card.get("name", "?"))
	# As many lines as the name bar has room for, and no more: a name that spills
	# into the art is worse than a name that is cut short.
	var lines := 2 if name_h >= name_size * 2.1 else 1
	var name_width := rect.size.x - pad * 2.0 - 2.0
	if lines == 1:
		name = _fit(font, name, name_width, name_size)
	draw_multiline_string(font, Vector2(rect.position.x + pad + 1.0, rect.position.y + pad + name_size),
		name, HORIZONTAL_ALIGNMENT_LEFT, name_width, name_size, lines, ink)

	var art := Rect2(
		rect.position + Vector2(pad, pad + name_h + pad * 0.5),
		Vector2(rect.size.x - pad * 2.0, rect.size.y * 0.42))
	var type := int(card.get("type", 0))
	if type & DeckModel.TYPE_MONSTER:
		var level := int(card.get("level", 0))
		# Level sits inside the art window along its bottom edge. Above the art is
		# the name's space, and a star that lands on a name is unreadable twice.
		var star_r := clampf(art.size.y * 0.050, 1.3, 5.0)
		var star_y := art.end.y - star_r - pad * 0.4
		if level > 0 and level <= 10:
			var step := star_r * 2.5
			var x := art.end.x - pad * 0.4 - step * (level - 1) - star_r
			for i in level:
				var c := Vector2(x + step * i, star_y)
				draw_colored_polygon(PackedVector2Array([
					c + Vector2(0, -star_r), c + Vector2(star_r, 0),
					c + Vector2(0, star_r), c + Vector2(-star_r, 0)]), Color(1, 0.72, 0.28))
		elif level > 10:
			draw_string(font, Vector2(art.position.x + pad * 0.3, star_y + star_r), "Lv %d" % level,
				HORIZONTAL_ALIGNMENT_LEFT, art.size.x, clampi(int(star_r * 2.6), 7, 18), Color(1, 0.72, 0.28))

	var stats_size := clampi(int(rect.size.y * 0.10), 7, 20)
	# Baseline, not bottom edge: a descender that falls outside the card is a
	# number half cut off.
	var baseline := rect.end.y - pad * 0.5 - font.get_descent(stats_size)
	if type & DeckModel.TYPE_MONSTER:
		var text := "%s/%s" % [stat(card.get("atk", 0)), stat(card.get("def", 0))]
		draw_string(font, Vector2(rect.position.x, baseline), text,
			HORIZONTAL_ALIGNMENT_RIGHT, rect.size.x - pad, stats_size, ink)
	else:
		var word := "Spell" if type & DeckModel.TYPE_SPELL else ("Trap" if type & DeckModel.TYPE_TRAP else "")
		if not word.is_empty() and rect.size.x >= 70.0:
			draw_string(font, Vector2(rect.position.x, baseline), word.to_upper(),
				HORIZONTAL_ALIGNMENT_RIGHT, rect.size.x - pad, stats_size, ink)

## The back of a card. Its own design, in indigo and gold: no zone uses either
## colour, so a set card cannot be mistaken for an empty zone.
func _draw_back(rect: Rect2, turn: float) -> void:
	if turn != 0.0:
		draw_set_transform(rect.get_center(), turn, Vector2.ONE)
		rect = Rect2(-Vector2(rect.size.y, rect.size.x) / 2.0, Vector2(rect.size.y, rect.size.x))
	draw_rect(rect, BACK_FILL)
	var pad := clampf(rect.size.x * 0.10, 2.0, 20.0)
	draw_rect(Rect2(rect.position + Vector2(pad, pad), rect.size - Vector2(pad, pad) * 2.0),
		BACK_PATTERN, false, maxf(1.0, rect.size.x * 0.012))
	var centre := rect.get_center()
	var r := minf(rect.size.x, rect.size.y) * 0.26
	var diamond := PackedVector2Array([
		centre + Vector2(0, -r), centre + Vector2(r * 0.72, 0),
		centre + Vector2(0, r), centre + Vector2(-r * 0.72, 0), centre + Vector2(0, -r)])
	draw_polyline(diamond, BACK_PATTERN, maxf(1.0, rect.size.x * 0.014), true)
	draw_circle(centre, r * 0.28, BACK_PATTERN)
	if turn != 0.0:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

## A name that does not fit is cut with an ellipsis rather than sliced: a card
## that reads "Gravekeeper'" looks broken, and a card that reads "Gravekeepe…"
## looks like a name that is longer than the card.
static func _fit(font: Font, text: String, width: float, font_size: int) -> String:
	if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= width:
		return text
	var cut := text
	while cut.length() > 1 and font.get_string_size(cut + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > width:
		cut = cut.substr(0, cut.length() - 1)
	return cut + "…"

## The card database stores "?" as a negative number.
static func stat(value: Variant) -> String:
	return "?" if int(value) < 0 else str(int(value))
