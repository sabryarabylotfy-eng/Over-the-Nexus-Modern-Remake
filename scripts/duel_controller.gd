extends RefCounted
## Seat-aware interaction lifecycle on top of OCGDuelSession.
## Every read and answer is bound to one fixed seat and a native prompt_id.
## Only verified prompt layouts become choices; unsupported data fails closed.

const Session = preload("res://scripts/ocg_duel_session.gd")
const Shape = preload("res://scripts/ocg_answer_shape.gd")

const STATE_UNAVAILABLE := "unavailable"
const STATE_READY := "ready"
const STATE_AWAITING_CHOICE := "awaiting_choice"
const STATE_UNSUPPORTED := "unsupported"
const STATE_ENDED := "ended"
const STATE_ERROR := "error"

const MSG_WIN := 5

## Prompt types this layer renders. Verified against playerop.cpp in the pinned
## core revision. 10 and 11 arrive decoded through OCGDuelSession; the rest are
## decoded here from the session's raw message events.
const VERIFIED_PROMPT_TYPES := [10, 11]
const VERIFIED_EXTRA_PROMPT_TYPES := [12, 13, 14, 15, 16, 18, 19]

## Message types the pinned core waits on a response for. Any of these that is
## not in VERIFIED_PROMPT_TYPES becomes STATE_UNSUPPORTED, and no response is
## submitted for it.
const UNVERIFIED_PROMPT_TYPES := [
	8, 20, 21, 22, 23, 24, 25, 26,
	132, 140, 141, 142, 143,
]

## Non-interactive messages from the pinned ocgapi_constants.h. They are kept in
## the event log and never turned into an action.
const NOTIFICATION_TYPES := [
	1, 2, 3, 4, 6, 7,
	30, 31, 32, 33, 34, 35, 36, 37, 38, 39, 40, 41, 42,
	50, 53, 54, 55, 56,
	60, 61, 62, 63, 64, 65,
	70, 71, 72, 73, 74, 75, 76,
	80, 81, 83,
	90, 91, 92, 93, 94, 95, 96, 97,
	100, 101, 102,
	110, 111, 112, 113, 114,
	120, 121, 122, 123,
	130, 131, 133,
	160, 161, 162, 163, 164, 165,
	170, 180, 190,
]

const IDLE_LIST_NAMES := ["summon", "special_summon", "reposition", "set_monster", "set_spell_trap"]
## Entry widths from playerop.cpp: summon/spsummon/mset/sset are 10 bytes,
## reposition is 7, chains are 19, battle attacks are 8.
const IDLE_LIST_WIDTHS := [10, 10, 7, 10, 10]
const CHAIN_WIDTH := 19
const ATTACK_WIDTH := 8
## MSG_SELECT_CHAIN writes each entry as code + loc_info + description +
## client mode, and loc_info serializes as controller, location, sequence and
## position (4 + 10 + 8 + 1). This is wider than the 19-byte idle/battle chain
## entry and is not interchangeable with it.
const SELECT_CHAIN_WIDTH := 23

const LOCATION_MZONE := 0x04
const LOCATION_SZONE := 0x08

const POSITION_NAMES := {
	0x1: "faceup_attack",
	0x2: "facedown_attack",
	0x4: "faceup_defense",
	0x8: "facedown_defense",
}

var state := STATE_UNAVAILABLE
## Who won, from the win frame's player byte, or -1 while the duel runs.
var winner := -1
var message := ""

var _session = Session.new()
var _duel: Object = null
var _seat := 0
var _prompt_id := 0
var _prompt_type := 0
var _is_retry := false
var _select_card_rng := RandomNumberGenerator.new()
var _prompt: Dictionary = {}
var _options: Array[Dictionary] = []
var _option_index: Dictionary = {}
var _events: Array = []
var _selection: Array[int] = []

func attach(duel: Object, seat: int = 0) -> bool:
	_duel = null
	_seat = seat
	winner = -1
	_reset_prompt()
	_events.clear()
	_session.reset()
	if seat < 0 or seat > 1:
		state = STATE_UNAVAILABLE
		message = "Seat must be 0 (human) or 1 (AI/opponent)."
		return false
	if duel == null or not duel.has_method("seat_view") or not duel.has_method("seat_answer"):
		state = STATE_UNAVAILABLE
		message = "A seat-capable OCGDuel with seat_view() and seat_answer() is required."
		return false
	_duel = duel
	_select_card_rng.randomize()
	state = STATE_READY
	message = "Seat %d attached. Poll for a seat-filtered engine view." % _seat
	return true

func detach() -> void:
	_duel = null
	_reset_prompt()
	_events.clear()
	state = STATE_UNAVAILABLE
	message = "No duel is attached."

func poll() -> Dictionary:
	if _duel == null:
		state = STATE_UNAVAILABLE
		message = "No duel is attached."
		return ui_state()
	# The native host controls engine pumping. This controller polls only from
	# READY, never while its seat has an outstanding choice.
	if state == STATE_ERROR and _recoverable_refusal:
		# The host refused one view at transport level (a batch it could not
		# hand this seat). That is not a state the duel is stuck in, so try
		# again rather than staying wedged for the rest of the game.
		_recoverable_refusal = false
		state = STATE_READY
	if state != STATE_READY:
		return ui_state()

	var result: Dictionary = _session.poll_seat(_duel, _seat)
	if not bool(result.get("ok", false)):
		_reset_prompt()
		state = STATE_ERROR
		_recoverable_refusal = int(result.get("code", 0)) > 0
		message = "The seat session rejected the view: %s (code %d, refused type %d)" % [str(result.get("error", "unknown error")), int(result.get("code", 0)), int(result.get("refused_type", 0))]
		return ui_state()
	if int(result.get("seat", -1)) != _seat:
		_reset_prompt()
		state = STATE_ERROR
		message = "The session returned a view for a different seat than the controller requested."
		return ui_state()

	var batch_prompt_id := int(result.get("prompt_id", 0))
	var batch_is_retry := bool(result.get("is_retry", false))
	_events = result.get("events", [])
	_apply_life_frames()
	if _events.is_empty():
		if batch_prompt_id != 0:
			_reset_prompt()
			state = STATE_ERROR
			message = "The native host supplied prompt_id %d without a decodable prompt frame." % batch_prompt_id
		return ui_state()

	var prompt_seen := false
	for event in _events:
		if str(event.get("kind", "")) == "prompt":
			if prompt_seen:
				_reset_prompt()
				state = STATE_ERROR
				message = "More than one actionable prompt reached seat %d in one view. Nothing was submitted." % _seat
				return ui_state()
			var prompt: Dictionary = event.get("prompt", {})
			if not _accept_prompt(prompt, batch_prompt_id, batch_is_retry):
				return ui_state()
			prompt_seen = true
			continue

		var message_type: int = int(event.get("type", -1))
		var body_value: Variant = event.get("body", PackedByteArray())
		var body: PackedByteArray = PackedByteArray()
		if typeof(body_value) == TYPE_PACKED_BYTE_ARRAY:
			body = body_value
		if VERIFIED_EXTRA_PROMPT_TYPES.has(message_type):
			if body.is_empty():
				_reset_prompt()
				state = STATE_ERROR
				message = "Prompt type %d has no byte-array body." % message_type
				return ui_state()
			var decoded: Dictionary = _decode_extra_prompt(message_type, body)
			if decoded.is_empty():
				_reset_prompt()
				state = STATE_ERROR
				message = "Prompt type %d is malformed. Nothing was submitted." % message_type
				return ui_state()
			# The decoder knows the message type; the answer shape depends on it.
			decoded["type"] = message_type
			if prompt_seen:
				_reset_prompt()
				state = STATE_ERROR
				message = "Multiple actionable prompts reached seat %d in one view." % _seat
				return ui_state()
			if not _accept_prompt(decoded, batch_prompt_id, batch_is_retry):
				return ui_state()
			if str(decoded.get("kind", "")) == "select_card" and (int(decoded.get("max", 0)) < 1 or int(decoded.get("min", 0)) > int(decoded.get("max", 0))):
				_options.clear()
				_option_index.clear()
				state = STATE_UNSUPPORTED
				message = "The engine sent an unsatisfiable card-selection range (%d to %d)." % [int(decoded.get("min", 0)), int(decoded.get("max", 0))]
				return ui_state()
			if str(decoded.get("kind", "")) == "place" and int(decoded.get("count", 0)) != 1:
				_options.clear()
				_option_index.clear()
				state = STATE_UNSUPPORTED
				message = "The engine requested %d placements; this controller supports one placement only." % int(decoded.get("count", 0))
				return ui_state()
			prompt_seen = true
			continue

		if message_type == MSG_WIN:
			# The win frame names the player who won. It is the one fact a UI
			# needs from it, and it is public by rule.
			if typeof(body_value) == TYPE_PACKED_BYTE_ARRAY and (body_value as PackedByteArray).size() >= 1:
				winner = int((body_value as PackedByteArray)[0])
			if prompt_seen:
				_reset_prompt()
				state = STATE_ERROR
				message = "A win notification arrived beside an outstanding prompt."
				return ui_state()
			_reset_prompt()
			state = STATE_ENDED
			message = "The duel has ended. Player %d won." % winner
			return ui_state()

		if UNVERIFIED_PROMPT_TYPES.has(message_type):
			if not _unsupported_prompt_owner_matches(message_type, body_value, batch_prompt_id, batch_is_retry):
				return ui_state()
			_options.clear()
			_option_index.clear()
			state = STATE_UNSUPPORTED
			message = "Seat %d received unsupported prompt type %d. No response was submitted." % [_seat, message_type]
			return ui_state()

		if not NOTIFICATION_TYPES.has(message_type):
			_reset_prompt()
			state = STATE_UNSUPPORTED
			message = "Seat %d received unrecognised message type %d; no action was inferred." % [_seat, message_type]
			return ui_state()

	if prompt_seen:
		state = STATE_AWAITING_CHOICE
		message = "A verified %s prompt for seat %d is awaiting a choice%s." % [
			str(_prompt.get("kind", "")), _seat,
			" after an engine retry" if _is_retry else ""
		]
	else:
		state = STATE_READY
		message = "Seat %d engine state read; no choice is being requested." % _seat
	return ui_state()

func _accept_prompt(prompt: Dictionary, prompt_id: int, is_retry: bool) -> bool:
	var owner := int(prompt.get("player", -1))
	if owner < 0 or owner > 1 or owner != _seat:
		_reset_prompt()
		state = STATE_ERROR
		message = "Prompt owner %d does not match controller seat %d. Nothing was exposed or submitted." % [owner, _seat]
		return false
	if prompt_id <= 0:
		_reset_prompt()
		state = STATE_ERROR
		message = "The native seat view did not supply a valid prompt_id for this prompt."
		return false
	_reset_prompt()
	_prompt_id = prompt_id
	_is_retry = is_retry
	_set_prompt(prompt)
	return true

func _unsupported_prompt_owner_matches(message_type: int, body: Variant, prompt_id: int, is_retry: bool) -> bool:
	if typeof(body) != TYPE_PACKED_BYTE_ARRAY or body.is_empty():
		_reset_prompt()
		state = STATE_ERROR
		message = "Unsupported prompt type %d has no verifiable owner byte; refusing it." % message_type
		return false
	var owner := int(body[0])
	if owner < 0 or owner > 1 or owner != _seat:
		_reset_prompt()
		state = STATE_ERROR
		message = "Unsupported prompt type %d names seat %d, not controller seat %d." % [message_type, owner, _seat]
		return false
	if prompt_id <= 0:
		_reset_prompt()
		state = STATE_ERROR
		message = "Unsupported prompt type %d has no valid host prompt_id." % message_type
		return false
	_reset_prompt()
	_prompt_id = prompt_id
	_is_retry = is_retry
	_prompt = {"kind": "unsupported", "player": owner}
	return true

func ui_state() -> Dictionary:
	return {
		"state": state,
		"message": message,
		"seat": _seat,
		"player": int(_prompt.get("player", -1)),
		"prompt_id": _prompt_id,
		"is_retry": _is_retry,
		"prompt_kind": str(_prompt.get("kind", "")),
		"options": _visible_options(),
		"flags": _flags(),
		"awaiting_player_input": state == STATE_AWAITING_CHOICE,
		"engine_actions_available": state == STATE_AWAITING_CHOICE and not _options.is_empty(),
		"selection": _selection.duplicate(),
		"events": [],
		"prompt": _visible_prompt(),
	}

func _visible_entry(value: Variant) -> Dictionary:
	if not value is Dictionary:
		return {}
	var safe: Dictionary = {}
	if value.has("code"):
		safe["code"] = int(value["code"])
	if value.has("direct_attackable"):
		safe["direct_attackable"] = int(value["direct_attackable"])
	return safe

func _visible_options() -> Array[Dictionary]:
	var visible: Array[Dictionary] = []
	for option in _options:
		var item: Dictionary = {}
		for key in ["id", "kind", "action_type", "index", "selected", "indices"]:
			if option.has(key):
				item[key] = option[key].duplicate(true) if option[key] is Dictionary or option[key] is Array else option[key]
		if option.has("entry"):
			item["entry"] = _visible_entry(option["entry"])
		visible.append(item)
	return visible

func _visible_prompt() -> Dictionary:
	var visible: Dictionary = {
		"kind": str(_prompt.get("kind", "")),
		"player": int(_prompt.get("player", -1)),
	}
	for key in ["min", "max", "cancelable", "multi", "forced", "spe_count", "count", "mask", "description", "to_battle", "to_end", "can_shuffle", "to_main2"]:
		if _prompt.has(key):
			var value: Variant = _prompt[key]
			visible[key] = value.duplicate(true) if value is Dictionary or value is Array else value
	if _prompt.has("cards"):
		var visible_cards: Array[Dictionary] = []
		for candidate in _prompt.cards:
			if candidate is Dictionary and candidate.get("entry", null) is PackedByteArray:
				var raw_entry: PackedByteArray = candidate["entry"]
				if raw_entry.size() == 14:
					# Candidate identities are authorized to the selecting seat;
					# source ordering, sequence and position are not UI data.
					visible_cards.append({"code": raw_entry.decode_u32(0)})
		visible["cards"] = visible_cards
	return visible

## The codes this seat drew, and only those. A MSG_DRAW frame carries the player
## byte first, then a count, then a 32-bit code and a 32-bit position per card;
## frames addressed to the other seat are not this seat's information and are
## ignored here. This is the one place the controller hands card identities to a
## UI, so it is narrow on purpose.
func own_draw_codes() -> Array[int]:
	var codes: Array[int] = []
	for event in _events:
		if int(event.get("type", -1)) != 90:
			continue
		var body_value: Variant = event.get("body", PackedByteArray())
		if typeof(body_value) != TYPE_PACKED_BYTE_ARRAY:
			continue
		var body: PackedByteArray = body_value
		if body.size() < 5 or int(body[0]) != _seat:
			continue
		var count := body.decode_u32(1)
		if 5 + count * 8 != body.size():
			continue
		for index in range(count):
			codes.append(body.decode_u32(5 + index * 8))
	return codes

## Both life totals, kept from the frames the host sent this seat. Damage,
## recovery and a direct LP update are public information, so either seat's
## controller reads the same numbers.
var _life_points := {0: 8000, 1: 8000}

## Life totals are applied once, when the batch arrives. Reading them must not
## apply the same frames again: a caller that asked twice would double-count.
func _apply_life_frames() -> void:
	for event in _events:
		var message_type := int(event.get("type", -1))
		var body_value: Variant = event.get("body", PackedByteArray())
		if typeof(body_value) != TYPE_PACKED_BYTE_ARRAY:
			continue
		var body: PackedByteArray = body_value
		if body.size() < 5:
			continue
		if message_type != 91 and message_type != 92 and message_type != 94:
			continue
		var who := int(body[0])
		if who != 0 and who != 1:
			continue
		var amount := body.decode_s32(1)
		if message_type == 91:
			_life_points[who] = int(_life_points[who]) - amount
		elif message_type == 92:
			_life_points[who] = int(_life_points[who]) + amount
		else:
			_life_points[who] = amount
	return

func own_life_points() -> Dictionary:
	return {"player": int(_life_points[_seat]), "rival": int(_life_points[1 - _seat])}

## Cards this seat moved onto its own field, from MSG_MOVE frames. A move frame
## is code(4), from(controller, location, sequence, position), to(the same), and
## only a move that ends on this seat's own field is this seat's board
## information: a move onto the opponent's field is not shown here at all.
func own_placements() -> Array[Dictionary]:
	var placements: Array[Dictionary] = []
	for event in _events:
		var message_type := int(event.get("type", -1))
		if message_type != 50 and message_type != 54:
			continue
		var body_value: Variant = event.get("body", PackedByteArray())
		if typeof(body_value) != TYPE_PACKED_BYTE_ARRAY:
			continue
		var body: PackedByteArray = body_value
		if message_type == 54:
			# MSG_SET: player(1), code(4), then the same loc_info as a move's
			# destination. A set card's identity is private to the other seat and
			# this seat is the one that set it.
			if body.size() != 15 or int(body[0]) != _seat:
				continue
			var set_location := int(body[6])
			if set_location != 0x04 and set_location != 0x08:
				continue
			placements.append({
				"code": body.decode_u32(1),
				"location": set_location,
				"sequence": body.decode_u32(7),
				"position": body.decode_u32(11),
			})
			continue
		if body.size() != 24:
			continue
		if int(body[14]) != _seat:
			continue
		var location := int(body[15])
		if location != 0x04 and location != 0x08:
			continue
		placements.append({
			"code": body.decode_u32(0),
			"location": location,
			"sequence": body.decode_u32(16),
			"position": body.decode_u32(20),
		})
	return placements

func is_awaiting_choice() -> bool:
	return state == STATE_AWAITING_CHOICE

func option_ids() -> Array[String]:
	var ids: Array[String] = []
	for option in _options:
		ids.append(str(option.get("id", "")))
	return ids

func current_prompt_id() -> int:
	return _prompt_id

func choose(option_id: String, expected_prompt_id: int) -> Dictionary:
	if state != STATE_AWAITING_CHOICE:
		return _choice_failure("No prompt is awaiting a choice.")
	if expected_prompt_id <= 0 or expected_prompt_id != _prompt_id:
		return _choice_failure("This UI action belongs to a stale or different prompt_id.")
	if int(_prompt.get("player", -1)) != _seat:
		return _choice_failure("The active prompt owner does not match this controller seat.")
	if not _option_index.has(option_id):
		return _choice_failure("That option is not offered by the current prompt.")
	var option: Dictionary = _option_index[option_id]
	var prompt_kind := str(_prompt.get("kind", ""))
	if prompt_kind == "select_card" and bool(_prompt.get("multi", false)):
		if str(option.get("kind", "")) == "card":
			return _toggle_selection(int(option["index"]))
		if str(option.get("kind", "")) == "submit":
			return _submit_selection()
	var encoded: Dictionary
	if prompt_kind == "option":
		encoded = _session.encode_option_choice(int(option.get("response_value", 0)))
	elif prompt_kind == "idle":
		encoded = _session.encode_idle_choice(_prompt, int(option["action_type"]), int(option["index"]))
	elif prompt_kind == "battle":
		encoded = _session.encode_battle_choice(_prompt, int(option["action_type"]), int(option["index"]))
	elif option.has("response_bytes"):
		var bytes: PackedByteArray = option["response_bytes"]
		encoded = {"ok": true, "response": bytes, "packed_value": 0, "error": ""}
	else:
		encoded = _encode_int32_response(int(option.get("response_value", 0)))
	if not bool(encoded.get("ok", false)):
		return _choice_failure(str(encoded.get("error", "the session rejected the choice")))
	return _submit_response(encoded.get("response", PackedByteArray()), option, option_id)

func _submit_response(response: PackedByteArray, option: Dictionary, option_id: String) -> Dictionary:
	if _duel == null or not _duel.has_method("seat_answer"):
		state = STATE_UNAVAILABLE
		message = "The seat-capable OCG duel is no longer available."
		return _choice_failure(message)
	# The host's own answer-length rules, applied before the call: a wrong shape
	# fails here with a readable reason instead of coming back as a host refusal,
	# and nothing is submitted. The host still checks, independently.
	var shape: Dictionary = Shape.validate(_prompt_type, _prompt, response)
	if not bool(shape.get("ok", false)):
		return _choice_failure(str(shape.get("error", "the answer does not match this prompt's native shape")))
	var used_prompt_id := _prompt_id
	var result: Dictionary = _session.answer(_duel, _seat, used_prompt_id, response)
	if not bool(result.get("ok", false)):
		var reason := str(result.get("error", "the native seat host refused the answer"))
		_reset_prompt()
		state = STATE_ERROR
		message = "The seat host refused seat %d prompt %d: %s" % [_seat, used_prompt_id, reason]
		return _choice_failure(message)
	var submitted := _visible_option(option)
	var placement := _own_placement_of(option)
	_reset_prompt()
	state = STATE_READY
	message = "Response dispatched for seat %d prompt %d. Poll to observe the engine's next state." % [_seat, used_prompt_id]
	return {
		"ok": true,
		"option": submitted,
		"seat": _seat,
		"prompt_id": used_prompt_id,
		"placement": placement,
		"attack": _own_attack_of(option),
		"error": "",
	}

## What this seat's own action just put on its own field, if anything. A summon,
## a set or a placement option already names the card and the zone it goes to:
## the player chose it, so it is this seat's information and not a guess about
## anyone else's. Empty for every other action.
var _recoverable_refusal: bool = false
var _pending_place_code: int = 0
var _pending_place_face_down: bool = false

## The zone this seat's own attack swings from, when the player chose an attack.
## It is its own monster in its own zone, so it is this seat's information and no
## other seat's board is read to produce it.
func _own_attack_of(option: Dictionary) -> Dictionary:
	if str(option.get("kind", "")) != "attack":
		return {}
	var entry_value: Variant = option.get("entry", {})
	if not entry_value is Dictionary:
		return {}
	var entry: Dictionary = entry_value
	if int(entry.get("location", 0)) != 0x04 or not entry.has("sequence"):
		return {}
	return {"zone": "monster%d" % int(entry["sequence"])}

## Where this seat put the card it just chose, as the player chose it: the option
## the player chose it, so it is this seat's information and not a guess about
## anyone else's. Empty for every other action.
func _own_placement_of(option: Dictionary) -> Dictionary:
	var kind := str(option.get("kind", ""))
	var entry_value: Variant = option.get("entry", {})
	if not entry_value is Dictionary:
		return {}
	var entry: Dictionary = entry_value
	# The summon/set entry names the card and the zone it leaves (the hand).
	# The zone it lands in arrives as the place prompt that follows, so hold the
	# card here and pair it with the answer the player makes next.
	if entry.has("code"):
		var chosen := int(entry.get("code", 0))
		if chosen > 0 and ["summon", "special_summon", "set_monster", "set_spell_trap"].has(kind):
			_pending_place_code = chosen
			_pending_place_face_down = kind == "set_monster" or kind == "set_spell_trap"
		return {}
	if _pending_place_code == 0:
		return {}
	if not entry.has("location") or not entry.has("sequence"):
		return {}
	var location := int(entry.get("location", 0))
	if location != 0x04 and location != 0x08:
		return {}
	var placement := {
		"code": _pending_place_code,
		"location": location,
		"sequence": int(entry.get("sequence", 0)),
		"face_down": _pending_place_face_down or bool(entry.get("face_down", false)),
	}
	_pending_place_code = 0
	_pending_place_face_down = false
	return placement

func _visible_option(option: Dictionary) -> Dictionary:
	var visible: Dictionary = {}
	for key in ["id", "kind", "action_type", "index", "selected", "indices"]:
		if option.has(key):
			visible[key] = option[key].duplicate(true) if option[key] is Dictionary or option[key] is Array else option[key]
	if option.has("entry"):
		visible["entry"] = _visible_entry(option["entry"])
	return visible

func _refresh_select_card_options() -> void:
	_options.clear()
	_option_index.clear()
	var cards: Array = _prompt.get("cards", [])
	for display_index in range(cards.size()):
		_add_select_card_option(display_index, cards[display_index])
	var minimum := int(_prompt.get("min", 1))
	var maximum := int(_prompt.get("max", 1))
	if _selection.size() >= minimum and _selection.size() <= maximum:
		_add_submit_selection_option()
	if bool(_prompt.get("cancelable", false)):
		_add_cancel_option()

func _add_select_card_option(display_index: int, candidate: Variant) -> void:
	if not candidate is Dictionary:
		return
	var entry: Variant = candidate.get("entry", null)
	var response_index := int(candidate.get("response_index", -1))
	if not entry is PackedByteArray or entry.size() != 14 or response_index < 0:
		return
	# The response index stays private. The UI sees only the randomized order.
	var response := PackedByteArray()
	response.resize(12)
	response.encode_s32(0, 0)
	response.encode_u32(4, 1)
	response.encode_u32(8, response_index)
	var option := {
		"id": "select_card:%d" % display_index,
		"kind": "card",
		"action_type": -1,
		"index": display_index,
		"response_index": response_index,
		"entry": {"code": entry.decode_u32(0)},
		"selected": _selection.has(display_index),
		"response_bytes": response,
	}
	_options.append(option)
	_option_index[str(option["id"])] = option

func _add_submit_selection_option() -> void:
	var option := {
		"id": "select_card:submit",
		"kind": "submit",
		"action_type": -1,
		"index": -1,
		"entry": {},
	}
	_options.append(option)
	_option_index[str(option["id"])] = option

func _toggle_selection(card_index: int) -> Dictionary:
	var existing := _selection.find(card_index)
	if existing == -1:
		if _selection.size() >= int(_prompt.get("max", 1)):
			return _choice_failure("That many cards is already the maximum this prompt accepts.")
		_selection.append(card_index)
	else:
		_selection.remove_at(existing)
	_refresh_select_card_options()
	message = "Selected %d card(s) of the %d to %d the engine asked for. Submit when the selection is complete." % [_selection.size(), int(_prompt.get("min", 1)), int(_prompt.get("max", 1))]
	return {
		"ok": true,
		"toggled": true,
		"submitted": false,
		"selected": _selection.duplicate(),
		"option": {},
		"error": "",
	}

func _submit_selection() -> Dictionary:
	var minimum := int(_prompt.get("min", 1))
	var maximum := int(_prompt.get("max", 1))
	if _selection.size() < minimum or _selection.size() > maximum:
		return _choice_failure("The selection holds %d cards, outside the %d to %d the engine asked for." % [_selection.size(), minimum, maximum])
	var response := PackedByteArray()
	response.resize(8 + 4 * _selection.size())
	response.encode_s32(0, 0)
	response.encode_u32(4, _selection.size())
	var cards: Array = _prompt.get("cards", [])
	for selected_index in range(_selection.size()):
		var display_index := _selection[selected_index]
		if display_index < 0 or display_index >= cards.size():
			return _choice_failure("The selected display item no longer maps to a current candidate.")
		var candidate: Variant = cards[display_index]
		if not candidate is Dictionary or int(candidate.get("response_index", -1)) < 0:
			return _choice_failure("The selected candidate has no valid private response mapping.")
		response.encode_u32(8 + 4 * selected_index, int(candidate["response_index"]))
	var submitted := {"id": "select_card:submit", "kind": "submit", "indices": _selection.duplicate()}
	return _submit_response(response, submitted, "select_card:submit")

## How many candidates the current selection holds. A policy needs this to know
## when a multi-card prompt is ready to submit; counting its own calls drifts the
## moment one toggle is refused.
func selection_size() -> int:
	return _selection.size()

func reset() -> void:
	_session.reset()
	_reset_prompt()
	_events.clear()
	state = STATE_READY if _duel != null else STATE_UNAVAILABLE
	message = "Controller state reset."

func _set_prompt(prompt: Dictionary) -> void:
	_prompt = prompt.duplicate(true)
	_prompt_type = int(_prompt.get("type", 0))
	_options.clear()
	_option_index.clear()
	if str(_prompt.get("kind", "")) == "idle":
		var lists: Array = _prompt.get("lists", [])
		for list_index in range(min(lists.size(), IDLE_LIST_NAMES.size())):
			var entries: Array = lists[list_index]
			for entry_index in range(entries.size()):
				_add_option(IDLE_LIST_NAMES[list_index], list_index, entry_index, entries[entry_index], IDLE_LIST_WIDTHS[list_index])
		var chains: Array = _prompt.get("chains", [])
		for chain_index in range(chains.size()):
			_add_option("activate", 5, chain_index, chains[chain_index], CHAIN_WIDTH)
		if bool(_prompt.get("to_battle", false)):
			_add_option("to_battle", 6, 0, PackedByteArray(), 0)
		if bool(_prompt.get("to_end", false)):
			_add_option("to_end", 7, 0, PackedByteArray(), 0)
		if bool(_prompt.get("can_shuffle", false)):
			_add_option("shuffle", 8, 0, PackedByteArray(), 0)
	elif str(_prompt.get("kind", "")) == "battle":
		var battle_chains: Array = _prompt.get("chains", [])
		for chain_index in range(battle_chains.size()):
			_add_option("activate", 0, chain_index, battle_chains[chain_index], CHAIN_WIDTH)
		var attacks: Array = _prompt.get("attacks", [])
		for attack_index in range(attacks.size()):
			_add_option("attack", 1, attack_index, attacks[attack_index], ATTACK_WIDTH)
		if bool(_prompt.get("to_main2", false)):
			_add_option("to_main2", 2, 0, PackedByteArray(), 0)
		if bool(_prompt.get("to_end", false)):
			_add_option("to_end", 3, 0, PackedByteArray(), 0)
	elif str(_prompt.get("kind", "")) == "chain":
		var chain_entries: Array = _prompt.get("chains", [])
		for chain_index in range(chain_entries.size()):
			_add_raw_option("activate", chain_index, chain_entries[chain_index], ":%d" % chain_index)
		if not bool(_prompt.get("forced", false)):
			_add_raw_option("pass", -1, PackedByteArray())
	elif str(_prompt.get("kind", "")) == "effectyn":
		_add_raw_option("yes", 1, PackedByteArray())
		_add_raw_option("no", 0, PackedByteArray())
	elif str(_prompt.get("kind", "")) == "yesno":
		_add_raw_option("yes", 1, PackedByteArray())
		_add_raw_option("no", 0, PackedByteArray())
	elif str(_prompt.get("kind", "")) == "option":
		var option_entries: Array = _prompt.get("options", [])
		for option_index in range(option_entries.size()):
			_add_raw_option("select", option_index, PackedByteArray(), ":%d" % option_index)
	elif str(_prompt.get("kind", "")) == "select_card":
		_prompt["multi"] = int(_prompt.get("max", 1)) > 1
		_refresh_select_card_options()
	elif str(_prompt.get("kind", "")) == "place":
		var mask := int(_prompt.get("mask", 0))
		var prompting_player := int(_prompt.get("player", 0))
		for side in [prompting_player, 1 - prompting_player]:
			for location in [LOCATION_MZONE, LOCATION_SZONE]:
				var highest_sequence := 6 if location == LOCATION_MZONE else 7
				for sequence in range(highest_sequence + 1):
					var bit := 1 << sequence
					if location == LOCATION_SZONE:
						bit <<= 8
					if side != prompting_player:
						bit <<= 16
					if mask & bit:
						continue
					_add_place_option(side, location, sequence)
	elif str(_prompt.get("kind", "")) == "position":
		var offered: Array = _prompt.get("positions", [])
		for position_value in offered:
			_add_raw_option(str(POSITION_NAMES.get(int(position_value), "position_%d" % int(position_value))), int(position_value), PackedByteArray())
	message = "A verified %s prompt is awaiting a choice from player %d." % [str(_prompt.get("kind", "")), int(_prompt.get("player", -1))]

func _add_cancel_option() -> void:
	var response := PackedByteArray()
	response.resize(4)
	response.encode_s32(0, -1)
	var option := {
		"id": "select_card:cancel",
		"kind": "cancel",
		"action_type": -1,
		"index": -1,
		"entry": {},
		"response_bytes": response,
	}
	_options.append(option)
	_option_index[str(option["id"])] = option

func _add_place_option(side: int, location: int, sequence: int) -> void:
	var zone_name := "mzone" if location == LOCATION_MZONE else "szone"
	var option := {
		"id": "place:%d_%s_%d" % [side, zone_name, sequence],
		"kind": zone_name,
		"action_type": -1,
		"index": sequence,
		"entry": {"player": side, "location": location, "sequence": sequence},
		"response_bytes": PackedByteArray([side, location, sequence]),
	}
	_options.append(option)
	_option_index[str(option["id"])] = option

func _add_raw_option(kind_name: String, response_value: int, entry: Variant, id_suffix: String = "") -> void:
	var option := {
		"id": "%s:%s%s" % [str(_prompt.get("kind", "")), kind_name, id_suffix],
		"kind": kind_name,
		"action_type": -1,
		"index": response_value,
		"response_value": response_value,
		"entry": _decode_entry(entry, SELECT_CHAIN_WIDTH),
	}
	_options.append(option)
	_option_index[str(option["id"])] = option

func _add_option(kind_name: String, action_type: int, index: int, entry: Variant, width: int) -> void:
	var option := {
		"id": "%s:%s:%d" % [str(_prompt.get("kind", "")), kind_name, index],
		"kind": kind_name,
		"action_type": action_type,
		"index": index,
		"entry": _decode_entry(entry, width),
	}
	_options.append(option)
	_option_index[str(option["id"])] = option

func _decode_entry(entry: Variant, width: int) -> Dictionary:
	if typeof(entry) != TYPE_PACKED_BYTE_ARRAY or width <= 0:
		return {}
	var bytes: PackedByteArray = entry
	if bytes.size() < 6:
		return {}
	var decoded := {
		"code": bytes.decode_u32(0),
		"controller": int(bytes[4]),
		"location": int(bytes[5]),
	}
	if width == ATTACK_WIDTH and bytes.size() >= 8:
		decoded["sequence"] = int(bytes[6])
		decoded["direct_attackable"] = int(bytes[7])
	elif width == SELECT_CHAIN_WIDTH and bytes.size() >= 23:
		decoded["sequence"] = bytes.decode_u32(6)
		decoded["position"] = bytes.decode_u32(10)
		decoded["description"] = bytes.decode_u64(14)
		decoded["client_mode"] = int(bytes[22])
	elif width == CHAIN_WIDTH and bytes.size() >= 19:
		decoded["sequence"] = bytes.decode_u32(6)
		decoded["description"] = bytes.decode_u64(10)
		decoded["client_mode"] = int(bytes[18])
	elif width == 14 and bytes.size() >= 14:
		decoded["sequence"] = bytes.decode_u32(6)
		decoded["position"] = bytes.decode_u32(10)
	elif width >= 10 and bytes.size() >= 10:
		decoded["sequence"] = bytes.decode_u32(6)
	elif width == 7 and bytes.size() >= 7:
		decoded["sequence"] = int(bytes[6])
	return decoded

func _decode_extra_prompt(message_type: int, body: PackedByteArray) -> Dictionary:
	match message_type:
		15:
			return _decode_select_card(body)
		16:
			return _decode_select_chain(body)
		12:
			return _decode_select_effectyn(body)
		13:
			return _decode_select_yesno(body)
		14:
			return _decode_select_option(body)
		18:
			return _decode_select_place(body)
		19:
			return _decode_select_position(body)
	return {}

func _decode_select_card(body: PackedByteArray) -> Dictionary:
	# playerid, cancelable, min, max, count, then count entries of a card code
	# and a loc_info (4 + 10 bytes). Verified against
	# playerop.cpp field::process(SelectCard).
	if body.size() < 14 or int(body[0]) > 1:
		return {}
	var count := body.decode_u32(10)
	if count == 0 or count > 4096:
		return {}
	if 14 + count * 14 != body.size():
		return {}
	var entries: Array[Dictionary] = []
	for response_index in range(count):
		var start := 14 + response_index * 14
		entries.append({
			"entry": body.slice(start, start + 14),
			"response_index": response_index,
		})
	# The owner may see eligible identities, but the original candidate order
	# can reveal deck order. Shuffle presentation and retain a private mapping.
	for i in range(entries.size() - 1, 0, -1):
		var j := _select_card_rng.randi_range(0, i)
		var candidate: Dictionary = entries[i]
		entries[i] = entries[j]
		entries[j] = candidate
	return {
		"player": int(body[0]),
		"kind": "select_card",
		"cancelable": int(body[1]) != 0,
		"min": body.decode_u32(2),
		"max": body.decode_u32(6),
		"multi": body.decode_u32(6) > 1 or body.decode_u32(2) > 1,
		"cards": entries,
	}

func _decode_select_chain(body: PackedByteArray) -> Dictionary:
	# playerid, spe_count, forced, hint_timing for both players, count, then
	# count entries. Verified against playerop.cpp field::process(SelectChain).
	if body.size() < 15 or int(body[0]) > 1:
		return {}
	var count := body.decode_u32(11)
	if count > 4096:
		return {}
	if 15 + count * SELECT_CHAIN_WIDTH != body.size():
		return {}
	var entries: Array[PackedByteArray] = []
	for index in range(count):
		var start := 15 + index * SELECT_CHAIN_WIDTH
		entries.append(body.slice(start, start + SELECT_CHAIN_WIDTH))
	return {
		"player": int(body[0]),
		"kind": "chain",
		"spe_count": int(body[1]),
		"forced": int(body[2]) != 0,
		"chains": entries,
	}

func _decode_select_effectyn(body: PackedByteArray) -> Dictionary:
	# playerid, card code, the card's loc_info, then the description. The
	# response is the same 1 or 0 as a plain yes/no prompt.
	if body.size() != 23 or int(body[0]) > 1:
		return {}
	return {
		"player": int(body[0]),
		"kind": "effectyn",
		"code": body.decode_u32(1),
		"entry": {
			"controller": int(body[5]),
			"location": int(body[6]),
			"sequence": body.decode_u32(7),
			"position": body.decode_u32(11),
		},
		"description": body.decode_u64(15),
	}

func _decode_select_yesno(body: PackedByteArray) -> Dictionary:
	# playerid, then the description the engine wants shown.
	if body.size() != 9 or int(body[0]) > 1:
		return {}
	return {
		"player": int(body[0]),
		"kind": "yesno",
		"description": body.decode_u64(1),
	}

func _decode_select_option(body: PackedByteArray) -> Dictionary:
	# playerid, one-byte count, then that many 64-bit option descriptions.
	if body.size() < 2 or int(body[0]) > 1:
		return {}
	var count := int(body[1])
	if count == 0 or 2 + count * 8 != body.size():
		return {}
	var entries: Array[PackedByteArray] = []
	for index in range(count):
		var start := 2 + index * 8
		entries.append(body.slice(start, start + 8))
	return {
		"player": int(body[0]),
		"kind": "option",
		"options": entries,
	}

func _decode_select_place(body: PackedByteArray) -> Dictionary:
	# playerid, one-byte count, then the 32-bit zone mask the core uses:
	# bits 0-7 the prompting player's monster zones, 8-15 their spell and trap
	# zones, and the same two ranges again at +16 for the other player.
	if body.size() != 6 or int(body[0]) > 1:
		return {}
	return {
		"player": int(body[0]),
		"kind": "place",
		"count": int(body[1]),
		"mask": body.decode_u32(2),
	}

func _decode_select_position(body: PackedByteArray) -> Dictionary:
	# playerid, card code, then the position bit mask.
	if body.size() != 6 or int(body[0]) > 1:
		return {}
	var positions := int(body[5]) & 0x0f
	if positions == 0:
		return {}
	var offered: Array[int] = []
	for bit in [0x1, 0x2, 0x4, 0x8]:
		if positions & bit:
			offered.append(bit)
	return {
		"player": int(body[0]),
		"kind": "position",
		"code": body.decode_u32(1),
		"positions": offered,
	}

func _encode_int32_response(value: int) -> Dictionary:
	var response := PackedByteArray()
	response.resize(4)
	response.encode_s32(0, value)
	return {"ok": true, "response": response, "packed_value": value, "error": ""}

func _flags() -> Dictionary:
	if _prompt.is_empty():
		return {}
	if str(_prompt.get("kind", "")) == "idle":
		return {
			"to_battle": bool(_prompt.get("to_battle", false)),
			"to_end": bool(_prompt.get("to_end", false)),
			"can_shuffle": bool(_prompt.get("can_shuffle", false)),
		}
	if str(_prompt.get("kind", "")) == "select_card":
		return {"min": int(_prompt.get("min", 0)), "max": int(_prompt.get("max", 0)), "cancelable": bool(_prompt.get("cancelable", false))}
	if str(_prompt.get("kind", "")) == "place":
		return {"count": int(_prompt.get("count", 0)), "mask": int(_prompt.get("mask", 0))}
	if str(_prompt.get("kind", "")) == "chain":
		return {
			"forced": bool(_prompt.get("forced", false)),
			"spe_count": int(_prompt.get("spe_count", 0)),
		}
	return {
		"to_main2": bool(_prompt.get("to_main2", false)),
		"to_end": bool(_prompt.get("to_end", false)),
	}

func _reset_prompt() -> void:
	_prompt = {}
	_prompt_type = 0
	_options.clear()
	_option_index.clear()
	_selection.clear()
	_prompt_id = 0
	_is_retry = false

func _choice_failure(reason: String) -> Dictionary:
	return {"ok": false, "option": {}, "seat": _seat, "prompt_id": _prompt_id, "error": reason}
