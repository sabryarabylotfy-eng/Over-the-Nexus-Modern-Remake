extends Control
const QaCapture = preload("res://scripts/qa_capture.gd")
## The garage duel: a real ocgcore duel played through the per-seat surface.
##
## Every message comes from OCGDuel.seat_view(seat) and every answer goes back
## through OCGDuel.seat_answer(seat, prompt_id, bytes). There is no raw stream
## here, and the game cannot answer a prompt it was not handed.
##
## Card data lives outside the exported pack (see scripts/card_data.gd).

const Ai = preload("res://scripts/duel_ai.gd")
const Controller = preload("res://scripts/duel_controller.gd")
const CardDataScript = preload("res://scripts/card_data.gd")
const Board = preload("res://scripts/duel_board.gd")
const BoardView = preload("res://scripts/duel_board_view.gd")

const DECK_NAMES_PATH := "res://data/cards/deck_names.json"

const DECK := [46986414, 46986414, 46986414, 46986414, 46986414, 55144522, 55144522, 55144522,
	83764718, 83764718, 26202165, 26202165, 26202165, 54652250, 54652250,
	89631139, 89631139, 89631139, 89631139, 89631139, 46986414, 46986414, 46986414, 46986414, 46986414,
	55144522, 55144522, 26202165, 26202165, 26202165, 54652250, 54652250, 54652250,
	89631139, 89631139, 89631139, 46986414, 46986414, 46986414, 55144522, 55144522, 55144522]

const START_LP := 8000
const ANSWERS_PER_FRAME := 60
const ANSWER_CAP := 200000

var _duel: Object
var _ai
var _lp := [START_LP, START_LP]
var _turns := 0
var _answered := 0
var _winner := -1
var _ended := false
var _failed := ""
var _controller
var _options_box: VBoxContainer
var _prompt_label: Label
var _waiting_for_human := false
var _current_options: Array = []
var _last_prompt: Dictionary = {}
var _last_raw_prompt: Dictionary = {}
var _last_option_labels: Array[String] = []
var _prompts_shown := 0
var _damage_frames := 0
var _win_frames := 0
var _no_control_prompts := 0
## Prompts this screen could not read at all, and tribute prompts it did read.
## A prompt nobody can read is a prompt the player cannot answer, so the count is
## kept where a test can see it rather than inferred from a stall.
var _invalid_prompts := 0
var _tribute_prompts := 0
var _place_prompts := 0
var _place_zone_targets := 0
var _place_prompts_with_targets := 0
var _position_prompts := 0
var _autoplay := false
var _autoplay_ai := false
var _catalog
var _board
var _board_view
var _card_images_dir := ""
var _deck_names: Dictionary = {}
var _choice_counts := {}
var _smoke_done := false

var _board_row: HBoxContainer
var _you_board: Label
var _rival_board: Label
var _hand_label: Label
var _title: Label
var _you_lp: Label
var _rival_lp: Label
var _turn_label: Label
var _log_label: Label
var _continue_button: Button

func _ready() -> void:
	if OS.get_environment("OTN_WALKIN") == "1":
		# The exported build's proof that a walk-in reaches the duel.
		print("WALKIN_DUEL_STARTED")
	# The duel is its own screen: the town's dialogue and objective HUD have no
	# place over it, and a dialogue left open would sit under the duel banner.
	DialogueManager.close_dialogue()
	QuestManager.visible = false
	_build_ui()
	_start_duel()

func _build_ui() -> void:
	# The duel is its own screen: a solid backdrop keeps the town from showing
	# through the HUD.
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.03, 0.05, 0.10, 1.0)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 32)
	add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 16)
	margin.add_child(column)

	_title = Label.new()
	_title.text = "GARAGE DUEL"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 30)
	column.add_child(_title)

	var lp_row := HBoxContainer.new()
	lp_row.alignment = BoxContainer.ALIGNMENT_CENTER
	lp_row.add_theme_constant_override("separation", 80)
	column.add_child(lp_row)
	_you_lp = Label.new()
	_you_lp.add_theme_font_size_override("font_size", 24)
	lp_row.add_child(_you_lp)
	_rival_lp = Label.new()
	_rival_lp.add_theme_font_size_override("font_size", 24)
	lp_row.add_child(_rival_lp)

	_you_board = Label.new()
	_you_board.add_theme_font_size_override("font_size", 16)
	column.add_child(_you_board)
	_rival_board = Label.new()
	_rival_board.add_theme_font_size_override("font_size", 16)
	column.add_child(_rival_board)

	_hand_label = Label.new()
	_hand_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hand_label.add_theme_font_size_override("font_size", 15)
	column.add_child(_hand_label)

	_turn_label = Label.new()
	_turn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_turn_label.add_theme_font_size_override("font_size", 18)
	column.add_child(_turn_label)

	_prompt_label = Label.new()
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.add_theme_font_size_override("font_size", 18)
	_prompt_label.text = ""
	column.add_child(_prompt_label)

	_options_box = VBoxContainer.new()
	_options_box.add_theme_constant_override("separation", 8)
	_options_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_options_box)

	_log_label = Label.new()
	_log_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_log_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_log_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log_label.add_theme_font_size_override("font_size", 16)
	column.add_child(_log_label)

	_continue_button = Button.new()
	_continue_button.text = "RETURN TO CRASH TOWN"
	_continue_button.custom_minimum_size = Vector2(0, 52)
	_continue_button.disabled = true
	_continue_button.pressed.connect(_on_continue)
	column.add_child(_continue_button)
	# The board is the screen now. The text HUD above stays in the tree because
	# its labels are what the smoke checks read, but it is not shown: a duel is a
	# table of cards, not a paragraph about a table of cards.
	for node in [backdrop, margin]:
		node.visible = false
	_board_view = BoardView.new()
	add_child(_board_view)
	_refresh()

func _start_duel() -> void:
	var data: Dictionary = CardDataScript.resolve()
	if not bool(data.get("ok", false)):
		_fail(str(data.get("error", "No card data.")))
		return
	if not ClassDB.class_exists("OCGDuel"):
		_fail("The duel engine extension is not loaded in this build.")
		return
	# Card faces live beside the card data, never inside the exported pack.
	_card_images_dir = String(data.get("scripts_dir", "")).get_base_dir().path_join("images")
	const seed_value := 22
	_duel = ClassDB.instantiate("OCGDuel")
	if not _duel.open(seed_value, String(data["scripts_dir"]), String(data["cards_bin"])):
		_fail("The duel engine could not open: " + String(_duel.last_error()))
		return
	var deck := PackedInt32Array(DECK)
	if not _duel.add_deck(0, deck) or not _duel.add_deck(1, deck):
		_fail("The duel engine refused a deck: " + String(_duel.last_error()))
		return
	_duel.start()
	if not _duel.seat_open(seed_value):
		_fail("The seat host refused to open: " + String(_duel.last_error()))
		return
	_ai = [Ai.new(), Ai.new()]
	_controller = Controller.new()
	if not _controller.attach(_duel, seed_value):
		_fail("The duel controller refused the duel: " + str(_controller.message))
		return
	var autoplay_mode := OS.get_environment("OTN_AUTOPLAY")
	_autoplay = autoplay_mode == "1"
	# "ai" hands his seat to the duel AI as well, which is how the loop test
	# plays a whole duel without a person and without a recorded script.
	_autoplay_ai = autoplay_mode == "ai"
	_catalog = CardCatalog.new()
	_catalog.load_catalog()
	_board = Board.new()

func _trace_counts() -> void:
	if OS.get_environment("OTN_CONTROLLER_TRACE") == "1" and _controller != null:
		print("CONTROLLER_MESSAGE_COUNTS ", _controller.debug_message_counts)

func _fail(message: String) -> void:
	# A stopped duel says so in the log, not only on a screen nobody can see in a
	# headless run. A silent failure here reads exactly like a duel that hangs.
	print("QA_DUEL_FAILED " + message)
	_trace_counts()
	_failed = message
	_ended = true
	_log_label.text = message
	_title.text = "DUEL UNAVAILABLE"
	_continue_button.disabled = false
	_refresh()

func _process(_delta: float) -> void:
	if _ended or _duel == null or _waiting_for_human:
		return
	var budget := ANSWERS_PER_FRAME
	while budget > 0 and not _ended:
		var progressed := _step_once()
		if not progressed:
			break
		budget -= 1
	_refresh()

func _step_once() -> bool:
	# One pump: the controller reads both seats through seat_view and owns the
	# prompt id, so nothing can answer a prompt it was not handed.
	var view: Dictionary = _controller.poll()
	if _board != null:
		# His seat carries identities; the rival's seat is ours to drive but its
		# cards are not ours to show, so only its counts are taken.
		var seat_events: Array = _controller.events_for(0)
		# Damage and the win are public facts, so they are counted from both
		# seats' views: whichever seat's batch carries them, the duel said them.
		var all_events: Array = seat_events.duplicate()
		all_events.append_array(_controller.events_for(1))
		for event in all_events:
			if str(event.get("kind", "")) == "raw_message":
				var message_type := int(event.get("type", -1))
				if message_type == 91:
					_damage_frames += 1
				elif message_type == 5:
					_win_frames += 1
		# The turn count is counted where the turns are seen, not carried as a
		# field nobody moves: one MSG_NEW_TURN (40) per turn on his own seat's
		# batch. The rival's batch carries the same message, so counting both
		# would double it.
		for event in seat_events:
			if str(event.get("kind", "")) == "raw_message" and int(event.get("type", -1)) == 40:
				_turns += 1
		# Each batch updates its own seat: his carries his identities, the rival's
		# carries counts with the codes zeroed for him.
		_board.ingest(seat_events, 0)
		_board.ingest(_controller.events_for(1), 1)
		if OS.get_environment("OTN_BOARD_LEAK") == "1":
			# A deliberate injection, used only to prove the board's identity
			# detector can go red: the rival's own view, fed in as if it were his.
			_board.ingest(_controller.events_for(1), 0)
	var state := str(view.get("state", ""))
	if state == "ended":
		_winner = 0
		_ended = true
		return false
	if state == "error" or state == "unsupported" or state == "unavailable":
		_fail(str(view.get("message", "The duel stopped: " + state)))
		return false
	if state != "awaiting_choice":
		return true
	var owner := int(view.get("player", -1))
	if owner == 0:
		if str(view.get("prompt_kind", "")) == "invalid_prompt":
			_invalid_prompts += 1
		if bool((view.get("prompt", {}) as Dictionary).get("tribute", false)):
			_tribute_prompts += 1
		if str(view.get("prompt_kind", "")) == "position":
			_position_prompts += 1
		if str(view.get("prompt_kind", "")) == "place":
			_place_prompts += 1
			# The same rule the board applies: a placement option is a zone target
			# only when it names a seat and a slot the board can draw.
			var zone_targets := 0
			for entry in _option_entries(view.get("options", [])):
				var location := int(entry.get("location", -1))
				var seat := int(entry.get("controller", -1))
				var sequence := int(entry.get("sequence", -1))
				if (location == 0x04 or location == 0x08) and (seat == 0 or seat == 1) and sequence >= 0 and sequence < 5:
					zone_targets += 1
			_place_zone_targets += zone_targets
			if zone_targets > 0:
				_place_prompts_with_targets += 1
	if OS.get_environment("OTN_PROMPT_TRACE") == "2":
		print("PROMPTKIND seat=%d kind=%s" % [owner, str(view.get("prompt_kind", "?"))])
	if OS.get_environment("OTN_PROMPT_TRACE") == "3" and str(view.get("prompt_kind", "")) == "invalid_prompt":
		var raw: PackedByteArray = _controller.raw_prompt()
		print("INVALID type=%d len=%d message=%s" % [int(raw[0]) if raw.size() > 0 else -1, raw.size(), str(_controller.get("message"))])
	if owner == 1 or (owner == 0 and _autoplay_ai):
		var raw: PackedByteArray = _controller.raw_prompt()
		if raw.is_empty():
			_fail("The engine is waiting on the rival, but the surface did not hand the prompt over. Nothing was sent.")
			return false
		var response: PackedByteArray = _ai[owner].answer(raw, _controller.prompt_is_retry())
		if response.is_empty():
			_fail("The rival's answerer has no response for prompt type %d. Nothing was sent." % int(raw[0]))
			return false
		var submitted: Dictionary = _controller.submit_raw(owner, response)
		if not bool(submitted.get("ok", false)):
			_fail("The engine refused the rival's answer: " + str(submitted.get("error", "unknown")))
			return false
		_answered += 1
		if _answered > ANSWER_CAP:
			_fail("The duel did not finish within %d answers." % ANSWER_CAP)
			return false
		return true
	if owner != 0:
		_fail("The engine handed a prompt to seat %d, and this duel has no player there. Nothing was sent." % owner)
		return false
	# His turn: the prompt becomes buttons. The screen waits for him and sends
	# nothing until he picks, so a prompt with no control can only stop, loudly.
	_show_options(view)
	return false


func _option_text(option: Dictionary) -> String:
	var kind := str(option.get("kind", "choice"))
	var entry: Dictionary = option.get("entry", {})
	match kind:
		"pass":
			return "Pass"
		"to_battle":
			return "Go to the Battle Phase"
		"to_end":
			return "End the turn"
		"to_main2":
			return "Go to Main Phase 2"
		"to_end_battle":
			return "End the Battle Phase"
		"end_turn":
			return "End the turn"
		"cancel":
			return "Do nothing"
		"submit":
			return "Confirm the selection"
		"end_phase":
			return "End the phase"
		"finish":
			return "Finish"
		"shuffle":
			# Core idle action type 8: it shuffles his hand, not the deck
			# (playerop.cpp writes it from infos.can_shuffle && hand > 1).
			return "Shuffle your hand"
	if entry.is_empty():
		return "%s %d" % [kind.capitalize(), int(option.get("index", 0)) + 1]
	if not entry.has("code"):
		# The controller stripped the identity: this card is not his to see.
		return "Face-down card"
	var code := int(entry.get("code", 0))
	var label := _card_name(code)
	var verb := kind.capitalize()
	if kind == "activate":
		verb = "Activate"
	elif kind == "special_summon":
		verb = "Special Summon"
	elif kind == "set_monster":
		verb = "Set"
	elif kind == "set_spell_trap":
		verb = "Set"
	elif kind == "reposition":
		verb = "Change position of"
	return "%s %s" % [verb, label]


func _option_style(fill: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style


func _card_name(code: int) -> String:
	if _catalog != null:
		var card: Dictionary = _catalog.get_card(str(code))
		var catalog_name := str(card.get("name", "")).strip_edges()
		if not catalog_name.is_empty():
			return catalog_name
	if _deck_names.is_empty():
		_deck_names = _load_deck_names()
	var known := str(_deck_names.get(str(code), "")).strip_edges()
	if not known.is_empty():
		return known
	return "card %d" % code


func _load_deck_names() -> Dictionary:
	var names := {}
	if not FileAccess.file_exists(DECK_NAMES_PATH):
		return names
	var file := FileAccess.open(DECK_NAMES_PATH, FileAccess.READ)
	if file == null:
		return names
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return names
	var table: Variant = (parsed as Dictionary).get("names", {})
	if typeof(table) == TYPE_DICTIONARY:
		names = table
	return names


func _show_options(view: Dictionary) -> void:
	for child in _options_box.get_children():
		_options_box.remove_child(child)
		child.queue_free()
	var options: Array = view.get("options", [])
	_current_options = options
	_last_prompt = (view.get("prompt", {}) as Dictionary).duplicate(true)
	# What the engine actually offered him, before the viewer filter: a test can
	# then check that nothing hidden from him reached the labels.
	_last_raw_prompt = (_controller.get("_prompt") as Dictionary).duplicate(true)
	_last_option_labels.clear()
	_prompts_shown += 1
	if options.is_empty():
		_no_control_prompts += 1
		_prompt_label.text = ""
		_fail("The duel is waiting on a '%s' choice and this screen has no control for it. Nothing was sent." % str(view.get("prompt_kind", "unknown")))
		return
	_prompt_label.text = "YOUR MOVE"
	for option in options:
		var option_id := str(option.get("id", ""))
		var button := Button.new()
		button.text = _option_text(option)
		button.custom_minimum_size = Vector2(0, 44)
		button.add_theme_font_size_override("font_size", 18)
		button.add_theme_stylebox_override("normal", _option_style(Color(0.10, 0.16, 0.26), Color(0.35, 0.55, 0.80)))
		button.add_theme_stylebox_override("hover", _option_style(Color(0.16, 0.26, 0.40), Color(0.55, 0.75, 1.0)))
		button.add_theme_stylebox_override("pressed", _option_style(Color(0.22, 0.34, 0.52), Color(0.75, 0.88, 1.0)))
		button.pressed.connect(_on_option_chosen.bind(option_id))
		_options_box.add_child(button)
		_last_option_labels.append(button.text)
	_waiting_for_human = true
	if OS.get_environment("OTN_PROMPT_TRACE") == "1":
		var targets := 0
		for entry in _option_entries():
			if int(entry.get("location", -1)) != -1:
				targets += 1
		print("PROMPT kind=%s options=%d board_targets=%d" % [str(view.get("prompt_kind", "?")), options.size(), targets])
	if _autoplay and not options.is_empty():
		# The autoplay used by the loop test takes the last control, which on an
		# idle prompt is the one that ends the turn: a policy that always takes
		# the first action can circle forever, and did.
		_on_option_chosen.call_deferred(str(options[options.size() - 1].get("id", "")))


func _on_option_chosen(option_id: String) -> void:
	if not _waiting_for_human:
		return
	_waiting_for_human = false
	for child in _options_box.get_children():
		_options_box.remove_child(child)
		child.queue_free()
	_prompt_label.text = ""
	var result: Dictionary = _controller.choose_for_seat(0, option_id)
	if not bool(result.get("ok", false)):
		_fail("The engine refused your choice: " + str(result.get("error", "unknown")))
		return
	_answered += 1
	_refresh()


func _refresh() -> void:
	if _board_view != null:
		_board_view.configure(_card_images_dir, _deck_names)
		_board_view.refresh(_board_state())
		if _waiting_for_human and not _current_options.is_empty():
			_board_view.set_options(_option_entries(), _on_option_chosen,
				str(_last_prompt.get("kind", "")), int(_last_prompt.get("code", 0)))
	if _board != null:
		_you_lp.text = "YUSEI  %d LP" % max(int(_board.lp[0]), 0)
		_rival_lp.text = "RIVAL  %d LP" % max(int(_board.lp[1]), 0)
		_you_board.text = "YUSEI    hand %d    monsters %d    spells/traps %d    graveyard %d" % [(_board.hand[0] as Array).size(), int(_board.monsters[0]), int(_board.spells[0]), int(_board.graves[0])]
		_rival_board.text = "RIVAL    hand %d    monsters %d    spells/traps %d    graveyard %d" % [(_board.hand[1] as Array).size(), int(_board.monsters[1]), int(_board.spells[1]), int(_board.graves[1])]
		_hand_label.text = "YOUR HAND: " + _hand_text()
	else:
		_you_lp.text = "YUSEI  %d LP" % max(_lp[0], 0)
		_rival_lp.text = "RIVAL  %d LP" % max(_lp[1], 0)
	if _ended and _winner >= 0 and OS.get_environment("OTN_LOOP_SMOKE") == "1" and not _smoke_done:
		_smoke_done = true
		_run_smoke_finish.call_deferred()
	if _ended and _winner >= 0:
		_turn_label.text = "%s WINS" % ("YUSEI" if _winner == 0 else "RIVAL")
		_title.text = "DUEL OVER"
		_continue_button.disabled = false
		_continue_button.text = "RETURN TO CRASH TOWN"
	elif _ended:
		_turn_label.text = "DUEL STOPPED"
	else:
		if _board != null:
			_turn_label.text = "TURN %d - %s" % [int(_board.turns), "your move" if int(_board.turn_player) == 0 else "rival's move"]

## Everything the board view is allowed to know. It is the board's public state,
## not the engine's: hand counts for both seats, identities only for his own, and
## a code of 0 wherever the identity was not his to see.
func _board_state() -> Dictionary:
	if _board == null:
		return {}
	return {
		"lp": [max(int(_board.lp[0]), 0), max(int(_board.lp[1]), 0)],
		"hand": (_board.hand[0] as Array).duplicate(),
		"hand_counts": [(_board.hand[0] as Array).size(), (_board.hand[1] as Array).size()],
		"mzones": _board.mzones,
		"szones": _board.szones,
		"graves": _board.graves,
		"deck": _board.deck,
		"turn_player": int(_board.turn_player),
		"phase": String(_board.phase),
		"message": String(_board.last_message),
	}


## What each option is allowed to be clicked as. The location and sequence come
## from the prompt's own entry, so the clickable thing is the thing the core asked
## about: a card in his hand, a zone, or a button for the rest.
func _option_entries(options: Array = []) -> Array:
	var entries: Array = []
	var source: Array = options if not options.is_empty() else _current_options
	for option in source:
		var entry: Dictionary = option.get("entry", {})
		entries.append({
			"id": str(option.get("id", "")),
			"label": _option_text(option),
			"code": int(entry.get("code", 0)),
			# Place prompts name the side as "player"; card prompts name it as
			# "controller". Both are the seat that owns the slot.
			"controller": int(entry.get("controller", entry.get("player", -1))),
			"location": int(entry.get("location", -1)),
			"sequence": int(entry.get("sequence", -1)),
		})
	return entries


func _hand_text() -> String:
	var codes: Array = _board.hand[0]
	if codes.is_empty():
		return "(empty)"
	var names := PackedStringArray()
	for code in codes:
		names.append(_card_name(int(code)))
	return ", ".join(names)


func _on_continue() -> void:
	QuestManager.visible = true
	LoopState.finish_duel(_winner, _turns)
	get_tree().change_scene_to_file("res://scenes/main.tscn")

func _run_smoke_finish() -> void:
	# The result line comes before any await. It is the only evidence a headless
	# run has, so a capture path must never be able to delay it or black it out,
	# and the capture note rides in the line so a frame-less run reads as a skip.
	var capture := QaCapture.skip_reason()
	print("QA_LOOP_RESULT duel_winner=%d turns=%d answered=%d capture=%s" % [
		_winner, _turns, _answered, capture if capture != "" else "shot"])
	await QaCapture.shot(self, "qa_02_duel_end")
	await get_tree().create_timer(0.3).timeout
	_on_continue()
