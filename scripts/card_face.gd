class_name CardFace
extends Control
## A card drawn in code: the anatomy a player reads, not a coloured block.
##
## Name bar at the top, an art window under it, the level or rank of a monster
## along the bottom of the art, a type line for spells and traps, and ATK/DEF in
## the bottom corner. Type colour fills the card, because type colour is what a
## player reads at a glance from across the board.
##
## A placed card draws no frame around itself: the card's own fill is its edge.
## The back is a design of its own, in indigo and gold, in colours no zone uses,
## so a set card cannot be mistaken for an empty zone.
##
## A card in defence is the whole card turned: the body, the name and the numbers
## all turn together, the way a card lying on a table does. Nothing is relocated
## and nothing is half-turned.
##
## The art is a local image when the player has imported one. When there is none
## the window shows a muted panel with a small mark, which reads as art that has
## not loaded rather than as a broken card.
##
## When the player has the printed card image, that image is the card: it is drawn
## whole, edge to edge, and nothing of ours is drawn over it - no frame, no name
## bar, no stat strip, no type colour. The printed border is the border. The card
## drawn in code below is the fallback for a card whose image has not been
## fetched, because a synthetic card is better than a hole.

signal picked(card: Dictionary)
signal alternate(card: Dictionary)
signal hovered(card: Dictionary)

## Where a card's picture is looked for, in order. None of these is in the
## repository: the card art is Konami's, it is not ours to redistribute, and the
## project rule is no ripped art in Git or in a release. The player fetches it
## once on their own machine with tools/fetch_card_art.py and it lands in the
## first of these, which is user://cardart/.
const ART_DIRS := ["user://cardart/", "res://assets/local_legacy/cards/"]
## Where the printed card image is looked for, in order. Same rule: it is fetched
## by the player, never committed, never bundled. tools/fetch_card_art.py writes
## here by default.
const FULL_DIRS := ["user://cardart/full/", "res://assets/local_legacy/cards/full/"]
const BACK_FILL := Color("1a2340")
const BACK_PATTERN := Color("c9a24a")
const PLACEHOLDER_FILL := Color(0, 0, 0, 0.30)
const PLACEHOLDER_MARK := Color(1, 1, 1, 0.22)
## Below this star radius the pips stop being countable and the level is written
## as a number instead. Field-scale cards are well under it.
const STAR_MIN_RADIUS := 2.6
static var _textures: Dictionary = {}
static var _full_textures: Dictionary = {}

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

## The filesystem path of a card's picture, or "" when there is none. res:// only
## exists in the editor and inside the exported pack, so a build reads art from
## user:// or from a cardart/ folder beside the executable - the places a file the
## player put there can actually live.
static func art_path(id: int) -> String:
	var file := "%d.jpg" % id
	for dir in ART_DIRS:
		var candidate: String = dir + file
		if FileAccess.file_exists(candidate):
			return ProjectSettings.globalize_path(candidate) if candidate.begins_with("res://") else candidate
	var beside := OS.get_executable_path().get_base_dir().path_join("cardart").path_join(file)
	if FileAccess.file_exists(beside):
		return beside
	return ""

## The filesystem path of a card's printed image, or "" when there is none. The
## same res:// rule applies: a build reads it from user:// or from a cardart/full/
## folder beside the executable.
static func full_path(id: int) -> String:
	var file := "%d.jpg" % id
	for dir in FULL_DIRS:
		var candidate: String = dir + file
		if FileAccess.file_exists(candidate):
			return ProjectSettings.globalize_path(candidate) if candidate.begins_with("res://") else candidate
	var beside := OS.get_executable_path().get_base_dir().path_join("cardart").path_join("full").path_join(file)
	if FileAccess.file_exists(beside):
		return beside
	return ""

static func _texture(id: int) -> Texture2D:
	if not _textures.has(id):
		var path := art_path(id)
		var image: Image = Image.load_from_file(path) if not path.is_empty() else null
		_textures[id] = ImageTexture.create_from_image(image) if image != null else null
	return _textures[id]

static func _full_texture(id: int) -> Texture2D:
	if not _full_textures.has(id):
		var path := full_path(id)
		var image: Image = Image.load_from_file(path) if not path.is_empty() else null
		_full_textures[id] = ImageTexture.create_from_image(image) if image != null else null
	return _full_textures[id]

func _draw() -> void:
	if card.is_empty() and not face_down:
		# An empty preview is a slot waiting for a card, not a black hole: the
		# column it sits in is otherwise dead space.
		var slot := Rect2(Vector2.ZERO, size)
		draw_rect(slot, Color(1, 1, 1, 0.03))
		draw_rect(slot, Color(1, 1, 1, 0.12), false, maxf(1.0, size.x * 0.008))
		var font := get_theme_default_font()
		var fs := clampi(int(size.x * 0.07), 8, 18)
		draw_string(font, Vector2(0, slot.get_center().y), "no card selected",
			HORIZONTAL_ALIGNMENT_CENTER, size.x, fs, Color(1, 1, 1, 0.28))
		return
	# The card is drawn into its own rect, and a defence card is that same rect
	# turned a quarter turn about its centre: one card, one layout, turned whole.
	var turn := PI / 2.0 if (defense and not face_down) else 0.0
	var body := Rect2(Vector2.ZERO, size)
	if turn != 0.0:
		draw_set_transform(body.get_center(), turn, Vector2.ONE)
		body = Rect2(-Vector2(size.y, size.x) / 2.0, Vector2(size.y, size.x))
	if face_down:
		_draw_back(body)
	elif not _draw_printed(body):
		_draw_face_body(body)
		_draw_face_text(body)
	if turn != 0.0:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

## The printed card, when the player has it: the image is the whole face and
## nothing is drawn on top of it. Returns false when there is no image, so the
## card falls back to the one drawn in code.
func _draw_printed(rect: Rect2) -> bool:
	var texture := _full_texture(int(card.get("id", 0)))
	if texture == null:
		return false
	draw_texture_rect(texture, rect, false)
	return true

func _metrics(rect: Rect2) -> Dictionary:
	var pad := clampf(rect.size.x * 0.055, 1.5, 12.0)
	var name_h := clampf(rect.size.y * 0.135, 8.0, 34.0)
	var art := Rect2(
		rect.position + Vector2(pad, pad + name_h + pad * 0.5),
		Vector2(rect.size.x - pad * 2.0, rect.size.y * 0.42))
	return {"pad": pad, "name_h": name_h, "art": art}

## The card's shape and colour: fill, name bar, art window. Nothing is stroked
## around the outside of a card.
func _draw_face_body(rect: Rect2) -> void:
	var m := _metrics(rect)
	var pad: float = m["pad"]
	var name_h: float = m["name_h"]
	var art: Rect2 = m["art"]
	draw_rect(rect, frame_color(card))
	draw_rect(Rect2(rect.position + Vector2(pad, pad), Vector2(rect.size.x - pad * 2.0, name_h)), Color(0, 0, 0, 0.35))
	draw_rect(art, Color(0, 0, 0, 0.25))
	var texture := _texture(int(card.get("id", 0)))
	if texture != null:
		draw_texture_rect(texture, art, false)
		return
	# Art that has not loaded, not a hole: a muted panel with a small mark.
	draw_rect(art, PLACEHOLDER_FILL)
	var centre := art.get_center()
	var r := minf(art.size.x, art.size.y) * 0.22
	draw_polyline(PackedVector2Array([
		centre + Vector2(0, -r), centre + Vector2(r, 0),
		centre + Vector2(0, r), centre + Vector2(-r, 0), centre + Vector2(0, -r)]),
		PLACEHOLDER_MARK, maxf(1.0, rect.size.x * 0.012), true)

## Everything a player reads, in the card's own coordinates: it turns with the
## card, so a defence card is read by tilting your head, not by finding the parts.
func _draw_face_text(rect: Rect2) -> void:
	var font := get_theme_default_font()
	var m := _metrics(rect)
	var pad: float = m["pad"]
	var name_h: float = m["name_h"]
	var art: Rect2 = m["art"]
	var ink := Color.BLACK if frame_color(card).get_luminance() > 0.55 else Color.WHITE
	var name_size := clampi(int(minf(name_h * 0.80, rect.size.x * 0.135)), 7, 26)
	var name := str(card.get("name", "?"))
	var lines := 2 if name_h >= name_size * 2.1 else 1
	var name_width := rect.size.x - pad * 2.0 - 2.0
	if lines == 1:
		name = _fit(font, name, name_width, name_size)
	draw_multiline_string(font, Vector2(rect.position.x + pad + 1.0, rect.position.y + pad + name_size),
		name, HORIZONTAL_ALIGNMENT_LEFT, name_width, name_size, lines, ink)

	var type := int(card.get("type", 0))
	if type & DeckModel.TYPE_MONSTER:
		_draw_level(font, art, int(card.get("level", 0)), pad)

	var stats_size := clampi(int(rect.size.y * 0.10), 7, 20)
	var baseline := rect.end.y - pad * 0.5 - font.get_descent(stats_size)
	if type & DeckModel.TYPE_MONSTER:
		draw_string(font, Vector2(rect.position.x, baseline),
			"%s/%s" % [stat(card.get("atk", 0)), stat(card.get("def", 0))],
			HORIZONTAL_ALIGNMENT_RIGHT, rect.size.x - pad, stats_size, ink)
	else:
		var word := "Spell" if type & DeckModel.TYPE_SPELL else ("Trap" if type & DeckModel.TYPE_TRAP else "")
		if not word.is_empty() and rect.size.x >= 70.0:
			draw_string(font, Vector2(rect.position.x, baseline), word.to_upper(),
				HORIZONTAL_ALIGNMENT_RIGHT, rect.size.x - pad, stats_size, ink)

## Level or rank along the bottom edge of the art. Pips when they are big enough
## to count, the number itself when they are not: a row of dots that cannot be
## counted is decoration pretending to be information.
func _draw_level(font: Font, art: Rect2, level: int, pad: float) -> void:
	if level <= 0:
		return
	var star_r := clampf(art.size.y * 0.050, 1.3, 5.0)
	var star_y := art.end.y - star_r - pad * 0.4
	if level <= 10 and star_r >= STAR_MIN_RADIUS:
		var step := star_r * 2.5
		var x := art.end.x - pad * 0.4 - step * (level - 1) - star_r
		for i in level:
			var c := Vector2(x + step * i, star_y)
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(0, -star_r), c + Vector2(star_r, 0),
				c + Vector2(0, star_r), c + Vector2(-star_r, 0)]), Color(1, 0.72, 0.28))
		return
	var size := clampi(int(art.size.y * 0.14), 7, 16)
	draw_string(font, Vector2(art.position.x + pad * 0.3, art.end.y - pad * 0.5 - font.get_descent(size)),
		("Lv %d" % level) if level <= 12 else ("Rk %d" % level),
		HORIZONTAL_ALIGNMENT_LEFT, art.size.x, size, Color(1, 0.72, 0.28))

## The back of a card: its own design, in indigo and gold.
func _draw_back(rect: Rect2) -> void:
	draw_rect(rect, BACK_FILL)
	var pad := clampf(rect.size.x * 0.10, 2.0, 20.0)
	draw_rect(Rect2(rect.position + Vector2(pad, pad), rect.size - Vector2(pad, pad) * 2.0),
		BACK_PATTERN, false, maxf(1.0, rect.size.x * 0.012))
	var centre := rect.get_center()
	var r := minf(rect.size.x, rect.size.y) * 0.26
	draw_polyline(PackedVector2Array([
		centre + Vector2(0, -r), centre + Vector2(r * 0.72, 0),
		centre + Vector2(0, r), centre + Vector2(-r * 0.72, 0), centre + Vector2(0, -r)]),
		BACK_PATTERN, maxf(1.0, rect.size.x * 0.014), true)
	draw_circle(centre, r * 0.28, BACK_PATTERN)

## A name that does not fit is cut with an ellipsis rather than sliced.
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
