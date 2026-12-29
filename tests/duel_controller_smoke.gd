extends SceneTree
## Tests the duel controller lifecycle, the verified-prompt rendering boundary
## and the refusal paths. No native extension is loaded and no engine state is
## fabricated beyond the documented frame format.

const Controller = preload("res://scripts/duel_controller.gd")
const Shape = preload("res://scripts/ocg_answer_shape.gd")

class FakeDuel:
	extends RefCounted
	var batches: Array[PackedByteArray] = []
	var responses: Array[PackedByteArray] = []
	var view_calls := 0
	var next_prompt_id := 100
	var pending_prompt_id := 0
	var pending_prompt_seat := -1
	var last_answer_seat := -1
	var last_answer_prompt_id := 0
	var next_is_retry := false

	var pending_type := 0
	var pending_facts: Dictionary = {}
	var refusals := 0

	func seat_view(seat: int) -> Dictionary:
		view_calls += 1
		var batch: PackedByteArray = batches.pop_front() if not batches.is_empty() else PackedByteArray()
		var prompt_id := 0
		if batch.size() >= 6:
			var message_type := int(batch[4])
			# The host's own list, not a second copy of it: a type the native host
			# does not treat as a prompt never gets a prompt_id here either.
			if Shape.is_prompt_type(message_type):
				prompt_id = next_prompt_id
				next_prompt_id += 1
				pending_prompt_id = prompt_id
				pending_prompt_seat = int(batch[5])
				pending_type = message_type
				pending_facts = Shape.facts_from_body(message_type, batch.slice(5))
		var retry := next_is_retry
		next_is_retry = false
		return {"ok": true, "bytes": batch, "prompt_id": prompt_id, "is_retry": retry, "seat": seat, "error": ""}

	func seat_answer(seat: int, prompt_id: int, data: PackedByteArray) -> int:
		if seat < 0 or seat > 1 or seat != pending_prompt_seat:
			return 2
		if prompt_id <= 0 or prompt_id != pending_prompt_id:
			return 3
		# The native answer-length rule, from the same table the host uses. A fake
		# that accepted any non-empty payload hid two encoder bugs; it no longer
		# does.
		var shape := Shape.validate(pending_type, pending_facts, data)
		if not bool(shape.get("ok", false)):
			refusals += 1
			return 1
		if data.is_empty():
			return 4
		last_answer_seat = seat
		last_answer_prompt_id = prompt_id
		responses.append(data)
		pending_prompt_id = 0
		pending_prompt_seat = -1
		return 0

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

func _initialize() -> void:
	call_deferred("_run")

var failures := 0

func _frame(message_type: int, body: PackedByteArray) -> PackedByteArray:
	var payload := PackedByteArray([message_type])
	payload.append_array(body)
	var frame := PackedByteArray()
	frame.resize(4)
	frame.encode_u32(0, payload.size())
	frame.append_array(payload)
	return frame

func _idle_body() -> PackedByteArray:
	# player 0, one summonable card, empty other lists, no chains,
	# to_battle = 1, to_end = 0, can_shuffle = 1
	var body := PackedByteArray([0])
	body.append_array(PackedByteArray([1, 0, 0, 0]))
	var entry := PackedByteArray()
	entry.resize(10)
	entry.encode_u32(0, 46986414)
	entry.encode_u8(4, 0)
	entry.encode_u8(5, 1)
	entry.encode_u32(6, 0)
	body.append_array(entry)
	for _i in range(4):
		body.append_array(PackedByteArray([0, 0, 0, 0]))
	body.append_array(PackedByteArray([0, 0, 0, 0]))
	body.append_array(PackedByteArray([1, 0, 1]))
	return body

func _battle_body() -> PackedByteArray:
	# player 1, no activatable chains, one attacker, to_main2 = 1, to_end = 0
	var body := PackedByteArray([1])
	body.append_array(PackedByteArray([0, 0, 0, 0]))
	body.append_array(PackedByteArray([1, 0, 0, 0]))
	var entry := PackedByteArray()
	entry.resize(8)
	entry.encode_u32(0, 89631139)
	entry.encode_u8(4, 1)
	entry.encode_u8(5, 4)
	entry.encode_u8(6, 2)
	entry.encode_u8(7, 1)
	body.append_array(entry)
	body.append_array(PackedByteArray([1, 0]))
	return body


func _chain_body(chain_count: int, forced: bool) -> PackedByteArray:
	var body := PackedByteArray([0, 0, 1 if forced else 0])
	body.append_array(PackedByteArray([0, 0, 0, 0]))
	body.append_array(PackedByteArray([0, 0, 0, 0]))
	var count := PackedByteArray()
	count.resize(4)
	count.encode_u32(0, chain_count)
	body.append_array(count)
	for i in range(chain_count):
		var entry := PackedByteArray()
		entry.resize(23)
		entry.encode_u32(0, 55144522 + i)
		entry.encode_u8(4, 0)
		entry.encode_u8(5, 1)
		entry.encode_u32(6, i)
		entry.encode_u32(10, 1)
		entry.encode_u64(14, 1000 + i)
		entry.encode_u8(22, 0)
		body.append_array(entry)
	return body

func _yesno_body() -> PackedByteArray:
	var body := PackedByteArray([0])
	var desc := PackedByteArray()
	desc.resize(8)
	desc.encode_u64(0, 1234)
	body.append_array(desc)
	return body

func _option_body(option_count: int) -> PackedByteArray:
	var body := PackedByteArray([0, option_count])
	for i in range(option_count):
		var entry := PackedByteArray()
		entry.resize(8)
		entry.encode_u64(0, 5000 + i)
		body.append_array(entry)
	return body

func _position_body(positions: int) -> PackedByteArray:
	var body := PackedByteArray([0])
	var code := PackedByteArray()
	code.resize(4)
	code.encode_u32(0, 89631139)
	body.append_array(code)
	body.append(positions)
	return body

func _test_chain_prompt() -> void:
	var duel := FakeDuel.new()
	duel.batches.append(_frame(16, _chain_body(2, false)))
	var controller = Controller.new()
	controller.attach(duel)
	var view: Dictionary = controller.poll()
	_expect(view.state == Controller.STATE_AWAITING_CHOICE and view.prompt_kind == "chain", "a verified chain prompt becomes awaiting_choice")
	var ids: Array = controller.option_ids()
	_expect(ids.size() == 3, "two chains plus the pass option are offered")
	_expect(ids.has("chain:activate:0") and ids.has("chain:activate:1") and ids.has("chain:pass"), "chain option ids name the entry and the pass")
	_expect(int(view.options[0].entry.code) == 55144522, "the chain entry keeps the engine's card code")
	_expect(not view.options[0].entry.has("position"), "the chain UI projection omits the loc_info position field")
	var passed: Dictionary = _choose(controller, "chain:pass")
	_expect(passed.ok and duel.responses.size() == 1, "passing on a chain submits one response")
	_expect(duel.responses[0].decode_s32(0) == -1, "passing encodes -1")

	var forced_duel := FakeDuel.new()
	forced_duel.batches.append(_frame(16, _chain_body(1, true)))
	var forced_controller = Controller.new()
	forced_controller.attach(forced_duel)
	forced_controller.poll()
	var forced_ids: Array = forced_controller.option_ids()
	_expect(forced_ids.size() == 1 and forced_ids.has("chain:activate:0"), "a forced chain offers no pass option")
	_expect(not _choose(forced_controller, "chain:pass").ok, "passing on a forced chain is refused")
	_expect(forced_duel.responses.is_empty(), "a refused pass submits nothing")

	var malformed := FakeDuel.new()
	malformed.batches.append(_frame(16, _chain_body(2, false).slice(0, 20)))
	var malformed_controller = Controller.new()
	malformed_controller.attach(malformed)
	var malformed_view: Dictionary = malformed_controller.poll()
	_expect(malformed_view.state == Controller.STATE_ERROR, "a truncated chain prompt is an explicit error")
	_expect(malformed_view.options.is_empty(), "a truncated chain prompt offers no options")

func _test_yesno_prompt() -> void:
	var duel := FakeDuel.new()
	duel.batches.append(_frame(13, _yesno_body()))
	var controller = Controller.new()
	controller.attach(duel)
	var view: Dictionary = controller.poll()
	_expect(view.state == Controller.STATE_AWAITING_CHOICE and view.prompt_kind == "yesno", "a verified yes/no prompt becomes awaiting_choice")
	_expect(controller.option_ids().size() == 2, "a yes/no prompt offers exactly yes and no")
	var yes: Dictionary = _choose(controller, "yesno:yes")
	_expect(yes.ok and duel.responses.size() == 1, "answering yes submits once")
	_expect(duel.responses[0].decode_s32(0) == 1, "yes encodes 1")

	var no_duel := FakeDuel.new()
	no_duel.batches.append(_frame(13, _yesno_body()))
	var no_controller = Controller.new()
	no_controller.attach(no_duel)
	no_controller.poll()
	var no: Dictionary = _choose(no_controller, "yesno:no")
	_expect(no.ok and no_duel.responses.size() == 1, "answering no submits once")
	_expect(no_duel.responses[0].decode_s32(0) == 0, "no encodes 0")

func _test_option_prompt() -> void:
	var duel := FakeDuel.new()
	duel.batches.append(_frame(14, _option_body(3)))
	var controller = Controller.new()
	controller.attach(duel)
	var view: Dictionary = controller.poll()
	_expect(view.state == Controller.STATE_AWAITING_CHOICE and view.prompt_kind == "option", "a verified option prompt becomes awaiting_choice")
	_expect(controller.option_ids().size() == 3, "one option per offered entry")
	var chosen: Dictionary = _choose(controller, "option:select:2")
	_expect(chosen.ok and duel.responses.size() == 1, "choosing an offered option submits once")
	# 3128630 "MSG_SELECT_OPTION answers with four bytes, not one": the core reads
	# returns.at<int32_t>(0), so a one-byte answer left the rest of the int32 zero
	# and every prompt took option 0. This assertion moved with that commit.
	_expect(duel.responses[0].size() == 4 and duel.responses[0].decode_u32(0) == 2, "the option index is encoded as the four-byte int32 the core reads")

	var missing_duel := FakeDuel.new()
	missing_duel.batches.append(_frame(14, _option_body(2)))
	var missing_controller = Controller.new()
	missing_controller.attach(missing_duel)
	missing_controller.poll()
	_expect(not _choose(missing_controller, "option:select:2").ok, "an option index the prompt did not offer is refused")
	_expect(missing_duel.responses.is_empty(), "a refused option submits nothing")

func _test_position_prompt() -> void:
	var duel := FakeDuel.new()
	duel.batches.append(_frame(19, _position_body(0x5)))
	var controller = Controller.new()
	controller.attach(duel)
	var view: Dictionary = controller.poll()
	_expect(view.state == Controller.STATE_AWAITING_CHOICE and view.prompt_kind == "position", "a verified position prompt becomes awaiting_choice")
	var ids: Array = controller.option_ids()
	_expect(ids.size() == 2, "only the two positions the mask offers are shown")
	_expect(ids.has("position:faceup_attack") and ids.has("position:faceup_defense"), "position option ids name the position")
	_expect(not ids.has("position:facedown_defense"), "a position outside the mask is not offered")
	var chosen: Dictionary = _choose(controller, "position:faceup_defense")
	_expect(chosen.ok and duel.responses.size() == 1, "an offered position submits once")
	_expect(duel.responses[0].decode_s32(0) == 4, "the position value is encoded")
	_expect(not _choose(controller, "position:faceup_attack").ok, "the position prompt cannot be answered twice")


func _place_body(count: int, mask: int) -> PackedByteArray:
	var body := PackedByteArray([0, count])
	var mask_bytes := PackedByteArray()
	mask_bytes.resize(4)
	mask_bytes.encode_u32(0, mask)
	body.append_array(mask_bytes)
	return body

func _test_place_prompt() -> void:
	var duel := FakeDuel.new()
	duel.batches.append(_frame(18, _place_body(1, 0x1)))
	var controller = Controller.new()
	controller.attach(duel)
	var view: Dictionary = controller.poll()
	_expect(view.state == Controller.STATE_AWAITING_CHOICE and view.prompt_kind == "place", "a verified place prompt becomes awaiting_choice")
	var ids: Array = controller.option_ids()
	_expect(ids.size() == 29, "every free zone on both sides is offered once")
	_expect(not ids.has("place:0_mzone_0"), "the zone the mask marks as used is not offered")
	_expect(ids.has("place:0_mzone_1"), "a free monster zone on the prompting side is offered")
	_expect(ids.has("place:0_szone_0"), "a free spell and trap zone is offered")
	_expect(ids.has("place:1_mzone_0") and ids.has("place:1_szone_7"), "the other player's free zones are offered")
	var chosen: Dictionary = _choose(controller, "place:0_mzone_1")
	_expect(chosen.ok and duel.responses.size() == 1, "an offered placement submits once")
	_expect(duel.responses[0].size() == 3, "the place response is a three-byte position triple")
	_expect(duel.responses[0][0] == 0 and duel.responses[0][1] == 4 and duel.responses[0][2] == 1, "the triple carries player, location and sequence")
	_expect(not _choose(controller, "place:0_mzone_1").ok, "the place prompt cannot be answered twice")

	var multi_duel := FakeDuel.new()
	multi_duel.batches.append(_frame(18, _place_body(2, 0)))
	var multi_controller = Controller.new()
	multi_controller.attach(multi_duel)
	var multi_view: Dictionary = multi_controller.poll()
	_expect(multi_view.state == Controller.STATE_UNSUPPORTED, "a prompt asking for several placements is unsupported rather than half-answered")
	_expect(multi_view.options.is_empty(), "a multi-placement prompt offers no options")
	_expect(not _choose(multi_controller, "place:0_mzone_0").ok, "nothing can be submitted for a multi-placement prompt")
	_expect(multi_duel.responses.is_empty(), "a multi-placement prompt submits nothing")


func _effectyn_body() -> PackedByteArray:
	var body := PackedByteArray([0])
	var code := PackedByteArray()
	code.resize(4)
	code.encode_u32(0, 26202165)
	body.append_array(code)
	var info := PackedByteArray()
	info.resize(10)
	info.encode_u8(0, 0)
	info.encode_u8(1, 4)
	info.encode_u32(2, 2)
	info.encode_u32(6, 1)
	body.append_array(info)
	var desc := PackedByteArray()
	desc.resize(8)
	desc.encode_u64(0, 777)
	body.append_array(desc)
	return body

func _test_effectyn_prompt() -> void:
	var duel := FakeDuel.new()
	duel.batches.append(_frame(12, _effectyn_body()))
	var controller = Controller.new()
	controller.attach(duel)
	var view: Dictionary = controller.poll()
	_expect(view.state == Controller.STATE_AWAITING_CHOICE and view.prompt_kind == "effectyn", "a verified effect yes/no prompt becomes awaiting_choice")
	_expect(controller.option_ids().size() == 2 and controller.option_ids().has("effectyn:yes"), "an effect yes/no prompt offers yes and no")
	_expect(not view.prompt.has("code") and not view.prompt.has("entry"), "the effect prompt projection does not expose raw card references")
	var yes: Dictionary = _choose(controller, "effectyn:yes")
	_expect(yes.ok and duel.responses.size() == 1, "answering an effect prompt submits once")
	_expect(duel.responses[0].decode_s32(0) == 1, "an effect yes encodes 1")


func _select_card_body(card_count: int, cancelable: bool, min_cards: int, max_cards: int) -> PackedByteArray:
	var body := PackedByteArray([0, 1 if cancelable else 0])
	for value in [min_cards, max_cards, card_count]:
		var word := PackedByteArray()
		word.resize(4)
		word.encode_u32(0, value)
		body.append_array(word)
	for i in range(card_count):
		var entry := PackedByteArray()
		entry.resize(14)
		entry.encode_u32(0, 46986414 + i)
		entry.encode_u8(4, 0)
		entry.encode_u8(5, 1)
		entry.encode_u32(6, i)
		entry.encode_u32(10, 1)
		body.append_array(entry)
	return body

func _test_select_card_prompt() -> void:
	var duel := FakeDuel.new()
	duel.batches.append(_frame(15, _select_card_body(8, true, 1, 1)))
	var controller = Controller.new()
	controller.attach(duel)
	controller._select_card_rng.seed = 8675309
	var view: Dictionary = controller.poll()
	_expect(view.state == Controller.STATE_AWAITING_CHOICE and view.prompt_kind == "select_card", "a verified card selection becomes awaiting_choice")
	_expect(not bool(view.prompt.get("multi", true)), "a one-card SELECT_CARD range is treated as a single choice")
	var ids: Array = controller.option_ids()
	_expect(ids.size() == 9 and ids.has("select_card:cancel"), "eight randomized cards plus cancel are offered")
	var wanted_display_index := -1
	var displayed_original_indices: Array[int] = []
	for option in view.options:
		if str(option.kind) != "card":
			continue
		var entry: Dictionary = option.get("entry", {})
		displayed_original_indices.append(int(entry.get("code", 0)) - 46986414)
		if int(entry.get("code", 0)) == 46986415:
			wanted_display_index = int(option.index)
			_expect(not entry.has("sequence") and not entry.has("position"), "SELECT_CARD UI data hides exact card sequence and position")
	_expect(displayed_original_indices.size() == 8 and displayed_original_indices != [0, 1, 2, 3, 4, 5, 6, 7], "SELECT_CARD candidates are not displayed in the core's original order")
	_expect(wanted_display_index >= 0, "the eligible candidate identity remains visible to its selecting seat")
	var chosen: Dictionary = _choose(controller, "select_card:%d" % wanted_display_index)
	_expect(chosen.ok and duel.responses.size() == 1, "an offered card submits once")
	_expect(duel.responses[0].size() == 12, "a single card response is type, count and index")
	_expect(duel.responses[0].decode_s32(0) == 0 and duel.responses[0].decode_u32(4) == 1 and duel.responses[0].decode_u32(8) == 1, "the displayed card maps back to its original engine candidate index")

	var cancel_duel := FakeDuel.new()
	cancel_duel.batches.append(_frame(15, _select_card_body(2, true, 1, 1)))
	var cancel_controller = Controller.new()
	cancel_controller.attach(cancel_duel)
	cancel_controller.poll()
	var cancelled: Dictionary = _choose(cancel_controller, "select_card:cancel")
	_expect(cancelled.ok and cancel_duel.responses.size() == 1, "cancelling an optional selection submits once")
	_expect(cancel_duel.responses[0].size() == 4 and cancel_duel.responses[0].decode_s32(0) == -1, "cancelling encodes -1")

	var strict_duel := FakeDuel.new()
	strict_duel.batches.append(_frame(15, _select_card_body(2, false, 1, 1)))
	var strict_controller = Controller.new()
	strict_controller.attach(strict_duel)
	strict_controller.poll()
	_expect(not strict_controller.option_ids().has("select_card:cancel"), "a non-cancelable selection offers no cancel")



func _test_multi_card_selection() -> void:
	var duel := FakeDuel.new()
	duel.batches.append(_frame(15, _select_card_body(4, false, 2, 3)))
	var controller = Controller.new()
	controller.attach(duel)
	controller._select_card_rng.seed = 424242
	var view: Dictionary = controller.poll()
	_expect(view.state == Controller.STATE_AWAITING_CHOICE, "a multi-card selection is answered instead of refused")
	_expect(bool(view.prompt.get("multi", false)), "a SELECT_CARD range above one enables toggle/submit behavior")
	_expect(controller.option_ids().size() == 4, "every randomized candidate is offered as a toggle and no submit yet")
	_expect(not controller.option_ids().has("select_card:submit"), "no submit is offered before the minimum is met")
	var response_index_by_display := {}
	for option in view.options:
		response_index_by_display[int(option.index)] = int(option.entry.code) - 46986414
	_expect(response_index_by_display.size() == 4, "the display order contains every candidate identity exactly once")

	var first: Dictionary = _choose(controller, "select_card:0")
	_expect(first.ok and bool(first.get("toggled", false)) and not bool(first.get("submitted", true)), "choosing a card toggles it without submitting")
	_expect(duel.responses.is_empty(), "a toggle submits nothing to the engine")
	_expect(not controller.option_ids().has("select_card:submit"), "one card is still below a minimum of two")

	_choose(controller, "select_card:2")
	_expect(controller.option_ids().has("select_card:submit"), "submit appears once the minimum is met")
	_expect(controller.ui_state().selection == [0, 2], "the pending selection is exposed to a UI")

	_choose(controller, "select_card:2")
	_expect(not controller.option_ids().has("select_card:submit"), "toggling a card off drops back below the minimum")
	_choose(controller, "select_card:2")
	_choose(controller, "select_card:1")
	_expect(controller.ui_state().selection.size() == 3, "three cards can be selected within the maximum")
	var over: Dictionary = _choose(controller, "select_card:3")
	_expect(not over.ok, "a fourth card is refused once the maximum of three is reached")
	_expect(duel.responses.is_empty(), "a refused toggle still submits nothing")

	_choose(controller, "select_card:1")
	var submitted: Dictionary = _choose(controller, "select_card:submit")
	_expect(submitted.ok and duel.responses.size() == 1, "submitting the selection sends exactly one response")
	var response: PackedByteArray = duel.responses[0]
	_expect(response.size() == 16, "a two-card response is type, count and two indices")
	_expect(response.decode_s32(0) == 0 and response.decode_u32(4) == 2, "the response declares type 0 and a count of two")
	_expect(response.decode_u32(8) == response_index_by_display[0] and response.decode_u32(12) == response_index_by_display[2], "the shuffled UI choices map back to the corresponding original engine indices")
	_expect(controller.state == Controller.STATE_READY, "a submitted selection returns the controller to ready")


func _test_poll_gate() -> void:
	var duel := FakeDuel.new()
	duel.batches.append(_frame(11, _idle_body()))
	var controller = Controller.new()
	controller.attach(duel)
	controller.poll()
	var calls_after_prompt: int = duel.view_calls
	var ids_before: Array = controller.option_ids()
	var again: Dictionary = controller.poll()
	_expect(duel.view_calls == calls_after_prompt, "polling while a prompt is pending does not call seat_view() again")
	_expect(again.state == Controller.STATE_AWAITING_CHOICE, "the pending prompt survives a repeated poll")
	_expect(controller.option_ids() == ids_before, "the offered options are unchanged by a repeated poll")

	var unsupported_duel := FakeDuel.new()
	unsupported_duel.batches.append(_frame(20, PackedByteArray([0])))
	var unsupported_controller = Controller.new()
	unsupported_controller.attach(unsupported_duel)
	unsupported_controller.poll()
	var calls_after_unsupported: int = unsupported_duel.view_calls
	unsupported_controller.poll()
	_expect(unsupported_duel.view_calls == calls_after_unsupported, "polling while a prompt is unsupported does not call seat_view() again")

	var ready_duel := FakeDuel.new()
	ready_duel.batches.append(_frame(11, _idle_body()))
	var ready_controller = Controller.new()
	ready_controller.attach(ready_duel)
	ready_controller.poll()
	_choose(ready_controller, "idle:summon:0")
	var calls_before_next: int = ready_duel.view_calls
	ready_controller.poll()
	_expect(ready_duel.view_calls == calls_before_next + 1, "polling after a submitted choice asks the host for the next seat view")

func _run() -> void:
	_test_unavailable()
	_test_idle_prompt()
	_test_poll_gate()
	_test_battle_prompt()
	_test_owner_mismatch_and_retry()
	_test_chain_prompt()
	_test_effectyn_prompt()
	_test_yesno_prompt()
	_test_option_prompt()
	_test_select_card_prompt()
	_test_multi_card_selection()
	_test_place_prompt()
	_test_position_prompt()
	_test_unsupported_and_unknown()
	_test_malformed_and_end()
	_test_answer_lengths()

	if failures == 0:
		print("DUEL CONTROLLER TESTS PASSED")
		quit(0)
	else:
		push_error("DUEL CONTROLLER TESTS FAILED: %d failure(s)" % failures)
		quit(1)

func _test_unavailable() -> void:
	var controller = Controller.new()
	_expect(not controller.attach(null), "attach(null) reports the extension as unavailable")
	_expect(controller.state == Controller.STATE_UNAVAILABLE, "a missing duel leaves the controller in the unavailable state")
	_expect(not controller.attach(RefCounted.new()), "an object without seat_view()/seat_answer() is refused")
	_expect(controller.ui_state().state == Controller.STATE_UNAVAILABLE, "unavailable state is visible to a UI")
	_expect(not bool(controller.ui_state().engine_actions_available), "unavailable state offers no engine actions")
	_expect(not _choose(controller, "idle:summon:0").ok, "choosing with no duel attached fails explicitly")
	_expect(controller.poll().state == Controller.STATE_UNAVAILABLE, "polling with no duel attached stays unavailable")

func _test_idle_prompt() -> void:
	var duel := FakeDuel.new()
	duel.batches.append(_frame(11, _idle_body()))
	var controller = Controller.new()
	_expect(controller.attach(duel), "a duel-like object with seat_view() and seat_answer() is accepted")
	_expect(controller.state == Controller.STATE_READY, "attach leaves the controller ready")

	var view: Dictionary = controller.poll()
	_expect(view.state == Controller.STATE_AWAITING_CHOICE, "a verified idle prompt becomes awaiting_choice")
	_expect(view.prompt_kind == "idle", "the prompt kind is reported as idle")
	_expect(view.player == 0 and view.seat == 0, "the prompt owner and selected seat are reported")
	_expect(view.prompt_id > 0, "the native host prompt_id is preserved in the UI state")
	_expect(not _contains_internal_fields(view), "UI state contains no raw bytes, response mappings, or exact zone references")
	_expect(bool(view.engine_actions_available), "an idle prompt with entries offers engine actions")

	var ids: Array = controller.option_ids()
	_expect(ids.size() == 3, "only the offered actions are enumerated: summon, battle phase, shuffle")
	_expect(ids.has("idle:summon:0"), "the summon entry is offered")
	_expect(ids.has("idle:to_battle:0"), "the battle phase transition is offered because the prompt flag allows it")
	_expect(ids.has("idle:shuffle:0"), "shuffle is offered because the prompt flag allows it")
	_expect(not ids.has("idle:to_end:0"), "end phase is not offered when the prompt flag does not allow it")
	_expect(not ids.has("idle:special_summon:0"), "an empty action list contributes no option")

	var options: Array = view.options
	var summon: Dictionary = options[0]
	_expect(int(summon.entry.code) == 46986414, "the offered entry keeps the engine's card code")
	_expect(not summon.entry.has("controller") and not summon.entry.has("location"), "the UI projection omits controller and location references")
	_expect(not summon.entry.has("sequence") and not summon.entry.has("position"), "the UI projection omits exact sequence and position")

	var rejected: Dictionary = _choose(controller, "idle:to_end:0")
	_expect(not rejected.ok, "an action the prompt does not offer is refused")
	_expect(duel.responses.is_empty(), "a refused action submits nothing to the engine")
	_expect(controller.state == Controller.STATE_AWAITING_CHOICE, "a refused action leaves the prompt on screen")

	var invalid: Dictionary = _choose(controller, "idle:summon:7")
	_expect(not invalid.ok, "an index outside the offered list is refused")
	_expect(duel.responses.is_empty(), "an out-of-range index submits nothing")

	var chosen: Dictionary = _choose(controller, "idle:summon:0")
	_expect(chosen.ok, "an offered summon is accepted")
	_expect(duel.responses.size() == 1, "exactly one response reaches the seat host")
	_expect(duel.last_answer_seat == 0 and duel.last_answer_prompt_id == view.prompt_id, "the response is submitted to the owning seat with the exact host prompt_id")
	_expect(duel.responses[0].size() == 4, "the idle response is four bytes")
	_expect(duel.responses[0].decode_s32(0) == 0, "the idle summon response packs command 0 with index 0")
	_expect(controller.state == Controller.STATE_READY, "a submitted choice returns the controller to ready")

	var second: Dictionary = _choose(controller, "idle:summon:0")
	_expect(not second.ok, "the same prompt cannot be answered twice")
	_expect(duel.responses.size() == 1, "the duplicate attempt submits nothing")
	_expect(duel.seat_answer(0, view.prompt_id, PackedByteArray([0])) != 0, "the seat fake refuses replay of a consumed prompt_id")

	var idle_view: Dictionary = controller.poll()
	_expect(idle_view.state == Controller.STATE_READY, "an empty batch keeps the controller ready instead of inventing a prompt")
	_expect(idle_view.options.is_empty(), "an empty batch offers no actions")

func _test_battle_prompt() -> void:
	var duel := FakeDuel.new()
	duel.batches.append(_frame(10, _battle_body()))
	var controller = Controller.new()
	controller.attach(duel, 1)
	var view: Dictionary = controller.poll()
	_expect(view.state == Controller.STATE_AWAITING_CHOICE and view.prompt_kind == "battle", "a verified battle prompt becomes awaiting_choice")
	_expect(view.player == 1, "the battle prompt keeps the engine's player id")

	var ids: Array = controller.option_ids()
	_expect(ids.size() == 2, "the battle prompt offers the attack and the allowed Main Phase 2")
	_expect(ids.has("battle:attack:0") and ids.has("battle:to_main2:0"), "battle option ids name the action and index")
	_expect(not ids.has("battle:to_end:0"), "battle end phase is not offered when its flag is clear")
	_expect(int(view.options[0].entry.code) == 89631139, "the attack entry keeps the engine's card code")
	_expect(int(view.options[0].entry.direct_attackable) == 1, "the attack entry keeps the direct-attackable byte")

	var attack: Dictionary = _choose(controller, "battle:attack:0")
	_expect(attack.ok and duel.responses.size() == 1, "an offered attack is submitted once")
	_expect(duel.responses[0].decode_s32(0) == 1, "the battle attack response packs command 1 with index 0")
	_expect(not _choose(controller, "battle:to_main2:0").ok, "a submitted battle prompt cannot be answered again")

func _test_owner_mismatch_and_retry() -> void:
	var mismatch_duel := FakeDuel.new()
	mismatch_duel.batches.append(_frame(13, _yesno_body()))
	var wrong_seat_controller = Controller.new()
	wrong_seat_controller.attach(mismatch_duel, 1)
	var mismatch_view: Dictionary = wrong_seat_controller.poll()
	_expect(mismatch_view.state == Controller.STATE_ERROR, "a prompt owned by seat 0 is refused by a seat 1 controller")
	_expect(mismatch_view.options.is_empty(), "an owner-mismatched prompt exposes no options")
	_expect(mismatch_duel.responses.is_empty(), "an owner-mismatched prompt submits nothing")

	var retry_duel := FakeDuel.new()
	retry_duel.next_is_retry = true
	retry_duel.batches.append(_frame(13, _yesno_body()))
	var retry_controller = Controller.new()
	retry_controller.attach(retry_duel, 0)
	var retry_view: Dictionary = retry_controller.poll()
	_expect(retry_view.state == Controller.STATE_AWAITING_CHOICE and retry_view.is_retry, "the retry marker is preserved with the returned prompt")
	_expect(retry_view.prompt_id > 0, "a retry prompt requires a current host prompt_id")
	var old_prompt_id: int = int(retry_view.get("prompt_id", 0))
	retry_duel.batches.append(_frame(13, _yesno_body()))
	var accepted: Dictionary = retry_controller.choose("yesno:yes", old_prompt_id)
	_expect(accepted.ok, "the retry prompt can be answered using its current prompt_id")
	var next_view: Dictionary = retry_controller.poll()
	_expect(next_view.state == Controller.STATE_AWAITING_CHOICE and next_view.prompt_id != old_prompt_id, "the next prompt receives a new host prompt_id")
	_expect(not retry_controller.choose("yesno:no", old_prompt_id).ok, "a delayed button from the prior prompt is refused even when the option ID repeats")
	_expect(retry_duel.responses.size() == 1, "the stale button does not dispatch a second answer")
	_expect(retry_controller.choose("yesno:no", next_view.prompt_id).ok, "the same visible option can be selected only with the new prompt_id")
	_expect(retry_duel.responses.size() == 2, "the new prompt receives exactly one answer")

func _test_unsupported_and_unknown() -> void:
	var chain_duel := FakeDuel.new()
	chain_duel.batches.append(_frame(20, PackedByteArray([0, 1, 0, 0, 0, 0])))
	var controller = Controller.new()
	controller.attach(chain_duel)
	var view: Dictionary = controller.poll()
	_expect(view.state == Controller.STATE_UNSUPPORTED, "an unverified prompt type is reported as unsupported")
	_expect(view.options.is_empty(), "an unsupported prompt offers no options")
	_expect(not bool(view.engine_actions_available), "an unsupported prompt claims no engine actions")
	_expect(view.message.find("20") != -1, "the unsupported message names the prompt type")
	_expect(not _choose(controller, "battle:attack:0").ok, "nothing can be submitted while the prompt is unsupported")
	_expect(chain_duel.responses.is_empty(), "an unsupported prompt submits nothing")

	var unknown_duel := FakeDuel.new()
	unknown_duel.batches.append(_frame(199, PackedByteArray([1])))
	var unknown_controller = Controller.new()
	unknown_controller.attach(unknown_duel)
	var unknown_view: Dictionary = unknown_controller.poll()
	_expect(unknown_view.state == Controller.STATE_UNSUPPORTED, "an unrecognised message type is not silently ignored")
	_expect(unknown_view.options.is_empty(), "an unrecognised message type offers no options")

func _test_malformed_and_end() -> void:
	var malformed_duel := FakeDuel.new()
	malformed_duel.batches.append(_frame(11, PackedByteArray([2])))
	var controller = Controller.new()
	controller.attach(malformed_duel)
	var view: Dictionary = controller.poll()
	_expect(view.state == Controller.STATE_ERROR, "a malformed verified prompt surfaces an explicit error")
	_expect(view.options.is_empty(), "a malformed prompt offers no options")
	_expect(not _choose(controller, "idle:summon:0").ok, "a malformed prompt cannot be answered")

	var end_duel := FakeDuel.new()
	end_duel.batches.append(_frame(5, PackedByteArray([0, 1, 1])))
	var end_controller = Controller.new()
	end_controller.attach(end_duel)
	var end_view: Dictionary = end_controller.poll()
	_expect(end_view.state == Controller.STATE_ENDED, "a win message ends the controller")
	var calls_after_end: int = end_duel.view_calls
	end_controller.poll()
	_expect(end_duel.view_calls == calls_after_end, "a finished duel is not polled again")
	_expect(not _choose(end_controller, "idle:summon:0").ok, "a finished duel accepts no choices")

## The two encoder bugs the fake used to hide, and the rule that hid them.
func _test_answer_lengths() -> void:
	# MSG_SELECT_OPTION answers with exactly four bytes. Changed by 3128630
	# "MSG_SELECT_OPTION answers with four bytes, not one": the core reads
	# returns.at<int32_t>(0), and a one-byte answer left the rest of the int32
	# zero, so every prompt took option 0 whatever was sent.
	var option_duel := FakeDuel.new()
	option_duel.batches.append(_frame(14, _option_body(3)))
	var option_controller = Controller.new()
	option_controller.attach(option_duel)
	var option_view: Dictionary = option_controller.poll()
	_expect(option_view.prompt_kind == "option", "an option prompt is offered as options")
	var option_choice: Dictionary = option_controller.choose("option:select:2", int(option_view.prompt_id))
	_expect(option_choice.ok, "choosing an offered option is accepted by a host that enforces the native length")
	_expect(option_duel.responses.size() == 1 and option_duel.responses[0].size() == 4, "an option answer is exactly four bytes")
	_expect(option_duel.responses[0].decode_u32(0) == 2, "the option answer carries the chosen index")
	_expect(option_duel.refusals == 0, "the native answer-length rule refused nothing on the option path")

	# A min 0 / max 3 MSG_SELECT_CARD may be declined with an empty selection.
	var card_duel := FakeDuel.new()
	card_duel.batches.append(_frame(15, _card_body(0, 3, 3)))
	var card_controller = Controller.new()
	card_controller.attach(card_duel)
	var card_view: Dictionary = card_controller.poll()
	_expect(card_controller.option_ids().has("select_card:submit"), "a min 0 selection offers submit with nothing chosen")
	var decline: Dictionary = card_controller.choose("select_card:submit", int(card_view.prompt_id))
	_expect(decline.ok, "declining an optional card selection is accepted")
	_expect(card_duel.responses.size() == 1 and card_duel.responses[0].size() == 8, "declining sends an empty count in eight bytes")

	# Three cards where the engine allowed up to three is legal too.
	var three_duel := FakeDuel.new()
	three_duel.batches.append(_frame(15, _card_body(0, 3, 3)))
	var three_controller = Controller.new()
	three_controller.attach(three_duel)
	var three_view: Dictionary = three_controller.poll()
	_expect(three_controller.choose("select_card:0", int(three_view.prompt_id)).ok, "a multi selection toggles a candidate")
	_expect(three_controller.choose("select_card:1", int(three_view.prompt_id)).ok, "a second candidate toggles")
	var three_choice: Dictionary = three_controller.choose("select_card:submit", int(three_view.prompt_id))
	_expect(three_choice.ok, "a selection of two is accepted when the range allows it")
	_expect(three_duel.responses[0].size() == 16, "two chosen cards answer in sixteen bytes")

	# The fake now refuses a wrong length, which is what makes the cases above mean
	# something.
	var strict_duel := FakeDuel.new()
	strict_duel.batches.append(_frame(14, _option_body(2)))
	var strict_controller = Controller.new()
	strict_controller.attach(strict_duel)
	var strict_view: Dictionary = strict_controller.poll()
	# One byte, not four: 3128630 made four bytes the rule, so the shape of the
	# old bug is what the fake has to refuse now.
	var wrong := PackedByteArray([0])
	_expect(strict_duel.seat_answer(0, int(strict_view.prompt_id), wrong) == 1, "the fake refuses a one-byte option answer")
	_expect(strict_duel.refusals == 1, "the refusal is counted rather than silently accepted")

func _card_body(minimum: int, maximum: int, count: int) -> PackedByteArray:
	var body := PackedByteArray([0, 0])
	for value in [minimum, maximum, count]:
		var word := PackedByteArray()
		word.resize(4)
		word.encode_u32(0, value)
		body.append_array(word)
	for i in range(count):
		var entry := PackedByteArray()
		entry.resize(14)
		entry.encode_u32(0, 89631139 + i)
		body.append_array(entry)
	return body

func _expect(condition: bool, description: String) -> void:
	if condition:
		print("PASS: " + description)
	else:
		failures += 1
		push_error("FAIL: " + description)
