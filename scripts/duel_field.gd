extends Control
## Duel field presentation: a tilted board with every zone. It holds no rules.
## A controller can feed it through set_state(). Without one it shows a preview
## hand dealt from the saved deck.

const FieldProjection = preload("res://scripts/ocg_field_projection.gd")

const COLUMNS := 7
## Board trapezoid in the 1280x720 base viewport.
const TOP_Y := 92.0
const BOTTOM_Y := 572.0
const TOP_HALF := 300.0
const BOTTOM_HALF := 428.0
const CENTER_X := 700.0
## Row depth boundaries: rival back row, rival monsters, middle, monsters, back row.
const ROWS := [0.0, 0.215, 0.43, 0.54, 0.765, 1.0]
const RIVAL_COLOR := Color("ff5d6c")
const PLAYER_COLOR := Color("34e0ff")

var library := LegacyDeckLibrary.new()
var deck_path := "user://decks/my_deck.json"
var state: Dictionary = {}
var _cards_layer: Control
var _preview: CardFace
var _info: Label
var _player_lp: Label
var _rival_lp: Label
var _live_duel: Object = null
var _live_viewer := 0
var _field_projection = FieldProjection.new()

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
		# Extra Monster Zones are shared physical cells; rival sequence numbers mirror.
		"player/extra_monster0": Vector2i(2, 2),
		"player/extra_monster1": Vector2i(4, 2),
		"rival/extra_monster0": Vector2i(4, 2),
		"rival/extra_monster1": Vector2i(2, 2),
		"player/pendulum0": Vector2i(1, 4),
		"player/pendulum1": Vector2i(5, 4),
		"rival/pendulum0": Vector2i(5, 0),
		"rival/pendulum1": Vector2i(1, 0),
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
	_build_ui()
	if not library.load_from_files():
		_info.text = "Card data failed to load: " + library.last_error
		return
	deal_preview()

func _exit_tree() -> void:
	QuestManager.visible = true

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("070b1a"))
	for i in 14:
		var x := i * 100.0
		draw_line(Vector2(x, 0), Vector2(CENTER_X + (x - CENTER_X) * 2.2, size.y), Color(0.2, 0.45, 0.8, 0.10), 1.0)
	var mat := PackedVector2Array([_point(-0.025, -0.02), _point(1.025, -0.02), _point(1.025, 1.02), _point(-0.025, 1.02)])
	draw_colored_polygon(mat, Color("0f1a36"))
	mat.append(mat[0])
	draw_polyline(mat, Color("ffb347"), 2.0, true)
	draw_line(_point(0.15, 0.485), _point(0.85, 0.485), Color(1, 0.7, 0.28, 0.5), 2.0, true)
	var font := get_theme_default_font()
	var cells := zone_cells()
	for key in cells:
		if key.begins_with("rival/extra_monster") or key.begins_with("rival/pendulum") or key.begins_with("player/pendulum"):
			continue
		var quad := zone_quad(cells[key])
		var color := PLAYER_COLOR if key.begins_with("player") else RIVAL_COLOR
		draw_colored_polygon(quad, Color(color, 0.07))
		var outline := quad.duplicate()
		outline.append(quad[0])
		draw_polyline(outline, Color(color, 0.65), 1.5, true)
		var zone: String = key.get_slice("/", 1)
		var caption := "M" if zone.begins_with("monster") else ("EMZ" if zone.begins_with("extra_monster") else ("P/S/T" if zone == "spell0" or zone == "spell4" else ("S/T" if zone.begins_with("spell") else zone.to_upper())))
		draw_string(font, Vector2(quad[3].x, quad[3].y - 4), caption, HORIZONTAL_ALIGNMENT_CENTER, quad[2].x - quad[3].x, 11, Color(color, 0.8))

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
	_label(Vector2(20, 16), 200, "FIELD PREVIEW\nNo duel rules run here.")
	_button(Vector2(1160, 560), "New hand", deal_preview)
	_button(Vector2(1160, 610), "Edit deck", func() -> void: get_tree().change_scene_to_file("res://scenes/deck/deck_editor.tscn"))
	_button(Vector2(1160, 660), "Back to town", func() -> void: get_tree().change_scene_to_file("res://scenes/main.tscn"))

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
	set_state({
		"player": {"lp": 4000, "hand": hand, "zones": {}, "deck": main.size() - hand.size(), "extra": model.sections["extra"].size()},
		"rival": {"lp": 4000, "hand_count": 5, "zones": {}, "deck": 35, "extra": 15},
	})
	_info.text = "Hand dealt from %s." % source

## zones: {"monster0": {"id": 1, "face_down": false, "defense": false}}
func set_state(next: Dictionary) -> void:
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
				var face := _place(cells[key], int(entry.get("id", 0)), entry.get("face_down", false), entry.get("defense", false))
				if zone == "grave" or zone == "banished":
					var pile_count := int(data.get("grave_count" if zone == "grave" else "banished_count", 0))
					if pile_count > 0:
						var tag := Label.new()
						tag.text = str(pile_count)
						tag.position = Vector2(2, 0)
						face.add_child(tag)
		for pile in ["deck", "extra"]:
			var count := int(data.get(pile, 0))
			if count > 0:
				var face := _place(cells["%s/%s" % [seat, pile]], 0, true, false)
				var tag := Label.new()
				tag.text = str(count)
				tag.position = Vector2(2, 0)
				face.add_child(tag)
	var hand: Array = state.get("player", {}).get("hand", [])
	for i in hand.size():
		_hand_card(library.get_card(int(hand[i])), false, i, hand.size(), 596.0, Vector2(80, 116))
	var rival_count := int(state.get("rival", {}).get("hand_count", 0))
	for i in rival_count:
		_hand_card({}, true, i, rival_count, 12.0, Vector2(48, 70))
	_set_lp_label(_player_lp, "YOU", state.get("player", {}))
	_set_lp_label(_rival_lp, "RIVAL", state.get("rival", {}))

## Unknown/malformed LP is not zero. Only an explicit non-negative integer is shown.
func _set_lp_label(label: Label, side: String, data: Dictionary) -> void:
	var value: Variant = data.get("lp", null)
	if typeof(value) != TYPE_INT or int(value) < 0:
		label.text = "%s  — LP" % side
		return
	label.text = "%s  %d LP" % [side, int(value)]

func _place(cell: Vector2i, id: int, face_down: bool, defense: bool) -> CardFace:
	var quad := zone_quad(cell)
	var height := (quad[3].y - quad[0].y) * 0.92
	var card_size := Vector2(height * 0.69, height)
	var face := CardFace.new(library.get_card(id), face_down, card_size)
	face.position = (quad[0] + quad[1] + quad[2] + quad[3]) / 4.0 - card_size / 2.0
	if defense:
		face.pivot_offset = card_size / 2.0
		face.rotation = PI / 2.0
	face.hovered.connect(_inspect)
	_cards_layer.add_child(face)
	return face

func _hand_card(card: Dictionary, is_hidden: bool, index: int, count: int, y: float, card_size: Vector2) -> void:
	var step := minf(card_size.x + 6.0, 620.0 / maxi(count, 1))
	var face := CardFace.new(card, is_hidden, card_size)
	face.position = Vector2(CENTER_X - (step * (count - 1) + card_size.x) / 2.0 + step * index, y)
	face.hovered.connect(_inspect)
	_cards_layer.add_child(face)

func _inspect(card: Dictionary) -> void:
	_preview.set_card(card)
	_info.text = str(card.get("name", ""))

 
## Attach a live duel already created by the game/session layer.
## The Field reads only seat-scoped snapshots; it never pumps the engine,
## answers prompts, or exposes raw OCG buffers.
func attach_live_duel(duel: Object, viewer: int = 0) -> bool:
	if viewer < 0 or viewer > 1:
		_info.text = "Invalid field viewer seat."
		return false
	if duel == null or not duel.has_method("seat_query_location"):
		_info.text = "A live seat-scoped OCGDuel is required."
		return false
	_live_duel = duel
	_live_viewer = viewer
	return refresh_live_duel()

## Call after the duel/session layer receives an engine update or accepted
## player action. No background polling is performed by the presentation layer.
func refresh_live_duel() -> bool:
	if _live_duel == null:
		_info.text = "No live duel is attached."
		return false
	var result: Dictionary = _field_projection.snapshot(_live_duel, _live_viewer)
	if not bool(result.get("ok", false)):
		_info.text = "Live field update failed: " + str(result.get("error", "unknown error"))
		# Clear the board rather than leaving the last good frame on screen.
		# A stale board shown as current is worse than an empty one.
		set_state({})
		return false
	set_state(result.get("state", {}))
	_info.text = "Live OCG field — viewer seat %d." % _live_viewer
	return true

func detach_live_duel() -> void:
	_live_duel = null
	_info.text = "Live duel detached."

func _lp_text(label: String, value: int) -> String:
	return "%s  — LP" % label if value < 0 else "%s  %d LP" % [label, value]
