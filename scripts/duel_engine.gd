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
const Policy = preload("res://scripts/duel_loop_policy.gd")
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
var _controller
var _policy
var _choice_counts := {}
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
	_policy = Policy.new()
	_controller = Controller.new()
	if not _controller.attach(_duel, seed_value):
		_fail("The duel controller refused the duel: " + str(_controller.message))
		return

func _trace_counts() -> void:
	if OS.get_environment("OTN_CONTROLLER_TRACE") == "1" and _controller != null:
		print("CONTROLLER_MESSAGE_COUNTS ", _controller.debug_message_counts)

func _fail(message: String) -> void:
	_trace_counts()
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
	# Every read and every answer goes through the controller, which reads the
	# seats through seat_view() and answers through seat_answer().
	var view: Dictionary = _controller.poll()
	var state := str(view.get("state", ""))
	if state == "ended":
		_winner = 0
		_ended = true
		return false
	if state == "error" or state == "unsupported" or state == "unavailable":
		_fail(str(view.get("message", "The controller stopped: " + state)))
		return false
	if state != "awaiting_choice":
		return true
	var answered_this_step := false
	if OS.get_environment("OTN_TRACE_PROMPT") == "1" and _answered < 200:
		var pr0: Dictionary = _controller.get("_prompt")
		print("PROMPT kind=%s player=%s pid=%s opts0=%d opts1=%d" % [str(pr0.get("kind", "?")), str(pr0.get("player", "?")), str(_controller.get("_prompt_id")), _controller.option_ids(0).size(), _controller.option_ids(1).size()])
	for seat in range(2):
		var ids: Array = _controller.option_ids(seat)
		if ids.is_empty():
			continue
		var chosen_id: String = _policy.pick(ids)
		var bucket: String = chosen_id.split(":")[0] + ":" + (chosen_id.split(":")[1] if chosen_id.split(":").size() > 1 else "")
		_choice_counts[bucket] = int(_choice_counts.get(bucket, 0)) + 1
		if OS.get_environment("OTN_CONTROLLER_TRACE") == "1" and _answered == 20000:
			print("CHOICE_COUNTS ", _choice_counts)
		if String(chosen_id).begins_with("select_card") and _answered < 400:
			var hex3 := ""
			var pr: Dictionary = _controller.get("_prompt")
			print("B select_card seat=%d player=%d pid=%d chosen=%s opts=%s" % [seat, int(pr.get("player", -1)), int(_controller.get("_prompt_id")), chosen_id, str(ids)])
		var result: Dictionary = _controller.choose_for_seat(seat, chosen_id)
		if not bool(result.get("ok", false)):
			_fail("The controller refused the choice: " + str(result.get("error", "unknown")))
			return false
		if OS.get_environment("OTN_CONTROLLER_TRACE") == "1" and _answered % 10000 == 0:
			_trace_counts()
			print("CHOICE_COUNTS ", _choice_counts)
		if OS.get_environment("OTN_TRACE_POLICY") == "1" and _answered % 500 == 0:
			print("CHOICE %d %s" % [_answered, String(result.get("option", {}).get("id", "?"))])
		if OS.get_environment("OTN_TRACE_BYTES") == "1" and _answered < 8:
			var hex2 := ""
			for byte in result.get("response", PackedByteArray()):
				hex2 += "%02x" % byte
			print("B id=%s bytes=%s" % [String(result.get("option", {}).get("id", "?")), hex2])
		_answered += 1
		answered_this_step = true
		if _answered > ANSWER_CAP:
			_fail("The duel did not finish within %d answers." % ANSWER_CAP)
			return false
	return answered_this_step

func _refresh() -> void:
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
		_turn_label.text = "%d answers played" % _answered

func _on_continue() -> void:
	QuestManager.visible = true
	LoopState.finish_duel(_winner, _turns)
	get_tree().change_scene_to_file("res://scenes/main.tscn")

func _run_smoke_finish() -> void:
	await QaCapture.shot(self, "qa_02_duel_end")
	print("QA_LOOP_RESULT duel_winner=%d turns=%d answered=%d" % [_winner, _turns, _answered])
	await get_tree().create_timer(0.3).timeout
	_on_continue()
