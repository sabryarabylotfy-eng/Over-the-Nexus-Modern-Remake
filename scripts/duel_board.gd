extends RefCounted
class_name DuelBoard
## A plain board state for the duel screen, built only from the messages the
## seat surface hands over.
##
## Nothing here queries the engine: the extension no longer offers a field query,
## so the board is a running total of what the duel said out loud. Every reader
## below was taken from the pinned core's own writer.

const MSG_NEW_TURN := 40
const MSG_MOVE := 50
const MSG_NEW_PHASE := 41
const MSG_DRAW := 90
const MSG_DAMAGE := 91
const MSG_RECOVER := 92

const LOC_DECK := 0x01
const LOC_HAND := 0x02
const LOC_MZONE := 0x04
const LOC_SZONE := 0x08
const LOC_GY := 0x10

const START_LP := 8000

var lp := [START_LP, START_LP]
var hand: Array = [[], []]
var monsters := [0, 0]
## Zone grids for the board view. Each entry is {} when the slot is empty, or
## {"code": int, "up": bool}. A hidden code is 0: the audience filter zeroes the
## identity of a set or face-down card for the seat that may not see it, so the
## view draws a back instead of a face. The slot is the sequence the core wrote
## in MSG_MOVE, not a position this code invented.
var mzones := [[{}, {}, {}, {}, {}], [{}, {}, {}, {}, {}]]
var szones := [[{}, {}, {}, {}, {}], [{}, {}, {}, {}, {}]]
var spells := [0, 0]
var graves := [0, 0]
var turn_player := 0
var turns := 0
## Deck and phase, for the board's corners and banner.
var deck := [40, 40]
var phase := ""
var last_message := ""

## batch_seat is the seat whose view these events came from. Each seat's batch
## only carries its own draws and its own moves, so a board fed both batches
## without saying which is which counts every draw twice and puts the rival's
## zeroed copies into his hand.
func ingest(events: Array, batch_seat: int = 0) -> void:
	for event in events:
		if str(event.get("kind", "")) != "raw_message":
			continue
		var message_type := int(event.get("type", -1))
		var body: PackedByteArray = event.get("body", PackedByteArray())
		match message_type:
			MSG_NEW_TURN:
				if body.size() >= 1:
					turn_player = int(body[0])
					turns += 1
			MSG_DRAW:
				_draw(body, batch_seat)
			MSG_NEW_PHASE:
				_phase(body)
			MSG_MOVE:
				_move(body, batch_seat)
			MSG_DAMAGE:
				if body.size() >= 5:
					lp[int(body[0])] = max(0, int(lp[int(body[0])]) - int(body.decode_u32(1)))
					last_message = "%s takes %d damage" % [_seat_name(int(body[0])), int(body.decode_u32(1))]
			MSG_RECOVER:
				if body.size() >= 5:
					lp[int(body[0])] = int(lp[int(body[0])]) + int(body.decode_u32(1))
					last_message = "%s gains %d LP" % [_seat_name(int(body[0])), int(body.decode_u32(1))]

func _phase(body: PackedByteArray) -> void:
	# MSG_NEW_PHASE carries a u16 phase and nothing else (processor.cpp:2793), so
	# there is no player byte in front of it.
	if body.size() < 2:
		return
	match int(body.decode_u16(0)):
		0x01: phase = "DRAW"
		0x02: phase = "STANDBY"
		0x04: phase = "MAIN 1"
		0x08: phase = "BATTLE START"
		0x10: phase = "BATTLE STEP"
		0x20: phase = "BATTLE"
		0x40: phase = "MAIN 2"
		0x80: phase = "END"
		_: phase = ""


func _seat_name(seat: int) -> String:
	return "Yusei" if seat == 0 else "Rival"

func _draw(body: PackedByteArray, batch_seat: int) -> void:
	# MSG_DRAW: player u8, count u32, then count entries of code u32, position u32.
	if body.size() < 5:
		return
	var player := int(body[0])
	var count := int(body.decode_u32(1))
	if body.size() < 5 + count * 8:
		return
	if player != batch_seat:
		return
	deck[player] = max(0, int(deck[player]) - count)
	for index in range(count):
		var code := int(body.decode_u32(5 + index * 8))
		# His own draw carries real codes; the rival's carries a count and a zero,
		# because the identity of a card in the rival's hand is not ours to know.
		(hand[player] as Array).append(code if player == 0 else 0)

func _move(body: PackedByteArray, batch_seat: int) -> void:
	# MSG_MOVE: code u32, from (controller u8, location u8, sequence u32, position u32),
	# to (the same four), reason u32. 29 bytes with the type byte, per the core.
	if body.size() < 25:
		return
	var code := int(body.decode_u32(0))
	var from_controller := int(body[4])
	var from_location := int(body[5])
	var from_sequence := int(body.decode_u32(6))
	var to_controller := int(body[14])
	var to_location := int(body[15])
	var to_sequence := int(body.decode_u32(16))
	var to_position := int(body.decode_u32(20))
	# A move between the two seats belongs to neither batch's own board: applying
	# it from both would count it twice, so each batch only carries its own.
	if from_controller != batch_seat or to_controller != batch_seat:
		return
	_leave(from_controller, from_location, from_sequence, code)
	_arrive(to_controller, to_location, to_sequence, code, to_position)

func _zone_grid(controller: int, location: int) -> Array:
	if location == LOC_MZONE:
		return mzones[controller]
	if location == LOC_SZONE:
		return szones[controller]
	return []


func _leave(controller: int, location: int, sequence: int, code: int) -> void:
	if controller < 0 or controller > 1:
		return
	var grid := _zone_grid(controller, location)
	if not grid.is_empty() and sequence >= 0 and sequence < grid.size():
		grid[sequence] = {}
	match location:
		LOC_DECK:
			deck[controller] = max(0, int(deck[controller]) - 1)
		LOC_MZONE:
			monsters[controller] = max(0, int(monsters[controller]) - 1)
		LOC_SZONE:
			spells[controller] = max(0, int(spells[controller]) - 1)
		LOC_GY:
			graves[controller] = max(0, int(graves[controller]) - 1)
		LOC_HAND:
			if controller == 0:
				var index := (hand[0] as Array).find(code)
				if index >= 0:
					(hand[0] as Array).remove_at(index)
			elif not (hand[1] as Array).is_empty():
				(hand[1] as Array).pop_back()

func _arrive(controller: int, location: int, sequence: int, code: int, position: int) -> void:
	if controller < 0 or controller > 1:
		return
	var grid := _zone_grid(controller, location)
	if not grid.is_empty() and sequence >= 0 and sequence < grid.size():
		# A position bit of 0x1 (face-up attack) or 0x4 (face-up defense) is the
		# only public reading: the core writes those when the card is visible.
		grid[sequence] = {"code": code, "up": (position & 0x5) != 0}
	match location:
		LOC_MZONE:
			monsters[controller] = int(monsters[controller]) + 1
		LOC_SZONE:
			spells[controller] = int(spells[controller]) + 1
		LOC_GY:
			graves[controller] = int(graves[controller]) + 1
		LOC_HAND:
			if controller == 0:
				if code != 0:
					(hand[0] as Array).append(code)
			else:
				(hand[1] as Array).append(0)
