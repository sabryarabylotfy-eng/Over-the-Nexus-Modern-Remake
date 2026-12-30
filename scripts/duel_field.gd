extends Control
## Duel field presentation: a tilted board with every zone. It holds no rules.
## A controller can feed it through set_state(). Without one it shows a preview
## hand dealt from the saved deck.
##
## No phase strip is drawn, and it is not an oversight. set_state() carries
## player and rival, each with hand, zones, deck and extra counts, and nothing
## else: there is no current phase in the data the field is given. A strip drawn
## now would have to assume one. It waits on the engine putting the current phase
## into the state; until then a strip would be a lie about the turn.

## Where the places to duel live. Each arena is a folder with an arena.json and
## an optional plate image; the folder is the registration, so adding a third
## arena is dropping a folder in, not editing this file.
const ARENA_FOLDER := "res://assets/arenas"
const DEFAULT_ARENA := "stadium"
## Where the mats live, same rule as the arenas: a folder with a mat.json is a
## mat, and a mat changes the board's looks but never its geometry.
const MAT_FOLDER := "res://assets/mats"
const DEFAULT_MAT := "tagforce"

const COLUMNS := 7
## Board trapezoid in the 1280x720 base viewport.
const TOP_Y := 92.0
const BOTTOM_Y := 572.0
const TOP_HALF := 300.0
const BOTTOM_HALF := 428.0
const CENTER_X := 700.0
## Row depth boundaries: rival back row, rival monsters, middle, monsters, back row.
const ROWS := [0.0, 0.215, 0.43, 0.54, 0.765, 1.0]
## A card on the board lies on the tilted plane: its own two axes follow the
## zone's edges, so the board's perspective carries through to the card. It keeps
## one size and its natural aspect; only the edge directions come from the quad.
const CARD_ASPECT := 0.693
## The board's colours come from the mat (scripts/duel_mat.gd); what stays here is
## the geometry, because the effects and the cards are anchored to it.
const ZONE_CARD_HEIGHT := 84.0
const ZONE_CARD_FIT := 0.9
## How far a zone card leans onto the slab. 1 = drawn inside its zone's
## parallelogram, 0 = square on the screen.
const CARD_TILT := 1.0
## Maps a Control's rectangle onto a parallelogram, so a card can lie on the
## tilted slab. Control has no shear of its own; this is the only place it can
## happen without replacing how a card is drawn.
const CARD_SHEAR_SHADER := """
shader_type canvas_item;
uniform vec2 c0 = vec2(0.0, 0.0);
uniform vec2 c1 = vec2(1.0, 0.0);
uniform vec2 c2 = vec2(1.0, 1.0);
uniform vec2 c3 = vec2(0.0, 1.0);
uniform vec2 origin = vec2(0.0, 0.0);
uniform vec2 card = vec2(1.0, 1.0);
void vertex() {
	vec2 t = VERTEX / card;
	vec2 top = mix(c0, c1, t.x);
	vec2 bottom = mix(c3, c2, t.x);
	VERTEX = mix(top, bottom, t.y) - origin;
}
"""
static var _shear_shader: Shader
const HAND_CARD_SIZE := Vector2(78, 113)
## The hand never touches the board: this much clear space sits above it.
const HAND_GAP_ABOVE := 14.0
const HAND_MARGIN_BOTTOM := 16.0
## The hand row never grows wider than this, whatever the count.
const HAND_ROW_WIDTH := 620.0
## The rival's hidden hand sits right of the status line, clear of it.
const RIVAL_HAND_X := 968.0
const RIVAL_COLOR := Color("ff5d6c")
const PLAYER_COLOR := Color("34e0ff")

var library := LegacyDeckLibrary.new()
var deck_path := "user://decks/my_deck.json"
var state: Dictionary = {}
var _cards_layer: Control
var _preview: CardFace
var _info: Label
var _arenas: Dictionary = {}
var arena: Arena = null
var _mats: Dictionary = {}
var mat: DuelMat = DuelMat.fallback()
var _player_lp: Label
var _rival_lp: Label
var _title: Label
var _status: Label
var _effects: DuelEffects
var _dealing := false

## Zone names: monster0..4, spell0..4, field, grave, banished, deck, extra.
static func zone_cells() -> Dictionary:
	var cells: Dictionary = {}
	for i in 5:
		cells["player/monster%d" % i] = Vector2i(i + 1, 3)
		cells["player/spell%d" % i] = Vector2i(i + 1, 4)
		cells["rival/monster%d" % i] = Vector2i(5 - i, 1)
		cells["rival/spell%d" % i] = Vector2i(5 - i, 0)
	cells.merge({
		"player/field": Vector2i(0, 3), "player/extra": Vector2i(0, 4),
		"player/grave": Vector2i(6, 3), "player/deck": Vector2i(6, 4),
		"player/banished": Vector2i(6, 2),
		"rival/field": Vector2i(6, 1), "rival/extra": Vector2i(6, 0),
		"rival/grave": Vector2i(0, 1), "rival/deck": Vector2i(0, 0),
		"rival/banished": Vector2i(0, 2),
	})
	return cells

static func _point(u: float, v: float) -> Vector2:
	var half := lerpf(TOP_HALF, BOTTOM_HALF, v)
	return Vector2(CENTER_X + (u * 2.0 - 1.0) * half, lerpf(TOP_Y, BOTTOM_Y, v))

static func zone_quad(cell: Vector2i) -> PackedVector2Array:
	var u0 := float(cell.x) / COLUMNS + 0.008
	var u1 := float(cell.x + 1) / COLUMNS - 0.008
	var v0: float = ROWS[cell.y] + 0.012
	var v1: float = ROWS[cell.y + 1] - 0.012
	return PackedVector2Array([_point(u0, v0), _point(u1, v0), _point(u1, v1), _point(u0, v1)])

func _ready() -> void:
	QuestManager.visible = false
	_arenas = Arena.load_all(ARENA_FOLDER)
	set_arena(DEFAULT_ARENA)
	_mats = DuelMat.load_all(MAT_FOLDER)
	set_mat(DEFAULT_MAT)
	_build_ui()
	if not library.load_from_files():
		_info.text = "Card data failed to load: " + library.last_error
		return
	deal_preview()

func _exit_tree() -> void:
	QuestManager.visible = true

## The arenas this build found, in no particular order, so a menu can offer them.
func arena_ids() -> Array:
	return _arenas.keys()

## The mats this build found, so a menu can offer them.
func mat_ids() -> Array:
	return _mats.keys()

## Play on another mat. Unknown names are ignored rather than leaving a blank board.
func set_mat(id: String) -> void:
	if not _mats.has(id):
		return
	mat = _mats[id]
	queue_redraw()

## Stand the board in another place. Unknown names are ignored rather than
## clearing the board's floor.
func set_arena(id: String) -> void:
	if not _arenas.has(id):
		return
	arena = _arenas[id]
	queue_redraw()

func _draw() -> void:
	_draw_arena()
	for i in 14:
		var x := i * 100.0
		var ray := 0.10 if arena == null else arena.ray_alpha
		if ray <= 0.0:
			break
		draw_line(Vector2(x, 0), Vector2(CENTER_X + (x - CENTER_X) * 2.2, size.y), Color(0.2, 0.45, 0.8, ray), 1.0)
	var slab := PackedVector2Array([_point(-0.025, -0.02), _point(1.025, -0.02), _point(1.025, 1.02), _point(-0.025, 1.02)])
	draw_colored_polygon(slab, mat.surface)
	# One slab, one frame: a bright edge, then a hairline just inside it. Tag Force
	# reads as an object because the board has an edge, not because it has a glow.
	slab.append(slab[0])
	draw_polyline(slab, mat.surface_edge, 3.0, true)
	var inner_edge := PackedVector2Array([_point(0.0, 0.012), _point(1.0, 0.012), _point(1.0, 0.988), _point(0.0, 0.988)])
	inner_edge.append(inner_edge[0])
	draw_polyline(inner_edge, mat.surface_inner, 1.0, true)
	draw_line(_point(0.03, 0.485), _point(0.97, 0.485), Color(0.62, 0.91, 0.96, 0.22), 1.0, true)
	var cells := zone_cells()
	for key in cells:
		var quad := zone_quad(cells[key])
		var color := PLAYER_COLOR if key.begins_with("player") else RIVAL_COLOR
		# Inset, not floating: the fill is the mat's own colour lifted a shade, and
		# the frame is drawn on the quad itself.
		draw_colored_polygon(quad, mat.zone_fill)
		var outline := quad.duplicate()
		outline.append(quad[0])
		draw_polyline(outline, Color(color, mat.zone_outline_alpha), 2.0, true)
		var lip := _inset(quad, 0.10)
		lip.append(lip[0])
		draw_polyline(lip, mat.zone_inner, 1.0, true)
		# Monster and spell/trap rows carry no mark at all: a player reads those
		# from the card in them, and the owner asked for the letters gone. Only the
		# five slots that are not card positions keep a glyph, and that is a
		# separate drawing path on purpose, so removing the letters could not take
		# the corner marks with them.
		var zone: String = key.get_slice("/", 1)
		if not (zone.begins_with("monster") or zone.begins_with("spell")):
			_draw_zone_glyph(zone, quad, Color(color, mat.glyph_alpha))

## A quad pulled in toward its own centre, so a second line can be drawn inside
## the first without moving the frame the effects anchor to.
static func _inset(quad: PackedVector2Array, amount: float) -> PackedVector2Array:
	var centre := _quad_centre(quad)
	return PackedVector2Array([
		quad[0].lerp(centre, amount), quad[1].lerp(centre, amount),
		quad[2].lerp(centre, amount), quad[3].lerp(centre, amount)])

static func _quad_centre(quad: PackedVector2Array) -> Vector2:
	return (quad[0] + quad[1] + quad[2] + quad[3]) / 4.0

## Field, extra, grave, deck and banished get a mark instead of a word: a thick
## single-colour glyph, the way the games mark those four slots.
## The place the board stands in: the arena's own plate, its horizon kept where
## the arena says it is, then its tint pushed over the top so the board stays the
## brightest thing on screen. With no plate, the arena's sky colour alone.
func _draw_arena() -> void:
	var sky := Color("070b1a")
	if arena != null:
		sky = arena.sky
	draw_rect(Rect2(Vector2.ZERO, size), sky)
	if arena == null or arena.plate == null:
		return
	var plate_size := Vector2(arena.plate.get_width(), arena.plate.get_height())
	var cover: float = maxf(size.x / plate_size.x, size.y / plate_size.y)
	var drawn := plate_size * cover
	var at := Vector2((size.x - drawn.x) * 0.5, size.y * arena.horizon - drawn.y * arena.horizon)
	draw_texture_rect(arena.plate, Rect2(at, drawn), false)
	if arena.tint.a > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), arena.tint)

func _draw_zone_glyph(zone: String, quad: PackedVector2Array, color: Color) -> void:
	var centre := _quad_centre(quad)
	var r: float = minf(quad[1].x - quad[0].x, quad[3].y - quad[0].y) * 0.24
	match zone:
		"field":
			var d := PackedVector2Array([centre + Vector2(0, -r), centre + Vector2(r, 0), centre + Vector2(0, r), centre + Vector2(-r, 0), centre + Vector2(0, -r)])
			draw_polyline(d, color, 2.0, true)
		"extra":
			draw_rect(Rect2(centre - Vector2(r, r), Vector2(r, r) * 2.0), color, false, 2.0)
			draw_line(centre + Vector2(-r, -r), centre + Vector2(r, r), color, 2.0, true)
			draw_line(centre + Vector2(-r, r), centre + Vector2(r, -r), color, 2.0, true)
		"grave", "deck":
			for i in 3:
				var rr := r * (1.0 - 0.30 * i)
				draw_arc(centre, rr, deg_to_rad(-40.0 + 120.0 * i), deg_to_rad(210.0 + 120.0 * i), 12, color, 2.0, true)
		"banished":
			var h := PackedVector2Array([
				centre + Vector2(-r, -r), centre + Vector2(r, -r), centre + Vector2(r * 0.18, 0),
				centre + Vector2(r, r), centre + Vector2(-r, r), centre + Vector2(-r * 0.18, 0),
				centre + Vector2(-r, -r)])
			draw_polyline(h, color, 2.0, true)

func _build_ui() -> void:
	_cards_layer = Control.new()
	_cards_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cards_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_cards_layer)
	_preview = CardFace.new({}, false, Vector2(190, 276))
	_preview.position = Vector2(20, 90)
	add_child(_preview)
	_info = _label(Vector2(20, 376), 190, "Hover a card to inspect it.")
	_rival_lp = _label(Vector2(230, 16), 200, "")
	_rival_lp.add_theme_color_override("font_color", RIVAL_COLOR)
	_player_lp = _label(Vector2(20, 660), 200, "")
	_player_lp.add_theme_color_override("font_color", PLAYER_COLOR)
	_title = _label(Vector2(20, 16), 220, "FIELD PREVIEW\nNo duel rules run here.")
	_status = _label(Vector2(250, 44), 540, "")
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_font_size_override("font_size", 15)
	# Clear of the board's border: the widest point of the frame is the bottom
	# right corner, so the column sits above it and to its right.
	_button(Vector2(1164, 196), "New hand", deal_preview)
	_button(Vector2(1164, 248), "Edit deck", func() -> void: get_tree().change_scene_to_file("res://scenes/deck/deck_editor.tscn"))
	_button(Vector2(1164, 300), "Back to town", func() -> void: get_tree().change_scene_to_file("res://scenes/main.tscn"))
	# The effects layer draws over the cards and takes no input, so it goes last.
	_effects = DuelEffects.new()
	_effects.field = self
	add_child(_effects)

## What the seat layer is asking or refusing, drawn where a player will see it.
## The board itself never invents a message: the text comes from the seat source.
func set_status(text: String, tone := "info") -> void:
	if _status == null:
		return
	_status.text = text
	var colour := Color(1, 1, 1, 0.72)
	if tone == "alert":
		colour = Color("ffb454")
	elif tone == "error":
		colour = Color("ff6b6b")
	elif tone == "ok":
		colour = Color("7fe08a")
	_status.add_theme_color_override("font_color", colour)

## The left column's hint line, for a caller that has something truer to say
## than the preview's own text.
func set_info(text: String) -> void:
	if _info != null:
		_info.text = text

## The board's own heading: preview, or a real duel and the seat it belongs to.
func set_title(text: String) -> void:
	if _title != null:
		_title.text = text

func _label(at: Vector2, width: float, text: String) -> Label:
	var label := Label.new()
	label.position = at
	label.size.x = width
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.text = text
	add_child(label)
	return label

func _button(at: Vector2, text: String, action: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.position = at
	button.size = Vector2(110, 40)
	button.pressed.connect(action)
	add_child(button)

## Deals five cards from the saved deck, or from the first legacy deck.
func deal_preview() -> void:
	var model := DeckModel.new()
	var source := "your saved deck"
	var saved_error := model.load_from(deck_path)
	# The board preview always shows a five-card hand. A saved draft with fewer
	# than five Main Deck cards is not a playable draw pile, so preview the first
	# legacy deck instead of presenting an impossible short hand as a real deal.
	if saved_error != OK or model.sections["main"].size() < 5:
		var names := library.deck_names()
		if names.is_empty():
			_info.text = "No deck with at least five Main Deck cards is available for preview."
			return
		source = "legacy deck " + names[0]
		model.load_deck(library.get_deck(names[0]))
	var main: Array = model.sections["main"].duplicate()
	main.shuffle()
	var hand: Array = main.slice(0, 5)
	# Dealing a new hand clears the board without being a duel event: no card on
	# it was destroyed, so the effects layer stays quiet for this one state.
	_dealing = true
	set_state({
		"player": {"lp": 4000, "hand": hand, "zones": {}, "deck": main.size() - hand.size(), "extra": model.sections["extra"].size()},
		"rival": {"lp": 4000, "hand_count": 5, "zones": {}, "deck": 35, "extra": 15},
	})
	_dealing = false
	_info.text = "Hand dealt from %s." % source

## zones: {"monster0": {"id": 1, "face_down": false, "defense": false}}
func set_state(next: Dictionary) -> void:
	# The state that was on screen until now: the effects layer reads what
	# changed between the two and plays it.
	var previous := state
	state = next.duplicate(true)
	for child in _cards_layer.get_children():
		_cards_layer.remove_child(child)
		child.queue_free()
	var cells := zone_cells()
	for seat in ["player", "rival"]:
		var data: Dictionary = state.get(seat, {})
		var zones: Dictionary = data.get("zones", {})
		for zone in zones:
			var key := "%s/%s" % [seat, zone]
			if cells.has(key):
				var entry: Dictionary = zones[zone]
				_place(cells[key], int(entry.get("id", 0)), entry.get("face_down", false), entry.get("defense", false), seat == "rival")
		for pile in ["deck", "extra"]:
			var count := int(data.get(pile, 0))
			if count > 0:
				var face := _place(cells["%s/%s" % [seat, pile]], 0, true, false, seat == "rival")
				var tag := Label.new()
				tag.text = str(count)
				tag.position = Vector2(2, 0)
				if seat == "rival":
					# The count belongs to the rival's pile, so it turns with that
					# card rather than floating upright on an upside-down card.
					tag.pivot_offset = tag.get_minimum_size() / 2.0
					tag.rotation = PI
				face.add_child(tag)
	var hand: Array = state.get("player", {}).get("hand", [])
	# A hand can legally hold a dozen cards, so the row shrinks to fit rather than
	# overlapping itself: the cards keep their aspect and stay whole, and the row
	# stays clear of the bottom edge at every count.
	var hand_size := HAND_CARD_SIZE
	var needed := hand.size() * (hand_size.x + 6.0)
	if needed > HAND_ROW_WIDTH and hand.size() > 0:
		var scale := HAND_ROW_WIDTH / needed
		hand_size = Vector2(floorf(hand_size.x * scale), floorf(hand_size.y * scale))
	# Lift the row clear of the board's bottom edge, and keep it clear of the
	# viewport's bottom at the same time: whichever bound is tighter wins.
	var hand_y := minf(size.y - hand_size.y - HAND_MARGIN_BOTTOM, BOTTOM_Y + HAND_GAP_ABOVE)
	for i in hand.size():
		_hand_card(library.get_card(int(hand[i])), false, i, hand.size(), hand_y, hand_size)
	var rival_count := int(state.get("rival", {}).get("hand_count", 0))
	for i in rival_count:
		_hand_card({}, true, i, rival_count, 10.0, Vector2(46, 66), RIVAL_HAND_X, true)
	_player_lp.text = "YOU  %d LP" % int(state.get("player", {}).get("lp", 0))
	_rival_lp.text = "RIVAL  %d LP" % int(state.get("rival", {}).get("lp", 0))
	if _effects != null:
		_effects.observe(previous, state, _dealing)

## A state dictionary cannot say that a monster swung, so the layer that answers
## the attack option says it here: the bolt flies from that zone to the other
## seat's side of the board.
func announce_attack(zone: String, attacker_seat := 0) -> void:
	if _effects != null:
		_effects.attack(zone, attacker_seat)

static func _shear_material(corners: Array, origin: Vector2, card: Vector2) -> ShaderMaterial:
	if _shear_shader == null:
		_shear_shader = Shader.new()
		_shear_shader.code = CARD_SHEAR_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = _shear_shader
	mat.set_shader_parameter("c0", corners[0])
	mat.set_shader_parameter("c1", corners[1])
	mat.set_shader_parameter("c2", corners[2])
	mat.set_shader_parameter("c3", corners[3])
	mat.set_shader_parameter("origin", origin)
	mat.set_shader_parameter("card", card)
	return mat

## A point inside a zone quad by its own relative position, so a card can be
## placed in a patch of the zone and inherit the zone's own edges.
static func _quad_point(quad: PackedVector2Array, u: float, v: float) -> Vector2:
	return quad[0].lerp(quad[1], u).lerp(quad[3].lerp(quad[2], u), v)

func _place(cell: Vector2i, id: int, face_down: bool, defense: bool, rival := false) -> CardFace:
	var quad := zone_quad(cell)
	var zone_width := ((quad[1] - quad[0]).length() + (quad[2] - quad[3]).length()) * 0.5
	var zone_height := ((quad[3] - quad[0]).length() + (quad[2] - quad[1]).length()) * 0.5
	# A card keeps its own aspect, and a zone is wider than a card, so the card
	# takes an even share of the zone's width and height rather than an even
	# number of pixels. The gap to the frame is then the same on all four sides
	# in the zone's own terms, which is what makes it sit in the slot instead of
	# drifting toward one edge.
	var card_size: Vector2
	if defense:
		# Turned: its long side runs across the zone, its short side into it.
		var turned := minf(zone_width * ZONE_CARD_FIT, zone_height * ZONE_CARD_FIT / CARD_ASPECT)
		card_size = Vector2(turned * CARD_ASPECT, turned)
	else:
		var upright := minf(zone_height * ZONE_CARD_FIT, zone_width * ZONE_CARD_FIT / CARD_ASPECT)
		card_size = Vector2(upright * CARD_ASPECT, upright)
	var face := CardFace.new(library.get_card(id), face_down, card_size)
	# The card lies on the slab: its rectangle is mapped onto a patch of the zone
	# quad, sampled at the same relative position, so the card's edges converge
	# with the zone's and its corners sit the same distance from the frame on all
	# four sides. A Control cannot be sheared, so the mapping happens in the
	# vertex shader; nothing about how a card is drawn changes.
	var fu: float = card_size.y / zone_width if defense else card_size.x / zone_width
	var fv: float = card_size.x / zone_height if defense else card_size.y / zone_height
	fu = clampf(fu, 0.05, 0.94)
	fv = clampf(fv, 0.05, 0.94)
	var u0 := 0.5 - fu * 0.5
	var u1 := 0.5 + fu * 0.5
	var v0 := 0.5 - fv * 0.5
	var v1 := 0.5 + fv * 0.5
	var corners: Array = []
	if defense:
		# Local x runs into the zone, local y runs across it.
		corners = [_quad_point(quad, u0, v0), _quad_point(quad, u0, v1),
			_quad_point(quad, u1, v1), _quad_point(quad, u1, v0)]
	else:
		corners = [_quad_point(quad, u0, v0), _quad_point(quad, u1, v0),
			_quad_point(quad, u1, v1), _quad_point(quad, u0, v1)]
	# The rival's cards face the rival, the way they do on a table: the same patch
	# of the same zone, with the card's own corners swapped end for end, so the
	# whole card turns - art, name, numbers - and the player reads it upside down.
	if rival:
		corners = [corners[2], corners[3], corners[0], corners[1]]
	# CARD_TILT = 0 pulls those four corners back to a rectangle at the same
	# centre, which lays the card square on the screen again.
	var centre := _quad_centre(quad)
	var half := card_size * 0.5
	var flat := [centre + Vector2(-half.x, -half.y), centre + Vector2(half.x, -half.y),
		centre + half, centre + Vector2(-half.x, half.y)]
	for i in 4:
		corners[i] = (corners[i] as Vector2).lerp(flat[i], 1.0 - CARD_TILT)
	# Known and accepted: the mouse target is the bounding box of that patch, so
	# in the corner zones the pick area leans a little off the drawn card. It
	# still hits; hand-rolling quad hit-testing would buy accuracy nobody feels.
	var box_min: Vector2 = corners[0]
	var box_max: Vector2 = corners[0]
	for c in corners:
		box_min = box_min.min(c)
		box_max = box_max.max(c)
	var origin := box_min.round()
	face.size = card_size
	face.pivot_offset = Vector2.ZERO
	face.rotation = 0.0
	face.position = origin
	face.material = _shear_material(corners, origin, card_size)
	face.hovered.connect(_inspect)
	_cards_layer.add_child(face)
	return face

func _hand_card(card: Dictionary, is_hidden: bool, index: int, count: int, y: float, card_size: Vector2, centre_x := CENTER_X, turned := false) -> void:
	var step := minf(card_size.x + 6.0, 620.0 / maxi(count, 1))
	var face := CardFace.new(card, is_hidden, card_size)
	face.position = Vector2(centre_x - (step * (count - 1) + card_size.x) / 2.0 + step * index, y).round()
	if turned:
		# A rival's hand faces the rival, so the player reads it upside down.
		face.pivot_offset = card_size / 2.0
		face.rotation = PI
	face.hovered.connect(_inspect)
	_cards_layer.add_child(face)

func _inspect(card: Dictionary) -> void:
	_preview.set_card(card)
	_info.text = str(card.get("name", ""))
