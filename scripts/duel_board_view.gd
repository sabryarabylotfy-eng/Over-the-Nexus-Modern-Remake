extends Control
## The duel board: card faces, zones, LP, turn and phase, drawn from the board
## state and nothing else.
##
## This is presentation on top of the prompts the seat surface already hands over.
## It reads no engine state: every card here arrived in a message this seat was
## allowed to receive, and a code of 0 means the identity was not his to see, so
## the slot is drawn as a card back.
##
## Layout is authored at 1280x720. The project stretches with canvas_items, so the
## same layout scales to 1920x1080 rather than reflowing.

const CARD_W := 92.0
const CARD_H := 128.0
const ZONE_W := 128.0
const ZONE_H := 96.0
const ZONE_GAP := 10.0
const HAND_GAP := 6.0

const COL_BACKDROP := Color(0.045, 0.055, 0.085, 1.0)
const COL_FELT := Color(0.075, 0.105, 0.125, 1.0)
const COL_ZONE := Color(0.115, 0.145, 0.17, 1.0)
const COL_ZONE_EDGE := Color(0.28, 0.33, 0.38, 1.0)
const COL_ZONE_HINT := Color(0.85, 0.72, 0.30, 1.0)
const COL_TEXT := Color(0.90, 0.92, 0.95, 1.0)
const COL_DIM := Color(0.62, 0.67, 0.72, 1.0)
const COL_LP := Color(0.25, 0.72, 0.45, 1.0)
const COL_LP_BACK := Color(0.13, 0.17, 0.20, 1.0)

var _images_dir := ""
var _names: Dictionary = {}
var _root: Control
var _opp_hand_row: HBoxContainer
var _opp_lp_fill: ColorRect
var _opp_lp_label: Label
var _you_lp_fill: ColorRect
var _you_lp_label: Label
var _opp_deck: Label
var _opp_grave: Label
var _you_deck: Label
var _you_grave: Label
var _opp_zones: Array = []
var _you_zones: Array = []
var _hand_row: HBoxContainer
var _banner: Label
var _message: Label
var _textures: Dictionary = {}

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()

## images_dir is the folder holding <code>.jpg beside the card data. An empty
## folder is fine: every card then draws its placeholder face, which is the same
## path a missing image takes.
func configure(images_dir: String, names: Dictionary) -> void:
	_images_dir = images_dir
	_names = names

func _build() -> void:
	var backdrop := ColorRect.new()
	backdrop.color = COL_BACKDROP
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)

	var felt := ColorRect.new()
	felt.color = COL_FELT
	felt.position = Vector2(24, 66)
	felt.size = Vector2(1232, 470)
	felt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(felt)

	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	# Opponent strip: LP bar, deck and grave counts, then the hand as backs.
	_opp_lp_fill = ColorRect.new()
	_opp_lp_fill.color = COL_LP
	_opp_lp_fill.position = Vector2(24, 18)
	_opp_lp_fill.size = Vector2(560, 18)
	_root.add_child(_opp_lp_fill)
	var opp_lp_back := ColorRect.new()
	opp_lp_back.color = COL_LP_BACK
	opp_lp_back.position = Vector2(24, 18)
	opp_lp_back.size = Vector2(560, 18)
	opp_lp_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(opp_lp_back)
	_opp_lp_fill.reparent(_root)
	_root.move_child(_opp_lp_fill, _root.get_child_count() - 1)
	_opp_lp_label = _label("RIVAL 8000", Vector2(24, 38), 16, COL_TEXT)
	_opp_deck = _label("DECK 0", Vector2(596, 16), 15, COL_DIM)
	_opp_grave = _label("GRAVE 0", Vector2(596, 34), 15, COL_DIM)
	_opp_hand_row = HBoxContainer.new()
	_opp_hand_row.position = Vector2(820, 8)
	_opp_hand_row.add_theme_constant_override("separation", 2)
	_root.add_child(_opp_hand_row)

	# Field: opponent's zones, the banner, then his own.
	_opp_zones = _zone_rows(76.0)
	_banner = _label("", Vector2(24, 286), 20, COL_TEXT)
	_banner.size = Vector2(1232, 26)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message = _label("", Vector2(24, 312), 15, COL_DIM)
	_message.size = Vector2(1232, 22)
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_you_zones = _zone_rows(330.0)

	# His strip: hand of faces along the bottom, LP bar and counts above it.
	_hand_row = HBoxContainer.new()
	_hand_row.position = Vector2(24, 542)
	_hand_row.add_theme_constant_override("separation", int(HAND_GAP))
	_root.add_child(_hand_row)
	_you_lp_fill = ColorRect.new()
	_you_lp_fill.color = COL_LP
	_you_lp_fill.position = Vector2(196, 692)
	_you_lp_fill.size = Vector2(400, 16)
	_root.add_child(_you_lp_fill)
	_you_lp_label = _label("YUSEI 8000", Vector2(24, 688), 16, COL_TEXT)
	_you_deck = _label("DECK 0", Vector2(620, 688), 15, COL_DIM)
	_you_grave = _label("GRAVE 0", Vector2(720, 688), 15, COL_DIM)

func _zone_rows(top: float) -> Array:
	var rows: Array = []
	for row in range(2):
		var row_box := HBoxContainer.new()
		row_box.add_theme_constant_override("separation", int(ZONE_GAP))
		var width := 5.0 * ZONE_W + 4.0 * ZONE_GAP
		row_box.position = Vector2((1280.0 - width) * 0.5, top + float(row) * (ZONE_H + 6.0))
		row_box.size = Vector2(width, ZONE_H)
		_root.add_child(row_box)
		var slots: Array = []
		for i in range(5):
			var slot := Panel.new()
			slot.custom_minimum_size = Vector2(ZONE_W, ZONE_H)
			var style := StyleBoxFlat.new()
			style.bg_color = COL_ZONE
			style.border_color = COL_ZONE_EDGE
			style.set_border_width_all(1)
			style.set_corner_radius_all(4)
			slot.add_theme_stylebox_override("panel", style)
			slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row_box.add_child(slot)
			slots.append(slot)
		rows.append(slots)
	return rows

func _label(text: String, at: Vector2, size: int, colour: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.position = at
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", colour)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(label)
	return label

func _texture_for(code: int) -> Texture2D:
	if _images_dir == "" or code <= 0:
		return null
	if _textures.has(code):
		return _textures[code]
	var path := _images_dir.path_join("%d.jpg" % code)
	var texture: Texture2D = null
	if FileAccess.file_exists(path):
		var image := Image.new()
		if image.load(path) == OK:
			texture = ImageTexture.create_from_image(image)
	_textures[code] = texture
	return texture

## One card. code 0 draws a back: that is a card this seat may not see the face
## of, and the view has no other way to know one.
func _card(code: int, width: float, height: float, back: bool = false) -> Control:
	var holder := Panel.new()
	holder.custom_minimum_size = Vector2(width, height)
	holder.size = Vector2(width, height)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.10, 0.11, 0.14, 1.0) if back else Color(0.14, 0.15, 0.19, 1.0)
	style.border_color = Color(0.35, 0.38, 0.44, 1.0)
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	holder.add_theme_stylebox_override("panel", style)
	if back or code <= 0:
		var mark := Label.new()
		mark.text = "CARD\nBACK" if back else "FACE\nDOWN"
		mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		mark.add_theme_font_size_override("font_size", max(9, int(height * 0.13)))
		mark.add_theme_color_override("font_color", COL_DIM)
		mark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(mark)
		return holder
	var texture := _texture_for(code)
	if texture != null:
		var art := TextureRect.new()
		art.texture = texture
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(art)
		return holder
	# No art for this id: a placeholder that still names the card, never an empty
	# slot. A blank slot reads as "nothing here", which is a different claim.
	var name := String(_names.get(str(code), "Card %d" % code))
	var name_label := Label.new()
	name_label.text = name
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_label.add_theme_font_size_override("font_size", max(10, int(height * 0.11)))
	name_label.add_theme_color_override("font_color", COL_TEXT)
	name_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	name_label.offset_left = 4
	name_label.offset_right = -4
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(name_label)
	return holder

## Row 0 is monsters, row 1 is spells and traps. Anything missing is an empty
## slot rather than an error: the first refresh can arrive before the duel does.
func _zone_entry(sz: Array, mz: Array, controller: int, row: int, index: int) -> Dictionary:
	var grid: Array = sz if row == 1 else mz
	if grid.size() <= controller:
		return {}
	var line: Array = grid[controller]
	if line.size() <= index:
		return {}
	return line[index]


func _fill_zone(slot: Panel, entry: Dictionary) -> void:
	for child in slot.get_children():
		slot.remove_child(child)
		child.queue_free()
	if entry.is_empty():
		return
	var code := int(entry.get("code", 0))
	var up := bool(entry.get("up", false))
	var card := _card(code, ZONE_W - 8.0, ZONE_H - 8.0, not up)
	card.position = Vector2(4, 4)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(card)

func _set_lp(fill: ColorRect, label: Label, who: String, value: int, bar_width: float) -> void:
	var ratio := clampf(float(value) / 8000.0, 0.0, 1.0)
	fill.size = Vector2(bar_width * ratio, fill.size.y)
	label.text = "%s %d" % [who, value]

## state is the board's own public state: lp, hand, zones, counts, turn, phase.
func refresh(state: Dictionary) -> void:
	var lp: Array = state.get("lp", [8000, 8000])
	_set_lp(_opp_lp_fill, _opp_lp_label, "RIVAL", int(lp[1]), 560.0)
	_set_lp(_you_lp_fill, _you_lp_label, "YUSEI", int(lp[0]), 400.0)
	_opp_deck.text = "DECK %d" % int(state.get("deck", [0, 0])[1])
	_you_deck.text = "DECK %d" % int(state.get("deck", [0, 0])[0])
	_opp_grave.text = "GRAVE %d" % int(state.get("graves", [0, 0])[1])
	_you_grave.text = "GRAVE %d" % int(state.get("graves", [0, 0])[0])

	var mz: Array = state.get("mzones", [])
	var sz: Array = state.get("szones", [])
	for row in range(2):
		for i in range(5):
			_fill_zone(_opp_zones[row][i], _zone_entry(sz, mz, 1, row, i))
			_fill_zone(_you_zones[row][i], _zone_entry(sz, mz, 0, row, i))

	var opp_hand: int = int(state.get("hand_counts", [0, 0])[1])
	for child in _opp_hand_row.get_children():
		_opp_hand_row.remove_child(child)
		child.queue_free()
	for i in range(opp_hand):
		_opp_hand_row.add_child(_card(0, 44.0, 60.0, true))

	var hand: Array = state.get("hand", [])
	for child in _hand_row.get_children():
		_hand_row.remove_child(child)
		child.queue_free()
	# The hand gets its own band and stays inside it. When the cards do not fit
	# side by side they fan, overlapping each other rather than leaving the frame.
	var count := hand.size()
	var separation := int(HAND_GAP)
	if count > 1:
		var room := 1232.0 - CARD_W
		separation = int(min(float(HAND_GAP), (room - CARD_W * float(count)) / float(count - 1)))
	_hand_row.add_theme_constant_override("separation", separation)
	var span := CARD_W * float(count) + float(separation) * float(max(0, count - 1))
	_hand_row.position.x = max(16.0, (1280.0 - span) * 0.5)
	for code in hand:
		_hand_row.add_child(_card(int(code), CARD_W, CARD_H))

	var turn := int(state.get("turn_player", 0))
	var phase := String(state.get("phase", ""))
	_banner.text = "%s - %s" % ["YOUR TURN" if turn == 0 else "RIVAL'S TURN", phase]
	_message.text = String(state.get("message", ""))
