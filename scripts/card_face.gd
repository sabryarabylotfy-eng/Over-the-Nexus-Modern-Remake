class_name CardFace
extends Control
## A card drawn in code. Shows a local image if the player imported one.

signal picked(card: Dictionary)
signal alternate(card: Dictionary)
signal hovered(card: Dictionary)

## Where card art is looked for, in order. res:// only exists in the editor and
## inside the exported pack, and the art is Konami's so we do not ship it; a build
## therefore reads it from a folder the player filled: user://cardart/ first, then
## a cardart/ folder beside the executable. The res:// path stays last so the
## editor and any pack that does carry art keep working.
const ART_DIRS := ["user://cardart/", "res://assets/local_legacy/cards/"]
static var _textures: Dictionary = {}

var card: Dictionary = {}
var face_down := false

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

## The path of a card's picture, or "" when there is none. Everything here is a
## plain filesystem path because a file the player put on their machine is not a
## res:// resource and cannot be loaded as one.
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

static func _texture(id: int) -> Texture2D:
	if not _textures.has(id):
		var path := art_path(id)
		var image: Image = Image.load_from_file(path) if not path.is_empty() else null
		_textures[id] = ImageTexture.create_from_image(image) if image != null else null
	return _textures[id]

func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	if face_down:
		draw_rect(rect, Color("101a33"))
		draw_rect(rect.grow(-3), Color("34e0ff"), false, 1.5)
		var c := size / 2
		var r := size.x * 0.28
		draw_polyline(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0), c + Vector2(0, -r)]), Color("ffb347"), 2.0)
		return
	if card.is_empty():
		return
	var texture := _texture(int(card.get("id", 0)))
	if texture != null:
		draw_texture_rect(texture, rect, false)
		return
	var frame := frame_color(card)
	var ink := Color.BLACK if frame.get_luminance() > 0.5 else Color.WHITE
	draw_rect(rect, frame)
	draw_rect(rect, Color(0, 0, 0, 0.8), false, 1.0)
	draw_rect(Rect2(size.x * 0.08, size.y * 0.34, size.x * 0.84, size.y * 0.42), Color(0, 0, 0, 0.28))
	var font := get_theme_default_font()
	var small := maxi(8, int(size.x / 7.5))
	draw_multiline_string(font, Vector2(4, small + 3), str(card.get("name", "?")), HORIZONTAL_ALIGNMENT_LEFT, size.x - 8, small, 3, ink)
	if int(card.get("type", 0)) & DeckModel.TYPE_MONSTER:
		draw_string(font, Vector2(3, size.y - 5), "%s/%s" % [stat(card.get("atk", 0)), stat(card.get("def", 0))], HORIZONTAL_ALIGNMENT_CENTER, size.x - 6, small, ink)

## The card database stores "?" as a negative number.
static func stat(value: Variant) -> String:
	return "?" if int(value) < 0 else str(int(value))
