extends SceneTree
## Verifies that hidden card identities received from raw engine messages do
## not reach the UI projection. This is a controller-boundary regression test,
## not proof that the native raw message buffer is safe for production use.

const Controller = preload("res://scripts/duel_controller.gd")

const OPPONENT_CODE := 89631139
const OWN_CODE := 46986414

class FakeDuel:
	extends RefCounted
	var batches: Array[PackedByteArray] = []
	var responses: Array[PackedByteArray] = []

	func process() -> PackedByteArray:
		return batches.pop_front() if not batches.is_empty() else PackedByteArray()

	func respond(data: PackedByteArray) -> void:
		responses.append(data)

var failures := 0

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

func _draw_body(player: int, codes: Array) -> PackedByteArray:
	var body := PackedByteArray([player])
	var counts := PackedByteArray()
	counts.resize(4)
	counts.encode_u32(0, codes.size())
	body.append_array(counts)
	for code in codes:
		var entry := PackedByteArray()
		entry.resize(8)
		entry.encode_u32(0, int(code))
		entry.encode_u32(4, 0x1)
		body.append_array(entry)
	return body

func _holds_code_in_bytes(bytes: PackedByteArray, code: int) -> bool:
	if bytes.size() < 4:
		return false
	var wanted := PackedByteArray()
	wanted.resize(4)
	wanted.encode_u32(0, code)
	for start in range(0, bytes.size() - 3):
		if bytes.slice(start, start + 4) == wanted:
			return true
	return false

func _contains_code(value: Variant, code: int) -> bool:
	match typeof(value):
		TYPE_INT:
			return int(value) == code
		TYPE_STRING, TYPE_STRING_NAME:
			return str(value).contains(str(code))
		TYPE_PACKED_BYTE_ARRAY:
			return _holds_code_in_bytes(value, code)
		TYPE_ARRAY:
			for item in value:
				if _contains_code(item, code):
					return true
		TYPE_DICTIONARY:
			for key in value:
				if _contains_code(value[key], code):
					return true
	return false

func _expect(condition: bool, description: String) -> void:
	if condition:
		print("PASS: " + description)
	else:
		failures += 1
		push_error("FAIL: " + description)

func _attached(batches: Array) -> Array:
	var duel := FakeDuel.new()
	for batch in batches:
		duel.batches.append(batch)
	var controller = Controller.new()
	return [controller, controller.attach(duel)]

func _run() -> void:
	_test_opponent_draw()
	_test_own_draw()
	_test_unknown_type_is_reported()
	print("----")
	if failures == 0:
		print("HIDDEN IDENTITY TESTS PASSED")
	else:
		print("HIDDEN IDENTITY TESTS FAILED: %d failure(s)" % failures)
	print("EXIT=" + str(1 if failures > 0 else 0))
	quit(1 if failures > 0 else 0)

func _test_opponent_draw() -> void:
	var parts := _attached([_frame(90, _draw_body(1, [OPPONENT_CODE]))])
	var controller = parts[0]
	_expect(bool(parts[1]), "the controller attaches to a duel source")
	var ui: Dictionary = controller.poll()
	_expect(str(ui.get("state", "")) != Controller.STATE_ERROR, "an opponent draw does not put the controller in an error state")
	_expect(_contains_code(controller.get("_events"), OPPONENT_CODE), "the controller really did receive the opponent's drawn card code")
	_expect(not _contains_code(ui, OPPONENT_CODE), "the opponent's drawn card code is absent from every nested UI field and byte array")
	_expect(ui.get("events", ["unset"]) == [], "no raw engine events reach the UI")

func _test_own_draw() -> void:
	var parts := _attached([_frame(90, _draw_body(0, [OWN_CODE]))])
	var controller = parts[0]
	var ui: Dictionary = controller.poll()
	_expect(str(ui.get("state", "")) != Controller.STATE_ERROR, "the controller's own draw does not put it in an error state")
	_expect(not _contains_code(ui, OWN_CODE), "a drawn card code does not reach the UI through any nested field or byte array")

func _test_unknown_type_is_reported() -> void:
	var parts := _attached([_frame(250, PackedByteArray([0, 0, 0, 0]))])
	var controller = parts[0]
	var ui: Dictionary = controller.poll()
	_expect(str(ui.get("state", "")) == Controller.STATE_UNSUPPORTED, "an unrecognised message type stops the controller in a reported state")
