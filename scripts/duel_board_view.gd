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
const ZONE_H := 88.0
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
var _hand_codes: Array = []
var _on_choose: Callable
var _action_row: HBoxContainer
var _action_signature := ""
var _targets: Array = []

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
	felt.size = Vector2(1232, 472)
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
	_opp_zones = _zone_rows(74.0)
	_banner = _label("", Vector2(24, 262), 20, COL_TEXT)
	_banner.size = Vector2(1232, 26)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_action_row = HBoxContainer.new()
	_action_row.position = Vector2(24, 310)
	_action_row.add_theme_constant_override("separation", 10)
	_action_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_action_row.size = Vector2(1232, 0)
	_root.add_child(_action_row)
	_message = _label("", Vector2(24, 288), 15, COL_DIM)
	_message.size = Vector2(1232, 22)
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_you_zones = _zone_rows(350.0)

	# His strip: hand of faces along the bottom, LP bar and counts above it.
	_hand_row = HBoxContainer.new()
	_hand_row.position = Vector2(24, 544)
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
	holder.set_meta("face_code", 0 if (back or code <= 0) else code)
	if back or code <= 0:
		# A narrow back has no room for words: it stays a plain card back rather
		# than printing two clipped letters.
		if width < 56.0:
			return holder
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


var _opp_hidden: Array = []
var _you_zone_entries: Array = []
## How many position prompts were answered by the card itself rather than a strip.
var position_on_card_count := 0
## The monster a position prompt lights, so the highlight can be taken back down.
var _position_slot: Control = null
## Bumped for every new prompt, so a click handler from an older prompt is dead.
var _prompt_generation := 0

func _fill_zone(slot: Panel, entry: Dictionary) -> void:
	for child in slot.get_children():
		slot.remove_child(child)
		child.queue_free()
	if entry.is_empty():
		return
	var code := int(entry.get("code", 0))
	var up := bool(entry.get("up", false))
	# A deliberate, env-gated leak used only by the detector's red proof: draw a
	# face for an entry the state says is face down.
	var force_face := OS.get_environment("OTN_BOARD_SHOW_HIDDEN") == "1"
	var card := _card(code, ZONE_W - 8.0, ZONE_H - 8.0, not up and not force_face)
	card.position = Vector2(4, 4)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(card)

func _set_lp(fill: ColorRect, label: Label, who: String, value: int, bar_width: float) -> void:
	var ratio := clampf(float(value) / 8000.0, 0.0, 1.0)
	fill.size = Vector2(bar_width * ratio, fill.size.y)
	label.text = "%s %d" % [who, value]

## Every card identity the board is currently showing as a face. The detector
## reads this, not the data behind it: what matters is what a person can see.
func face_codes_on_screen() -> Array:
	var codes: Array = []
	for node in find_children("*", "", true, false):
		if node.has_meta("face_code") and int(node.get_meta("face_code")) > 0:
			codes.append(int(node.get_meta("face_code")))
	return codes

## Every string the board is currently showing. A name on screen is as much a
## leak as a picture of the card.
func texts_on_screen() -> Array:
	var texts: Array = []
	for node in find_children("*", "", true, false):
		if node is Label and String(node.text) != "":
			texts.append(String(node.text))
	return texts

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
	_you_zone_entries = []
	for i in range(5):
		_you_zone_entries.append(_zone_entry(sz, mz, 0, 0, i))
	_opp_hidden = [[], []]
	for row in range(2):
		var line: Array = []
		for i in range(5):
			var entry := _zone_entry(sz, mz, 1, row, i)
			line.append(not entry.is_empty() and not bool(entry.get("up", false)))
		_opp_hidden[row] = line
	for row in range(2):
		for i in range(5):
			_fill_zone(_opp_zones[row][i], _zone_entry(sz, mz, 1, row, i))
			_fill_zone(_you_zones[row][i], _zone_entry(sz, mz, 0, row, i))

	var opp_hand: int = int(state.get("hand_counts", [0, 0])[1])
	for child in _opp_hand_row.get_children():
		_opp_hand_row.remove_child(child)
		child.queue_free()
	# The rival's hand backs fan inside the top strip the same way his own hand
	# fans along the bottom: eleven backs used to run off the right edge.
	var back_w := 44.0
	var opp_sep := 2
	if opp_hand > 1:
		opp_sep = int(min(2.0, (440.0 - back_w * float(opp_hand)) / float(opp_hand - 1)))
	_opp_hand_row.add_theme_constant_override("separation", opp_sep)
	var opp_span := back_w * float(opp_hand) + float(opp_sep) * float(max(0, opp_hand - 1))
	_opp_hand_row.position.x = max(700.0, 1256.0 - opp_span)
	for i in range(opp_hand):
		_opp_hand_row.add_child(_card(0, back_w, 60.0, true))

	var hand: Array = state.get("hand", [])
	_hand_codes = hand.duplicate()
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

	if _targets.is_empty():
		for child in _hand_row.get_children():
			child.modulate = Color(1, 1, 1, 1)
		for rows in [_you_zones, _opp_zones]:
			for row in rows:
				for slot in row:
					slot.modulate = Color(1, 1, 1, 1)

	var turn := int(state.get("turn_player", 0))
	var phase := String(state.get("phase", ""))
	_banner.text = "%s - %s" % ["YOUR TURN" if turn == 0 else "RIVAL'S TURN", phase]
	_message.text = String(state.get("message", ""))

## The clickable set comes from what the core asked about, not from the layout:
## an entry that names a card in his hand makes that card clickable, an entry that
## names a zone lights that zone, and anything else becomes a button in the strip
## under the banner. Nothing else on the board accepts a click, so a wrong click
## has nowhere to land rather than being rejected after the fact.
func set_options(entries: Array, on_choose: Callable, prompt_kind: String = "", focus_code: int = 0) -> void:
	_on_choose = on_choose
	var signature := "%s|%d|" % [prompt_kind, focus_code]
	for entry in entries:
		signature += "%s|%s;" % [str(entry.get("id", "")), str(entry.get("label", ""))]
	if signature == _action_signature:
		return
	_action_signature = signature
	_prompt_generation += 1
	_clear_targets()
	if prompt_kind == "position" and focus_code > 0 and _mark_position(focus_code, entries):
		_dim_everything_else()
		return
	var actions: Array = []
	for entry in entries:
		var location := int(entry.get("location", -1))
		var sequence := int(entry.get("sequence", -1))
		var controller := int(entry.get("controller", -1))
		var code := int(entry.get("code", 0))
		var matched := false
		if location == 0x02 and code > 0:
			matched = _mark_hand(code, str(entry.get("id", "")))
		elif (location == 0x04 or location == 0x08) and sequence >= 0 and sequence < 5:
			matched = _mark_zone(controller, location, sequence, str(entry.get("id", "")))
		if not matched:
			actions.append(entry)
	_build_actions(actions)
	_dim_everything_else()

## The clickable set has to be obvious, not merely correct. Everything that is
## not a target fades, so what the core asked about is the only thing that looks
## alive on the board.
func _dim_everything_else() -> void:
	var targets: Array = []
	for target in _targets:
		targets.append(target["node"])
	for child in _hand_row.get_children():
		child.modulate = Color(1, 1, 1, 1) if targets.has(child) else Color(1, 1, 1, 0.32)
	for rows in [_you_zones, _opp_zones]:
		for row in rows:
			for slot in row:
				slot.modulate = Color(1, 1, 1, 1) if targets.has(slot) else Color(1, 1, 1, 0.32)

func _clear_targets() -> void:
	for target in _targets:
		var node: Control = target["node"]
		if not is_instance_valid(node):
			continue
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if node is Panel:
			var style := StyleBoxFlat.new()
			style.bg_color = COL_ZONE
			style.border_color = COL_ZONE_EDGE
			style.set_border_width_all(1)
			style.set_corner_radius_all(4)
			node.add_theme_stylebox_override("panel", style)
	_targets.clear()
	if _position_slot != null and is_instance_valid(_position_slot):
		_reset_slot(_position_slot)
	_position_slot = null
	for child in _action_row.get_children():
		_action_row.remove_child(child)
		child.queue_free()

func _reset_slot(node: Control) -> void:
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# A cleared target must also stop answering: the click handler outlives the
	# prompt it was made for, and a stale one answers the next prompt with the
	# last prompt's option id.
	if node is Panel:
		var style := StyleBoxFlat.new()
		style.bg_color = COL_ZONE
		style.border_color = COL_ZONE_EDGE
		style.set_border_width_all(1)
		style.set_corner_radius_all(4)
		node.add_theme_stylebox_override("panel", style)

func _hint_style(node: Control) -> void:
	if node is Panel:
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.16, 0.20, 0.26, 1.0)
		style.border_color = COL_ZONE_HINT
		style.set_border_width_all(3)
		style.set_corner_radius_all(4)
		node.add_theme_stylebox_override("panel", style)

func _highlight(node: Control, option_id: String) -> void:
	node.mouse_filter = Control.MOUSE_FILTER_STOP
	_hint_style(node)
	# A click handler outlives the prompt it was made for, so it carries the
	# prompt it belongs to: once the board moves on, a stale handler answers
	# nothing. Otherwise a click on a zone the last prompt offered would answer
	# the current prompt with the last prompt's option id.
	var generation := _prompt_generation
	node.gui_input.connect(func(event: InputEvent) -> void:
		if generation != _prompt_generation:
			return
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			if _on_choose.is_valid():
				_on_choose.call(option_id)
	)
	_targets.append({"node": node, "id": option_id})

## The monster a position prompt is about is lit, not clickable: the choice is
## the two buttons on it, and a click on the card itself must send nothing.
func _light_slot(node: Control) -> void:
	node.mouse_filter = Control.MOUSE_FILTER_STOP
	_hint_style(node)
	_position_slot = node

## A position change belongs to the card it changes, not to a strip at the bottom:
## the monster that can be repositioned is lit and the choices sit on it.
func _mark_position(code: int, entries: Array) -> bool:
	var slot: Panel = null
	for i in range(5):
		var entry: Dictionary = _you_zone_entries[i] if _you_zone_entries.size() > i else {}
		if not entry.is_empty() and int(entry.get("code", 0)) == code:
			slot = _you_zones[0][i]
			break
	if slot == null:
		return false
	_light_slot(slot)
	position_on_card_count += 1
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	row.position = Vector2(4, ZONE_H - 32)
	row.size = Vector2(ZONE_W - 8, 26)
	slot.add_child(row)
	for entry in entries:
		var button := Button.new()
		var label := String(entry.get("label", "?"))
		button.text = label.substr(0, 3).to_upper()
		button.tooltip_text = label
		button.add_theme_font_size_override("font_size", 13)
		button.custom_minimum_size = Vector2(36, 24)
		var option_id := str(entry.get("id", ""))
		button.pressed.connect(func() -> void:
			if _on_choose.is_valid():
				_on_choose.call(option_id)
		)
		row.add_child(button)
		_targets.append({"node": button, "id": option_id})
	return true


func _mark_hand(code: int, option_id: String) -> bool:
	var matched := false
	var index := 0
	for child in _hand_row.get_children():
		if index < _hand_codes.size() and int(_hand_codes[index]) == code:
			_highlight(child, option_id)
			matched = true
		index += 1
	return matched

func _mark_zone(controller: int, location: int, sequence: int, option_id: String) -> bool:
	# A zone target must name a seat we can draw. Without this, an entry that lost
	# its seat fell through to the opponent's rows and lit a zone the prompt never
	# offered.
	if controller != 0 and controller != 1:
		return false
	var rows: Array = _you_zones if controller == 0 else _opp_zones
	var row := 0 if location == 0x04 else 1
	if rows.size() <= row:
		return false
	var slots: Array = rows[row]
	if slots.size() <= sequence:
		return false
	_highlight(slots[sequence], option_id)
	return true

func _build_actions(entries: Array) -> void:
	for entry in entries:
		var button := Button.new()
		button.text = String(entry.get("label", "?"))
		button.add_theme_font_size_override("font_size", 17)
		button.custom_minimum_size = Vector2(0, 34)
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.10, 0.16, 0.26)
		style.border_color = Color(0.40, 0.58, 0.82)
		style.set_border_width_all(2)
		style.set_corner_radius_all(5)
		button.add_theme_stylebox_override("normal", style)
		var option_id := str(entry.get("id", ""))
		button.pressed.connect(func() -> void:
			if _on_choose.is_valid():
				_on_choose.call(option_id)
		)
		_action_row.add_child(button)

## The rendered-board identity audit. It does not ask the data whether it is
## allowed to show something; it reads what is on screen and checks it against
## the only two things that are always public: his own cards and face-up cards.
## Returns one line per violation, empty when the board is clean.
func audit_hidden_cards() -> Array:
	var violations: Array = []
	for child in _opp_hand_row.get_children():
		if int(child.get_meta("face_code", 0)) > 0:
			violations.append("rival hand shows card %d as a face" % int(child.get_meta("face_code", 0)))
	for row in range(2):
		for i in range(5):
			var slot: Panel = _opp_zones[row][i]
			for card in slot.get_children():
				var shown := int(card.get_meta("face_code", 0))
				if shown > 0 and _opp_hidden[row][i]:
					violations.append("rival face-down slot %d/%d shows card %d as a face" % [row, i, shown])
	return violations
