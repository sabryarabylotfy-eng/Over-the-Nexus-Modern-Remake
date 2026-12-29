extends SceneTree
## Tests the duel controller lifecycle, the verified-prompt rendering boundary
## and the refusal paths. No native extension is loaded and no engine state is
## fabricated beyond the documented frame format.

const Controller = preload("res://scripts/duel_controller.gd")

## A duel-like object speaking the seat surface, which is what the cutover left
## behind: seat_view(seat) returns {ok, bytes, prompt_id, is_retry} and
## seat_answer(seat, prompt_id, response) returns a result code. There is no
## process()/respond() pair to fake any more - the capability moved, it was not
## deleted, so this fake moved with it.
class FakeDuel:
	extends RefCounted
	var batches: Array[PackedByteArray] = []
	var responses: Array[PackedByteArray] = []
	var view_calls := 0
	var _prompt_id := 0

	func seat_view(seat: int) -> Dictionary:
		if seat != 0:
			# The seat with nothing to answer still answers: an empty batch with
			# no events, which the controller reads as "nothing from this seat".
			return {"ok": true, "bytes": PackedByteArray(), "prompt_id": 0, "is_retry": false}
		view_calls += 1
		var bytes: PackedByteArray = batches.pop_front() if not batches.is_empty() else PackedByteArray()
		if bytes.is_empty():
			return {"ok": true, "bytes": PackedByteArray(), "prompt_id": 0, "is_retry": false}
		_prompt_id += 1
		return {"ok": true, "bytes": bytes, "prompt_id": _prompt_id, "is_retry": false}

	func seat_answer(seat: int, prompt_id: int, response: PackedByteArray) -> int:
		responses.append(response)
		return 0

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

func _test_hidden_prompt_redaction() -> void:
	var controller = Controller.new()
	var facedown := PackedByteArray()
	facedown.resize(23)
	facedown.encode_u32(0, 123456)
	facedown.encode_u8(4, 1)
	facedown.encode_u8(5, 4)
	facedown.encode_u32(6, 2)
	facedown.encode_u32(10, 0x2)
	facedown.encode_u64(14, 987654)
	facedown.encode_u8(22, 0)
	var chain_prompt := {"player": 0, "kind": "chain", "chains": [facedown]}
	var safe_chain: Dictionary = controller._viewer_safe_prompt(chain_prompt)
	var safe_entry: PackedByteArray = safe_chain.chains[0]
	_expect(safe_entry.decode_u32(0) == 0, "a chain prompt redacts an opponent facedown card code")
	_expect(safe_entry.decode_u64(14) == 0, "a chain prompt redacts a description that may identify the hidden card")

	var faceup := facedown.duplicate()
	faceup.encode_u32(10, 0x1)
	var safe_faceup: Dictionary = controller._viewer_safe_prompt({"player": 0, "kind": "chain", "chains": [faceup]})
	_expect(safe_faceup.chains[0].decode_u32(0) == 123456, "a face-up opponent chain card remains identifiable")

	var overlay := facedown.duplicate()
	overlay.encode_u8(5, 0x84)
	overlay.encode_u32(10, 0x2)
	var safe_overlay: Dictionary = controller._viewer_safe_prompt({"player": 0, "kind": "chain", "chains": [overlay]})
	_expect(safe_overlay.chains[0].decode_u32(0) == 123456, "overlay material index is never mistaken for a facedown position")

	var effect_prompt := {
		"player": 0,
		"kind": "effectyn",
		"code": 654321,
		"entry": {"controller": 1, "location": 4, "sequence": 0, "position": 0x8},
		"description": 456789,
	}
	var safe_effect: Dictionary = controller._viewer_safe_prompt(effect_prompt)
	_expect(not safe_effect.has("code") and not safe_effect.has("description"), "effect prompts redact hidden opponent card identity and description")

	controller._options.append({"id": "chain:activate:0", "entry": {"code": 123456, "controller": 1, "location": 4, "sequence": 0, "description": 987654}})
	var safe_options: Array[Dictionary] = controller._viewer_safe_options(0)
	_expect(not safe_options[0].entry.has("code") and not safe_options[0].entry.has("description"), "viewer option projections redact opponent identity when position is unavailable")

	var hidden_chain_body := _chain_body(1, true)
	# The first 23-byte chain entry begins after the 15-byte prompt header.
	hidden_chain_body.encode_u8(19, 1) # controller = opponent seat
	hidden_chain_body.encode_u8(20, 4) # monster zone
	hidden_chain_body.encode_u32(25, 0x2) # facedown defense position
	var hidden_chain_duel := FakeDuel.new()
	hidden_chain_duel.batches.append(_frame(16, hidden_chain_body))
	var hidden_chain_controller = Controller.new()
	hidden_chain_controller.attach(hidden_chain_duel)
	hidden_chain_controller.poll()
	var chosen_hidden_chain: Dictionary = hidden_chain_controller.choose("chain:activate:0")
	_expect(chosen_hidden_chain.ok, "the owning viewer can submit an offered opponent-card chain action")
	_expect(not chosen_hidden_chain.option.entry.has("code") and not chosen_hidden_chain.option.entry.has("description"), "choose() returns a sanitized copy for a hidden opponent chain card")
	_expect(hidden_chain_duel.responses.size() == 1, "sanitizing the returned choice does not block the engine response")

	var missing_owner: Dictionary = controller._viewer_safe_prompt({
		"player": 0, "kind": "effectyn", "code": 999, "description": 888,
	})
	_expect(not missing_owner.has("code") and not missing_owner.has("description"), "effect prompt without ownership metadata fails closed")

	var idle_raw: Dictionary = controller._viewer_safe_prompt({
		"player": 0, "kind": "idle", "lists": [[facedown]], "chains": [facedown],
	})
	_expect(not idle_raw.has("lists") and not idle_raw.has("chains"), "idle viewer prompt omits raw packed card identity payloads")

	var battle_raw: Dictionary = controller._viewer_safe_prompt({
		"player": 0, "kind": "battle", "chains": [facedown], "attacks": [facedown],
	})
	_expect(not battle_raw.has("chains") and not battle_raw.has("attacks"), "battle viewer prompt omits raw packed card identity payloads")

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
	var opponent_view: Dictionary = controller.ui_state(1)
	_expect(opponent_view.selection.is_empty(), "the non-owning seat cannot read the pending card selection")
	_expect(opponent_view.options.is_empty() and not bool(opponent_view.get("awaiting_player_input", false)), "the non-owning seat receives no candidate options or input authority")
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


func _select_card_body(card_count: int, cancelable: bool, min_cards: int, max_cards: int, controller: int = 0, position: int = 1) -> PackedByteArray:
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
		entry.encode_u8(4, controller)
		entry.encode_u8(5, 1)
		entry.encode_u32(6, i)
		entry.encode_u32(10, position)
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
	_expect(int(view.options[1].entry.code) == 46986415, "the prompt owner can identify an eligible own-deck search candidate")
	_expect(not view.options[1].entry.has("sequence"), "the prompt owner cannot read the candidate's exact deck position")
	_expect(view.prompt.cards[1].size() == 14 and view.prompt.cards[1].decode_u32(0) == 46986415, "the owner receives eligible candidate identity but not deck sequence")
	var hidden_duel := FakeDuel.new()
	hidden_duel.batches.append(_frame(15, _select_card_body(1, false, 1, 1, 1, 0x8)))
	var hidden_controller = Controller.new()
	hidden_controller.attach(hidden_duel)
	var hidden_view: Dictionary = hidden_controller.poll()
	_expect(not hidden_view.options[0].entry.has("code"), "an opponent facedown SELECT_CARD candidate remains redacted")
	_expect(hidden_view.prompt.cards[0].size() == 10, "opponent facedown candidate prompt omits its card code")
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
	_expect(int(strict_controller.ui_state().options[0].entry.code) == 46986414 and not strict_controller.ui_state().options[0].entry.has("sequence"), "the prompt owner sees eligible candidate identity but not its deck sequence in select-card UI state")

	var multi_duel := FakeDuel.new()
	multi_duel.batches.append(_frame(15, _select_card_body(3, false, 2, 3)))
	var multi_controller = Controller.new()
	multi_controller.attach(multi_duel)
	var multi_view: Dictionary = multi_controller.poll()
	_expect(multi_view.state == Controller.STATE_AWAITING_CHOICE, "a valid multi-card selection becomes an actionable prompt")
	_expect(multi_view.options.size() == 3, "a non-cancelable multi-card prompt offers all three candidates")
	_expect(multi_duel.responses.is_empty(), "opening a multi-card prompt does not submit a partial response")
	_expect(multi_view.get("selection", []).is_empty(), "a multi-card prompt starts with no selected candidates")

func _run() -> void:
	var controller_script: Script = load("res://scripts/duel_controller.gd")
	if controller_script == null or not controller_script.can_instantiate():
		push_error("DuelController failed to compile; refusing a false-green smoke run.")
		quit(1)
		return
	_test_unavailable()
	_test_idle_prompt()
	_test_battle_prompt()
	_test_chain_prompt()
	_test_hidden_prompt_redaction()
	_test_effectyn_prompt()
	_test_yesno_prompt()
	_test_option_prompt()
	_test_select_card_prompt()
	_test_multi_card_selection()
	_test_place_prompt()
	_test_position_prompt()
	_test_unsupported_and_unknown()
	_test_malformed_and_end()
	_test_poll_safety_and_retry()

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
	_expect(view.events.is_empty(), "raw OCG events are never exposed through the viewer state")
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
	_expect(view.state == Controller.STATE_AWAITING_CHOICE and view.prompt_kind == "opponent_turn", "a seat 1 battle prompt is hidden behind an opponent-turn marker")
	_expect(view.player == 1, "the battle prompt keeps the engine's player id")

	var ids: Array = controller.option_ids(1)
	_expect(view.options.is_empty(), "seat 1 prompt payload is hidden from the default human viewer")
	_expect(view.events.is_empty(), "raw OCG message events are never exposed through UI state")
	_expect(view.prompt_kind == "opponent_turn", "the non-owner sees only a generic opponent-turn marker")
	var owner_view: Dictionary = controller.ui_state(1)
	_expect(owner_view.prompt_kind == "battle" and owner_view.options.size() == 2, "the owning seat receives its own prompt and options")
	_expect(view.message == "The other seat has an active or most recent engine prompt.", "the non-owner receives no prompt-specific status text")
	_expect(owner_view.message.find("battle") != -1, "the owning seat receives its own prompt status text")
	var invalid_view: Dictionary = controller.ui_state(2)
	_expect(invalid_view.prompt_kind.is_empty() and invalid_view.player == -1, "an invalid viewer receives no prompt marker or player identity")
	_expect(owner_view.events.is_empty(), "the owning seat still cannot access unfiltered raw events")
	_expect(controller.ui_state(2).options.is_empty(), "an invalid viewer seat receives no options")
	_expect(controller.ui_state(0.0).options.is_empty(), "a float viewer seat is rejected without coercion")
	_expect(controller.option_ids("1").is_empty(), "a string viewer seat cannot enumerate options")
	_expect(not controller.choose_for_seat(1.0, "battle:attack:0").ok, "a float response seat is rejected without coercion")
	_expect(controller.option_ids().is_empty(), "human seat 0 cannot enumerate seat 1 option ids")
	_expect(ids.size() == 2, "the battle prompt offers the attack and the allowed Main Phase 2 to its owner")
	_expect(ids.has("battle:attack:0") and ids.has("battle:to_main2:0"), "battle option ids name the action and index")
	_expect(not ids.has("battle:to_end:0"), "battle end phase is not offered when its flag is clear")
	_expect(int(owner_view.options[0].entry.code) == 89631139, "the owning seat's attack entry keeps the engine's offered card code")
	_expect(int(owner_view.options[0].entry.direct_attackable) == 1, "the owning seat's attack entry keeps the direct-attackable byte")

	var human_attack: Dictionary = controller.choose("battle:attack:0")
	_expect(not human_attack.ok and duel.responses.is_empty(), "seat 0 cannot submit a response to seat 1 prompt")
	var attack: Dictionary = controller.choose_for_seat(1, "battle:attack:0")
	_expect(attack.ok and duel.responses.size() == 1, "the owning seat can submit its offered attack once")
	_expect(duel.responses[0].decode_s32(0) == 1, "the battle attack response packs command 1 with index 0")
	var non_owner_after_choice: Dictionary = controller.ui_state(0)
	_expect(non_owner_after_choice.message == "The other seat has an active or most recent engine prompt.", "a non-owner cannot read the opponent's submitted option id")
	_expect(not controller.choose("battle:to_main2:0").ok, "a submitted battle prompt cannot be answered again")

func _test_unsupported_and_unknown() -> void:
	# Type 21, not 20: 20 became a verified prompt type, so a malformed body for
	# it now fails closed as an error rather than as unsupported. 21 is still on
	# the unverified list, which is the behaviour this asserts.
	var chain_duel := FakeDuel.new()
	chain_duel.batches.append(_frame(21, PackedByteArray([0, 1, 0, 0, 0, 0])))
	var controller = Controller.new()
	controller.attach(chain_duel)
	var view: Dictionary = controller.poll()
	_expect(view.state == Controller.STATE_UNSUPPORTED, "an unverified prompt type is reported as unsupported")
	_expect(view.options.is_empty(), "an unsupported prompt offers no options")
	_expect(not bool(view.engine_actions_available), "an unsupported prompt claims no engine actions")
	_expect(view.message.find("21") != -1, "the unsupported message names the prompt type")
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
	var calls_after_end: int = end_duel.view_calls
	end_controller.poll()
	_expect(end_duel.view_calls == calls_after_end, "a finished duel is not read again")
	_expect(not end_controller.choose("idle:summon:0").ok, "a finished duel accepts no choices")

func _test_poll_safety_and_retry() -> void:
	# A second poll while a prompt is waiting must be a pure UI-state read.
	var waiting_duel := FakeDuel.new()
	waiting_duel.batches.append(_frame(11, _idle_body()))
	var waiting_controller = Controller.new()
	waiting_controller.attach(waiting_duel)
	var first_view: Dictionary = waiting_controller.poll()
	var calls_after_prompt: int = waiting_duel.view_calls
	var repeated_view: Dictionary = waiting_controller.poll()
	_expect(first_view.state == Controller.STATE_AWAITING_CHOICE, "the initial prompt enters awaiting_choice")
	_expect(waiting_duel.view_calls == calls_after_prompt, "polling again while awaiting a choice does not read the seat again")
	_expect(repeated_view.state == Controller.STATE_AWAITING_CHOICE and repeated_view.options.size() == first_view.options.size(), "a repeated poll preserves the exact waiting prompt")

	# Unsupported and malformed states are sticky; polling cannot erase them.
	# Type 21: 20 is a verified prompt type now, so it would land on the error
	# path rather than the unsupported one.
	var unsupported_duel := FakeDuel.new()
	unsupported_duel.batches.append(_frame(21, PackedByteArray([0, 1, 0, 0, 0, 0])))
	var unsupported_controller = Controller.new()
	unsupported_controller.attach(unsupported_duel)
	unsupported_controller.poll()
	var unsupported_calls: int = unsupported_duel.view_calls
	_expect(unsupported_controller.poll().state == Controller.STATE_UNSUPPORTED, "polling does not clear an unsupported prompt")
	_expect(unsupported_duel.view_calls == unsupported_calls, "polling an unsupported state does not read the seat again")

	var malformed_duel := FakeDuel.new()
	malformed_duel.batches.append(_frame(11, PackedByteArray([2])))
	var malformed_controller = Controller.new()
	malformed_controller.attach(malformed_duel)
	malformed_controller.poll()
	var malformed_calls: int = malformed_duel.view_calls
	_expect(malformed_controller.poll().state == Controller.STATE_ERROR, "polling does not clear a malformed-prompt error")
	_expect(malformed_duel.view_calls == malformed_calls, "polling an error state does not read the seat again")

	# MSG_RETRY means the core rejected the response and still needs one; do
	# not mislabel it as an ordinary notification or return to READY.
	var retry_duel := FakeDuel.new()
	retry_duel.batches.append(_frame(13, PackedByteArray([0, 0, 0, 0, 0, 0, 0, 0, 0])))
	var retry_controller = Controller.new()
	retry_controller.attach(retry_duel)
	var yesno_view: Dictionary = retry_controller.poll()
	_expect(yesno_view.state == Controller.STATE_AWAITING_CHOICE, "a valid yes/no prompt is accepted before retry test")
	var yes_id := retry_controller.option_ids()[0]
	_expect(retry_controller.choose(yes_id).ok, "the test submits one yes/no response")
	retry_duel.batches.append(_frame(1, PackedByteArray()))
	var retry_view: Dictionary = retry_controller.poll()
	_expect(retry_view.state == Controller.STATE_ERROR, "MSG_RETRY becomes an explicit error instead of READY")
	_expect(retry_view.options.is_empty(), "MSG_RETRY exposes no stale or invented options")
	var retry_calls: int = retry_duel.view_calls
	_expect(retry_controller.poll().state == Controller.STATE_ERROR, "MSG_RETRY error remains visible")
	_expect(retry_duel.view_calls == retry_calls, "polling after MSG_RETRY does not consume another core step")

func _expect(condition: bool, description: String) -> void:
	if condition:
		print("PASS: " + description)
	else:
		failures += 1
		push_error("FAIL: " + description)
