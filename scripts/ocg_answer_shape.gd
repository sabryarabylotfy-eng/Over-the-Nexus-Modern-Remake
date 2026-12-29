extends RefCounted
class_name OCGAnswerShape
## The native host's answer rules, in one place.
##
## The controller, the fake host used by the GDScript tests, and the real host in
## native/ocg_bridge/ocg_seat.c must agree about how many bytes each prompt type
## accepts. They did not: the controller answered MSG_SELECT_OPTION with four
## bytes where the core reads one, and it answered a min=0 MSG_SELECT_CARD decline
## with eight where the host demanded twelve. Both were invisible to the test
## suite because the fake accepted any non-empty payload.
##
## This module is the GDScript copy of the host's rules, mirroring
## ocg_seat.c is_prompt_type() and ocg_seat_check_answer_shape(). The controller
## validates every answer against it before submitting, so a wrong length fails
## with a clear message instead of a host refusal. The fake host validates with the
## same functions, so a drift between the two shows up as a failing test rather
## than as a stalled duel. The C host keeps its own check: two independent copies
## of one rule is the point, and the range rules below are what the C side now
## enforces too.

## Prompt types the core waits on a response for. Mirrors is_prompt_type() in
## native/ocg_bridge/ocg_host.c. The controller and the fake both derive from
## this list, so a type the host does not treat as a prompt cannot be treated as
## one by either of them.
const PROMPT_TYPES := [
	10, 11, 12, 13, 14, 15, 16, 18, 19,
	20, 21, 22, 23, 24, 25, 26,
	140, 141, 142, 143,
]

## Answers with one fixed length, from the pinned core's own readers.
const FIXED_LENGTH := {
	10: 4,   # MSG_SELECT_BATTLECMD: u32 command | index << 16
	11: 4,   # MSG_SELECT_IDLECMD
	12: 4,   # MSG_SELECT_EFFECTYN: u32 1 or 0
	13: 4,   # MSG_SELECT_YESNO
	14: 4,   # MSG_SELECT_OPTION: the core reads a u32 index
	16: 4,   # MSG_SELECT_CHAIN: u32 index, or -1 to pass
	19: 4,   # MSG_SELECT_POSITION: u32 position bit
	22: 16,  # MSG_SELECT_COUNTER
	26: 8,   # MSG_SELECT_UNSELECT_CARD
	140: 8,  # MSG_ANNOUNCE_RACE
	141: 8,  # MSG_ANNOUNCE_ATTRIB
	142: 4,  # MSG_ANNOUNCE_CARD
	143: 4,  # MSG_ANNOUNCE_NUMBER
}

static func is_prompt_type(message_type: int) -> bool:
	return PROMPT_TYPES.has(message_type)

## The byte lengths this prompt type accepts, as {ok, min, max, step}.
## min == max means one exact length. Anything this module does not know is
## refused rather than guessed.
static func allowed_length(message_type: int, prompt: Dictionary) -> Dictionary:
	if FIXED_LENGTH.has(message_type):
		var exact := int(FIXED_LENGTH[message_type])
		return {"ok": true, "min": exact, "max": exact, "step": exact}
	if message_type == 15 or message_type == 20:
		# MSG_SELECT_CARD and MSG_SELECT_TRIBUTE: int32 count, then that many
		# int32 candidate indices. The count must sit inside the range the engine
		# asked for, so the answer is 8 + min*4 through 8 + max*4, four bytes at
		# a time. The host used to demand exactly one count, which refused every
		# legal answer that was not min cards long - including declining when
		# min was 0.
		var minimum := int(prompt.get("min", 0))
		var maximum := int(prompt.get("max", 0))
		if maximum < minimum or minimum < 0:
			return {"ok": false, "min": 0, "max": 0, "step": 1,
				"error": "the prompt's selection range is unsatisfiable"}
		# A cancelable prompt also accepts the bare int32 -1 that means "none of
		# them", which is four bytes rather than a count followed by indices.
		var lowest := 4 if bool(prompt.get("cancelable", false)) else 8 + minimum * 4
		return {"ok": true, "min": lowest, "max": 8 + maximum * 4, "step": 4}
	if message_type == 18 or message_type == 24:
		# MSG_SELECT_PLACE and MSG_SELECT_DISFIELD: one (player, location,
		# sequence) triple per requested placement.
		var count := int(prompt.get("count", 0))
		return {"ok": true, "min": count * 3, "max": count * 3, "step": 3}
	if message_type == 21 or message_type == 25:
		var counter_count := int(prompt.get("count", 0))
		return {"ok": true, "min": counter_count, "max": counter_count, "step": 1}
	if message_type == 23:
		var selectable := int(prompt.get("selectable", 1))
		if selectable <= 0:
			return {"ok": true, "min": 8, "max": 8, "step": 4}
		return {"ok": true, "min": 12, "max": 12, "step": 4}
	return {"ok": false, "min": 0, "max": 0, "step": 1,
		"error": "prompt type %d has no verified answer shape" % message_type}

## The numbers a length rule needs, read from the wire layout the host reads.
## The offsets are the same ones ocg_seat_check_answer_shape() uses: the frame's
## four-byte length prefix is not part of the body handed in here, so the player
## byte sits at body[0] and the fields follow it.
static func facts_from_body(message_type: int, body: PackedByteArray) -> Dictionary:
	var facts := {}
	if message_type == 15 or message_type == 20:
		if body.size() >= 14:
			facts["cancelable"] = int(body[1]) != 0
			facts["min"] = body.decode_u32(2)
			facts["max"] = body.decode_u32(6)
			facts["count"] = body.decode_u32(10)
	elif message_type == 18 or message_type == 24 or message_type == 21 or message_type == 25:
		if body.size() >= 2:
			facts["count"] = int(body[1])
	elif message_type == 23:
		if body.size() >= 15:
			facts["selectable"] = 1
	return facts

## Whether this response is a length the host would accept for this prompt.
static func validate(message_type: int, prompt: Dictionary, response: PackedByteArray) -> Dictionary:
	var rule := allowed_length(message_type, prompt)
	if not bool(rule.get("ok", false)):
		return rule
	var length := response.size()
	var low := int(rule["min"])
	var high := int(rule["max"])
	var step := int(rule["step"])
	if length < low or length > high:
		return {"ok": false, "min": low, "max": high, "step": step,
			"error": "the answer is %d bytes; prompt type %d accepts %d to %d" % [length, message_type, low, high]}
	if step > 1 and (length - low) % step != 0:
		return {"ok": false, "min": low, "max": high, "step": step,
			"error": "the answer is %d bytes; prompt type %d steps in %d bytes from %d" % [length, message_type, step, low]}
	return {"ok": true, "min": low, "max": high, "step": step, "error": ""}
