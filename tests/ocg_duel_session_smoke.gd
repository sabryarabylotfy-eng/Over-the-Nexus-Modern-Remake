extends SceneTree
## Tests the session boundary without loading a native extension or fabricating responses.

const Session = preload("res://scripts/ocg_duel_session.gd")

class FakeDuel:
	extends RefCounted
	var batches: Array[PackedByteArray] = []
	var last_error := ""
	func seat_view(_seat: int) -> Dictionary:
		return {
			"ok": true,
			"bytes": batches.pop_front() if not batches.is_empty() else PackedByteArray(),
			"prompt_id": 7,
			"is_retry": false,
			"refused_type": 0,
			"error": "",
		}
	func seat_answer(_seat: int, prompt_id: int, data: PackedByteArray) -> int:
		if prompt_id <= 0:
			last_error = "no prompt"
			return 2
		if data.is_empty():
			last_error = "empty answer"
			return 5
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

func _idle_prompt() -> PackedByteArray:
	var body := PackedByteArray([0])
	for _i in range(5):
		body.append_array(PackedByteArray([0, 0, 0, 0]))
	body.append_array(PackedByteArray([0, 0, 0, 0]))
	body.append_array(PackedByteArray([0, 0, 0]))
	return body

func _battle_prompt() -> PackedByteArray:
	var body := PackedByteArray([1])
	body.append_array(PackedByteArray([0, 0, 0, 0]))
	body.append_array(PackedByteArray([0, 0, 0, 0]))
	body.append_array(PackedByteArray([1, 0]))
	return body

func _idle_prompt_with_actions() -> PackedByteArray:
	var body := PackedByteArray([0])
	body.append_array(PackedByteArray([1, 0, 0, 0]))
	body.append_array(PackedByteArray([11, 0, 4, 0, 0, 0, 0, 0, 0, 0]))
	for _i in range(4):
		body.append_array(PackedByteArray([0, 0, 0, 0]))
	body.append_array(PackedByteArray([1, 0, 0, 0]))
	body.append_array(PackedByteArray([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1]))
	body.append_array(PackedByteArray([1, 0, 0]))
	return body

func _battle_prompt_with_actions() -> PackedByteArray:
	var body := PackedByteArray([1])
	body.append_array(PackedByteArray([1, 0, 0, 0]))
	body.append_array(PackedByteArray([21, 0, 4, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1]))
	body.append_array(PackedByteArray([1, 0, 0, 0]))
	body.append_array(PackedByteArray([21, 0, 4, 0, 0, 0, 0, 0]))
	body.append_array(PackedByteArray([1, 0]))
	return body

func _run() -> void:
	var session = Session.new()
	var idle := _frame(11, _idle_prompt())
	var battle := _frame(10, _battle_prompt())
	var combined := idle.duplicate()
	combined.append_array(battle)
	var result: Dictionary = session.ingest_batch(combined)
	_expect(result.ok and result.events.size() == 2, "two verified menu prompts become two prompt events")
	_expect(result.events.size() == 2 and result.events[0].kind == "prompt" and result.events[0].prompt.kind == "idle", "idle prompt is typed")
	_expect(result.events.size() == 2 and result.events[1].prompt.kind == "battle" and result.events[1].prompt.player == 1, "battle prompt preserves player id")
	_expect(result.pending_bytes == 0, "complete batch leaves no buffered bytes")

	var notification: Dictionary = session.ingest_batch(_frame(5, PackedByteArray([1, 0])))
	_expect(notification.ok and notification.events.size() == 1, "non-menu message remains an event")
	_expect(notification.events.size() == 1 and notification.events[0].kind == "raw_message" and notification.events[0].type == 5, "non-menu message stays opaque and is not called a prompt")

	session.reset()
	var split := idle.slice(0, 6)
	var partial: Dictionary = session.ingest_batch(split)
	_expect(partial.ok and partial.events.is_empty() and partial.pending_bytes == 6, "partial message remains buffered without false event")
	var rest: Dictionary = session.ingest_batch(idle.slice(6))
	_expect(rest.ok and rest.events.size() == 1 and rest.events[0].prompt.kind == "idle", "split frame completes into one verified prompt")

	session.reset()
	var malformed := _frame(11, PackedByteArray([2]))
	var rejected: Dictionary = session.ingest_batch(malformed)
	_expect(not rejected.ok and rejected.events.is_empty() and not rejected.error.is_empty(), "malformed known prompt is rejected and never exposed")

	var fake := FakeDuel.new()
	fake.batches.append(battle)
	var polled: Dictionary = session.poll_seat(fake, 0)
	_expect(polled.ok and polled.events.size() == 1 and polled.events[0].prompt.kind == "battle", "poll_seat obtains the fresh batch from the seat view")
	_expect(polled.ok and int(polled.prompt_id) == 7 and not polled.is_retry, "poll_seat carries the prompt id the host handed out")
	var answered: Dictionary = session.answer(fake, 0, int(polled.prompt_id), session.encode_battle_choice(polled.events[0].prompt, 2).response)
	_expect(answered.ok, "an answer is accepted for the prompt id the host handed out")
	_expect(not session.answer(fake, 0, 0, PackedByteArray([0, 0, 0, 0])).ok, "an answer without a prompt id is refused")
	_expect(not session.answer(fake, 0, 9, PackedByteArray()).ok, "an empty answer is refused")


	var idle_actions_result: Dictionary = session.ingest_batch(_frame(11, _idle_prompt_with_actions()))
	var idle_actions: Dictionary = idle_actions_result.events[0].prompt if idle_actions_result.ok and not idle_actions_result.events.is_empty() else {}
	var summon_response: Dictionary = session.encode_idle_choice(idle_actions, 0, 0)
	_expect(summon_response.ok and int(summon_response.packed_value) == 0 and summon_response.response.size() == 4, "idle summon choice encodes verified command type and index")
	var chain_response: Dictionary = session.encode_idle_choice(idle_actions, 5, 0)
	_expect(chain_response.ok and int(chain_response.packed_value) == 5, "idle activation choice encodes the verified chain index")
	var phase_response: Dictionary = session.encode_idle_choice(idle_actions, 6)
	_expect(phase_response.ok and int(phase_response.packed_value) == 6, "offered battle-phase transition encodes")
	_expect(not session.encode_idle_choice(idle_actions, 0, 1).ok, "idle choice outside the legal entry list is rejected")
	_expect(not session.encode_idle_choice(idle_actions, 7).ok, "unoffered idle end phase is rejected")

	var battle_actions_result: Dictionary = session.ingest_batch(_frame(10, _battle_prompt_with_actions()))
	var battle_actions: Dictionary = battle_actions_result.events[0].prompt if battle_actions_result.ok and not battle_actions_result.events.is_empty() else {}
	var attack_response: Dictionary = session.encode_battle_choice(battle_actions, 1, 0)
	_expect(attack_response.ok and int(attack_response.packed_value) == 1, "battle attack choice encodes verified attack index")
	_expect(not session.encode_battle_choice(battle_actions, 1, 1).ok, "battle attack outside legal list is rejected")
	var main2_response: Dictionary = session.encode_battle_choice(battle_actions, 2)
	_expect(main2_response.ok and int(main2_response.packed_value) == 2, "offered Main Phase 2 transition encodes")
	_expect(not session.encode_battle_choice(battle_actions, 3).ok, "unoffered battle end phase is rejected")
	_expect(not session.encode_battle_choice(idle_actions, 1, 0).ok, "idle prompt cannot be used for battle response")

	var forged_idle_string := {"kind": "idle", "to_battle": "false"}
	var forged_idle_number := {"kind": "idle", "to_battle": 2}
	var forged_idle_array := {"kind": "idle", "to_battle": [true]}
	_expect(not session.encode_idle_choice(forged_idle_string, 6).ok, "string truthy idle phase flag is rejected")
	_expect(not session.encode_idle_choice(forged_idle_number, 6).ok, "numeric truthy idle phase flag is rejected")
	_expect(not session.encode_idle_choice(forged_idle_array, 6).ok, "array truthy idle phase flag is rejected")
	var forged_battle_string := {"kind": "battle", "to_main2": "true"}
	var forged_battle_number := {"kind": "battle", "to_main2": 1}
	_expect(not session.encode_battle_choice(forged_battle_string, 2).ok, "string truthy battle phase flag is rejected")
	_expect(not session.encode_battle_choice(forged_battle_number, 2).ok, "numeric truthy battle phase flag is rejected")
	var literal_true_idle := {"kind": "idle", "to_battle": true}
	var literal_true_battle := {"kind": "battle", "to_main2": true}
	_expect(session.encode_idle_choice(literal_true_idle, 6).ok, "literal true idle phase flag remains accepted")
	_expect(session.encode_battle_choice(literal_true_battle, 2).ok, "literal true battle phase flag remains accepted")

	var invalid: Dictionary = session.poll_seat(RefCounted.new(), 0)
	_expect(not invalid.ok and not invalid.error.is_empty(), "invalid duel object fails explicitly")

	if failures == 0:
		print("OCG DUEL SESSION TESTS PASSED")
		quit(0)
	else:
		push_error("OCG DUEL SESSION TESTS FAILED: %d failure(s)" % failures)
		quit(1)

func _expect(condition: bool, description: String) -> void:
	if condition:
		print("PASS: " + description)
	else:
		failures += 1
		push_error("FAIL: " + description)
