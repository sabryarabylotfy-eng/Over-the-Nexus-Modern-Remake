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
const MSG_DRAW := 90
const MSG_DAMAGE := 91
const MSG_RECOVER := 92

const LOC_HAND := 0x02
const LOC_MZONE := 0x04
const LOC_SZONE := 0x08
const LOC_GY := 0x10

const START_LP := 8000

var lp := [START_LP, START_LP]
var hand: Array = [[], []]
var monsters := [0, 0]
var spells := [0, 0]
var graves := [0, 0]
var turn_player := 0
var turns := 0
var last_message := ""

## allow_codes is false for the seat this screen is not playing: its counts are
## public, its card identities are not, and they are never stored here.
func ingest(events: Array, allow_codes: bool = true) -> void:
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
				_draw(body, allow_codes)
			MSG_MOVE:
				_move(body)
			MSG_DAMAGE:
				if body.size() >= 5:
					lp[int(body[0])] = max(0, int(lp[int(body[0])]) - int(body.decode_u32(1)))
					last_message = "%s takes %d damage" % [_seat_name(int(body[0])), int(body.decode_u32(1))]
			MSG_RECOVER:
				if body.size() >= 5:
					lp[int(body[0])] = int(lp[int(body[0])]) + int(body.decode_u32(1))
					last_message = "%s gains %d LP" % [_seat_name(int(body[0])), int(body.decode_u32(1))]

func _seat_name(seat: int) -> String:
	return "Yusei" if seat == 0 else "Rival"

func _draw(body: PackedByteArray, allow_codes: bool) -> void:
	# MSG_DRAW: player u8, count u32, then count entries of code u32, position u32.
	if body.size() < 5:
		return
	var player := int(body[0])
	var count := int(body.decode_u32(1))
	if body.size() < 5 + count * 8:
		return
	for index in range(count):
		var code := int(body.decode_u32(5 + index * 8))
		# The count is public for both seats; the codes are only real for his.
		(hand[player] as Array).append(code if (player == 0 and allow_codes) else 0)

func _move(body: PackedByteArray) -> void:
	# MSG_MOVE: code u32, from (controller u8, location u8, sequence u32, position u32),
	# to (the same four), reason u32. 29 bytes with the type byte, per the core.
	if body.size() < 25:
		return
	var code := int(body.decode_u32(0))
	var from_controller := int(body[4])
	var from_location := int(body[5])
	var to_controller := int(body[14])
	var to_location := int(body[15])
	_leave(from_controller, from_location, code)
	_arrive(to_controller, to_location, code)

func _leave(controller: int, location: int, code: int) -> void:
	if controller < 0 or controller > 1:
		return
	match location:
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

func _arrive(controller: int, location: int, code: int) -> void:
	if controller < 0 or controller > 1:
		return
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
