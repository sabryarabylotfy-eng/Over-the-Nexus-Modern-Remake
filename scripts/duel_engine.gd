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
const CardDataScript = preload("res://scripts/card_data.gd")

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
var _smoke_done := false

var _title: Label
var _you_lp: Label
var _rival_lp: Label
var _turn_label: Label
var _log_label: Label
var _continue_button: Button

func _ready() -> void:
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

	_turn_label = Label.new()
	_turn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_turn_label.add_theme_font_size_override("font_size", 18)
	column.add_child(_turn_label)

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
	_refresh()

func _start_duel() -> void:
	var data: Dictionary = CardDataScript.resolve()
	if not bool(data.get("ok", false)):
		_fail(str(data.get("error", "No card data.")))
		return
	if not ClassDB.class_exists("OCGDuel"):
		_fail("The duel engine extension is not loaded in this build.")
		return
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

func _fail(message: String) -> void:
	_failed = message
	_ended = true
	_log_label.text = message
	_title.text = "DUEL UNAVAILABLE"
	_continue_button.disabled = false
	_refresh()

func _process(_delta: float) -> void:
	if _ended or _duel == null:
		return
	var budget := ANSWERS_PER_FRAME
	while budget > 0 and not _ended:
		var progressed := _step_once()
		if not progressed:
			break
		budget -= 1
	_refresh()

func _step_once() -> bool:
	var did := false
	for seat in range(2):
		if _ended:
			break
		var view: Dictionary = _duel.seat_view(seat)
		if not bool(view.get("ok", false)):
			_fail("The seat view was refused: " + str(view.get("error", "")))
			return false
		var bytes: PackedByteArray = view.get("bytes", PackedByteArray())
		var prompt_id := int(view.get("prompt_id", 0))
		var is_retry := bool(view.get("is_retry", false))
		var prompt := PackedByteArray()
		var offset := 0
		while offset + 4 <= bytes.size():
			var length := bytes.decode_u32(offset)
			offset += 4
			if length == 0 or offset + length > bytes.size():
				break
			var kind := bytes[offset]
			if kind == 5 and length >= 2:
				_winner = bytes[offset + 1]
				_ended = true
			elif kind == 40:
				_turns += 1
			elif kind == 91 and length >= 5:
				_lp[bytes[offset + 1]] -= bytes.decode_u32(offset + 2)
			elif kind == 92 and length >= 5:
				_lp[bytes[offset + 1]] += bytes.decode_u32(offset + 2)
			elif kind == 94 and length >= 5:
				_lp[bytes[offset + 1]] = bytes.decode_u32(offset + 2)
			if (kind >= 10 and kind <= 26) or (kind >= 140 and kind <= 143):
				prompt = bytes.slice(offset, offset + length)
			offset += length
		if prompt_id != 0 and not _ended:
			if prompt.is_empty():
				_fail("The host handed out a prompt id with no prompt.")
				return false
			var response: PackedByteArray = _ai[seat].answer(prompt, is_retry)
			if response.is_empty():
				_fail("No answer policy for prompt type %d." % prompt[0])
				return false
			var code: int = _duel.seat_answer(seat, prompt_id, response)
			if code != 0:
				_fail("The seat host refused an answer (code %d, prompt type %d)." % [code, prompt[0]])
				return false
			_answered += 1
			did = true
			if _answered > ANSWER_CAP:
				_fail("The duel did not finish within %d answers." % ANSWER_CAP)
				return false
	return did

func _refresh() -> void:
	_you_lp.text = "YUSEI  %d LP" % max(_lp[0], 0)
	_rival_lp.text = "RIVAL  %d LP" % max(_lp[1], 0)
	if _ended and _winner >= 0 and OS.get_environment("OTN_LOOP_SMOKE") == "1" and not _smoke_done:
		_smoke_done = true
		_run_smoke_finish.call_deferred()
	if _ended and _winner >= 0:
		_turn_label.text = "TURN %d  -  %s WINS" % [_turns, "YUSEI" if _winner == 0 else "RIVAL"]
		_title.text = "DUEL OVER"
		_continue_button.disabled = false
		_continue_button.text = "RETURN TO CRASH TOWN"
	elif _ended:
		_turn_label.text = "DUEL STOPPED"
	else:
		_turn_label.text = "TURN %d  -  %d answers played" % [_turns, _answered]

func _on_continue() -> void:
	QuestManager.visible = true
	LoopState.finish_duel(_winner, _turns)
	get_tree().change_scene_to_file("res://scenes/main.tscn")

func _run_smoke_finish() -> void:
	await QaCapture.shot(self, "qa_02_duel_end")
	print("QA_LOOP_RESULT duel_winner=%d turns=%d answered=%d" % [_winner, _turns, _answered])
	await get_tree().create_timer(0.3).timeout
	_on_continue()
