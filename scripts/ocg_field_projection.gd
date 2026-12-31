extends RefCounted
class_name OCGFieldProjection
## Reads a safe, seat-relative snapshot for the Duel Field.
## This script never pumps the duel or submits responses; it only calls
## seat_query_location() and consumes the strict decoder's public card views.
##
## Hidden identity has two independent guards, and both have to fail before a
## face-down or opponent card shows a code on the board:
##   1. the native seat query omits the code for cards the seat may not see, and
##      the decoder records that as identified = false;
##   2. _card_code() returns 0 unless the card is marked identified, so a code
##      present without the flag is ignored here.
## Measured, not assumed: injecting a code alone into a face-down card changed
## nothing, and only forcing the code and identified together made the real-path
## test fail. Do not "simplify" either guard on its own.
##
## Sides are defined by the viewer, not by the card: target == viewer is
## "player" and the other seat is "rival". A snapshot taken with viewer 0 can
## therefore never report a seat-0 card under rival.

const Decoder = preload("res://scripts/ocg_location_decoder.gd")

const LOCATION_DECK := 0x01
const LOCATION_HAND := 0x02
const LOCATION_MZONE := 0x04
const LOCATION_SZONE := 0x08
const LOCATION_GRAVE := 0x10
const LOCATION_REMOVED := 0x20
const LOCATION_EXTRA := 0x40

const QUERY_CODE := 0x00000001
const QUERY_POSITION := 0x00000002
const QUERY_IS_PUBLIC := 0x00100000
const CARD_QUERY_FLAGS := QUERY_CODE | QUERY_POSITION | QUERY_IS_PUBLIC
const COUNT_QUERY_FLAGS := QUERY_POSITION | QUERY_IS_PUBLIC

var _decoder = Decoder.new()

## The caller owns the duel lifecycle. viewer=0 is the human seat.
## A failure in any requested location fails the whole snapshot: no partial or
## stale board is returned as if it were current.
func snapshot(duel: Object, viewer: int = 0) -> Dictionary:
	if viewer < 0 or viewer > 1:
		return _failure("The field viewer must be seat 0 or seat 1.")
	if duel == null or not duel.has_method("seat_query_location"):
		return _failure("A seat-capable OCGDuel with seat_query_location() is required.")

	var result: Dictionary = {}
	for target in range(2):
		var side := "player" if target == viewer else "rival"
		var data: Dictionary = {
			"lp": -1,
			"hand": [],
			"hand_count": 0,
			"zones": {},
			"deck": 0,
			"extra": 0,
			"grave_count": 0,
			"banished_count": 0,
		}

		for location in [LOCATION_MZONE, LOCATION_SZONE, LOCATION_HAND, LOCATION_GRAVE, LOCATION_REMOVED]:
			var query := _query(duel, viewer, target, location, CARD_QUERY_FLAGS)
			if not bool(query.get("ok", false)):
				return _failure("%s location query failed: %s" % [side, str(query.get("error", ""))])
			var cards: Array = query.get("cards", [])
			if location == LOCATION_MZONE or location == LOCATION_SZONE:
				var map_error := _map_field_zones(data["zones"], cards, location)
				if not map_error.is_empty():
					return _failure("%s" % map_error)
			elif location == LOCATION_HAND:
				var hand: Array[int] = []
				for card in cards:
					hand.append(_card_code(card))
				data["hand"] = hand
				data["hand_count"] = hand.size()
			elif location == LOCATION_GRAVE:
				data["grave_count"] = cards.size()
				_map_top_pile(data["zones"], "grave", cards)
			elif location == LOCATION_REMOVED:
				data["banished_count"] = cards.size()
				_map_top_pile(data["zones"], "banished", cards)

		for location in [LOCATION_DECK, LOCATION_EXTRA]:
			var query := _query(duel, viewer, target, location, COUNT_QUERY_FLAGS)
			if not bool(query.get("ok", false)):
				return _failure("%s pile query failed: %s" % [side, str(query.get("error", ""))])
			var pile_cards: Array = query.get("cards", [])
			var count := pile_cards.size()
			if location == LOCATION_DECK:
				data["deck"] = count
			else:
				data["extra"] = count

		result[side] = data

	return {"ok": true, "state": result, "error": ""}

func _query(duel: Object, viewer: int, target: int, location: int, flags: int) -> Dictionary:
	if not Decoder.supports_query_request(viewer, target, location, flags):
		return {"ok": false, "error": "The requested seat/location/field mask is not supported."}
	var raw: Variant = duel.call("seat_query_location", viewer, target, location, flags)
	if typeof(raw) != TYPE_PACKED_BYTE_ARRAY:
		return {"ok": false, "error": "seat_query_location() did not return a PackedByteArray."}
	var bytes: PackedByteArray = raw
	if bytes.is_empty():
		var reason := str(duel.call("last_error")) if duel.has_method("last_error") else "empty native query"
		return {"ok": false, "error": reason}
	return _decoder.decode_location(bytes, viewer, target, location)

func _map_field_zones(zones: Dictionary, cards: Array, location: int) -> String:
	for sequence in cards.size():
		var card: Dictionary = cards[sequence]
		if bool(card.get("empty", false)):
			continue
		var zone := ""
		if location == LOCATION_MZONE:
			if sequence < 5:
				zone = "monster%d" % sequence
			elif sequence < 7:
				zone = "extra_monster%d" % (sequence - 5)
			else:
				return "The engine returned an unsupported Monster Zone sequence %d." % sequence
		else:
			if sequence < 5:
				zone = "spell%d" % sequence
			elif sequence == 5:
				zone = "field"
			elif sequence < 8:
				zone = "pendulum%d" % (sequence - 6)
			else:
				return "The engine returned an unsupported Spell/Trap Zone sequence %d." % sequence
		zones[zone] = _card_entry(card)
	return ""

func _map_top_pile(zones: Dictionary, zone: String, cards: Array) -> void:
	for index in range(cards.size() - 1, -1, -1):
		var card: Dictionary = cards[index]
		if not bool(card.get("empty", false)):
			zones[zone] = _card_entry(card)
			return

func _card_entry(card: Dictionary) -> Dictionary:
	var position := int(card.get("position", 0))
	return {
		"id": _card_code(card),
		"face_down": bool(card.get("face_down", false)),
		"defense": (position & 0x0C) != 0,
	}

func _card_code(card: Dictionary) -> int:
	return int(card.get("code", 0)) if bool(card.get("identified", false)) else 0

func _failure(reason: String) -> Dictionary:
	return {"ok": false, "state": {}, "error": reason}
