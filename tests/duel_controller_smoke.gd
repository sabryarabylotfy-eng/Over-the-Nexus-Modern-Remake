extends SceneTree
## Tests the duel controller lifecycle, the verified-prompt rendering boundary
## and the refusal paths. No native extension is loaded and no engine state is
## fabricated beyond the documented frame format.

const Controller = preload("res://scripts/duel_controller.gd")

class FakeDuel:
	extends RefCounted
	var batches: Array[PackedByteArray] = []
	var responses: Array[PackedByteArray] = []
	var process_calls := 0

	func process() -> PackedByteArray:
		process_calls += 1
		return batches.pop_front() if not batches.is_empty() else PackedByteArray()

	func respond(data: PackedByteArray) -> void:
		responses.append(data)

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
	_expect(int(view.options[0].entry.position) == 1, "the chain entry keeps the loc_info position field")
	var passed: Dictionary = controller.choose("chain:pass")
	_expect(passed.ok and duel.responses.size() == 1, "passing on a chain submits one response")
	_expect(duel.responses[0].decode_s32(0) == -1, "passing encodes -1")

	var forced_duel := FakeDuel.new()
	forced_duel.batches.append(_frame(16, _chain_body(1, true)))
	var forced_controller = Controller.new()
	forced_controller.attach(forced_duel)
	forced_controller.poll()
	var forced_ids: Array = forced_controller.option_ids()
	_expect(forced_ids.size() == 1 and forced_ids.has("chain:activate:0"), "a forced chain offers no pass option")
	_expect(not forced_controller.choose("chain:pass").ok, "passing on a forced chain is refused")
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
	var yes: Dictionary = controller.choose("yesno:yes")
	_expect(yes.ok and duel.responses.size() == 1, "answering yes submits once")
	_expect(duel.responses[0].decode_s32(0) == 1, "yes encodes 1")

	var no_duel := FakeDuel.new()
	no_duel.batches.append(_frame(13, _yesno_body()))
	var no_controller = Controller.new()
	no_controller.attach(no_duel)
	no_controller.poll()
	var no: Dictionary = no_controller.choose("yesno:no")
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
	var chosen: Dictionary = controller.choose("option:select:2")
	_expect(chosen.ok and duel.responses.size() == 1, "choosing an offered option submits once")
	_expect(duel.responses[0].decode_s32(0) == 2, "the option index is encoded")

	var missing_duel := FakeDuel.new()
	missing_duel.batches.append(_frame(14, _option_body(2)))
	var missing_controller = Controller.new()
	missing_controller.attach(missing_duel)
	missing_controller.poll()
	_expect(not missing_controller.choose("option:select:2").ok, "an option index the prompt did not offer is refused")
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
	var chosen: Dictionary = controller.choose("position:faceup_defense")
	_expect(chosen.ok and duel.responses.size() == 1, "an offered position submits once")
	_expect(duel.responses[0].decode_s32(0) == 4, "the position value is encoded")
	_expect(not controller.choose("position:faceup_attack").ok, "the position prompt cannot be answered twice")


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
	var chosen: Dictionary = controller.choose("place:0_mzone_1")
	_expect(chosen.ok and duel.responses.size() == 1, "an offered placement submits once")
	_expect(duel.responses[0].size() == 3, "the place response is a three-byte position triple")
	_expect(duel.responses[0][0] == 0 and duel.responses[0][1] == 4 and duel.responses[0][2] == 1, "the triple carries player, location and sequence")
	_expect(not controller.choose("place:0_mzone_1").ok, "the place prompt cannot be answered twice")

	var multi_duel := FakeDuel.new()
	multi_duel.batches.append(_frame(18, _place_body(2, 0)))
	var multi_controller = Controller.new()
	multi_controller.attach(multi_duel)
	var multi_view: Dictionary = multi_controller.poll()
	_expect(multi_view.state == Controller.STATE_UNSUPPORTED, "a prompt asking for several placements is unsupported rather than half-answered")
	_expect(multi_view.options.is_empty(), "a multi-placement prompt offers no options")
	_expect(not multi_controller.choose("place:0_mzone_0").ok, "nothing can be submitted for a multi-placement prompt")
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
	_expect(int(view.prompt.code) == 26202165, "the effect prompt keeps the card code")
	_expect(int(view.prompt.entry.sequence) == 2 and int(view.prompt.entry.location) == 4, "the effect prompt keeps the card location")
	var yes: Dictionary = controller.choose("effectyn:yes")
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
	duel.batches.append(_frame(15, _select_card_body(3, true, 1, 1)))
	var controller = Controller.new()
	controller.attach(duel)
	var view: Dictionary = controller.poll()
	_expect(view.state == Controller.STATE_AWAITING_CHOICE and view.prompt_kind == "select_card", "a verified card selection becomes awaiting_choice")
	var ids: Array = controller.option_ids()
	_expect(ids.size() == 4, "three cards plus cancel are offered")
	_expect(ids.has("select_card:2") and ids.has("select_card:cancel"), "card options carry the index and the cancel")
	_expect(int(view.options[1].entry.code) == 46986415, "the card entry keeps the engine's card code")
	var chosen: Dictionary = controller.choose("select_card:2")
	_expect(chosen.ok and duel.responses.size() == 1, "an offered card submits once")
	_expect(duel.responses[0].size() == 12, "a single card response is type, count and index")
	_expect(duel.responses[0].decode_s32(0) == 0 and duel.responses[0].decode_u32(4) == 1 and duel.responses[0].decode_u32(8) == 2, "the response selects type 0, one card, index 2")

	var cancel_duel := FakeDuel.new()
	cancel_duel.batches.append(_frame(15, _select_card_body(2, true, 1, 1)))
	var cancel_controller = Controller.new()
	cancel_controller.attach(cancel_duel)
	cancel_controller.poll()
	var cancelled: Dictionary = cancel_controller.choose("select_card:cancel")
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
	var view: Dictionary = controller.poll()
	_expect(view.state == Controller.STATE_AWAITING_CHOICE, "a multi-card selection is answered instead of refused")
	_expect(controller.option_ids().size() == 4, "every card is offered as a toggle and no submit yet")
	_expect(not controller.option_ids().has("select_card:submit"), "no submit is offered before the minimum is met")

	var first: Dictionary = controller.choose("select_card:0")
	_expect(first.ok and bool(first.get("toggled", false)) and not bool(first.get("submitted", true)), "choosing a card toggles it without submitting")
	_expect(duel.responses.is_empty(), "a toggle submits nothing to the engine")
	_expect(not controller.option_ids().has("select_card:submit"), "one card is still below a minimum of two")

	controller.choose("select_card:2")
	_expect(controller.option_ids().has("select_card:submit"), "submit appears once the minimum is met")
	_expect(controller.ui_state().selection == [0, 2], "the pending selection is exposed to a UI")

	controller.choose("select_card:2")
	_expect(not controller.option_ids().has("select_card:submit"), "toggling a card off drops back below the minimum")
	controller.choose("select_card:2")
	controller.choose("select_card:1")
	_expect(controller.ui_state().selection.size() == 3, "three cards can be selected within the maximum")
	var over: Dictionary = controller.choose("select_card:3")
	_expect(not over.ok, "a fourth card is refused once the maximum of three is reached")
	_expect(duel.responses.is_empty(), "a refused toggle still submits nothing")

	controller.choose("select_card:1")
	var submitted: Dictionary = controller.choose("select_card:submit")
	_expect(submitted.ok and duel.responses.size() == 1, "submitting the selection sends exactly one response")
	var response: PackedByteArray = duel.responses[0]
	_expect(response.size() == 16, "a two-card response is type, count and two indices")
	_expect(response.decode_s32(0) == 0 and response.decode_u32(4) == 2, "the response declares type 0 and a count of two")
	_expect(response.decode_u32(8) == 0 and response.decode_u32(12) == 2, "the response carries the selected indices")
	_expect(controller.state == Controller.STATE_READY, "a submitted selection returns the controller to ready")


func _test_poll_gate() -> void:
	var duel := FakeDuel.new()
	duel.batches.append(_frame(11, _idle_body()))
	var controller = Controller.new()
	controller.attach(duel)
	controller.poll()
	var calls_after_prompt: int = duel.process_calls
	var ids_before: Array = controller.option_ids()
	var again: Dictionary = controller.poll()
	_expect(duel.process_calls == calls_after_prompt, "polling while a prompt is pending does not call process() again")
	_expect(again.state == Controller.STATE_AWAITING_CHOICE, "the pending prompt survives a repeated poll")
	_expect(controller.option_ids() == ids_before, "the offered options are unchanged by a repeated poll")

	var unsupported_duel := FakeDuel.new()
	unsupported_duel.batches.append(_frame(20, PackedByteArray([0])))
	var unsupported_controller = Controller.new()
	unsupported_controller.attach(unsupported_duel)
	unsupported_controller.poll()
	var calls_after_unsupported: int = unsupported_duel.process_calls
	unsupported_controller.poll()
	_expect(unsupported_duel.process_calls == calls_after_unsupported, "polling while a prompt is unsupported does not call process() again")

	var ready_duel := FakeDuel.new()
	ready_duel.batches.append(_frame(11, _idle_body()))
	var ready_controller = Controller.new()
	ready_controller.attach(ready_duel)
	ready_controller.poll()
	ready_controller.choose("idle:summon:0")
	var calls_before_next: int = ready_duel.process_calls
	ready_controller.poll()
	_expect(ready_duel.process_calls == calls_before_next + 1, "polling after a submitted choice asks the engine for the next step")

func _run() -> void:
	_test_unavailable()
	_test_idle_prompt()
	_test_poll_gate()
	_test_battle_prompt()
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
	_expect(not controller.attach(RefCounted.new()), "an object without process()/respond() is refused")
	_expect(controller.ui_state().state == Controller.STATE_UNAVAILABLE, "unavailable state is visible to a UI")
	_expect(not bool(controller.ui_state().engine_actions_available), "unavailable state offers no engine actions")
	_expect(not controller.choose("idle:summon:0").ok, "choosing with no duel attached fails explicitly")
	_expect(controller.poll().state == Controller.STATE_UNAVAILABLE, "polling with no duel attached stays unavailable")

func _test_idle_prompt() -> void:
	var duel := FakeDuel.new()
	duel.batches.append(_frame(11, _idle_body()))
	var controller = Controller.new()
	_expect(controller.attach(duel), "a duel-like object with process() and respond() is accepted")
	_expect(controller.state == Controller.STATE_READY, "attach leaves the controller ready")

	var view: Dictionary = controller.poll()
	_expect(view.state == Controller.STATE_AWAITING_CHOICE, "a verified idle prompt becomes awaiting_choice")
	_expect(view.prompt_kind == "idle", "the prompt kind is reported as idle")
	_expect(view.player == 0, "the prompt player id is reported")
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
	_expect(int(summon.entry.controller) == 0 and int(summon.entry.location) == 1, "the offered entry keeps controller and location")
	_expect(int(summon.entry.sequence) == 0, "the offered entry keeps the sequence")

	var rejected: Dictionary = controller.choose("idle:to_end:0")
	_expect(not rejected.ok, "an action the prompt does not offer is refused")
	_expect(duel.responses.is_empty(), "a refused action submits nothing to the engine")
	_expect(controller.state == Controller.STATE_AWAITING_CHOICE, "a refused action leaves the prompt on screen")

	var invalid: Dictionary = controller.choose("idle:summon:7")
	_expect(not invalid.ok, "an index outside the offered list is refused")
	_expect(duel.responses.is_empty(), "an out-of-range index submits nothing")

	var chosen: Dictionary = controller.choose("idle:summon:0")
	_expect(chosen.ok, "an offered summon is accepted")
	_expect(duel.responses.size() == 1, "exactly one response reaches the engine")
	_expect(duel.responses[0].size() == 4, "the idle response is four bytes")
	_expect(duel.responses[0].decode_s32(0) == 0, "the idle summon response packs command 0 with index 0")
	_expect(controller.state == Controller.STATE_READY, "a submitted choice returns the controller to ready")

	var second: Dictionary = controller.choose("idle:summon:0")
	_expect(not second.ok, "the same prompt cannot be answered twice")
	_expect(duel.responses.size() == 1, "the duplicate attempt submits nothing")

	var idle_view: Dictionary = controller.poll()
	_expect(idle_view.state == Controller.STATE_READY, "an empty batch keeps the controller ready instead of inventing a prompt")
	_expect(idle_view.options.is_empty(), "an empty batch offers no actions")

func _test_battle_prompt() -> void:
	var duel := FakeDuel.new()
	duel.batches.append(_frame(10, _battle_body()))
	var controller = Controller.new()
	controller.attach(duel)
	var view: Dictionary = controller.poll()
	_expect(view.state == Controller.STATE_AWAITING_CHOICE and view.prompt_kind == "battle", "a verified battle prompt becomes awaiting_choice")
	_expect(view.player == 1, "the battle prompt keeps the engine's player id")

	var ids: Array = controller.option_ids()
	_expect(ids.size() == 2, "the battle prompt offers the attack and the allowed Main Phase 2")
	_expect(ids.has("battle:attack:0") and ids.has("battle:to_main2:0"), "battle option ids name the action and index")
	_expect(not ids.has("battle:to_end:0"), "battle end phase is not offered when its flag is clear")
	_expect(int(view.options[0].entry.code) == 89631139, "the attack entry keeps the engine's card code")
	_expect(int(view.options[0].entry.direct_attackable) == 1, "the attack entry keeps the direct-attackable byte")

	var attack: Dictionary = controller.choose("battle:attack:0")
	_expect(attack.ok and duel.responses.size() == 1, "an offered attack is submitted once")
	_expect(duel.responses[0].decode_s32(0) == 1, "the battle attack response packs command 1 with index 0")
	_expect(not controller.choose("battle:to_main2:0").ok, "a submitted battle prompt cannot be answered again")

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
	_expect(not controller.choose("battle:attack:0").ok, "nothing can be submitted while the prompt is unsupported")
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
	_expect(not controller.choose("idle:summon:0").ok, "a malformed prompt cannot be answered")

	var end_duel := FakeDuel.new()
	end_duel.batches.append(_frame(5, PackedByteArray([0, 1, 1])))
	var end_controller = Controller.new()
	end_controller.attach(end_duel)
	var end_view: Dictionary = end_controller.poll()
	_expect(end_view.state == Controller.STATE_ENDED, "a win message ends the controller")
	var calls_after_end: int = end_duel.process_calls
	end_controller.poll()
	_expect(end_duel.process_calls == calls_after_end, "a finished duel is not polled again")
	_expect(not end_controller.choose("idle:summon:0").ok, "a finished duel accepts no choices")

func _expect(condition: bool, description: String) -> void:
	if condition:
		print("PASS: " + description)
	else:
		failures += 1
		push_error("FAIL: " + description)
