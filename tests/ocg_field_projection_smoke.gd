extends SceneTree

const FieldProjectionScript = preload("res://scripts/ocg_field_projection.gd")
const Decoder = preload("res://scripts/ocg_location_decoder.gd")

func _initialize() -> void:
	call_deferred("_run")

class FakeDuel:
	extends RefCounted
	var replies: Dictionary = {}
	var calls: Array = []
	var error_text := ""

	func seat_query_location(seat: int, target: int, location: int, flags: int) -> PackedByteArray:
		calls.append({"seat": seat, "target": target, "location": location, "flags": flags})
		return replies.get("%d:%d" % [target, location], PackedByteArray())

	func last_error() -> String:
		return error_text

func _run() -> void:
	var duel := FakeDuel.new()
	duel.replies["0:4"] = _query([
		_record(1001, 0x01, true, true),
		_record(1002, 0x08, false, true),
		_empty(), _empty(), _empty(), _empty(), _empty()
	])
	duel.replies["1:4"] = _query([
		_record(0, 0x08, false, false),
		_record(2001, 0x01, true, true),
		_empty(), _empty(), _empty(), _empty(), _empty()
	])
	duel.replies["0:8"] = _query([_record(3001, 0x08, false, true)] + _empty_slots(7))
	duel.replies["1:8"] = _query([_record(0, 0x08, false, false)] + _empty_slots(7))
	duel.replies["0:2"] = _query([_record(4001, 0, false, true), _record(4002, 0, false, true)])
	duel.replies["1:2"] = _query([_record(0, 0, false, false), _record(0, 0, false, false)])
	duel.replies["0:16"] = _query([_record(5001, 0, true, true), _empty()])
	duel.replies["1:16"] = _query([_empty()])
	duel.replies["0:32"] = _query([_record(6001, 0, true, true)])
	duel.replies["1:32"] = _query([_record(0, 0x08, false, false)])
	duel.replies["0:1"] = _query(_empty_slots(5))
	duel.replies["1:1"] = _query(_empty_slots(5))
	duel.replies["0:64"] = _query(_empty_slots(15))
	duel.replies["1:64"] = _query(_empty_slots(15))

	var projection := FieldProjectionScript.new()
	var result: Dictionary = projection.snapshot(duel, 0)
	_expect(bool(result.get("ok", false)), "seat-scoped snapshot should decode")
	if not bool(result.get("ok", false)):
		push_error(str(result.get("error", "")))
		quit(1)
		return
	var state: Dictionary = result.state
	var player: Dictionary = state.player
	var rival: Dictionary = state.rival

	_expect(int(player.zones.monster0.id) == 1001, "own face-up MZONE identity should be visible")
	_expect(int(player.zones.monster1.id) == 1002 and bool(player.zones.monster1.face_down), "own facedown MZONE card should stay rendered facedown")
	_expect(int(rival.zones.monster0.id) == 0 and bool(rival.zones.monster0.face_down), "hidden opponent MZONE identity must remain redacted")
	_expect(int(rival.zones.monster1.id) == 2001, "public face-up opponent MZONE identity should be visible")
	_expect(int(rival.zones.spell0.id) == 0 and bool(rival.zones.spell0.face_down), "hidden opponent back-row identity must remain redacted")
	_expect(player.hand == [4001, 4002], "own hand identities should be visible")
	_expect(rival.hand == [0, 0] and int(rival.hand_count) == 2, "opponent hand should expose count, not identities")
	_expect(int(player.deck) == 5 and int(rival.deck) == 5, "Deck counts should preserve slots")
	_expect(int(player.extra) == 15 and int(rival.extra) == 15, "Extra Deck counts should preserve slots")
	_expect(int(player.grave_count) == 2 and int(player.zones.grave.id) == 5001, "top Graveyard card and count should be projected")
	_expect(int(rival.banished_count) == 1 and int(rival.zones.banished.id) == 0, "hidden banished card should stay hidden")

	var deck_queries := 0
	for call in duel.calls:
		_expect(int(call.seat) == 0, "every query should use the viewer's fixed seat token")
		if int(call.location) == Decoder.LOCATION_DECK:
			deck_queries += 1
			_expect((int(call.flags) & Decoder.QUERY_CODE) == 0, "Deck queries must never request CODE")
	_expect(deck_queries == 2, "both Decks should be queried without identities")

	if failures == 0:
		print("OCG FIELD PROJECTION TESTS PASSED")
		quit(0)
	else:
		push_error("OCG FIELD PROJECTION TESTS FAILED: %d" % failures)
		quit(1)

var failures := 0

func _expect(condition: bool, message: String) -> void:
	if condition:
		print("PASS: " + message)
	else:
		push_error("FAIL: " + message)
		failures += 1

func _empty_slots(count: int) -> Array:
	var slots: Array = []
	for _i in count:
		slots.append(_empty())
	return slots

func _empty() -> PackedByteArray:
	return PackedByteArray()

func _field(field_id: int, value: PackedByteArray = PackedByteArray()) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(2)
	out.encode_u16(0, 4 + value.size())
	var header := PackedByteArray()
	header.resize(4)
	header.encode_u32(0, field_id)
	out.append_array(header)
	out.append_array(value)
	return out

func _u32(value: int) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(4)
	out.encode_u32(0, value)
	return out

func _record(code: int, position: int, is_public: bool, include_code: bool) -> PackedByteArray:
	var out := PackedByteArray()
	if include_code:
		out.append_array(_field(Decoder.QUERY_CODE, _u32(code)))
	out.append_array(_field(Decoder.QUERY_POSITION, _u32(position)))
	var public_value := PackedByteArray([1 if is_public else 0])
	out.append_array(_field(Decoder.QUERY_IS_PUBLIC, public_value))
	out.append_array(_field(Decoder.QUERY_END))
	return out

func _query(slots: Array) -> PackedByteArray:
	var payload := PackedByteArray()
	for slot in slots:
		if slot.is_empty():
			payload.append_array(PackedByteArray([0, 0]))
		else:
			payload.append_array(slot)
	var out := PackedByteArray()
	out.resize(4)
	out.encode_u32(0, payload.size())
	out.append_array(payload)
	return out
