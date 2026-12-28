extends SceneTree
## Hands the controller engine messages that carry a card's real identity and
## proves nothing derived from them reaches the UI.
##
## This is the case issue #83 exists for. MSG_DRAW carries the drawn card's real
## passcode and MSG_MOVE carries the moved card's passcode, so the batch the
## controller reads is not private by itself. The controller's `ui_state()` is
## what a UI reads, so the identity must not appear there in any form.
##
## The test first proves the controller really received the identity, then
## searches every field of `ui_state()` for it. No native extension is loaded:
## the frames are built here in the documented format.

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
	# MSG_DRAW: player, count u32, then (code u32, position u32) per card.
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

func _holds_code(held: Variant, code: int) -> bool:
	# The stream hands the controller raw message bodies, so the identity is
	# there as four little-endian bytes, not as a decimal number.
	if typeof(held) != TYPE_ARRAY:
		return false
	var wanted := PackedByteArray()
	wanted.resize(4)
	wanted.encode_u32(0, code)
	for event in held:
		if typeof(event) != TYPE_DICTIONARY:
			continue
		var body: Variant = event.get("body", null)
		if typeof(body) != TYPE_PACKED_BYTE_ARRAY:
			continue
		var body_bytes: PackedByteArray = body
		for start in range(0, max(0, body_bytes.size() - 3)):
			if body_bytes.slice(start, start + 4) == wanted:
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
	_expect(_holds_code(controller.get("_events"), OPPONENT_CODE), "the controller really did receive the opponent's drawn card code")
	_expect(not str(ui).contains(str(OPPONENT_CODE)), "the opponent's drawn card code appears nowhere in what a UI can read as a number")
	_expect(ui.get("events", ["unset"]) == [], "no raw engine events reach the UI")
	_expect(not _holds_code(ui.get("events"), OPPONENT_CODE), "the event channel a UI can read does not carry the opponent's card code")

func _test_own_draw() -> void:
	var parts := _attached([_frame(90, _draw_body(0, [OWN_CODE]))])
	var controller = parts[0]
	var ui: Dictionary = controller.poll()
	_expect(str(ui.get("state", "")) != Controller.STATE_ERROR, "the controller's own draw does not put it in an error state")
	_expect(not str(ui).contains(str(OWN_CODE)), "a drawn card code does not reach the UI through the event channel")

func _test_unknown_type_is_reported() -> void:
	# Control: the type byte of every frame is inspected, so the silence above
	# is a decision rather than a message that was never looked at.
	var parts := _attached([_frame(250, PackedByteArray([0, 0, 0, 0]))])
	var controller = parts[0]
	var ui: Dictionary = controller.poll()
	_expect(str(ui.get("state", "")) == Controller.STATE_UNSUPPORTED, "an unrecognised message type stops the controller in a reported state")
