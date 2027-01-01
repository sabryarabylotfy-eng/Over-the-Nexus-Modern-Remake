extends SceneTree
## The engine prompt families this controller used to refuse, and the two that
## stay refused on purpose.
##
## Covered here: SORT_CHAIN (21), SELECT_COUNTER (22), SELECT_SUM (23),
## SELECT_DISFIELD (24), SORT_CARD (25), ROCK_PAPER_SCISSORS (132),
## ANNOUNCE_RACE (140), ANNOUNCE_ATTRIB (141) and ANNOUNCE_NUMBER (143).
## Still refused: MSG_REQUEST_DECK (8), which the pinned core never writes, and
## ANNOUNCE_CARD (142), whose valid answer needs the core's own card database.
##
## Every frame is built from the pinned writer in playerop.cpp, and the fake
## host re-checks each answer with the same arithmetic the pinned reader uses.
## That second part matters: a controller that sent the right shape with the
## wrong meaning would otherwise be accepted by a fake host that only counted
## bytes.
##
## Run: godot --headless --path . --script res://tests/duel_controller_prompt_families_smoke.gd

const Controller = preload("res://scripts/duel_controller.gd")

const MZONE := 4
const SZONE := 8

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _expect(condition: bool, label: String) -> void:
	if condition:
		print("PASS: " + label)
		return
	failures += 1
	print("FAIL: " + label)

func _choose(controller: Variant, option_id: String) -> Dictionary:
	return controller.choose(option_id, controller.current_prompt_id())

func _contains_internal_fields(value: Variant) -> bool:
	if typeof(value) == TYPE_PACKED_BYTE_ARRAY:
		return true
	if value is Dictionary:
		for key in ["response_bytes", "response_index", "sequence", "position", "controller", "location"]:
			if value.has(key):
				return true
		for key in value:
			if _contains_internal_fields(value[key]):
				return true
	elif value is Array:
		for item in value:
			if _contains_internal_fields(item):
				return true
	return false

# ---------------------------------------------------------------- fake host

class FakeDuel:
	extends RefCounted
	var batches: Array[PackedByteArray] = []
	var responses: Array[PackedByteArray] = []
	var next_prompt_id := 500
	var pending_prompt_id := 0
	var pending_prompt_seat := -1
	var pending_prompt_type := -1
	var pending_prompt_body := PackedByteArray()
	var view_calls := 0

	const PROMPT_TYPES := [8, 10, 11, 12, 13, 14, 15, 16, 18, 19, 20, 21, 22, 23, 24, 25, 26, 132, 140, 141, 142, 143]

	func seat_view(seat: int) -> Dictionary:
		view_calls += 1
		var batch: PackedByteArray = batches.pop_front() if not batches.is_empty() else PackedByteArray()
		var prompt_id := 0
		if batch.size() >= 6:
			var message_type := int(batch[4])
			if PROMPT_TYPES.has(message_type):
				prompt_id = next_prompt_id
				next_prompt_id += 1
				pending_prompt_id = prompt_id
				pending_prompt_seat = int(batch[5])
				pending_prompt_type = message_type
				pending_prompt_body = batch.slice(5)
		return {"ok": true, "bytes": batch, "prompt_id": prompt_id, "is_retry": false, "seat": seat, "error": ""}

	func seat_answer(seat: int, prompt_id: int, data: PackedByteArray) -> int:
		if seat < 0 or seat > 1 or seat != pending_prompt_seat:
			return 2
		if prompt_id <= 0 or prompt_id != pending_prompt_id:
			return 3
		if data.is_empty():
			return 4
		var ok := true
		match pending_prompt_type:
			21, 25:
				ok = _valid_sort(data)
			22:
				ok = _valid_counter(data)
			23:
				ok = _valid_sum(data)
			18, 24:
				ok = _valid_place(data)
			132:
				ok = _valid_rps(data)
			140:
				ok = _valid_race(data)
			141:
				ok = _valid_attrib(data)
			143:
				ok = _valid_number(data)
		if not ok:
			return 4
		responses.append(data)
		pending_prompt_id = 0
		pending_prompt_seat = -1
		pending_prompt_type = -1
		return 0

	## playerop.cpp:876 reads one int8 per candidate: -1 means "do not sort",
	## anything else has to be a permutation of 0..count-1 (playerop.cpp:870-880).
	func _valid_sort(data: PackedByteArray) -> bool:
		if pending_prompt_body.size() < 5:
			return false
		var count := pending_prompt_body.decode_u32(1)
		if data.size() == 1 and data.decode_s8(0) == -1:
			return true
		if data.size() != count:
			return false
		var seen := {}
		for index in range(count):
			var value := data.decode_s8(index)
			if value < 0 or value >= count or seen.has(value):
				return false
			seen[value] = true
		return true

	## playerop.cpp:769-782 reads one int16 per candidate: none above what the
	## card holds, and the total exactly the requested count.
	func _valid_counter(data: PackedByteArray) -> bool:
		if pending_prompt_body.size() < 9:
			return false
		var needed := pending_prompt_body.decode_u16(3)
		var candidates := pending_prompt_body.decode_u32(5)
		if data.size() != candidates * 2:
			return false
		var total := 0
		for index in range(candidates):
			var placed := data.decode_s16(index * 2)
			var held := pending_prompt_body.decode_u16(9 + index * 9 + 7)
			if placed < 0 or placed > held:
				return false
			total += placed
		return total == needed

	## playerop.cpp:815-845: the pick count inside min..max, the indexes inside
	## the selectable list, and the sum equation over mandatory plus chosen cards.
	func _valid_sum(data: PackedByteArray) -> bool:
		if pending_prompt_body.size() < 14:
			return false
		if data.size() < 8 or data.decode_s32(0) != 0:
			return false
		var mode := int(pending_prompt_body[1])
		var acc := pending_prompt_body.decode_u32(2)
		var minimum := pending_prompt_body.decode_u32(6)
		var maximum := pending_prompt_body.decode_u32(10)
		var must_count := pending_prompt_body.decode_u32(14)
		var selectable_at := 14 + 4 + must_count * 18
		if selectable_at + 4 > pending_prompt_body.size():
			return false
		var selectable := pending_prompt_body.decode_u32(selectable_at)
		var entries_at := selectable_at + 4
		var chosen := data.decode_u32(4)
		if data.size() != 8 + chosen * 4:
			return false
		var params: Array[int] = []
		for index in range(must_count):
			params.append(pending_prompt_body.decode_s32(14 + 4 + index * 18 + 14))
		var seen := {}
		for index in range(chosen):
			var pick := data.decode_u32(8 + index * 4)
			if pick >= selectable or seen.has(pick):
				return false
			seen[pick] = true
			params.append(pending_prompt_body.decode_s32(entries_at + pick * 18 + 14))
		if mode == 0:
			if chosen < minimum or chosen > maximum:
				return false
			return _sum_check(params, 0, acc)
		if params.is_empty():
			return false
		var smallest := 0
		var largest := 0
		var least := 0x7fffffff
		for op in params:
			var low := op & 0xffff
			var high := op >> 16
			var chosen_low := high if (high != 0 and high < low) else low
			smallest += chosen_low
			largest += high if high > low else low
			if chosen_low < least:
				least = chosen_low
		return not (largest < acc or smallest - least >= acc)

	func _sum_check(params: Array[int], index: int, acc: int) -> bool:
		if acc == 0 or index >= params.size():
			return false
		var low := params[index] & 0xffff
		var high := params[index] >> 16
		if index == params.size() - 1:
			return acc == low or acc == high
		if acc > low and _sum_check(params, index + 1, acc - low):
			return true
		if high > 0 and acc > high and _sum_check(params, index + 1, acc - high):
			return true
		return false

	## playerop.cpp:595-620: count triples, no zone already in the mask.
	func _valid_place(data: PackedByteArray) -> bool:
		if pending_prompt_body.size() != 6:
			return false
		var count := int(pending_prompt_body[1])
		var mask := pending_prompt_body.decode_u32(2)
		var owner := int(pending_prompt_body[0])
		if data.size() != count * 3:
			return false
		for index in range(count):
			var side := int(data[index * 3])
			var location := int(data[index * 3 + 1])
			var sequence := int(data[index * 3 + 2])
			if side > 1 or (location != MZONE and location != SZONE):
				return false
			if sequence > (6 if location == MZONE else 7):
				return false
			var bit := 1 << sequence
			if location == SZONE:
				bit <<= 8
			if side != owner:
				bit <<= 16
			if mask & bit:
				return false
		return true

	func _valid_rps(data: PackedByteArray) -> bool:
		if data.size() != 4:
			return false
		var hand := data.decode_s32(0)
		return hand >= 1 and hand <= 3

	func _valid_race(data: PackedByteArray) -> bool:
		if data.size() != 8:
			return false
		var mask := data.decode_u64(0)
		var available := pending_prompt_body.decode_u64(2)
		var needed := int(pending_prompt_body[1])
		if mask & ~available != 0:
			return false
		return _bits(mask) == needed

	func _valid_attrib(data: PackedByteArray) -> bool:
		if data.size() != 4:
			return false
		var mask := data.decode_u32(0)
		var available := pending_prompt_body.decode_u32(2)
		var needed := int(pending_prompt_body[1])
		if mask & ~available != 0:
			return false
		return _bits(mask) == needed

	func _valid_number(data: PackedByteArray) -> bool:
		if data.size() != 4:
			return false
		var index := data.decode_s32(0)
		return index >= 0 and index < int(pending_prompt_body[1])

	func _bits(value: int) -> int:
		var count := 0
		var bit := 1
		while bit > 0:
			if value & bit:
				count += 1
			bit <<= 1
		return count

# ---------------------------------------------------------------- frames

func _u16(value: int) -> PackedByteArray:
	var bytes := PackedByteArray()
	bytes.resize(2)
	bytes.encode_u16(0, value)
	return bytes

func _u32(value: int) -> PackedByteArray:
	var bytes := PackedByteArray()
	bytes.resize(4)
	bytes.encode_u32(0, value)
	return bytes

func _u64(value: int) -> PackedByteArray:
	var bytes := PackedByteArray()
	bytes.resize(8)
	bytes.encode_u64(0, value)
	return bytes

func _frame(message_type: int, body: PackedByteArray) -> PackedByteArray:
	var payload := PackedByteArray([message_type])
	payload.append_array(body)
	var frame := PackedByteArray()
	frame.resize(4)
	frame.encode_u32(0, payload.size())
	frame.append_array(payload)
	return frame

## playerop.cpp:887: player, count, then count x (code u32, controller u8,
## location u32, sequence u32).
func _sort_body(codes: Array) -> PackedByteArray:
	var body := PackedByteArray([0])
	body.append_array(_u32(codes.size()))
	for index in range(codes.size()):
		var entry := PackedByteArray()
		entry.resize(13)
		entry.encode_u32(0, int(codes[index]))
		entry.encode_u8(4, 0)
		entry.encode_u32(5, MZONE)
		entry.encode_u32(9, index)
		body.append_array(entry)
	return body

## playerop.cpp:741: player, counter type, count, candidate count, then count x
## (code u32, controller u8, location u8, sequence u8, amount u16).
func _counter_body(countertype: int, needed: int, entries: Array) -> PackedByteArray:
	var body := PackedByteArray([0])
	body.append_array(_u16(countertype))
	body.append_array(_u16(needed))
	body.append_array(_u32(entries.size()))
	for entry_data in entries:
		var entry := PackedByteArray()
		entry.resize(9)
		entry.encode_u32(0, int(entry_data[0]))
		entry.encode_u8(4, int(entry_data[1]))
		entry.encode_u8(5, int(entry_data[2]))
		entry.encode_u8(6, int(entry_data[3]))
		entry.encode_u16(7, int(entry_data[4]))
		body.append_array(entry)
	return body

## playerop.cpp:796: player, mode, acc, min, max, mandatory list, selectable
## list, each a u32 count and then 18-byte entries (code u32, loc_info 10, sum
## parameter u32).
func _sum_list(entries: Array) -> PackedByteArray:
	var bytes := PackedByteArray()
	bytes.append_array(_u32(entries.size()))
	for entry_data in entries:
		var entry := PackedByteArray()
		entry.resize(18)
		entry.encode_u32(0, int(entry_data[0]))
		entry.encode_u8(4, 0)
		entry.encode_u8(5, MZONE)
		entry.encode_u32(6, int(entry_data[1]))
		entry.encode_u32(10, 1)
		entry.encode_s32(14, int(entry_data[2]))
		bytes.append_array(entry)
	return bytes

func _sum_body(mode: int, acc: int, minimum: int, maximum: int, mandatory: Array, selectable: Array) -> PackedByteArray:
	var body := PackedByteArray([0, mode])
	body.append_array(_u32(acc))
	body.append_array(_u32(minimum))
	body.append_array(_u32(maximum))
	body.append_array(_sum_list(mandatory))
	body.append_array(_sum_list(selectable))
	return body

## playerop.cpp:562 writes MSG_SELECT_DISFIELD from the same function as
## MSG_SELECT_PLACE: player, count, zone mask u32.
func _place_body(count: int, mask: int) -> PackedByteArray:
	var body := PackedByteArray([0, count])
	body.append_array(_u32(mask))
	return body

func _race_body(count: int, available: int) -> PackedByteArray:
	var body := PackedByteArray([0, count])
	body.append_array(_u64(available))
	return body

func _attrib_body(count: int, available: int) -> PackedByteArray:
	var body := PackedByteArray([0, count])
	body.append_array(_u32(available))
	return body

func _number_body(values: Array) -> PackedByteArray:
	var body := PackedByteArray([0, values.size()])
	for value in values:
		body.append_array(_u64(int(value)))
	return body

func _announce_card_body(opcodes: Array) -> PackedByteArray:
	var body := PackedByteArray([0, opcodes.size()])
	for opcode in opcodes:
		body.append_array(_u64(int(opcode)))
	return body

# ---------------------------------------------------------------- sort

func _test_sort_keep() -> void:
	var duel := FakeDuel.new()
	duel.batches.append(_frame(21, _sort_body([111, 222])))
	var controller = Controller.new()
	controller.attach(duel, 0)
	var view: Dictionary = controller.poll()
	_expect(view.state == Controller.STATE_AWAITING_CHOICE and view.prompt_kind == "sort", "a sort-chain prompt becomes awaiting_choice")
	_expect(str(view.flags.get("sort_kind", "")) == "chain", "the sort prompt says it is ordering chain links")
	var ids: Array = controller.option_ids()
	_expect(ids.has("sort:keep"), "a sort prompt always offers keeping the engine's own order")
	var kept: Dictionary = _choose(controller, "sort:keep")
	_expect(kept.ok and duel.responses.size() == 1, "keeping the order submits one response")
	_expect(duel.responses[0].size() == 1 and duel.responses[0].decode_s8(0) == -1, "keeping the order encodes a single -1 byte")
	_expect(not _choose(controller, "sort:keep").ok, "the sort prompt cannot be answered twice")

func _test_sort_order_mapping() -> void:
	# The core reads answer[i] as the new POSITION of candidate i
	# (processor.cpp:5074), not as a list of indexes. Choosing the order
	# 2, 0, 1 therefore has to leave as [1, 2, 0].
	var duel := FakeDuel.new()
	duel.batches.append(_frame(21, _sort_body([111, 222, 333])))
	var controller = Controller.new()
	controller.attach(duel, 0)
	controller.poll()
	_expect(controller.option_ids().size() == 4, "three cards plus keep are offered before any is placed")
	_expect(_choose(controller, "sort:next:2").ok, "the third card can be placed first")
	_expect(not controller.option_ids().has("sort:next:2"), "a placed card is no longer offered")
	_expect(_choose(controller, "sort:next:0").ok, "the first card can be placed second")
	_expect(_choose(controller, "sort:next:1").ok, "the second card can be placed third")
	var ids: Array = controller.option_ids()
	_expect(ids.has("sort:submit"), "a complete order offers a submit")
	var submitted: Dictionary = _choose(controller, "sort:submit")
	_expect(submitted.ok and duel.responses.size() == 1, "a complete order submits once")
	var answer: PackedByteArray = duel.responses[0]
	_expect(answer.size() == 3, "the sort answer carries one byte per candidate")
	_expect(answer[0] == 1 and answer[1] == 2 and answer[2] == 0, "the answer gives each candidate its chosen position, not the order as a list")

func _test_sort_incomplete_refused() -> void:
	var duel := FakeDuel.new()
	duel.batches.append(_frame(25, _sort_body([111, 222])))
	var controller = Controller.new()
	controller.attach(duel, 0)
	controller.poll()
	_choose(controller, "sort:next:0")
	var ids: Array = controller.option_ids()
	_expect(not ids.has("sort:submit"), "a half-built order offers no submit")
	_expect(not _choose(controller, "sort:submit").ok, "a half-built order cannot be submitted")
	_expect(duel.responses.is_empty(), "a refused incomplete order submits nothing")

func _test_sort_card_kind() -> void:
	var duel := FakeDuel.new()
	duel.batches.append(_frame(25, _sort_body([111, 222])))
	var controller = Controller.new()
	controller.attach(duel, 0)
	var view: Dictionary = controller.poll()
	_expect(str(view.flags.get("sort_kind", "")) == "card", "SORT_CARD says it is ordering deck cards")
	_expect(int(view.flags.get("count", 0)) == 2, "the sort prompt reports how many cards it wants ordered")
	_expect(not _contains_internal_fields(view), "the sort UI state carries no internal fields")

func _test_sort_malformed() -> void:
	var duel := FakeDuel.new()
	duel.batches.append(_frame(21, _sort_body([111, 222]).slice(0, 10)))
	var controller = Controller.new()
	controller.attach(duel, 0)
	var view: Dictionary = controller.poll()
	_expect(view.state == Controller.STATE_ERROR, "a truncated sort prompt is an explicit error")
	_expect(view.options.is_empty(), "a truncated sort prompt offers no options")

# ---------------------------------------------------------------- counters

func _test_counter_placement() -> void:
	var duel := FakeDuel.new()
	duel.batches.append(_frame(22, _counter_body(0x1000, 2, [[111, 0, MZONE, 0, 2], [222, 0, MZONE, 1, 1]])))
	var controller = Controller.new()
	controller.attach(duel, 0)
	var view: Dictionary = controller.poll()
	_expect(view.state == Controller.STATE_AWAITING_CHOICE and view.prompt_kind == "select_counter", "a counter prompt becomes awaiting_choice")
	_expect(int(view.flags.get("count", 0)) == 2, "the counter prompt reports how many counters it wants placed")
	_expect(controller.option_ids().size() == 2, "one add option per card with room, and no submit yet")
	_expect(_choose(controller, "select_counter:add:0").ok, "a counter can be placed on the first card")
	_expect(not controller.option_ids().has("select_counter:submit"), "one counter of two offers no submit")
	_expect(_choose(controller, "select_counter:add:0").ok, "a second counter can go on the same card")
	var ids: Array = controller.option_ids()
	_expect(ids.has("select_counter:submit"), "placing the requested total offers a submit")
	_expect(not ids.has("select_counter:add:0"), "a card that holds all its counters is no longer offered")
	var submitted: Dictionary = _choose(controller, "select_counter:submit")
	_expect(submitted.ok and duel.responses.size() == 1, "a complete counter split submits once")
	var answer: PackedByteArray = duel.responses[0]
	_expect(answer.size() == 4, "the counter answer carries one int16 per candidate")
	_expect(answer.decode_s16(0) == 2 and answer.decode_s16(2) == 0, "the answer names the two counters on the first card and none on the second")

func _test_counter_guards() -> void:
	var duel := FakeDuel.new()
	duel.batches.append(_frame(22, _counter_body(0x1000, 3, [[111, 0, MZONE, 0, 1], [222, 0, MZONE, 1, 2]])))
	var controller = Controller.new()
	controller.attach(duel, 0)
	controller.poll()
	_expect(_choose(controller, "select_counter:add:0").ok, "the first counter goes on the first card")
	_expect(not _choose(controller, "select_counter:add:0").ok, "a card that holds one counter refuses a second")
	_expect(not controller.option_ids().has("select_counter:submit"), "a split short of the requested total offers no submit")
	_expect(duel.responses.is_empty(), "a refused counter split submits nothing")

func _test_counter_hidden_candidate() -> void:
	# The seat view zeroes an opponent card's counter amount, so a prompt whose
	# only visible capacity cannot reach the total is refused rather than half
	# answered.
	var duel := FakeDuel.new()
	duel.batches.append(_frame(22, _counter_body(0x1000, 2, [[111, 1, MZONE, 0, 0], [222, 0, MZONE, 1, 1]])))
	var controller = Controller.new()
	controller.attach(duel, 0)
	var view: Dictionary = controller.poll()
	_expect(view.state == Controller.STATE_UNSUPPORTED, "a counter prompt this seat cannot satisfy is unsupported")
	_expect(view.options.is_empty(), "an unsatisfiable counter prompt offers no options")
	_expect(view.message.find("counter") != -1, "the refusal says it is about counters")
	_expect(duel.responses.is_empty(), "an unsatisfiable counter prompt submits nothing")

# ---------------------------------------------------------------- sums

func _test_select_sum_mode0() -> void:
	# acc 5 with parameters 3, 2 and 9: only 3 + 2 reaches it.
	var duel := FakeDuel.new()
	duel.batches.append(_frame(23, _sum_body(0, 5, 1, 2, [], [[111, 0, 3], [222, 1, 2], [333, 2, 9]])))
	var controller = Controller.new()
	controller.attach(duel, 0)
	var view: Dictionary = controller.poll()
	_expect(view.state == Controller.STATE_AWAITING_CHOICE and view.prompt_kind == "select_sum", "a card-sum prompt becomes awaiting_choice")
	_expect(int(view.flags.get("acc", 0)) == 5, "the sum prompt reports the total the engine wants")
	_expect(controller.option_ids().size() == 3, "every selectable card is offered as a toggle and no submit yet")
	_expect(_choose(controller, "select_sum:card:2").ok, "a card can be selected")
	_expect(not controller.option_ids().has("select_sum:submit"), "one card worth 9 does not reach a total of 5 and offers no submit")
	_expect(_choose(controller, "select_sum:card:2").ok, "a selected card can be dropped again")
	_expect(_choose(controller, "select_sum:card:0").ok, "the card worth 3 can be selected")
	_expect(not controller.option_ids().has("select_sum:submit"), "3 alone does not reach the total")
	_expect(_choose(controller, "select_sum:card:1").ok, "the card worth 2 can be selected")
	_expect(controller.option_ids().has("select_sum:submit"), "3 + 2 offers a submit")
	_expect(_choose(controller, "select_sum:card:2").ok, "the card worth 9 can be added to the pair")
	_expect(not controller.option_ids().has("select_sum:submit"), "3 + 2 + 9 does not reach the total and offers no submit")
	_choose(controller, "select_sum:card:2")
	_expect(controller.option_ids().has("select_sum:submit"), "dropping the 9 offers the submit again")
	var submitted: Dictionary = _choose(controller, "select_sum:submit")
	_expect(submitted.ok and duel.responses.size() == 1, "the reaching set submits once")
	var answer: PackedByteArray = duel.responses[0]
	_expect(answer.decode_s32(0) == 0 and answer.decode_u32(4) == 2, "the sum answer is the standard card response with two picks")
	_expect(answer.decode_u32(8) == 0 and answer.decode_u32(12) == 1, "the answer indexes the selectable list")

func _test_select_sum_mandatory_and_mode1() -> void:
	# Mode 1 (max == 0): a mandatory card worth 4 plus one optional card worth 2
	# has to reach acc 5, and 4 + 2 does by the smallest/largest rule.
	var duel := FakeDuel.new()
	duel.batches.append(_frame(23, _sum_body(1, 5, 0, 0, [[111, 0, 4]], [[222, 1, 2]])))
	var controller = Controller.new()
	controller.attach(duel, 0)
	var view: Dictionary = controller.poll()
	_expect(int(view.flags.get("mode", -1)) == 1, "the sum prompt reports the engine's unbounded mode")
	_expect(int(view.flags.get("max", -1)) == 0, "the unbounded mode carries a zero maximum")
	_expect(view.prompt.get("must", []).size() == 1, "the mandatory card is shown for context")
	_expect(controller.option_ids().size() == 1, "only the selectable card is offered")
	_expect(not controller.option_ids().has("select_sum:submit"), "the mandatory card alone does not reach the total")
	_choose(controller, "select_sum:card:0")
	_expect(controller.option_ids().has("select_sum:submit"), "the mandatory card plus the optional one reaches the total")
	_expect(_choose(controller, "select_sum:submit").ok and duel.responses.size() == 1, "the unbounded sum submits once")

func _test_counter_malformed() -> void:
	var duel := FakeDuel.new()
	duel.batches.append(_frame(22, _counter_body(0x1000, 1, [[111, 0, MZONE, 0, 1]]).slice(0, 14)))
	var controller = Controller.new()
	controller.attach(duel, 0)
	var view: Dictionary = controller.poll()
	_expect(view.state == Controller.STATE_ERROR, "a truncated counter prompt is an explicit error")
	_expect(view.options.is_empty(), "a truncated counter prompt offers no options")

func _test_announce_malformed() -> void:
	var race_duel := FakeDuel.new()
	race_duel.batches.append(_frame(140, _race_body(1, 0x1).slice(0, 7)))
	var race_controller = Controller.new()
	race_controller.attach(race_duel, 0)
	_expect(race_controller.poll().state == Controller.STATE_ERROR, "a truncated race announcement is an explicit error")

	var number_duel := FakeDuel.new()
	number_duel.batches.append(_frame(143, _number_body([1, 2]).slice(0, 9)))
	var number_controller = Controller.new()
	number_controller.attach(number_duel, 0)
	_expect(number_controller.poll().state == Controller.STATE_ERROR, "a truncated number announcement is an explicit error")

func _test_select_sum_malformed() -> void:
	var duel := FakeDuel.new()
	duel.batches.append(_frame(23, _sum_body(0, 5, 1, 2, [], [[111, 0, 3]]).slice(0, 20)))
	var controller = Controller.new()
	controller.attach(duel, 0)
	var view: Dictionary = controller.poll()
	_expect(view.state == Controller.STATE_ERROR, "a truncated sum prompt is an explicit error")
	_expect(view.options.is_empty(), "a truncated sum prompt offers no options")

	# Trailing bytes after the selectable list mean the frame is not the shape
	# the writer produced, so it is refused rather than read generously.
	var padded := FakeDuel.new()
	var body := _sum_body(0, 5, 1, 2, [], [[111, 0, 3]])
	body.append(0)
	padded.batches.append(_frame(23, body))
	var padded_controller = Controller.new()
	padded_controller.attach(padded, 0)
	_expect(padded_controller.poll().state == Controller.STATE_ERROR, "a sum prompt with trailing bytes is an explicit error")

# ---------------------------------------------------------------- disfield

func _test_disfield() -> void:
	# 24 shares the placement layout and reader with 18. The mask holds zones
	# already used or disabled: here the prompting player's monster zone 0, all
	# of their spell and trap zones, and everything the other player owns.
	var mask := 0x1 | 0xFF00 | 0xFFFF0000
	var duel := FakeDuel.new()
	duel.batches.append(_frame(24, _place_body(1, mask)))
	var controller = Controller.new()
	controller.attach(duel, 0)
	var view: Dictionary = controller.poll()
	_expect(view.state == Controller.STATE_AWAITING_CHOICE and view.prompt_kind == "place", "a disable-field prompt becomes awaiting_choice as a placement")
	_expect(bool(view.flags.get("disables", false)), "the prompt says the player is disabling zones, not placing into them")
	var ids: Array = controller.option_ids()
	_expect(ids.size() == 6, "only the six free monster zones of the prompting player are offered")
	_expect(not ids.has("place:0_mzone_0"), "a zone already in the mask is not offered")
	_expect(ids.has("place:0_mzone_3"), "a free zone is offered")
	var chosen: Dictionary = _choose(controller, "place:0_mzone_3")
	_expect(chosen.ok and duel.responses.size() == 1, "a disable choice submits once")
	_expect(duel.responses[0] == PackedByteArray([0, MZONE, 3]), "the disable answer is the placement triple")

func _test_disfield_multiple_refused() -> void:
	var duel := FakeDuel.new()
	duel.batches.append(_frame(24, _place_body(2, 0x1)))
	var controller = Controller.new()
	controller.attach(duel, 0)
	var view: Dictionary = controller.poll()
	_expect(view.state == Controller.STATE_UNSUPPORTED, "a disable prompt asking for two zones is unsupported rather than half answered")
	_expect(view.options.is_empty(), "a two-zone disable prompt offers no options")
	_expect(duel.responses.is_empty(), "a two-zone disable prompt submits nothing")

# ---------------------------------------------------------------- scissors

func _test_rps() -> void:
	var duel := FakeDuel.new()
	duel.batches.append(_frame(132, PackedByteArray([0])))
	var controller = Controller.new()
	controller.attach(duel, 0)
	var view: Dictionary = controller.poll()
	_expect(view.state == Controller.STATE_AWAITING_CHOICE and view.prompt_kind == "rps", "a rock-paper-scissors prompt becomes awaiting_choice")
	var ids: Array = controller.option_ids()
	_expect(ids == ["rps:rock", "rps:scissors", "rps:paper"], "the three hands are offered in the core's own numbering order")
	_expect(str(view.options[2].entry.get("label", "")) == "paper", "the third hand is labelled paper")
	var chosen: Dictionary = _choose(controller, "rps:paper")
	_expect(chosen.ok and duel.responses.size() == 1, "a hand submits once")
	_expect(duel.responses[0].decode_s32(0) == 3, "paper encodes 3, which beats 1 in the core's toss table")
	_expect(not _contains_internal_fields(view), "the scissors UI state carries no internal fields")

# ---------------------------------------------------------------- announces

func _test_announce_race() -> void:
	var available := 0x1 | 0x2000 | 0x80000000
	var duel := FakeDuel.new()
	duel.batches.append(_frame(140, _race_body(1, available)))
	var controller = Controller.new()
	controller.attach(duel, 0)
	var view: Dictionary = controller.poll()
	_expect(view.state == Controller.STATE_AWAITING_CHOICE and view.prompt_kind == "announce_race", "a race announcement becomes awaiting_choice")
	var ids: Array = controller.option_ids()
	_expect(ids == ["announce_race:warrior", "announce_race:dragon", "announce_race:galaxy"], "only the offered races are listed, by name")
	var chosen: Dictionary = _choose(controller, "announce_race:dragon")
	_expect(chosen.ok and duel.responses.size() == 1, "declaring one race submits once")
	_expect(duel.responses[0].size() == 8, "a race answer is a 64-bit mask")
	_expect(duel.responses[0].decode_u64(0) == 0x2000, "the declared race is the bit for dragon")

	# RACE_YOKAI is 0x4000000000000000 in the pinned header, so the mask has to
	# survive a bit above 32 and a 64-bit write.
	var wide := FakeDuel.new()
	wide.batches.append(_frame(140, _race_body(1, 0x4000000000000000 | 0x1)))
	var wide_controller = Controller.new()
	wide_controller.attach(wide, 0)
	wide_controller.poll()
	_expect(wide_controller.option_ids() == ["announce_race:warrior", "announce_race:yokai"], "a race above bit 31 is offered")
	_expect(_choose(wide_controller, "announce_race:yokai").ok, "a race above bit 31 can be declared")
	_expect(wide.responses[0].decode_u64(0) == 0x4000000000000000, "the wide race bit survives the 64-bit answer")

func _test_announce_race_two() -> void:
	var duel := FakeDuel.new()
	duel.batches.append(_frame(140, _race_body(2, 0x1 | 0x2 | 0x4)))
	var controller = Controller.new()
	controller.attach(duel, 0)
	var view: Dictionary = controller.poll()
	_expect(int(view.flags.get("count", 0)) == 2, "the prompt reports that two races are wanted")
	_expect(not controller.option_ids().has("announce_race:submit"), "one declaration of two offers no submit")
	_expect(_choose(controller, "announce_race:warrior").ok, "the first race can be declared")
	_expect(not controller.option_ids().has("announce_race:submit"), "one of two declarations offers no submit")
	_expect(_choose(controller, "announce_race:fairy").ok, "the second race can be declared")
	_expect(controller.option_ids().has("announce_race:submit"), "two of two declarations offers a submit")
	_expect(controller.option_ids().has("announce_race:spellcaster"), "an unchosen race is still listed while the count is full")
	_expect(not _choose(controller, "announce_race:spellcaster").ok, "a race beyond the requested count cannot be added")
	var submitted: Dictionary = _choose(controller, "announce_race:submit")
	_expect(submitted.ok and duel.responses.size() == 1, "two declared races submit once")
	_expect(duel.responses[0].decode_u64(0) == 0x5, "the answer carries both declared bits")

func _test_announce_race_unsatisfiable() -> void:
	var duel := FakeDuel.new()
	duel.batches.append(_frame(140, _race_body(3, 0x1 | 0x2)))
	var controller = Controller.new()
	controller.attach(duel, 0)
	var view: Dictionary = controller.poll()
	_expect(view.state == Controller.STATE_UNSUPPORTED, "asking for more declarations than the mask offers is unsupported")
	_expect(view.options.is_empty(), "an unsatisfiable race prompt offers no options")
	_expect(view.message.find("declaration") != -1, "the refusal says it is about declarations")

func _test_announce_attrib() -> void:
	var duel := FakeDuel.new()
	duel.batches.append(_frame(141, _attrib_body(1, 0x1 | 0x20)))
	var controller = Controller.new()
	controller.attach(duel, 0)
	var view: Dictionary = controller.poll()
	_expect(view.state == Controller.STATE_AWAITING_CHOICE and view.prompt_kind == "announce_attrib", "an attribute announcement becomes awaiting_choice")
	_expect(controller.option_ids() == ["announce_attrib:earth", "announce_attrib:dark"], "only the offered attributes are listed, by name")
	var chosen: Dictionary = _choose(controller, "announce_attrib:dark")
	_expect(chosen.ok and duel.responses.size() == 1, "declaring one attribute submits once")
	_expect(duel.responses[0].size() == 4, "an attribute answer is a 32-bit mask")
	_expect(duel.responses[0].decode_u32(0) == 0x20, "the declared attribute is the bit for dark")

func _test_announce_number() -> void:
	var duel := FakeDuel.new()
	duel.batches.append(_frame(143, _number_body([3, 5, 7])))
	var controller = Controller.new()
	controller.attach(duel, 0)
	var view: Dictionary = controller.poll()
	_expect(view.state == Controller.STATE_AWAITING_CHOICE and view.prompt_kind == "announce_number", "a number announcement becomes awaiting_choice")
	_expect(controller.option_ids() == ["announce_number:0", "announce_number:1", "announce_number:2"], "one option per offered value")
	_expect(int(view.options[1].entry.get("value", 0)) == 5, "the option shows the value the engine offered")
	var chosen: Dictionary = _choose(controller, "announce_number:1")
	_expect(chosen.ok and duel.responses.size() == 1, "a number submits once")
	_expect(duel.responses[0].decode_s32(0) == 1, "the answer is the index into the offered values, not the value itself")

# ---------------------------------------------------------------- refusals

func _test_announce_card_refused() -> void:
	var duel := FakeDuel.new()
	duel.batches.append(_frame(142, _announce_card_body([0x1, 0x4000000100000000])))
	var controller = Controller.new()
	controller.attach(duel, 0)
	var view: Dictionary = controller.poll()
	_expect(view.state == Controller.STATE_UNSUPPORTED, "a card-name announcement is refused")
	_expect(view.prompt_kind == "announce_card", "the refusal names the prompt family it decoded")
	_expect(view.options.is_empty(), "a card-name announcement offers no answer")
	_expect(view.message.find("card name") != -1, "the refusal says the engine asked for a card name")
	_expect(view.message.find("2 constraint opcode") != -1, "the refusal reports the constraint program it cannot evaluate")
	_expect(duel.responses.is_empty(), "a card-name announcement submits nothing")
	_expect(not _choose(controller, "announce_card:0").ok, "nothing can be chosen for a card-name announcement")

func _test_request_deck_refused() -> void:
	var duel := FakeDuel.new()
	duel.batches.append(_frame(8, PackedByteArray([0, 0, 0, 0])))
	var controller = Controller.new()
	controller.attach(duel, 0)
	var view: Dictionary = controller.poll()
	_expect(view.state == Controller.STATE_UNSUPPORTED, "a deck request is still refused")
	_expect(view.options.is_empty(), "a deck request offers no options")
	_expect(view.message.find("unsupported prompt type 8") != -1, "the deck request is refused as an unsupported prompt, not as an unknown message")
	_expect(duel.responses.is_empty(), "a deck request submits nothing")

	# The refusal path for a type with no verified writer also checks the owner
	# byte, so a bodyless deck request is an explicit error rather than a shrug.
	var bodyless := FakeDuel.new()
	bodyless.batches.append(_frame(8, PackedByteArray()))
	var bodyless_controller = Controller.new()
	bodyless_controller.attach(bodyless, 0)
	var bodyless_view: Dictionary = bodyless_controller.poll()
	_expect(bodyless_view.state == Controller.STATE_ERROR, "a deck request with no owner byte fails closed")
	_expect(bodyless_view.message.find("owner byte") != -1, "the refusal says the owner byte is missing")

func _test_owner_mismatch_new_family() -> void:
	var duel := FakeDuel.new()
	duel.batches.append(_frame(132, PackedByteArray([1])))
	var controller = Controller.new()
	controller.attach(duel, 0)
	var view: Dictionary = controller.poll()
	_expect(view.state == Controller.STATE_ERROR, "a scissors prompt addressed to the other seat fails closed")
	_expect(view.options.is_empty(), "a prompt for the other seat exposes no options")
	_expect(duel.responses.is_empty(), "a prompt for the other seat submits nothing")

func _test_ui_projection() -> void:
	var cases := [
		[21, _sort_body([111, 222])],
		[22, _counter_body(0x1000, 1, [[111, 0, MZONE, 0, 1]])],
		[23, _sum_body(0, 3, 1, 1, [], [[111, 0, 3]])],
		[24, _place_body(1, 0x1)],
		[140, _race_body(1, 0x1)],
		[141, _attrib_body(1, 0x1)],
		[143, _number_body([1, 2])],
	]
	for entry in cases:
		var duel := FakeDuel.new()
		duel.batches.append(_frame(int(entry[0]), entry[1]))
		var controller = Controller.new()
		controller.attach(duel, 0)
		var view: Dictionary = controller.poll()
		_expect(not _contains_internal_fields(view), "message type %d exposes no internal fields to the UI" % int(entry[0]))
		_expect(not bool(view.get("engine_actions_available", false)) or view.options.size() > 0, "message type %d offers only listed options" % int(entry[0]))

# ---------------------------------------------------------------- run

func _run() -> void:
	_test_sort_keep()
	_test_sort_order_mapping()
	_test_sort_incomplete_refused()
	_test_sort_card_kind()
	_test_sort_malformed()
	_test_counter_placement()
	_test_counter_guards()
	_test_counter_hidden_candidate()
	_test_select_sum_mode0()
	_test_select_sum_mandatory_and_mode1()
	_test_select_sum_malformed()
	_test_counter_malformed()
	_test_announce_malformed()
	_test_disfield()
	_test_disfield_multiple_refused()
	_test_rps()
	_test_announce_race()
	_test_announce_race_two()
	_test_announce_race_unsatisfiable()
	_test_announce_attrib()
	_test_announce_number()
	_test_announce_card_refused()
	_test_request_deck_refused()
	_test_owner_mismatch_new_family()
	_test_ui_projection()
	if failures > 0:
		print("DUEL CONTROLLER PROMPT FAMILY TESTS FAILED: %d check(s)" % failures)
		quit(1)
		return
	print("DUEL CONTROLLER PROMPT FAMILY TESTS PASSED")
	quit(0)
