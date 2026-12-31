extends RefCounted
class_name OCGDuelStatus
## The public duel state a player needs: LP, turn, phase and the result.
##
## The engine never sends a "here is the state" message. What it does send, to
## both seats, is a small set of public notifications that the native audience
## validator already allows through (native/ocg_bridge/ocg_audience.c,
## public_payload_ok): MSG_WIN 5, MSG_NEW_TURN 40, MSG_NEW_PHASE 41 and
## MSG_LPUPDATE 94. This class reads exactly those four shapes and nothing
## else: no card identity, no prompt payload, no seat-private data.
##
## LP starts at 8000 because the native host sets both teams' startingLP to
## 8000 (native/ocg_bridge/ocg_bridge.c). The core does not report that value,
## so it is a documented host constant here, not a guess; every later value
## comes from a MSG_LPUPDATE frame, and lp_reported says which players the
## engine has actually reported.

const MSG_WIN := 5
const MSG_NEW_TURN := 40
const MSG_NEW_PHASE := 41
const MSG_LPUPDATE := 94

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
