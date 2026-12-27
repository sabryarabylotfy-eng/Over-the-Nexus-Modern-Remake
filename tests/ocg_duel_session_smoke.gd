extends SceneTree
## Tests the session boundary without loading a native extension or fabricating responses.

const Session = preload("res://scripts/ocg_duel_session.gd")

class FakeDuel:
	extends RefCounted
	var batches: Array[PackedByteArray] = []
	func process() -> PackedByteArray:
		return batches.pop_front() if not batches.is_empty() else PackedByteArray()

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
	var polled: Dictionary = session.poll(fake)
	_expect(polled.ok and polled.events.size() == 1 and polled.events[0].prompt.kind == "battle", "poll obtains the fresh batch from OCGDuel.process()")

	var invalid: Dictionary = session.poll(RefCounted.new())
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
