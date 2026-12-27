extends SceneTree
## Unit tests for OCG's length-prefixed message framing.

const Stream = preload("res://scripts/ocg_message_stream.gd")

func _initialize() -> void:
	call_deferred("_run")

func _frame(message_type: int, body: PackedByteArray) -> PackedByteArray:
	var payload := PackedByteArray([message_type])
	payload.append_array(body)
	var frame := PackedByteArray()
	frame.resize(4)
	frame.encode_u32(0, payload.size())
	frame.append_array(payload)
	return frame

func _run() -> void:
	var stream = Stream.new()
	var first := _frame(11, PackedByteArray([0, 1, 2]))
	var second := _frame(5, PackedByteArray([1, 0]))
	var combined := first.duplicate()
	combined.append_array(second)

	var decoded: Array[Dictionary] = stream.feed(combined)
	_expect(decoded.size() == 2, "two concatenated frames decode")
	_expect(decoded.size() == 2 and int(decoded[0].get("type", -1)) == 11, "first message type is preserved")
	_expect(decoded.size() == 2 and decoded[0].get("body", PackedByteArray()) == PackedByteArray([0, 1, 2]), "first message body is preserved")
	_expect(decoded.size() == 2 and int(decoded[1].get("type", -1)) == 5, "second message type is preserved")
	_expect(stream.pending_byte_count() == 0, "complete batch leaves no pending bytes")

	stream.reset()
	var split := _frame(19, PackedByteArray([8, 9, 10]))
	var head := split.slice(0, 6)
	var tail := split.slice(6)
	var partial := stream.feed(head)
	_expect(partial.is_empty(), "incomplete frame is not emitted")
	_expect(stream.pending_byte_count() == 6, "incomplete bytes are retained")
	var completed := stream.feed(tail)
	_expect(completed.size() == 1 and int(completed[0].get("type", -1)) == 19, "frame completes across chunks")
	_expect(stream.pending_byte_count() == 0, "completed split frame clears pending bytes")

	stream.reset()
	var zero := PackedByteArray([0, 0, 0, 0])
	var rejected := stream.feed(zero)
	_expect(rejected.is_empty() and not stream.last_error.is_empty(), "zero-length frame is rejected")
	_expect(stream.pending_byte_count() == 0, "invalid frame clears pending bytes")

	stream.reset()
	var oversized := PackedByteArray([1, 0, 0, 1])
	var rejected_large := stream.feed(oversized)
	_expect(rejected_large.is_empty() and not stream.last_error.is_empty(), "oversized frame is rejected")

	if failures == 0:
		print("OCG MESSAGE STREAM TESTS PASSED")
		quit(0)
	else:
		push_error("OCG MESSAGE STREAM TESTS FAILED: %d failure(s)" % failures)
		quit(1)

var failures := 0

func _expect(condition: bool, description: String) -> void:
	if condition:
		print("PASS: " + description)
	else:
		failures += 1
		push_error("FAIL: " + description)
