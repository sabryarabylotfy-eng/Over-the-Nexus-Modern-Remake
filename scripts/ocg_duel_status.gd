extends RefCounted
class_name OCGDuelStatus
## The public duel state a player needs: LP, turn, phase and the result.
##
## The engine never sends a "here is the state" message. What it does send is a
## small set of public notifications that the native audience validator already
## allows through (native/ocg_bridge/ocg_audience.c, public_payload_ok):
## MSG_WIN 5, MSG_NEW_TURN 40, MSG_NEW_PHASE 41, MSG_DAMAGE 91, MSG_RECOVER 92,
## MSG_LPUPDATE 94 and MSG_PAY_LPCOST 100. This class reads exactly those shapes
## and nothing else: no card identity, no prompt payload, no seat-private data.
##
## LP starts at 8000 because the native host sets both teams' startingLP to 8000
## (native/ocg_bridge/ocg_bridge.c). The core never sends that number, and it
## does not send a running total either: it reports damage, recoveries, costs and
## - only when a card sets LP directly - an exact resulting value. So LP here is
## the documented start plus every delta the engine reported, with MSG_LPUPDATE
## overriding with the engine's exact number when one arrives. That is the same
## arithmetic the engine did to its own player state, from the engine's own
## messages, not a guess. lp_reported says which players the engine has told us
## anything about.
##
## ONE INSTANCE PER DUEL, SHARED BY BOTH SEATS. The native seat view delivers a
## pumped batch to whichever seat asked for it, so a public notification is
## delivered once, to one seat, not to both. Two independent readers would each
## see half the duel: that is exactly how the first real run reported no LP and
## no winner while the duel had plainly ended.

const MSG_WIN := 5
const MSG_NEW_TURN := 40
const MSG_NEW_PHASE := 41
const MSG_DAMAGE := 91
const MSG_RECOVER := 92
const MSG_LPUPDATE := 94
const MSG_PAY_LPCOST := 100

const STARTING_LP := 8000

## Phase bit values from the pinned core's ocgapi_constants.h. The audience
## validator accepts only these, so an unknown bit is a fault, not a new phase.
const PHASE_NAMES := {
	0x01: "draw",
	0x02: "standby",
	0x04: "main1",
	0x08: "battle start",
	0x10: "battle step",
	0x20: "damage",
	0x40: "damage calculation",
	0x80: "battle end",
	0x100: "main2",
	0x200: "end",
}

var lp: Array[int] = [STARTING_LP, STARTING_LP]
var lp_reported: Array[bool] = [false, false]
var turn := 0
var turn_player := -1
var phase := ""
var winner := -1
var ended := false
var frames_applied := 0
var last_error := ""

## Returns false only for a frame this class claims to understand and cannot.
## A frame of another type is ignored: prompts and card notifications belong to
## the controller, not here.
func apply(frame_type: int, body: PackedByteArray) -> bool:
	match frame_type:
		MSG_LPUPDATE:
			# player byte, then the resulting LP as u32. Zero is a valid state.
			if body.size() != 5:
				return _fail("MSG_LPUPDATE carried %d bytes, not 5." % body.size())
			if int(body[0]) > 1:
				return _fail("MSG_LPUPDATE named player %d." % int(body[0]))
			lp[int(body[0])] = body.decode_u32(1)
			lp_reported[int(body[0])] = true
		MSG_DAMAGE:
			# player, then the damage amount as u32. The engine has already
			# subtracted it from its own player state when it writes this.
			var damaged := _lp_delta(body, "MSG_DAMAGE", true)
			if damaged < 0:
				return false
			lp[damaged] = maxi(0, lp[damaged] - body.decode_u32(1))
			lp_reported[damaged] = true
		MSG_RECOVER:
			var recovered := _lp_delta(body, "MSG_RECOVER")
			if recovered < 0:
				return false
			lp[recovered] = lp[recovered] + body.decode_u32(1)
			lp_reported[recovered] = true
		MSG_PAY_LPCOST:
			var paid := _lp_delta(body, "MSG_PAY_LPCOST")
			if paid < 0:
				return false
			lp[paid] = maxi(0, lp[paid] - body.decode_u32(1))
			lp_reported[paid] = true
		MSG_NEW_TURN:
			if body.size() != 1:
				return _fail("MSG_NEW_TURN carried %d bytes, not 1." % body.size())
			if int(body[0]) > 1:
				return _fail("MSG_NEW_TURN named player %d." % int(body[0]))
			turn += 1
			turn_player = int(body[0])
		MSG_NEW_PHASE:
			if body.size() != 2:
				return _fail("MSG_NEW_PHASE carried %d bytes, not 2." % body.size())
			var phase_bit := body.decode_u16(0)
			if not PHASE_NAMES.has(phase_bit):
				return _fail("MSG_NEW_PHASE carried unknown phase bit 0x%x." % phase_bit)
			phase = str(PHASE_NAMES[phase_bit])
		MSG_WIN:
			# player, then the winner (0, 1, or 2 for a draw).
			if body.size() < 2:
				return _fail("MSG_WIN carried %d bytes, not 2." % body.size())
			var result := int(body[1])
			if result < 0 or result > 2:
				return _fail("MSG_WIN named winner %d." % result)
			ended = true
			winner = result
		_:
			return true
	frames_applied += 1
	return true

## Both delta frames carry a player byte and a u32 amount. Returns the player,
## or -1 with last_error set when the frame is not that shape.
func _lp_delta(body: PackedByteArray, name: String, allow_zero: bool = false) -> int:
	if body.size() != 5:
		last_error = "%s carried %d bytes, not 5." % [name, body.size()]
		return -1
	if int(body[0]) > 1:
		last_error = "%s named player %d." % [name, int(body[0])]
		return -1
	if not allow_zero and body.decode_u32(1) == 0:
		last_error = "%s carried a zero amount." % name
		return -1
	return int(body[0])

func to_ui() -> Dictionary:
	return {
		"lp": [lp[0], lp[1]],
		"lp_reported": [lp_reported[0], lp_reported[1]],
		"turn": turn,
		"turn_player": turn_player,
		"phase": phase,
		"winner": winner,
		"ended": ended,
	}

## One line for the field. Empty until the engine has said something.
func summary(viewer: int = 0) -> String:
	var parts: Array[String] = []
	if turn > 0:
		parts.append("Turn %d" % turn)
	if not phase.is_empty():
		parts.append(phase.to_upper())
	if turn_player >= 0:
		parts.append("your turn" if turn_player == viewer else "rival's turn")
	return " · ".join(parts)

## The result line, or an empty string while the duel is still running.
func result_line(viewer: int = 0) -> String:
	if not ended:
		return ""
	if winner == 2:
		return "DUEL OVER — DRAW"
	return "DUEL OVER — YOU WIN" if winner == viewer else "DUEL OVER — RIVAL WINS"

func _fail(reason: String) -> bool:
	last_error = reason
	return false
