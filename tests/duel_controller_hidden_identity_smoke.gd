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
	var tokens := {0: 111, 1: 222}
	var prompt_ids := {0: 0, 1: 0}

	# The controller reads through the seat surface, so the fake offers it.
	func seat_token(seat: int) -> int:
		return int(tokens.get(seat, 0))

	func seat_open(_entropy: int) -> bool:
		return true

	func seat_view(seat: int) -> Dictionary:
		var batch: PackedByteArray = batches.pop_front() if not batches.is_empty() else PackedByteArray()
		return {
			"ok": true,
			"bytes": batch,
			"prompt_id": 0,
			"is_retry": false,
			"refused_type": 0,
			"error": "",
			"seat": seat,
		}

	func seat_answer(_seat: int, _prompt_id: int, data: PackedByteArray) -> int:
		responses.append(data)
		return 0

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
		TYPE_FLOAT:
			# A float that renders as the code is the same leak as an int.
			return int(value) == code or str(value).contains(str(code))
		TYPE_ARRAY:
			for item in value:
				if _contains_code(item, code):
					return true
		TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_INT64_ARRAY:
			for item in value:
				if _contains_code(item, code):
					return true
		TYPE_PACKED_STRING_ARRAY:
			for item in value:
				if _contains_code(item, code):
					return true
		TYPE_DICTIONARY:
			for key in value:
				# Keys render too: a code used as a key is still a code.
				if _contains_code(key, code):
					return true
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
	var attached := controller.attach(duel)
	# Hard precondition: a smoke that goes on to assert anything about the
	# controller is meaningless if the controller never attached. This is the
	# blindness that let the earlier version pass with nothing attached.
	if not attached:
		failures += 1
		push_error("FAIL: the controller did not attach; every assertion after this would be empty")
	return [controller, attached]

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

	# Positive controls: the detector has to catch the code in every shape it can
	# be carried in, not only as a plain int. These three are the shapes that used
	# to walk past it.
	var code_as_float := { "value": float(OPPONENT_CODE) }
	var code_as_key := { OPPONENT_CODE: "hidden" }
	var code_in_packed := { "list": PackedInt32Array([OPPONENT_CODE]) }
	_expect(_contains_code(code_as_float, OPPONENT_CODE), "the detector catches the code carried as a float")
	_expect(_contains_code(code_as_key, OPPONENT_CODE), "the detector catches the code carried as a dictionary key")
	_expect(_contains_code(code_in_packed, OPPONENT_CODE), "the detector catches the code inside a PackedInt32Array")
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
