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

func _run() -> void:
	_test_unavailable()
	_test_idle_prompt()
	_test_battle_prompt()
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
	chain_duel.batches.append(_frame(16, PackedByteArray([0, 1, 0, 0, 0, 0])))
	var controller = Controller.new()
	controller.attach(chain_duel)
	var view: Dictionary = controller.poll()
	_expect(view.state == Controller.STATE_UNSUPPORTED, "an unverified prompt type is reported as unsupported")
	_expect(view.options.is_empty(), "an unsupported prompt offers no options")
	_expect(not bool(view.engine_actions_available), "an unsupported prompt claims no engine actions")
	_expect(view.message.find("16") != -1, "the unsupported message names the prompt type")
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
