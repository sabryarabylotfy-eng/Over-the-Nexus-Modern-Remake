extends RefCounted
class_name DuelAi
## The policy both seats use when nobody is giving orders: take the first legal
## action the prompt offers, and when the core retries, pick something it will
## accept.
##
## This is the same policy the seat-surface proof drives with (test_duel.gd and
## native/ocg_bridge/test_bridge.c), kept here so the game answers prompts the
## same way the proof does. It is not a real opponent; it is a legal-move picker.

const IDLE_STREAK_LIMIT := 200

var _idle_to_bp := 0
var _idle_to_ep := 0
var _idle_first := 0xff
var _battle_to_m2 := 0
var _battle_to_ep := 0
var _battle_first := 0xff
var _idle_streak := 0

func answer(prompt: PackedByteArray, is_retry: bool) -> PackedByteArray:
	if prompt.is_empty():
		return PackedByteArray()
	match prompt[0]:
		10: return _battle_command(prompt, is_retry)
		11: return _idle_command(prompt, is_retry)
		16: return _chain(prompt)
		15, 20: return _select_cards(prompt)
		26: return _unselect(prompt)
		21, 25: return _sort(prompt)
		18, 24: return _place(prompt)
		19: return _position(prompt)
		12, 13: return _i32(0)
		14: return PackedByteArray([0])
		23: return _tribute(prompt)
		22: return _four(0, 1, 0, 0)
		140, 141: return _four(1, 1, 0, 0).slice(0, 8)
		142, 143: return _i32(0)
	return PackedByteArray()

func _battle_command(prompt: PackedByteArray, is_retry: bool) -> PackedByteArray:
	var size := prompt.size()
	var offset := 2
	var act := _u32(prompt, offset)
	offset += 4 + act * 19
	var atk := _u32(prompt, offset) if offset + 4 <= size else 0
	offset += 4 + atk * 8
	var to_m2 := prompt[offset] if offset < size else 0
	var to_ep := prompt[offset + 1] if offset + 1 < size else 0
	_battle_to_m2 = to_m2
	_battle_to_ep = to_ep
	if _battle_first == 0xff:
		_battle_first = 1 if atk > 0 else (2 if to_m2 else 3)
	var value := 3
	if is_retry:
		value = _battle_retry()
	elif act > 0:
		value = 5
	elif atk > 0:
		value = 1
	elif to_m2:
		value = 2
	return _i32(value)

func _idle_command(prompt: PackedByteArray, is_retry: bool) -> PackedByteArray:
	var size := prompt.size()
	var offset := 2
	var counts := [0, 0, 0, 0, 0]
	for index in range(5):
		counts[index] = _u32(prompt, offset)
		offset += 4 + counts[index] * (7 if index == 2 else 10)
	var act := _u32(prompt, offset) if offset + 4 <= size else 0
	offset += 4 + act * 19
	var to_bp := prompt[offset] if offset < size else 0
	var to_ep := prompt[offset + 1] if offset + 1 < size else 0
	_idle_to_bp = to_bp
	_idle_to_ep = to_ep
	if _idle_first == 0xff:
		_idle_first = 5 if act > 0 else (0 if counts[0] > 0 else (4 if counts[4] > 0 else (3 if counts[2] > 0 else (6 if to_bp else 7))))
	var value := 7
	if is_retry:
		value = _idle_retry()
	elif act > 0:
		value = 5
	elif counts[0] > 0:
		_idle_streak += 1
		value = 6 if _idle_streak > IDLE_STREAK_LIMIT else 0
	elif counts[4] > 0:
		value = 4
	elif counts[2] > 0:
		value = 3
	elif to_bp:
		value = 6
	if value == 6 or value == 7:
		_idle_streak = 0
	return _i32(value)

func _idle_retry() -> int:
	if _idle_to_ep:
		return 7
	if _idle_to_bp:
		return 6
	return _idle_first if _idle_first != 0xff else 0

func _battle_retry() -> int:
	if _battle_to_ep:
		return 3
	if _battle_to_m2:
		return 2
	return _battle_first if _battle_first != 0xff else 3

func _chain(prompt: PackedByteArray) -> PackedByteArray:
	var forced := prompt[3]
	var count := _u32(prompt, 12)
	return _i32(0 if (forced != 0 and count > 0) else -1)

func _select_cards(prompt: PackedByteArray) -> PackedByteArray:
	var minimum := _u32(prompt, 3)
	var maximum := _u32(prompt, 7)
	var available := _u32(prompt, 11)
	var take := minimum if minimum > 0 else (1 if maximum > 0 else 0)
	if take > available:
		take = available
	var response := PackedByteArray()
	response.resize(8 + 4 * take)
	response.encode_s32(0, 0)
	response.encode_s32(4, take)
	for index in range(take):
		response.encode_s32(8 + 4 * index, index)
	return response

func _unselect(prompt: PackedByteArray) -> PackedByteArray:
	var response := PackedByteArray()
	response.resize(8)
	response.encode_s32(0, -1 if (prompt[2] != 0 or prompt[3] != 0) else 1)
	response.encode_s32(4, 0)
	return response

func _sort(prompt: PackedByteArray) -> PackedByteArray:
	var count := _u32(prompt, 2)
	if count > 64:
		count = 64
	var response := PackedByteArray()
	response.resize(count)
	for index in range(count):
		response[index] = index
	return response

func _place(prompt: PackedByteArray) -> PackedByteArray:
	var player := prompt[1]
	var count := prompt[2]
	var used := _u32(prompt, 3)
	var response := PackedByteArray()
	for index in range(count):
		if index >= 10:
			break
		var placed := false
		for sequence in range(8):
			var bit := (1 << sequence) << 8
			if (used & bit) == 0:
				response.append(player)
				response.append(8)
				response.append(sequence)
				used |= bit
				placed = true
				break
		if not placed:
			for sequence in range(7):
				var bit := 1 << sequence
				if (used & bit) == 0:
					response.append(player)
					response.append(4)
					response.append(sequence)
					used |= bit
					break
	return response

func _position(prompt: PackedByteArray) -> PackedByteArray:
	var positions := prompt[6]
	var value := 2
	if positions & 0x1:
		value = 1
	elif positions & 0x4:
		value = 4
	elif positions & 0x8:
		value = 8
	return _i32(value)

func _tribute(prompt: PackedByteArray) -> PackedByteArray:
	var must := _u32(prompt, 15)
	var offset := 19 + must * 14
	var selectable := _u32(prompt, offset) if offset + 4 <= prompt.size() else 0
	var take := 1 if selectable > 0 else 0
	var response := PackedByteArray()
	response.resize(8 + 4 * take)
	response.encode_s32(0, 0)
	response.encode_s32(4, take)
	if take == 1:
		response.encode_s32(8, 0)
	return response

func _i32(value: int) -> PackedByteArray:
	var response := PackedByteArray()
	response.resize(4)
	response.encode_s32(0, value)
	return response

func _four(a: int, b: int, c: int, d: int) -> PackedByteArray:
	var response := PackedByteArray()
	response.resize(16)
	response.encode_s32(0, a)
	response.encode_s32(4, b)
	response.encode_s32(8, c)
	response.encode_s32(12, d)
	return response

func _u32(buffer: PackedByteArray, offset: int) -> int:
	if offset < 0 or offset + 4 > buffer.size():
		return 0
	return buffer.decode_u32(offset)
