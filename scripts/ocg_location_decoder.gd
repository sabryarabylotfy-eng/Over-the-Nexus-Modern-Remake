extends RefCounted
class_name OCGLocationDecoder
## Strict decoder for the pinned core's OCG_DuelQueryLocation buffer.
## Call only with bytes returned by OCGDuel.seat_query_location(seat,...).
## Never pass a raw/non-seat query buffer to this class.

const MAX_QUERY_BYTES := 1048576
const MAX_CARDS := 256
const MAX_FIELDS_PER_CARD := 16

const QUERY_CODE := 0x00000001
const QUERY_POSITION := 0x00000002
const QUERY_TYPE := 0x00000008
const QUERY_LEVEL := 0x00000010
const QUERY_RANK := 0x00000020
const QUERY_ATTRIBUTE := 0x00000040
const QUERY_RACE := 0x00000080
const QUERY_ATTACK := 0x00000100
const QUERY_DEFENSE := 0x00000200
const QUERY_IS_PUBLIC := 0x00100000
const QUERY_LSCALE := 0x00200000
const QUERY_RSCALE := 0x00400000
const QUERY_LINK := 0x00800000
const QUERY_END := 0x80000000

## Only request fields represented by FIELD_LENGTHS. In particular, do not use
## the broader AI_QUERY_FLAGS mask: it includes variable-length fields and
## fixed fields this decoder intentionally does not accept.
const SUPPORTED_QUERY_FLAGS := QUERY_CODE | QUERY_POSITION | QUERY_TYPE | QUERY_LEVEL | QUERY_RANK | QUERY_ATTRIBUTE | QUERY_RACE | QUERY_ATTACK | QUERY_DEFENSE | QUERY_IS_PUBLIC | QUERY_LSCALE | QUERY_RSCALE | QUERY_LINK

const POS_FACEUP := 0x05
const POS_FACEDOWN := 0x0A
const POSITION_MASK := POS_FACEUP | POS_FACEDOWN

const LOCATION_DECK := 0x01
const LOCATION_OVERLAY := 0x80
const SUPPORTED_LOCATION_FLAGS := 0xFF

const FIELD_LENGTHS := {
	QUERY_CODE: 4,
	QUERY_POSITION: 4,
	QUERY_TYPE: 4,
	QUERY_LEVEL: 4,
	QUERY_RANK: 4,
	QUERY_ATTRIBUTE: 4,
	QUERY_RACE: 8,
	QUERY_ATTACK: 4,
	QUERY_DEFENSE: 4,
	QUERY_IS_PUBLIC: 1,
	QUERY_LSCALE: 4,
	QUERY_RSCALE: 4,
	QUERY_LINK: 8,
	QUERY_END: 0,
}

## Reject query masks that could make the core emit fields outside FIELD_LENGTHS.
static func supports_query_flags(flags: int) -> bool:
	return flags > 0 and (flags & ~SUPPORTED_QUERY_FLAGS) == 0

## Validate the complete seat-scoped query before calling the native API.
## Never request card codes from either player's Deck; identities there remain
## hidden even when the caller owns the Deck.
static func supports_query_request(viewer: int, target: int, location: int, flags: int) -> bool:
	if viewer < 0 or viewer > 1 or target < 0 or target > 1:
		return false
	if location <= 0 or (location & ~SUPPORTED_LOCATION_FLAGS) != 0:
		return false
	if not supports_query_flags(flags):
		return false
	if (location & LOCATION_DECK) != 0 and (flags & QUERY_CODE) != 0:
		return false
	return true

## Result records preserve zone order. Empty slots are {"empty": true}.
## Hidden opponent cards contain placement/public metadata only and never gain
## a synthetic code/name from the caller.
func decode_location(data: PackedByteArray, viewer: int, target: int, location: int) -> Dictionary:
	if viewer < 0 or viewer > 1 or target < 0 or target > 1:
		return _failure("Viewer and target must both be seat 0 or 1.")
	if location <= 0 or (location & ~SUPPORTED_LOCATION_FLAGS) != 0:
		return _failure("Location query contains an unknown or empty location mask.")
	var is_overlay_query := (location & LOCATION_OVERLAY) != 0
	if is_overlay_query and location != LOCATION_OVERLAY:
		return _failure("Overlay queries must be isolated from non-overlay locations.")
	if data.size() < 4:
		return _failure("Location query is shorter than its four-byte payload header.")
	if data.size() > MAX_QUERY_BYTES:
		return _failure("Location query exceeds the byte safety limit.")

	var declared_payload := int(data.decode_u32(0))
	if declared_payload != data.size() - 4:
		return _failure("Location query payload length does not match the buffer.")

	var cards: Array[Dictionary] = []
	var cursor := 4
	while cursor < data.size():
		if cards.size() >= MAX_CARDS:
			return _failure("Location query contains more slots than the safety limit.")
		if cursor + 2 > data.size():
			return _failure("Location query ends inside a slot length.")

		var first_length := int(data.decode_u16(cursor))
		if first_length == 0:
			cards.append({"empty": true})
			cursor += 2
			continue
		var fields: Dictionary = {}
		var seen_end := false
		var field_count := 0

		while cursor < data.size():
			if cursor + 2 > data.size():
				return _failure("Card query ends inside a field length.")
			var field_length := int(data.decode_u16(cursor))
			if field_length < 4:
				return _failure("Card query field is shorter than its four-byte field ID.")
			var field_end := cursor + 2 + field_length
			if field_end > data.size():
				return _failure("Card query field extends past the buffer.")

			var field_id := int(data.decode_u32(cursor + 2))
			var value_offset := cursor + 6
			var value_length := field_length - 4
			cursor = field_end

			if not FIELD_LENGTHS.has(field_id):
				return _failure("Card query contains an unrecognised field ID.")
			if value_length != int(FIELD_LENGTHS[field_id]):
				return _failure("Card query field has an unexpected payload size.")
			if field_id == QUERY_END:
				seen_end = true
				break
			if fields.has(field_id):
				return _failure("Card query repeats a field ID.")
			field_count += 1
			if field_count > MAX_FIELDS_PER_CARD:
				return _failure("Card query contains too many fields.")

			match field_id:
				QUERY_IS_PUBLIC:
					var public_byte := int(data[value_offset])
					if public_byte > 1:
						return _failure("Card public-state flag must be zero or one.")
					fields[field_id] = public_byte == 1
				QUERY_ATTACK, QUERY_DEFENSE:
					fields[field_id] = data.decode_s32(value_offset)
				QUERY_RACE:
					fields[field_id] = data.decode_u64(value_offset)
				QUERY_LINK:
					fields[field_id] = {
						"rating": int(data.decode_u32(value_offset)),
						"marker": int(data.decode_u32(value_offset + 4)),
					}
				_:
					fields[field_id] = int(data.decode_u32(value_offset))

		if not seen_end:
			return _failure("Card query has no QUERY_END terminator.")
		if not fields.has(QUERY_POSITION) or not fields.has(QUERY_IS_PUBLIC):
			return _failure("Card query is missing mandatory position/public metadata.")

		var is_public := bool(fields[QUERY_IS_PUBLIC])
		if viewer != target and not is_public:
			# The native sanitizer's hidden-opponent contract is strict: only
			# position, public-state, and QUERY_END may survive.
			if fields.size() != 2:
				return _failure("Hidden opponent card contains private fields after seat redaction.")

		var position := int(fields[QUERY_POSITION])
		if is_overlay_query:
			# For overlay cards, get_info_location() serializes the overlay
			# sequence in the QUERY_POSITION slot, not a battle position.
			if position >= MAX_CARDS:
				return _failure("Overlay sequence exceeds the location safety limit.")
		elif (position & ~POSITION_MASK) != 0:
			return _failure("Card position contains bits outside the pinned OCG position flags.")
		var card_view: Dictionary = {
			"empty": false,
			"position": position,
			"is_public": is_public,
			"identified": fields.has(QUERY_CODE),
		}
		if not is_overlay_query:
			card_view["face_down"] = (position & POS_FACEDOWN) != 0
		if fields.has(QUERY_CODE):
			card_view["code"] = int(fields[QUERY_CODE])
		if fields.has(QUERY_TYPE):
			card_view["type"] = int(fields[QUERY_TYPE])
		if fields.has(QUERY_LEVEL):
			card_view["level"] = int(fields[QUERY_LEVEL])
		if fields.has(QUERY_RANK):
			card_view["rank"] = int(fields[QUERY_RANK])
		if fields.has(QUERY_ATTRIBUTE):
			card_view["attribute"] = int(fields[QUERY_ATTRIBUTE])
		if fields.has(QUERY_RACE):
			card_view["race"] = int(fields[QUERY_RACE])
		if fields.has(QUERY_ATTACK):
			card_view["attack"] = int(fields[QUERY_ATTACK])
		if fields.has(QUERY_DEFENSE):
			card_view["defense"] = int(fields[QUERY_DEFENSE])
		if fields.has(QUERY_LSCALE):
			card_view["left_scale"] = int(fields[QUERY_LSCALE])
		if fields.has(QUERY_RSCALE):
			card_view["right_scale"] = int(fields[QUERY_RSCALE])
		if fields.has(QUERY_LINK):
			card_view["link"] = fields[QUERY_LINK].duplicate(true)
		cards.append(card_view)

	return {"ok": true, "cards": cards, "error": ""}

func _failure(reason: String) -> Dictionary:
	return {"ok": false, "cards": [], "error": reason}
