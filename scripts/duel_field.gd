extends Control
## Duel field presentation: a tilted board with every zone. It holds no rules.
## A controller can feed it through set_state(). Without one it shows a preview
## hand dealt from the saved deck.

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
const DuelController = preload("res://scripts/duel_controller.gd")
const LocationDecoder = preload("res://scripts/ocg_location_decoder.gd")
const QUERY_FLAGS := 0x0010031B
const COUNT_QUERY_FLAGS := 0x00100002

var library := LegacyDeckLibrary.new()
var deck_path := "user://decks/my_deck.json"
var state: Dictionary = {}
var _cards_layer: Control
var _preview: CardFace
var _info: Label
var _player_lp: Label
var _rival_lp: Label
var _mode_label: Label
var _status_label: Label
var _prompt_panel: PanelContainer
var _prompt_actions: VBoxContainer
var _start_button: Button
var _preview_controls: Array[Button] = []
var _duel: Object = null
var _controllers: Array = []
var _location_decoder = LocationDecoder.new()
var _live_active := false
var _poll_clock := 0.0
var _query_clock := 0.0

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
	set_process(true)
	QuestManager.visible = false
	_build_ui()
	if not library.load_from_files():
		_info.text = "Card data failed to load: " + library.last_error
		return
	deal_preview()

func _exit_tree() -> void:
	for controller in _controllers:
		if controller != null:
			controller.detach()
	_controllers.clear()
	_duel = null
	QuestManager.visible = true

func _process(delta: float) -> void:
	if not _live_active:
		return
	_poll_clock += delta
	_query_clock += delta
	if _poll_clock >= 0.20:
		_poll_clock = 0.0
		_poll_live_controllers()
	if _query_clock >= 0.65:
		_query_clock = 0.0
		_refresh_live_field()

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
		var quad := zone_quad(cells[key])
		var color := PLAYER_COLOR if key.begins_with("player") else RIVAL_COLOR
		draw_colored_polygon(quad, Color(color, 0.07))
		var outline := quad.duplicate()
		outline.append(quad[0])
		draw_polyline(outline, Color(color, 0.65), 1.5, true)
		var zone: String = key.get_slice("/", 1)
		var caption := "M" if zone.begins_with("monster") else ("S/T" if zone.begins_with("spell") else zone.to_upper())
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
	_mode_label = _label(Vector2(20, 16), 200, "FIELD PREVIEW\\nNo duel rules run here.")
	_status_label = _label(Vector2(250, 16), 820, "Start a real duel when the native engine is available.")
	_prompt_panel = PanelContainer.new()
	_prompt_panel.position = Vector2(18, 86)
	_prompt_panel.size = Vector2(220, 470)
	_prompt_panel.visible = false
	add_child(_prompt_panel)
	var prompt_scroll := ScrollContainer.new()
	prompt_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	prompt_scroll.custom_minimum_size = Vector2(210, 450)
	_prompt_panel.add_child(prompt_scroll)
	_prompt_actions = VBoxContainer.new()
	_prompt_actions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_prompt_actions.add_theme_constant_override("separation", 6)
	prompt_scroll.add_child(_prompt_actions)
	_start_button = Button.new()
	_start_button.text = "Start Duel"
	_start_button.position = Vector2(1160, 510)
	_start_button.size = Vector2(110, 40)
	_start_button.pressed.connect(start_live_duel)
	add_child(_start_button)
	_preview_controls.append(_button(Vector2(1160, 560), "New hand", deal_preview))
	_preview_controls.append(_button(Vector2(1160, 610), "Edit deck", func() -> void: get_tree().change_scene_to_file("res://scenes/deck/deck_editor.tscn")))
	_button(Vector2(1160, 660), "Back to town", func() -> void: get_tree().change_scene_to_file("res://scenes/main.tscn"))

func _label(at: Vector2, width: float, text: String) -> Label:
	var label := Label.new()
	label.position = at
	label.size.x = width
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.text = text
	add_child(label)
	return label

func _button(at: Vector2, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.position = at
	button.size = Vector2(110, 40)
	button.pressed.connect(action)
	add_child(button)
	return button

## Deals five cards from the saved deck, or from the first legacy deck.
func deal_preview() -> void:
	if _live_active:
		return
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
				_place(cells[key], int(entry.get("id", 0)), entry.get("face_down", false), entry.get("defense", false))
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
	var player_data: Dictionary = state.get("player", {})
	var rival_data: Dictionary = state.get("rival", {})
	_player_lp.text = "YOU  %d LP" % int(player_data.get("lp", 0)) if player_data.has("lp") else "YOU  — LP"
	_rival_lp.text = "RIVAL  %d LP" % int(rival_data.get("lp", 0)) if rival_data.has("lp") else "RIVAL  — LP"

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


## Start an actual offline OCG duel. Seat 0 remains the human; seat 1 remains
## the opponent. This connects the field to real legal prompts and zone queries.
## It deliberately does not fabricate an opponent response when AI is absent.
func start_live_duel() -> bool:
	if _live_active:
		return true
	if not library.is_loaded() and not library.load_from_files():
		_status_label.text = "Card data unavailable: " + library.last_error
		return false
	if not ClassDB.class_exists("OCGDuel"):
		_status_label.text = "Native OCG extension is not installed. The preview is still available."
		return false
	var cards_path := ProjectSettings.globalize_path("res://ocg/cards.bin")
	var scripts_path := ProjectSettings.globalize_path("res://ocg/scripts")
	if not FileAccess.file_exists(cards_path) or not DirAccess.dir_exists_absolute(scripts_path):
		_status_label.text = "Native card table/scripts are not staged. Build the local OCG runtime first."
		return false
	var deck := _runtime_deck()
	if deck.is_empty():
		_status_label.text = "A valid Main Deck with at least 40 known cards is required."
		return false
	_duel = ClassDB.instantiate("OCGDuel")
	if _duel == null:
		_status_label.text = "Godot could not create the native OCG duel."
		return false
	var seed := int(Time.get_ticks_usec() & 0x7fffffff)
	if not bool(_duel.call("open", seed, scripts_path, cards_path)):
		_status_label.text = "OCG open failed: " + str(_duel.call("last_error"))
		_duel = null
		return false
	var packed_deck := PackedInt32Array()
	for card_id in deck:
		packed_deck.append(int(card_id))
	for seat in range(2):
		if not bool(_duel.call("add_deck", seat, packed_deck)):
			_status_label.text = "OCG rejected seat %d deck: %s" % [seat, str(_duel.call("last_error"))]
			_duel = null
			return false
	_duel.call("start")
	if not bool(_duel.call("seat_open", seed)):
		_status_label.text = "Seat host failed to open: " + str(_duel.call("last_error"))
		_duel = null
		return false
	_controllers = [DuelController.new(), DuelController.new()]
	for seat in range(2):
		if not bool(_controllers[seat].attach(_duel, seat)):
			_status_label.text = "Seat %d controller failed: %s" % [seat, _controllers[seat].message]
			for controller in _controllers:
				controller.detach()
			_controllers.clear()
			_duel = null
			return false
	_live_active = true
	_poll_clock = 0.0
	_query_clock = 0.0
	_preview.visible = false
	_info.visible = false
	_prompt_panel.visible = true
	_start_button.disabled = true
	for preview_control in _preview_controls:
		preview_control.disabled = true
	_mode_label.text = "LIVE OCG DUEL"
	_status_label.text = "Real engine connected. You are seat 0; opponent is seat 1. Waiting for engine prompt."
	_refresh_live_field()
	_poll_live_controllers()
	return true

func _runtime_deck() -> Array:
	var main: Array = []
	var extra: Array = []
	var model := DeckModel.new()
	if model.load_from(deck_path) == OK:
		main = model.sections.get("main", []).duplicate()
		extra = model.sections.get("extra", []).duplicate()
	if main.size() < DeckModel.MAIN_MINIMUM or main.size() > DeckModel.LIMITS["main"]:
		main.clear()
		extra.clear()
		for deck_name in library.deck_names():
			var candidate: Dictionary = library.get_deck(deck_name)
			var candidate_main: Array = candidate.get("main", [])
			if candidate_main.size() >= DeckModel.MAIN_MINIMUM and candidate_main.size() <= DeckModel.LIMITS["main"]:
				main = candidate_main.duplicate()
				extra = candidate.get("extra", []).duplicate()
				break
	var result: Array = []
	for card_id in main:
		var id := int(card_id)
		if id <= 0 or not library.has_card(id):
			return []
		result.append(id)
	if result.size() < DeckModel.MAIN_MINIMUM or result.size() > DeckModel.LIMITS["main"]:
		return []
	for card_id in extra:
		var id := int(card_id)
		if id <= 0 or not library.has_card(id):
			return []
		result.append(id)
	return result

func _poll_live_controllers() -> void:
	if not _live_active or _controllers.size() != 2:
		return
	var views: Array[Dictionary] = []
	for seat in range(2):
		views.append(_controllers[seat].poll())
	for seat in range(2):
		var view: Dictionary = views[seat]
		var controller_state := str(view.get("state", ""))
		if controller_state == DuelController.STATE_ERROR or controller_state == DuelController.STATE_UNAVAILABLE:
			_status_label.text = "Seat %d stopped safely: %s" % [seat, str(view.get("message", ""))]
			_live_active = false
			_clear_prompt_actions()
			return
		if controller_state == DuelController.STATE_UNSUPPORTED:
			_status_label.text = "Engine prompt needs a supported handler: " + str(view.get("message", ""))
			_live_active = false
			_clear_prompt_actions()
			return
		if controller_state == DuelController.STATE_ENDED:
			_status_label.text = "The OCG engine reports that the duel has ended."
			_live_active = false
			_clear_prompt_actions()
			return
	if str(views[0].get("state", "")) == DuelController.STATE_AWAITING_CHOICE:
		_show_human_prompt(views[0])
	elif str(views[1].get("state", "")) == DuelController.STATE_AWAITING_CHOICE:
		_clear_prompt_actions()
		_status_label.text = "Opponent seat 1 has a legal engine prompt. Opponent decision logic is not connected yet."
	else:
		_clear_prompt_actions()
		_status_label.text = "Live duel running. Waiting for the next seat-owned engine prompt."

func _show_human_prompt(view: Dictionary) -> void:
	_clear_prompt_actions()
	var prompt_id := int(view.get("prompt_id", 0))
	var prompt_kind := str(view.get("prompt_kind", "choice"))
	var heading := Label.new()
	heading.text = "YOUR TURN — " + prompt_kind.to_upper()
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_prompt_actions.add_child(heading)
	var message := Label.new()
	message.text = str(view.get("message", "Choose a legal action."))
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_prompt_actions.add_child(message)
	var options: Array = view.get("options", [])
	for option in options:
		if not option is Dictionary:
			continue
		var option_id := str(option.get("id", ""))
		if option_id.is_empty():
			continue
		var button := Button.new()
		button.text = _option_label(option)
		button.custom_minimum_size = Vector2(190, 38)
		button.pressed.connect(_on_live_option_pressed.bind(option_id, prompt_id))
		_prompt_actions.add_child(button)
	if options.is_empty():
		var empty := Label.new()
		empty.text = "No verified action is available."
		_prompt_actions.add_child(empty)
	_status_label.text = "Seat 0: choose one of the engine's legal actions."

func _option_label(option: Dictionary) -> String:
	var kind := str(option.get("kind", "action")).replace("_", " ").capitalize()
	if bool(option.get("selected", false)):
		kind = "✓ " + kind
	var entry: Dictionary = option.get("entry", {})
	var code := int(entry.get("code", 0))
	if code > 0:
		var card := library.get_card(code)
		var card_name := str(card.get("name", "Card %d" % code))
		return "%s: %s" % [kind, card_name]
	if kind == "Submit":
		return "Confirm selection"
	if kind == "Pass":
		return "Pass / decline"
	return kind

func _on_live_option_pressed(option_id: String, prompt_id: int) -> void:
	if not _live_active or _controllers.size() != 2:
		return
	var result: Dictionary = _controllers[0].choose(option_id, prompt_id)
	if not bool(result.get("ok", false)):
		_status_label.text = str(result.get("error", "The engine refused this action."))
		return
	if bool(result.get("toggled", false)):
		_show_human_prompt(_controllers[0].ui_state())
		return
	_status_label.text = "Action sent to the OCG engine. Waiting for its next state."
	_clear_prompt_actions()
	_poll_clock = 0.20

func _clear_prompt_actions() -> void:
	if _prompt_actions == null:
		return
	for child in _prompt_actions.get_children():
		_prompt_actions.remove_child(child)
		child.queue_free()

func _refresh_live_field() -> void:
	if not _live_active or _duel == null:
		return
	var player := _read_seat_snapshot(0)
	var rival := _read_seat_snapshot(1)
	if not bool(player.get("ok", false)) or not bool(rival.get("ok", false)):
		_status_label.text = "Live field query refused: " + str(player.get("error", rival.get("error", "unknown query error")))
		_live_active = false
		return
	set_state({"player": player.data, "rival": rival.data})

func _read_seat_snapshot(viewer: int) -> Dictionary:
	var hand := _read_location(0, viewer, 0x02, QUERY_FLAGS)
	var monsters := _read_location(0, viewer, 0x04, QUERY_FLAGS)
	var spells := _read_location(0, viewer, 0x08, QUERY_FLAGS)
	var deck := _read_location(0, viewer, 0x01, COUNT_QUERY_FLAGS)
	var extra := _read_location(0, viewer, 0x40, COUNT_QUERY_FLAGS)
	var grave := _read_location(0, viewer, 0x10, QUERY_FLAGS)
	var banished := _read_location(0, viewer, 0x20, QUERY_FLAGS)
	if not bool(hand.get("ok", false)) or not bool(monsters.get("ok", false)) or not bool(spells.get("ok", false)) or not bool(deck.get("ok", false)) or not bool(extra.get("ok", false)) or not bool(grave.get("ok", false)) or not bool(banished.get("ok", false)):
		var failure := hand if not bool(hand.get("ok", false)) else (monsters if not bool(monsters.get("ok", false)) else (spells if not bool(spells.get("ok", false)) else (deck if not bool(deck.get("ok", false)) else (extra if not bool(extra.get("ok", false)) else (grave if not bool(grave.get("ok", false)) else banished)))))
		return {"ok": false, "error": str(failure.get("error", "location query failed"))}
	var hand_ids: Array[int] = []
	var hand_count := 0
	for card in hand.cards:
		if not bool(card.get("empty", false)):
			hand_count += 1
			if bool(card.get("identified", false)) and card.has("code"):
				hand_ids.append(int(card.code))
	var zones: Dictionary = {}
	for index in range(mini(5, monsters.cards.size())):
		var card: Dictionary = monsters.cards[index]
		if not bool(card.get("empty", false)):
			zones["monster%d" % index] = _zone_entry(card)
	for index in range(mini(5, spells.cards.size())):
		var card: Dictionary = spells.cards[index]
		if not bool(card.get("empty", false)):
			zones["spell%d" % index] = _zone_entry(card)
	return {"ok": true, "data": {
		"hand": hand_ids,
		"hand_count": hand_count,
		"zones": zones,
		"deck": deck.cards.size(),
		"extra": extra.cards.size(),
		"grave_count": grave.cards.size(),
		"banished_count": banished.cards.size()
	}}

func _read_location(viewer: int, target: int, location: int, flags: int) -> Dictionary:
	if not LocationDecoder.supports_query_request(viewer, target, location, flags):
		return {"ok": false, "error": "unsupported or unsafe OCG location query"}
	var bytes: PackedByteArray = _duel.call("seat_query_location", viewer, target, location, flags)
	if bytes.is_empty():
		return {"ok": false, "error": str(_duel.call("last_error"))}
	return _location_decoder.decode_location(bytes, viewer, target, location)

func _zone_entry(card: Dictionary) -> Dictionary:
	var position := int(card.get("position", 0))
	return {
		"id": int(card.get("code", 0)),
		"face_down": (not bool(card.get("identified", false))) or bool(card.get("face_down", false)),
		"defense": (position & 0x0C) != 0
	}
