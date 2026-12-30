extends SceneTree
## Regression tests for strict seat-filtered OCG location query decoding.

const Decoder = preload("res://scripts/ocg_location_decoder.gd")
const QUERY_CODE := 0x00000001
const QUERY_POSITION := 0x00000002
const QUERY_TYPE := 0x00000008
const QUERY_ATTACK := 0x00000100
const QUERY_IS_PUBLIC := 0x00100000
const QUERY_END := 0x80000000
const LOCATION_MZONE := 0x04
const LOCATION_OVERLAY := 0x80

var _passed := 0
var _failed := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var decoder = Decoder.new()

	_check(Decoder.supports_query_flags(0x3db), "verified fixed-width field query mask is accepted")
	_check(not Decoder.supports_query_flags(0x1a43d3), "broad AI query mask with unsupported fields is refused")
	_check(not Decoder.supports_query_flags(0), "empty query mask is refused")
	_check(Decoder.supports_query_request(0, 0, Decoder.LOCATION_DECK, Decoder.QUERY_POSITION | Decoder.QUERY_IS_PUBLIC), "owner Deck query may request non-identity placement metadata")
	_check(not Decoder.supports_query_request(0, 0, Decoder.LOCATION_DECK, Decoder.QUERY_CODE | Decoder.QUERY_POSITION | Decoder.QUERY_IS_PUBLIC), "owner Deck query may not request card identities")
	_check(not Decoder.supports_query_request(0, 1, Decoder.LOCATION_DECK, Decoder.QUERY_CODE | Decoder.QUERY_POSITION | Decoder.QUERY_IS_PUBLIC), "opponent Deck query may not request card identities")
	_check(Decoder.supports_query_request(0, 1, 0x04, Decoder.QUERY_CODE | Decoder.QUERY_POSITION | Decoder.QUERY_IS_PUBLIC), "public-capable opponent MZONE query may request sanitized identities")
	_check(not Decoder.supports_query_request(2, 0, 0x04, Decoder.QUERY_POSITION | Decoder.QUERY_IS_PUBLIC), "out-of-range viewer is rejected before native query")
	_check(not Decoder.supports_query_request(0, 1, 0x100, Decoder.QUERY_POSITION | Decoder.QUERY_IS_PUBLIC), "unknown location bits are rejected before native query")

	var public_card := _card_buffer([
		[QUERY_CODE, _u32(46986414)],
		[QUERY_POSITION, _u32(1)],
		[QUERY_TYPE, _u32(17)],
		[QUERY_ATTACK, _u32(2500)],
		[QUERY_IS_PUBLIC, _u8(1)],
	])
	var public_result: Dictionary = _decode_location(decoder, public_card, 0, 1)
	_check(bool(public_result.ok), "public opponent card query decodes")
	if bool(public_result.ok):
		var public_view: Dictionary = public_result.cards[0]
		_check(int(public_view.get("code", 0)) == 46986414, "public card code is retained")
		_check(int(public_view.get("attack", 0)) == 2500, "public card attack is retained")
		_check(not bool(public_view.get("face_down", true)), "face-up public card is rendered face-up")

	var signed_card := _card_buffer([
		[QUERY_POSITION, _u32(1)],
		[QUERY_ATTACK, _i32(-100)],
		[Decoder.QUERY_DEFENSE, _i32(-200)],
		[QUERY_IS_PUBLIC, _u8(1)],
	])
	var signed_result: Dictionary = _decode_location(decoder, signed_card, 0, 1)
	_check(bool(signed_result.ok), "signed attack and defense values decode")
	if bool(signed_result.ok):
		_check(int(signed_result.cards[0].get("attack", 0)) == -100, "negative attack remains signed")
		_check(int(signed_result.cards[0].get("defense", 0)) == -200, "negative defense remains signed")

	var extended_card := _card_buffer([
		[QUERY_CODE, _u32(111)],
		[QUERY_POSITION, _u32(1)],
		[QUERY_IS_PUBLIC, _u8(1)],
		[0x00000080, _u64(4294967297)],
		[0x00800000, _u64(0x1234567800000007)],
	])
	var extended_result: Dictionary = _decode_location(decoder, extended_card, 0, 1)
	_check(bool(extended_result.ok), "64-bit race and link query fields decode")
	if bool(extended_result.ok):
		_check(int(extended_result.cards[0].get("race", 0)) == 4294967297, "64-bit race value is preserved")
		var link: Dictionary = extended_result.cards[0].get("link", {})
		_check(int(link.get("rating", 0)) == 7, "link rating is decoded")
		_check(int(link.get("marker", 0)) == 0x12345678, "link marker is decoded")

	var hidden_card := _card_buffer([
		[QUERY_POSITION, _u32(8)],
		[QUERY_IS_PUBLIC, _u8(0)],
	])
	var hidden_result: Dictionary = _decode_location(decoder, hidden_card, 0, 1)
	_check(bool(hidden_result.ok), "redacted opponent card query decodes")
	if bool(hidden_result.ok):
		var hidden_view: Dictionary = hidden_result.cards[0]
		_check(not hidden_view.has("code"), "redacted opponent card has no code field")
		_check(not hidden_view.has("attack"), "redacted opponent card has no private stats")
		_check(not bool(hidden_view.get("identified", true)), "redacted opponent card remains unidentified")
		_check(bool(hidden_view.get("face_down", false)), "facedown position is preserved")

	var own_hidden_card := _card_buffer([
		[QUERY_CODE, _u32(89631139)],
		[QUERY_POSITION, _u32(8)],
		[QUERY_IS_PUBLIC, _u8(0)],
	])
	var own_result: Dictionary = _decode_location(decoder, own_hidden_card, 0, 0)
	_check(bool(own_result.ok), "owner may decode their own concealed card identity")
	if bool(own_result.ok):
		_check(int(own_result.cards[0].get("code", 0)) == 89631139, "owner identity is available in the own-seat projection")
		_check(bool(own_result.cards[0].get("face_down", false)), "own facedown card is still marked facedown for rendering")

	var with_empty_slot := _pack([_empty_slot(), _card_record([
		[QUERY_POSITION, _u32(1)],
		[QUERY_IS_PUBLIC, _u8(1)],
	])])
	var empty_result: Dictionary = _decode_location(decoder, with_empty_slot, 0, 1)
	_check(bool(empty_result.ok), "empty slots are accepted")
	if bool(empty_result.ok):
		_check(empty_result.cards.size() == 2, "zone order and slot count are preserved")
		_check(bool(empty_result.cards[0].get("empty", false)), "empty slot remains empty")

	_check(not bool(_decode_location(decoder, public_card, -1, 1).ok), "invalid viewer seat is rejected")
	_check(not bool(_decode_location(decoder, public_card, 0, 2).ok), "invalid target seat is rejected")

	var empty_zone := _raw_buffer(PackedByteArray())
	var empty_zone_result: Dictionary = _decode_location(decoder, empty_zone, 0, 1)
	_check(bool(empty_zone_result.ok), "zero-slot zone with header only is accepted")
	if bool(empty_zone_result.ok):
		_check(empty_zone_result.cards.is_empty(), "zero-slot zone returns no cards")

	for position in [0x2, 0x4, 0x8]:
		var position_card := _card_buffer([
			[QUERY_POSITION, _u32(position)],
			[QUERY_IS_PUBLIC, _u8(0 if position == 0x2 or position == 0x8 else 1)],
		])
		var position_result: Dictionary = _decode_location(decoder, position_card, 0, 1)
		_check(bool(position_result.ok), "alternate OCG battle position decodes")
		if bool(position_result.ok):
			_check(bool(position_result.cards[0].get("face_down", false)) == (position == 0x2 or position == 0x8), "both facedown positions are recognized")

	var unset_position_card := _card_buffer([
		[QUERY_POSITION, _u32(0)],
		[QUERY_IS_PUBLIC, _u8(0)],
	])
	var unset_position_result: Dictionary = _decode_location(decoder, unset_position_card, 0, 1)
	_check(bool(unset_position_result.ok), "unset non-field position is accepted")
	if bool(unset_position_result.ok):
		_check(not bool(unset_position_result.cards[0].get("face_down", true)), "unset position is not mislabeled as a facedown battle position")

	var invalid_position_card := _card_buffer([
		[QUERY_POSITION, _u32(0x10)],
		[QUERY_IS_PUBLIC, _u8(0)],
	])
	_check(not bool(_decode_location(decoder, invalid_position_card, 0, 1).ok), "position bits outside the pinned OCG flags are refused")

	var overlay_card := _card_buffer([
		[QUERY_POSITION, _u32(2)],
		[QUERY_IS_PUBLIC, _u8(0)],
	])
	var overlay_result: Dictionary = _decode_location(decoder, overlay_card, 0, 1, LOCATION_OVERLAY)
	_check(bool(overlay_result.ok), "overlay sequence is accepted as a non-battle position")
	if bool(overlay_result.ok):
		_check(int(overlay_result.cards[0].get("position", -1)) == 2, "overlay sequence is preserved")
		_check(not overlay_result.cards[0].has("face_down"), "overlay sequence is not mislabeled as a facedown battle position")
	_check(not bool(_decode_location(decoder, overlay_card, 0, 1, LOCATION_OVERLAY | LOCATION_MZONE).ok), "mixed overlay/non-overlay location query is refused")

	var wrong_header := public_card.duplicate()
	wrong_header.encode_u32(0, int(wrong_header.decode_u32(0)) + 1)
	_check(not bool(_decode_location(decoder, wrong_header, 0, 1).ok), "mismatched payload header is rejected")

	var private_leak := _card_buffer([
		[QUERY_CODE, _u32(12345678)],
		[QUERY_POSITION, _u32(8)],
		[QUERY_IS_PUBLIC, _u8(0)],
	])
	_check(not bool(_decode_location(decoder, private_leak, 0, 1).ok), "hidden opponent identity leak is refused")

	var unknown_field := _card_buffer([
		[0x10000000, _u32(1)],
		[QUERY_POSITION, _u32(1)],
		[QUERY_IS_PUBLIC, _u8(1)],
	])
	_check(not bool(_decode_location(decoder, unknown_field, 0, 1).ok), "unrequested/unknown query field is refused")

	var duplicate_field := _card_buffer([
		[QUERY_POSITION, _u32(1)],
		[QUERY_POSITION, _u32(2)],
		[QUERY_IS_PUBLIC, _u8(1)],
	])
	_check(not bool(_decode_location(decoder, duplicate_field, 0, 1).ok), "duplicate query field is refused")

	var missing_position := _card_buffer([
		[QUERY_CODE, _u32(1)],
		[QUERY_IS_PUBLIC, _u8(1)],
	])
	_check(not bool(_decode_location(decoder, missing_position, 0, 1).ok), "missing position field is refused")

	var missing_public := _card_buffer([
		[QUERY_POSITION, _u32(1)],
	])
	_check(not bool(_decode_location(decoder, missing_public, 0, 1).ok), "missing public-state field is refused")

	var invalid_public := _card_buffer([
		[QUERY_POSITION, _u32(1)],
		[QUERY_IS_PUBLIC, _u8(2)],
	])
	_check(not bool(_decode_location(decoder, invalid_public, 0, 1).ok), "non-boolean public-state field is refused")

	var missing_term_payload := PackedByteArray()
	missing_term_payload.append_array(_field(QUERY_POSITION, _u32(1)))
	missing_term_payload.append_array(_field(QUERY_IS_PUBLIC, _u8(1)))
	var missing_terminator := _raw_buffer(missing_term_payload)
	_check(not bool(_decode_location(decoder, missing_terminator, 0, 1).ok), "missing QUERY_END is refused")

	var bad_field_length := _pack([_raw_bytes([3, 0, 1, 0, 0, 0])])
	_check(not bool(_decode_location(decoder, bad_field_length, 0, 1).ok), "undersized field is refused")

	var trailing_byte := public_card.duplicate()
	trailing_byte.append(0)
	trailing_byte.encode_u32(0, trailing_byte.size() - 4)
	_check(not bool(_decode_location(decoder, trailing_byte, 0, 1).ok), "truncated next slot is refused")

	var bad_known_payload := PackedByteArray()
	bad_known_payload.append_array(_field(QUERY_POSITION, _u32(1)))
	bad_known_payload.append_array(_field(QUERY_ATTACK, PackedByteArray([1, 2])))
	bad_known_payload.append_array(_field(QUERY_IS_PUBLIC, _u8(1)))
	bad_known_payload.append_array(_field(QUERY_END, PackedByteArray()))
	_check(not bool(_decode_location(decoder, _raw_buffer(bad_known_payload), 0, 1).ok), "known field with wrong payload width is refused")

	var too_many_slots := PackedByteArray()
	for _i in Decoder.MAX_CARDS + 1:
		too_many_slots.append_array(_empty_slot())
	_check(not bool(_decode_location(decoder, _raw_buffer(too_many_slots), 0, 1).ok), "slot count above the safety limit is refused")

	var oversized := PackedByteArray()
	oversized.resize(Decoder.MAX_QUERY_BYTES + 1)
	oversized.encode_u32(0, oversized.size() - 4)
	_check(not bool(_decode_location(decoder, oversized, 0, 1).ok), "query above the byte safety limit is refused")

	if _failed == 0:
		print("OCG LOCATION DECODER TESTS PASSED: %d PASS / 0 FAIL" % _passed)
		quit(0)
	else:
		push_error("OCG LOCATION DECODER TESTS FAILED: %d PASS / %d FAIL" % [_passed, _failed])
		quit(1)


func _decode_location(decoder: RefCounted, data: PackedByteArray, viewer: int, target: int, location: int = LOCATION_MZONE) -> Dictionary:
	return decoder.decode_location(data, viewer, target, location)

func _check(condition: bool, label: String) -> void:
	if condition:
		_passed += 1
	else:
		_failed += 1
		push_error("FAIL: " + label)

func _u8(value: int) -> PackedByteArray:
	var result := PackedByteArray()
	result.resize(1)
	result.encode_u8(0, value)
	return result

func _u32(value: int) -> PackedByteArray:
	var result := PackedByteArray()
	result.resize(4)
	result.encode_u32(0, value)
	return result

func _i32(value: int) -> PackedByteArray:
	var result := PackedByteArray()
	result.resize(4)
	result.encode_s32(0, value)
	return result

func _u64(value: int) -> PackedByteArray:
	var result := PackedByteArray()
	result.resize(8)
	result.encode_u64(0, value)
	return result

func _field(field_id: int, payload: PackedByteArray) -> PackedByteArray:
	var result := PackedByteArray()
	var field_length := 4 + payload.size()
	result.resize(2)
	result.encode_u16(0, field_length)
	var id_bytes := _u32(field_id)
	result.append_array(id_bytes)
	result.append_array(payload)
	return result

func _card_buffer(fields: Array) -> PackedByteArray:
	return _pack([_card_record(fields)])

func _card_record(fields: Array) -> PackedByteArray:
	var result := PackedByteArray()
	for entry in fields:
		result.append_array(_field(int(entry[0]), entry[1]))
	result.append_array(_field(QUERY_END, PackedByteArray()))
	return result

func _empty_slot() -> PackedByteArray:
	return PackedByteArray([0, 0])

func _pack(records: Array) -> PackedByteArray:
	var payload := PackedByteArray()
	for record in records:
		payload.append_array(record)
	return _raw_buffer(payload)

func _raw_buffer(payload: PackedByteArray) -> PackedByteArray:
	var result := PackedByteArray()
	result.resize(4)
	result.encode_u32(0, payload.size())
	result.append_array(payload)
	return result

func _raw_bytes(values: Array[int]) -> PackedByteArray:
	var result := PackedByteArray()
	for value in values:
		result.append(value)
	return result

