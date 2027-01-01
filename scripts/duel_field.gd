extends Control
## Duel field presentation: a tilted board with every zone. It holds no rules.
## A controller can feed it through set_state(). Without one it shows a preview
## hand dealt from the saved deck.

const FieldProjection = preload("res://scripts/ocg_field_projection.gd")
const DuelController = preload("res://scripts/duel_controller.gd")
const Opponent = preload("res://scripts/duel_opponent.gd")
const DuelStatus = preload("res://scripts/ocg_duel_status.gd")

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
const FIELD_ZONE_COLOR := Color("ffb347")
const PLAYER_COLOR := Color("34e0ff")

var library := LegacyDeckLibrary.new()
var deck_path := DuelDecks.SAVED_DECK_PATH
var state: Dictionary = {}
var _cards_layer: Control
var _preview: CardFace
var _info: Label
var _player_lp: Label
var _rival_lp: Label
var _live_duel: Object = null
var _live_viewer := 0
var _field_projection = FieldProjection.new()
var _mode_label: Label
var _status_label: Label
var _prompt_panel: PanelContainer
var _prompt_actions: VBoxContainer
var _start_button: Button
var _preview_controls: Array[Button] = []
var _controllers: Array = []
var _opponent = Opponent.new()
## LP, turn, phase and result, as the seat-0 controller last read them from the
## engine's own public notifications.
var _live_status: Dictionary = {}
var _duel_status = null
var _turn_label: Label
var _result_label: Label
var _live_active := false
var _poll_clock := 0.0
var _query_clock := 0.0
## The prompt panel is rebuilt only when this fingerprint changes. Rebuilding it
## on every poll frees a button between mouse-down and mouse-up, so a real click
## never lands, drops hover and keyboard focus, and wipes the refusal message the
## player is still reading. The ScrollContainer's offset itself survives a
## rebuild; focus does not.
var _prompt_fingerprint := ""
var _prompt_heading: Label
var _prompt_message: Label
var _prompt_empty: Label
var _prompt_buttons: Array[Button] = []
var _prompt_button_ids: Array[String] = []
## The duel the town asked for, or {} when the field was opened from the pause
## menu. It carries the town's npc, quest and seed, and it is what the field
## reports a result back against.
## The two decks the running duel was dealt from, kept so a test can see the
## pair the field actually used rather than the pair it meant to use.
var last_deck_pair: Dictionary = {}
var _town_duel: Dictionary = {}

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
	set_process(true)
	QuestManager.visible = false
	_build_ui()
	if not library.load_from_files():
		_info.text = "Card data failed to load: " + library.last_error
		return
	deal_preview()
	_pick_up_town_duel()

## A duel accepted in town starts here, with the seed it was accepted with, so an
## interrupted duel that is started again is the same duel.
func _pick_up_town_duel() -> void:
	var loop := get_node_or_null("/root/CrashTownLoop")
	if loop == null:
		return
	_town_duel = loop.call("take_pending_duel")
	if _town_duel.is_empty():
		return
	var challenger := _challenger_name(String(_town_duel.get("npc_id", "")))
	if not challenger.is_empty():
		_set_status("Challenger: %s" % challenger)
	start_live_duel(int(_town_duel.get("seed", 0)))

func _challenger_name(npc_id: String) -> String:
	if npc_id.is_empty():
		return ""
	var npc: Dictionary = ContentRegistry.get_npc(npc_id)
	if npc.is_empty():
		return ""
	return ContentRegistry.get_localized_text(String(npc.get("display_name_key", "")))

## The town gets the outcome the engine reported. A session that stopped without
## a result reports nothing, so the duel stays pending in the save and the town
## can offer it again rather than the player losing it.
func _resolve_town_duel(result_text: String) -> void:
	if _town_duel.is_empty() or result_text.is_empty():
		return
	var loop := get_node_or_null("/root/CrashTownLoop")
	if loop == null:
		return
	var winner := int(_live_status.get("winner", -1))
	var outcome := "unfinished"
	if winner == _live_viewer:
		outcome = "win"
	elif winner == 2:
		outcome = "draw"
	elif winner >= 0:
		outcome = "loss"
	var resolved: Dictionary = loop.call("resolve_duel", outcome)
	if bool(resolved.get("ok", false)):
		_town_duel = {}
		_set_status("Result recorded. Back to town puts you back where you left.")
	else:
		# The result never reached the disk. Keep the town's duel so the next
		# attempt can record it, and say so instead of claiming it was recorded.
		_set_status("The result could not be saved, so it is still pending. Back to town and finish the duel again.")

func _exit_tree() -> void:
	for controller in _controllers:
		if controller != null:
			controller.detach()
	_controllers.clear()
	detach_live_duel()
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
		if key.begins_with("rival/extra_monster") or key.begins_with("rival/pendulum") or key.begins_with("player/pendulum"):
			continue
		var quad := zone_quad(cells[key])
		var color := PLAYER_COLOR if key.begins_with("player") else RIVAL_COLOR
		var is_field_zone: bool = key.ends_with("/field")
		# The Field Spell zone sits in the monster row's leftmost column. Drawn in
		# the same colour as a monster zone it read as an empty monster slot with
		# the neighbouring card inside it, so it carries the board's accent instead.
		if is_field_zone:
			color = FIELD_ZONE_COLOR
		draw_colored_polygon(quad, Color(color, 0.14 if is_field_zone else 0.07))
		var outline := quad.duplicate()
		outline.append(quad[0])
		draw_polyline(outline, Color(color, 0.85 if is_field_zone else 0.65), 2.0 if is_field_zone else 1.5, true)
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
	_rival_lp = _label(Vector2(250, 16), 200, "")
	_rival_lp.add_theme_color_override("font_color", RIVAL_COLOR)
	_player_lp = _label(Vector2(20, 660), 200, "")
	_player_lp.add_theme_color_override("font_color", PLAYER_COLOR)
	_mode_label = _label(Vector2(20, 16), 200, "FIELD PREVIEW\nNo duel rules run here.")
	# The rival's hand is dealt across the top centre (568..832 at five cards), so
	# the status strip stays left of it and the turn strip sits with the player's
	# own LP at the bottom, where nothing else is drawn.
	_status_label = _label(Vector2(250, 40), 300, "Start a real duel when the native engine is available.")
	_turn_label = _label(Vector2(230, 648), 200, "")
	_result_label = _label(Vector2(400, 296), 480, "")
	_result_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_result_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_label.add_theme_font_size_override("font_size", 28)
	_result_label.visible = false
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
	_button(Vector2(1160, 660), "Back to town", _return_to_town)

## Back to town goes through the loop when the town asked for this duel, so the
## player is put back where they were and the town can show the result. Opened
## from the pause menu there is no town request and this is the plain scene
## change it always was.
func _return_to_town() -> void:
	var loop := get_node_or_null("/root/CrashTownLoop")
	if loop != null:
		loop.call("return_to_town")
		return
	get_tree().change_scene_to_file("res://scenes/main.tscn")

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

## Start a real offline duel. Seat 0 is always the human and seat 1 the rival.
## The Field renders seat-0-safe projection data and never invents an AI move.
func start_live_duel(seed_override: int = 0) -> bool:
	if _live_active:
		return true
	if not library.is_loaded() and not library.load_from_files():
		_set_status("Card data unavailable: " + library.last_error)
		return false
	if not ClassDB.class_exists("OCGDuel"):
		_set_status("Native OCG extension is not installed. The preview is still available.")
		return false
	var cards_path := ProjectSettings.globalize_path("res://ocg/cards.bin")
	var scripts_path := ProjectSettings.globalize_path("res://ocg/scripts")
	if not FileAccess.file_exists(cards_path) or not DirAccess.dir_exists_absolute(scripts_path):
		_set_status("Native card table/scripts are not staged. Build the local OCG runtime first.")
		return false
	var pair := duel_pair()
	if not bool(pair.get("ok", false)):
		_set_status(String(pair.get("error", "The decks for this duel could not be resolved.")))
		return false
	last_deck_pair = pair.duplicate(true)
	_live_duel = ClassDB.instantiate("OCGDuel")
	if _live_duel == null:
		_set_status("Godot could not create the native OCG duel.")
		return false
	var seed := seed_override if seed_override > 0 else int(Time.get_ticks_usec() & 0x7fffffff)
	if not bool(_live_duel.call("open", seed, scripts_path, cards_path)):
		_set_status("OCG open failed: " + str(_live_duel.call("last_error")))
		_live_duel = null
		return false
	# One deck per seat. Seat 0 is always the player and seat 1 is always the
	# opponent, and they are no longer the same list.
	for seat in range(2):
		var cards: Array = pair.get("player", []) if seat == 0 else pair.get("opponent", [])
		var packed_deck := PackedInt32Array()
		for card_id in cards:
			packed_deck.append(int(card_id))
		if not bool(_live_duel.call("add_deck", seat, packed_deck)):
			_set_status("OCG rejected seat %d deck: %s" % [seat, str(_live_duel.call("last_error"))])
			_live_duel = null
			return false
	_live_duel.call("start")
	if not bool(_live_duel.call("seat_open", seed)):
		_set_status("Seat host failed to open: " + str(_live_duel.call("last_error")))
		_live_duel = null
		return false
	# One public status for both seats: the native seat view hands each public
	# notification to whichever seat asked for the batch, so two private readers
	# would each see half the duel.
	_duel_status = DuelStatus.new()
	_controllers = [DuelController.new(), DuelController.new()]
	for seat in range(2):
		if not bool(_controllers[seat].attach(_live_duel, seat, _duel_status)):
			_set_status("Seat %d controller failed: %s" % [seat, _controllers[seat].message])
			for controller in _controllers:
				controller.detach()
			_controllers.clear()
			_live_duel = null
			return false
	_live_active = true
	_poll_clock = 0.0
	_query_clock = 0.0
	_mode_label.text = "LIVE OCG DUEL"
	# The OCG core emits the opening draws on its first host pump. Poll both
	# fixed seats before taking the initial field snapshot, otherwise the UI
	# would project an empty hand even though the duel has already started.
	_poll_live_controllers()
	if not _live_active:
		return false
	if not attach_live_duel(_live_duel, 0):
		_set_status("The live field projection failed: " + _info.text)
		_live_active = false
		_mode_label.text = "FIELD PREVIEW"
		for controller in _controllers:
			controller.detach()
		_controllers.clear()
		detach_live_duel()
		_live_duel = null
		_start_button.disabled = false
		return false
	_preview.visible = false
	_info.visible = false
	_prompt_panel.visible = true
	_show_result("")
	_apply_status_labels()
	_start_button.disabled = true
	for preview_control in _preview_controls:
		preview_control.disabled = true
	return true

## The two decks this duel is played with.
##
## A town duel uses the pair the town resolved and recorded when the player
## accepted it, so a reload deals the same two decks instead of resolving them
## again against content that may have changed. A duel with no recorded pair is
## resolved from its duel record. The pause menu's practice duel has no opponent
## record at all, so both seats play the player's own deck.
func duel_pair() -> Dictionary:
	if not _town_duel.is_empty():
		var stored: Variant = _town_duel.get("decks", {})
		if typeof(stored) == TYPE_DICTIONARY and not (stored as Dictionary).is_empty():
			return DuelDecks.validate_pair(stored)
		var duel_id := String(_town_duel.get("duel_id", ""))
		if duel_id.is_empty():
			return {"ok": false, "error": "The pending duel has no duel id, so its decks cannot be resolved."}
		var registry := get_node_or_null("/root/ContentRegistry")
		if registry == null:
			return {"ok": false, "error": "The content registry is not available, so the duel was not started."}
		var record: Dictionary = registry.call("get_duel", duel_id)
		if record.is_empty():
			return {"ok": false, "error": "The duel '%s' has no content record, so it was not started." % duel_id}
		return DuelDecks.pair_for(record, library, deck_path)
	var practice := DuelDecks.player_deck(deck_path, library)
	if not bool(practice.get("ok", false)):
		return practice
	var cards: Array = practice.get("cards", [])
	return {
		"ok": true,
		"error": "",
		"player": cards.duplicate(),
		"opponent": cards.duplicate(),
		"player_source": String(practice.get("source", "")),
		"player_main_size": int(practice.get("main_size", 0)),
		"opponent_deck": "",
		"opponent_main_size": int(practice.get("main_size", 0)),
		"rules": "",
	}

func _refresh_live_field() -> void:
	if not _live_active:
		return
	if not refresh_live_duel():
		_end_live_session("Live field refresh failed: " + _info.text)
		return
	_apply_status_labels()

func _poll_live_controllers() -> void:
	if not _live_active or _controllers.size() != 2:
		return
	var views: Array[Dictionary] = []
	for seat in range(2):
		views.append(_controllers[seat].poll())
	_live_status = views[0].get("status", {})
	for seat in range(2):
		var view: Dictionary = views[seat]
		var controller_state := str(view.get("state", ""))
		if controller_state == DuelController.STATE_ERROR or controller_state == DuelController.STATE_UNAVAILABLE:
			_end_live_session("Seat %d stopped safely: %s" % [seat, str(view.get("message", ""))])
			return
		if controller_state == DuelController.STATE_UNSUPPORTED:
			_end_live_session("Engine prompt needs a supported handler: " + str(view.get("message", "")))
			return
		if controller_state == DuelController.STATE_ENDED:
			_end_live_session("The OCG engine reports that the duel has ended.")
			return
	if str(views[0].get("state", "")) == DuelController.STATE_AWAITING_CHOICE:
		var human: Dictionary = human_prompt_view(views)
		if human.is_empty():
			_clear_prompt_actions()
			_set_status("The engine routed a prompt to seat 1 through the human controller. Nothing was submitted.")
		else:
			_show_human_prompt(human)
	elif str(views[1].get("state", "")) == DuelController.STATE_AWAITING_CHOICE:
		_clear_prompt_actions()
		_run_opponent()
	else:
		_clear_prompt_actions()
		_set_status("Live duel running. Waiting for the next seat-owned engine prompt.")

## Seat 1 answers its own prompts through the same controller the player uses.
## The opponent only ever picks an option id the controller offered, so a wrong
## decision is a refused choice, never a move the engine did not offer.
func _run_opponent() -> void:
	var played := 0
	for round in range(8):
		var result: Dictionary = _opponent.take_turn(_controllers[1])
		if not bool(result.get("ok", false)):
			_end_live_session("The rival stopped: %s" % str(result.get("reason", "it declined the prompt")))
			return
		played += int(result.get("actions", 0))
		if not bool(result.get("submitted", false)):
			break
		if str(_controllers[1].ui_state().get("state", "")) != DuelController.STATE_AWAITING_CHOICE:
			break
	if played > 0:
		_set_status("Rival played %d engine action(s)." % played)

## The status strip: turn, phase and whose turn it is, from the engine's own
## public notifications. Nothing here is inferred from the board.
func _status_line() -> String:
	if _live_status.is_empty():
		return ""
	var parts: Array[String] = []
	var turn := int(_live_status.get("turn", 0))
	if turn > 0:
		parts.append("TURN %d" % turn)
	var phase := str(_live_status.get("phase", ""))
	if not phase.is_empty():
		parts.append(phase.to_upper())
	var turn_player := int(_live_status.get("turn_player", -1))
	if turn_player >= 0:
		parts.append("YOUR TURN" if turn_player == _live_viewer else "RIVAL'S TURN")
	# Two lines: the strip sits in a narrow column beside the player's LP.
	var head := " · ".join(parts.slice(0, 2))
	if parts.size() < 3:
		return head
	return "%s\n%s" % [head, parts[2]]

## LP comes from the engine's LP notifications; the seat projection has no LP
## field at all, so it is applied to the same labels after a board refresh.
func _apply_status_labels() -> void:
	if _turn_label != null:
		_turn_label.text = _status_line()
	var lp: Array = _live_status.get("lp", [])
	if lp.size() == 2:
		_set_lp_label(_player_lp, "YOU", {"lp": int(lp[0])})
		_set_lp_label(_rival_lp, "RIVAL", {"lp": int(lp[1])})

func _result_text() -> String:
	if _live_status.is_empty() or not bool(_live_status.get("ended", false)):
		return ""
	var winner := int(_live_status.get("winner", -1))
	if winner == 2:
		return "DUEL OVER — DRAW"
	return "DUEL OVER — YOU WIN" if winner == _live_viewer else "DUEL OVER — RIVAL WINS"

func _show_result(text: String) -> void:
	if _result_label == null:
		return
	_result_label.text = text
	_result_label.visible = not text.is_empty()

## Which seat's view may drive the human prompt. A view that says its prompt
## belongs to seat 1 never does: seat 1 is driven by DuelOpponent through the same
## controller (#128), and showing its prompt as the human's would hand the player
## a turn that is not theirs.
static func human_prompt_view(views: Array) -> Dictionary:
	if views.size() != 2:
		return {}
	var first: Dictionary = views[0]
	if str(first.get("state", "")) != DuelController.STATE_AWAITING_CHOICE:
		return {}
	if int(first.get("player", 0)) == 1:
		return {}
	return first

## Ends the live session and gives the player a way back. Every terminal state
## used to leave _start_button disabled and the prompt panel empty, so the duel
## was over with no way to start another one in that scene.
func _end_live_session(reason: String) -> void:
	_live_active = false
	_clear_prompt_actions()
	for controller in _controllers:
		if controller != null:
			controller.detach()
	_controllers.clear()
	detach_live_duel()
	_live_duel = null
	_prompt_panel.visible = false
	_mode_label.text = "FIELD PREVIEW"
	_start_button.disabled = false
	for preview_control in _preview_controls:
		preview_control.disabled = false
	var result := _result_text()
	_show_result(result)
	if result.is_empty():
		_preview.visible = true
		_info.visible = true
		_set_status(reason)
	else:
		# The duel ended with a result: keep the final board, write the result
		# once in the banner, and stop claiming a live turn or a live LP.
		var lp: Array = _live_status.get("lp", [])
		if lp.size() == 2:
			_set_lp_label(_player_lp, "YOU", {"lp": int(lp[0])})
			_set_lp_label(_rival_lp, "RIVAL", {"lp": int(lp[1])})
		_turn_label.text = ""
		# The banner already says the duel is over; this slot says what the field
		# is now, and the info line must not read "detached" at the moment the
		# player wins.
		_mode_label.text = "FINAL BOARD"
		_info.text = ""
		_set_status(reason)
	_resolve_town_duel(result)
	_live_status = {}

func _show_human_prompt(view: Dictionary) -> void:
	var fingerprint := _prompt_fingerprint_for(view)
	if fingerprint == _prompt_fingerprint:
		return
	var options: Array = []
	for option in view.get("options", []):
		if option is Dictionary and not str(option.get("id", "")).is_empty():
			options.append(option)
	var ids: Array[String] = []
	for option in options:
		ids.append(str(option.get("id", "")))
	_prompt_fingerprint = fingerprint
	_ensure_prompt_widgets()
	_prompt_heading.text = "YOUR CHOICE — " + str(view.get("prompt_kind", "choice")).to_upper()
	_prompt_message.text = str(view.get("message", "Choose a legal action."))
	# Reuse the live button instances when the option set is unchanged, so a
	# selection toggle neither frees the pressed button nor resets the scroll.
	if ids == _prompt_button_ids:
		for index in _prompt_buttons.size():
			_prompt_buttons[index].text = _option_label(options[index])
	else:
		_rebuild_prompt_buttons(ids, options, int(view.get("prompt_id", 0)))
	_prompt_empty.visible = ids.is_empty()
	_set_status("Seat 0: choose one of the engine's legal actions.")

## Everything the panel shows, in one string. Only a change here rebuilds it.
func _prompt_fingerprint_for(view: Dictionary) -> String:
	var parts: Array[String] = [
		str(int(view.get("prompt_id", 0))),
		str(view.get("prompt_kind", "")),
		str(view.get("message", "")),
		str(view.get("selection", [])),
	]
	for option in view.get("options", []):
		if option is Dictionary:
			parts.append(str(option.get("id", "")))
			parts.append("1" if bool(option.get("selected", false)) else "0")
	return "|".join(parts)

func _ensure_prompt_widgets() -> void:
	if _prompt_heading != null:
		return
	_prompt_heading = Label.new()
	_prompt_heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_prompt_actions.add_child(_prompt_heading)
	_prompt_message = Label.new()
	_prompt_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_prompt_actions.add_child(_prompt_message)
	_prompt_empty = Label.new()
	_prompt_empty.text = "No verified action is available."
	_prompt_empty.visible = false
	_prompt_actions.add_child(_prompt_empty)

func _rebuild_prompt_buttons(ids: Array[String], options: Array, prompt_id: int) -> void:
	for button in _prompt_buttons:
		_prompt_actions.remove_child(button)
		button.queue_free()
	_prompt_buttons.clear()
	_prompt_button_ids = ids.duplicate()
	for index in ids.size():
		var button := Button.new()
		button.text = _option_label(options[index])
		button.custom_minimum_size = Vector2(190, 38)
		button.pressed.connect(_on_live_option_pressed.bind(ids[index], prompt_id))
		_prompt_actions.add_child(button)
		_prompt_buttons.append(button)
	_prompt_actions.move_child(_prompt_empty, -1)

func _option_label(option: Dictionary) -> String:
	var kind := str(option.get("kind", "action")).replace("_", " ").capitalize()
	if bool(option.get("selected", false)):
		kind = "✓ " + kind
	var entry: Dictionary = option.get("entry", {})
	var code := int(entry.get("code", 0))
	if code > 0:
		var card := library.get_card(code)
		return "%s: %s" % [kind, str(card.get("name", "Card %d" % code))]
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
		_set_status(str(result.get("error", "The engine refused this action.")))
		return
	if bool(result.get("toggled", false)):
		_show_human_prompt(_controllers[0].ui_state())
		return
	_set_status("Action sent to the OCG engine. Waiting for its next state.")
	_clear_prompt_actions()
	_poll_clock = 0.20

func _clear_prompt_actions() -> void:
	if _prompt_actions == null:
		return
	_prompt_fingerprint = ""
	_prompt_heading = null
	_prompt_message = null
	_prompt_empty = null
	_prompt_buttons.clear()
	_prompt_button_ids.clear()
	for child in _prompt_actions.get_children():
		_prompt_actions.remove_child(child)
		child.queue_free()

## Status text is written only when it changes. A repeated assignment would
## replace a refusal message the player is still reading on the next poll.
func _set_status(next: String) -> void:
	if _status_label == null or _status_label.text == next:
		return
	_status_label.text = next
