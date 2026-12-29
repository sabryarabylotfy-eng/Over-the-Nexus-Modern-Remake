extends RefCounted
class_name DuelSeatSource
## Real engine state for the duel field, through the sanitized seat surface.
##
## Seat 0 is the human and seat 1 is the opponent: the seat is fixed at open()
## and never swapped, whatever the coin toss does. Everything here comes from
## OCGDuelSession.poll_seat(), so this layer only ever sees the view the host
## built for its own seat. A prompt is bound to the host's prompt_id; an answer
## carries that id back, and the host refuses a stale, duplicate, replayed or
## other-seat submission.
##
## What this layer does not do is render every prompt family. It renders the two
## menu prompts (battle and idle). Any other prompt becomes a fail-closed state:
## a named message, no options, and no submission. That is deliberate - a field
## that guessed at an unverified family would answer the engine wrongly.

const Session = preload("res://scripts/ocg_duel_session.gd")
const Shape = preload("res://scripts/ocg_answer_shape.gd")

const MSG_WIN := 5
const MSG_DRAW := 90

var available := false
var message := ""
var phase := "unavailable"
var hand: Array[int] = []
var prompt: Dictionary = {}
var prompt_id := 0
var seat := 0
var winner := -1
var deck_count := 0
var rival_hand := 0

var _duel: Object = null
var _session = Session.new()
var _draw_cursor := 0

func open(seed_value: int, deck: Array, scripts_dir: String, cards_bin: String, play_seat := 0) -> bool:
	seat = play_seat
	hand.clear()
	prompt = {}
	prompt_id = 0
	winner = -1
	if seat != 0 and seat != 1:
		phase = "unavailable"
		message = "Seat must be 0 (human) or 1 (opponent)."
		return false
	if not ClassDB.class_exists("OCGDuel"):
		phase = "unavailable"
		message = "The native duel extension is not loaded, so the field stays a preview."
		return false
	_duel = ClassDB.instantiate("OCGDuel")
	if not bool(_duel.call("open", seed_value, scripts_dir, cards_bin)):
		phase = "error"
		message = "The engine refused to open: %s" % str(_duel.call("last_error"))
		return false
	var packed := PackedInt32Array(deck)
	if not bool(_duel.call("add_deck", 0, packed)) or not bool(_duel.call("add_deck", 1, packed)):
		phase = "error"
		message = "The engine refused the deck: %s" % str(_duel.call("last_error"))
		return false
	_duel.call("start")
	if not bool(_duel.call("seat_open", seed_value)):
		phase = "error"
		message = "The seat host refused to open: %s" % str(_duel.call("last_error"))
		return false
	deck_count = deck.size()
	available = true
	phase = "ready"
	message = "Real duel open, seed %d. Seat %d." % [seed_value, seat]
	return true

## Reads one seat view. Own draws become the hand; a menu prompt becomes a
## question; every other prompt family fails closed.
func poll() -> void:
	if not available:
		return
	var result: Dictionary = _session.poll_seat(_duel, seat)
	if not bool(result.get("ok", false)):
		phase = "error"
		message = "The seat session rejected the view: %s" % str(result.get("error", "unknown error"))
		return
	if int(result.get("seat", -1)) != seat:
		phase = "error"
		message = "The session returned a view for another seat."
		return
	prompt = {}
	prompt_id = 0
	var events: Array = result.get("events", [])
	var saw_prompt := false
	for event in events:
		if str(event.get("kind", "")) == "prompt":
			var decoded: Dictionary = event.get("prompt", {})
			var owner := int(decoded.get("player", -1))
			if owner != seat:
				phase = "error"
				message = "A prompt owned by player %d reached seat %d. Nothing was shown or submitted." % [owner, seat]
				return
			if saw_prompt:
				phase = "error"
				message = "More than one prompt reached seat %d in one view." % seat
				return
			prompt = decoded.duplicate(true)
			prompt_id = int(result.get("prompt_id", 0))
			if prompt_id <= 0:
				phase = "error"
				message = "The host supplied no prompt_id for this prompt."
				return
			saw_prompt = true
			continue
		var message_type := int(event.get("type", -1))
		if message_type == MSG_WIN:
			winner = int(_win_player(event))
			phase = "ended"
			message = "The duel has ended."
			prompt = {}
			prompt_id = 0
			return
		if message_type == MSG_DRAW:
			_collect_draw(event.get("body", PackedByteArray()))
			continue
		if Shape.is_prompt_type(message_type):
			# A prompt family the field does not render. Named, refused, and no
			# answer is sent: the engine waits rather than receiving a guess.
			prompt = {"kind": "unsupported", "type": message_type}
			prompt_id = 0
			phase = "unsupported"
			message = "Seat %d was asked prompt type %d, which this field does not render. No answer was submitted." % [seat, message_type]
			return
	if saw_prompt:
		phase = "prompt"
		message = _prompt_message()
	else:
		phase = "ready"
		message = "Seat %d engine state read; no choice is being requested." % seat

## Own draws only: a MSG_DRAW frame whose player byte is this seat carries the
## codes this seat is allowed to see. Anything else is ignored here.
func _collect_draw(body_value: Variant) -> void:
	if typeof(body_value) != TYPE_PACKED_BYTE_ARRAY:
		return
	var body: PackedByteArray = body_value
	if body.size() < 5 or int(body[0]) != seat:
		return
	var count := body.decode_u32(1)
	# MSG_DRAW writes a 32-bit code and a 32-bit position for every card, so an
	# entry is eight bytes. Reading four-byte entries silently found nothing,
	# which is exactly the sort of guess that makes a hand look empty.
	if 5 + count * 8 != body.size():
		return
	for index in range(count):
		hand.append(body.decode_u32(5 + index * 8))

func _win_player(event: Dictionary) -> int:
	var body_value: Variant = event.get("body", PackedByteArray())
	if typeof(body_value) == TYPE_PACKED_BYTE_ARRAY and (body_value as PackedByteArray).size() >= 1:
		return int((body_value as PackedByteArray)[0])
	return -1

func _prompt_message() -> String:
	var kind := str(prompt.get("kind", ""))
	if kind == "idle":
		return "Main phase: your move."
	if kind == "battle":
		return "Battle phase: choose an attack, or end the phase."
	return "Seat %d is being asked a %s prompt." % [seat, kind]

## Idle and battle answers only, and only through the seat API with the prompt id
## the host handed out. action_type follows the core's command encoding.
func answer_menu(action_type: int, index := 0) -> Dictionary:
	if phase != "prompt" or prompt_id <= 0:
		return {"ok": false, "error": "No prompt is awaiting an answer."}
	var kind := str(prompt.get("kind", ""))
	var encoded: Dictionary
	if kind == "idle":
		encoded = _session.encode_idle_choice(prompt, action_type, index)
	elif kind == "battle":
		encoded = _session.encode_battle_choice(prompt, action_type, index)
	else:
		return {"ok": false, "error": "This field does not answer %s prompts." % kind}
	if not bool(encoded.get("ok", false)):
		return {"ok": false, "error": str(encoded.get("error", "the session refused the choice"))}
	var used := prompt_id
	var result: Dictionary = _session.answer(_duel, seat, used, encoded.get("response", PackedByteArray()))
	if not bool(result.get("ok", false)):
		phase = "error"
		message = "The seat host refused seat %d prompt %d: %s" % [seat, used, str(result.get("error", ""))]
		return {"ok": false, "error": message}
	prompt = {}
	prompt_id = 0
	phase = "ready"
	message = "Answer sent for seat %d prompt %d. Poll for the engine's next state." % [seat, used]
	return {"ok": true, "prompt_id": used, "error": ""}

## The state dictionary the field draws. Only what this seat may see.
func field_state() -> Dictionary:
	return {
		"player": {"lp": 4000, "hand": hand.duplicate(), "zones": {}, "deck": deck_count, "extra": 0},
		"rival": {"lp": 4000, "hand_count": rival_hand, "zones": {}, "deck": 0, "extra": 0},
	}
