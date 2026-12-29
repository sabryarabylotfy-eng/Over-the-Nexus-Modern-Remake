extends RefCounted
class_name DuelController
## Owns the player-facing duel interaction lifecycle on top of OCGDuelSession.
##
## Scope: this layer renders nine verified prompt families: MSG_SELECT_IDLECMD
## (11), MSG_SELECT_BATTLECMD (10), and types 12, 13, 14, 15, 16, 18 and 19.
## Layouts and response contracts are verified against the pinned core revision
## e09e644dc833a73aec384355e7d2bc9187c4d329. Other response-bearing messages
## fail closed as unsupported. This is not a complete playable duel controller.
##
## Legal actions are enumerated one-to-one from decoded prompt entries. The
## controller never adds an action the engine did not offer, and a UI can only
## submit an option id that the controller itself produced for the prompt that
## is currently on screen.

const Session = preload("res://scripts/ocg_duel_session.gd")
const SeatRouter = preload("res://scripts/duel_seat_router.gd")

const STATE_UNAVAILABLE := "unavailable"
const STATE_READY := "ready"
const STATE_AWAITING_CHOICE := "awaiting_choice"
const STATE_UNSUPPORTED := "unsupported"
const STATE_ENDED := "ended"
const STATE_ERROR := "error"

const MSG_RETRY := 1
const MSG_WIN := 5

## Prompt types decoded by OCGDuelSession's verified idle/battle decoders.
## Additional verified prompt families are listed separately below.
const VERIFIED_PROMPT_TYPES := [10, 11]
const VERIFIED_EXTRA_PROMPT_TYPES := [12, 13, 14, 15, 16, 18, 19, 20]

## Response-bearing message types not handled by either verified prompt list
## fail closed as STATE_UNSUPPORTED; no response is submitted for them.
## 20 is not here. It was, while it was also in VERIFIED_EXTRA_PROMPT_TYPES, and
## the verified list is checked first, so the entry was dead: type 20 has a real
## decoder (_decode_select_tribute) and a malformed body for it fails closed as an
## error rather than as unsupported. Removing it changes no behaviour; leaving it
## would tell the next person that SELECT_TRIBUTE is unhandled when it is handled.
const UNVERIFIED_PROMPT_TYPES := [
	8, 21, 22, 23, 24, 25, 26,
	132, 140, 141, 142, 143,
]

## Non-interactive messages from the pinned ocgapi_constants.h. They are kept in
## the event log and never turned into an action.
const NOTIFICATION_TYPES := [
	2, 3, 4, 6, 7,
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
const LOCATION_OVERLAY := 0x80
const POSITION_FACEDOWN_MASK := 0x0a

const POSITION_NAMES := {
	0x1: "faceup_attack",
	0x2: "facedown_attack",
	0x4: "faceup_defense",
	0x8: "facedown_defense",
}

var state := STATE_UNAVAILABLE
var message := ""
var _message_owner_seat := -1
var _prompt_id := 0
var debug_message_counts := {}
var _prompt_is_retry := false

var _session = Session.new()
var _duel: Object = null
var _prompt: Dictionary = {}
var _prompt_raw := PackedByteArray()
var _options: Array[Dictionary] = []
var _option_index: Dictionary = {}
var _events: Array = []
var _seat_events: Array = [[], []]
var _selection: Array[int] = []

func attach(duel: Object, seat_entropy: int = 1) -> bool:
	_duel = null
	_reset_prompt()
	_message_owner_seat = -1
	_events.clear()
	_session.reset()
	if duel == null or not duel.has_method("seat_view") or not duel.has_method("seat_answer"):
		state = STATE_UNAVAILABLE
		message = "The OCG duel extension is not available: an object exposing seat_view() and seat_answer() is required."
		return false
	# The seat host must be open before any view can be read; the controller is
	# the host here, so it opens it once and keeps the tokens to itself.
	if duel.has_method("seat_token") and int(duel.call("seat_token", 0)) == 0:
		if not bool(duel.call("seat_open", seat_entropy)):
			state = STATE_UNAVAILABLE
			message = "The seat host refused to open: %s" % str(duel.call("last_error"))
			return false
	_duel = duel
	_prompt_id = 0
	state = STATE_READY
	message = "Duel attached. Poll to read engine state."
	return true

func detach() -> void:
	_duel = null
	_reset_prompt()
	_message_owner_seat = -1
	_events.clear()
	state = STATE_UNAVAILABLE
	message = "No duel is attached."

func poll() -> Dictionary:
	if _duel == null:
		state = STATE_UNAVAILABLE
		message = "No duel is attached."
		return ui_state()
	# OCG_DuelProcess is not a harmless read: calling it while the core is
	# waiting for a response can consume the core's default response (notably
	# an implicit pass on an optional chain). Only poll from READY, after attach
	# or after choose() has submitted the previous response.
	if state != STATE_READY:
		return ui_state()

	# The seat surface gives each seat its own view, and the core only ever waits
	# on one processor, so at most one seat has a prompt per poll. If two do, this
	# controller cannot express that state and says so instead of guessing.
	var result: Dictionary = {}
	var prompt_seats := 0
	for candidate in range(2):
		var seat_result: Dictionary = _session.poll_seat(_duel, candidate)
		_seat_events[candidate] = seat_result.get("events", [])
		if not bool(seat_result.get("ok", false)):
			_reset_prompt()
			state = STATE_ERROR
			message = "The session rejected seat %d's view: %s" % [candidate, str(seat_result.get("error", "unknown error"))]
			return ui_state()
		if not bool(seat_result.get("events", []).is_empty()):
			result = seat_result
			if int(seat_result.get("prompt_id", 0)) != 0:
				prompt_seats += 1
	if prompt_seats > 1:
		_reset_prompt()
		state = STATE_ERROR
		message = "Both seats were handed a prompt in one poll. This controller drives one prompt at a time and will not guess which to answer."
		return ui_state()
	if result.is_empty():
		return ui_state()
	_prompt_id = int(result.get("prompt_id", 0))
	_prompt_is_retry = bool(result.get("is_retry", false))

	_events = result.get("events", [])
	if OS.get_environment("OTN_CONTROLLER_TRACE") == "1":
		for event in _events:
			var key := "prompt" if str(event.get("kind", "")) == "prompt" else str(int(event.get("type", -1)))
			debug_message_counts[key] = int(debug_message_counts.get(key, 0)) + 1
	if _events.is_empty():
		# Nothing new from the engine. Keep whatever is on screen, including a
		# prompt that is still waiting for a choice.
		return ui_state()

	var prompt_seen := false
	for event in _events:
		if str(event.get("kind", "")) == "prompt":
			_set_prompt(event.get("prompt", {}))
			_prompt_raw = event.get("raw", PackedByteArray())
			prompt_seen = true
			continue
		var message_type := int(event.get("type", -1))
		if message_type == MSG_RETRY:
			_reset_prompt()
			state = STATE_ERROR
			message = "The engine rejected the submitted response and is waiting for a replacement. The controller cannot safely reconstruct that prompt; the duel is paused."
			return ui_state()
		if VERIFIED_EXTRA_PROMPT_TYPES.has(message_type):
			var decoded := _decode_extra_prompt(message_type, event.get("body", PackedByteArray()))
			if decoded.is_empty():
				_reset_prompt()
				state = STATE_ERROR
				message = "Prompt type %d is verified but this message is malformed. Nothing was submitted." % message_type
				return ui_state()
			if str(decoded.get("kind", "")) == "select_card" and (int(decoded.get("max", 0)) < 1 or int(decoded.get("min", 0)) > int(decoded.get("max", 0))):
				_reset_prompt()
				state = STATE_UNSUPPORTED
				message = "The engine sent a card selection range that cannot be satisfied (%d to %d). Nothing was submitted." % [int(decoded.get("min", 0)), int(decoded.get("max", 0))]
				return ui_state()
			if str(decoded.get("kind", "")) == "place" and int(decoded.get("count", 0)) != 1:
				_reset_prompt()
				state = STATE_UNSUPPORTED
				message = "The engine is asking for %d placements in one prompt. This controller only answers single-placement prompts, so nothing was submitted." % int(decoded.get("count", 0))
				return ui_state()
			_set_prompt(decoded)
			_prompt_raw = event.get("raw", PackedByteArray())
			prompt_seen = true
			continue
		if message_type == MSG_WIN:
			_reset_prompt()
			state = STATE_ENDED
			message = "The duel has ended."
			return ui_state()
		if UNVERIFIED_PROMPT_TYPES.has(message_type):
			_reset_prompt()
			state = STATE_UNSUPPORTED
			message = "The engine is waiting on prompt type %d, which this controller has no verified layout or response encoder for. Nothing was submitted." % message_type
			return ui_state()
		if not NOTIFICATION_TYPES.has(message_type):
			_reset_prompt()
			state = STATE_UNSUPPORTED
			message = "The engine sent unrecognised message type %d. This controller will not guess what it means or respond to it." % message_type
			return ui_state()

	if prompt_seen:
		state = STATE_AWAITING_CHOICE
	elif state == STATE_AWAITING_CHOICE:
		# A batch of notifications arrived while a prompt was on screen. The
		# prompt still stands until it is answered or the engine replaces it.
		pass
	else:
		state = STATE_READY
		message = "Engine state read; no choice is being requested."
	return ui_state()

func ui_state(viewer_seat: Variant = SeatRouter.HUMAN_SEAT) -> Dictionary:
	var valid_viewer := SeatRouter.is_valid_seat(viewer_seat)
	var prompt_player := int(_prompt.get("player", -1))
	var owns_prompt: bool = valid_viewer and SeatRouter.is_valid_seat(prompt_player) and prompt_player == viewer_seat
	var safe_prompt: Dictionary = {}
	var safe_options: Array[Dictionary] = []
	var safe_flags: Dictionary = {}
	if owns_prompt:
		safe_prompt = _viewer_safe_prompt(_prompt)
		safe_options = _viewer_safe_options(viewer_seat)
		safe_flags = _flags()
	elif valid_viewer and SeatRouter.is_valid_seat(prompt_player):
		# Reveal only that the other seat is acting; never expose its prompt
		# payload, candidates, response data, or flags to this viewer.
		safe_prompt = {"player": prompt_player, "kind": "opponent_turn"}
	return {
		"state": state,
		"message": _viewer_message(viewer_seat, valid_viewer),
		"player": prompt_player if valid_viewer and SeatRouter.is_valid_seat(prompt_player) else -1,
		"prompt_kind": str(safe_prompt.get("kind", "")),
		"options": safe_options,
		"flags": safe_flags,
		"awaiting_player_input": state == STATE_AWAITING_CHOICE and owns_prompt,
		"engine_actions_available": state == STATE_AWAITING_CHOICE and owns_prompt and not safe_options.is_empty(),
		"selection": _selection.duplicate() if owns_prompt else [],
		# Raw OCG events are intentionally private to this controller until a
		# separately audited audience filter exists.
		"events": [],
		"prompt": safe_prompt,
	}

func _viewer_message(viewer_seat: Variant, valid_viewer: bool) -> String:
	if not valid_viewer:
		return "Invalid viewer seat; no duel data is available."
	if state == STATE_ENDED or _message_owner_seat == -1 or _message_owner_seat == viewer_seat:
		return message
	return "The other seat has an active or most recent engine prompt."

func _viewer_safe_prompt(prompt: Dictionary) -> Dictionary:
	var safe_prompt := prompt.duplicate(true)
	var viewer_seat := int(prompt.get("player", -1))
	var prompt_kind := str(safe_prompt.get("kind", ""))
	if prompt_kind == "select_card":
		# SELECT_CARD is a targeted search prompt: its owner may identify
		# eligible candidates, including cards in their own deck. Other-seat
		# hidden candidates are redacted. Never expose deck sequence/order.
		# SELECT_TRIBUTE shares this prompt kind but its entries are 11 bytes
		# (code, controller, location, sequence, release parameter), and every
		# candidate is a face-up monster on the field, so nothing in them is
		# hidden. Reading a tribute entry as a 14-byte card entry turned every
		# tribute prompt into invalid_prompt, which a player cannot answer.
		var entry_width := int(safe_prompt.get("entry_width", 14))
		var source_cards: Array = safe_prompt.get("cards", [])
		var safe_cards: Array[PackedByteArray] = []
		for candidate in source_cards:
			if typeof(candidate) != TYPE_PACKED_BYTE_ARRAY or candidate.size() != entry_width:
				return {"player": viewer_seat, "kind": "invalid_prompt"}
			if entry_width == 11:
				safe_cards.append(candidate)
				continue
			var entry := _decode_entry(candidate, 14)
			var safe_candidate: PackedByteArray = candidate.duplicate()
			if _entry_hidden_from_viewer(entry, viewer_seat):
				safe_candidate = candidate.slice(4, 14)
				safe_candidate.encode_u32(2, 0)
			else:
				# Keep the authorized card code, but hide its exact deck position.
				safe_candidate.encode_u32(6, 0)
			safe_cards.append(safe_candidate)
		safe_prompt["cards"] = safe_cards
	elif prompt_kind == "chain":
		# SELECT_CHAIN entries are code + loc_info + description + mode.
		# The prompt is routed to one seat, but an entry can still identify an
		# opponent's facedown card. Never infer visibility from overlay index.
		var source_chains: Array = safe_prompt.get("chains", [])
		var safe_chains: Array[PackedByteArray] = []
		for candidate in source_chains:
			if typeof(candidate) != TYPE_PACKED_BYTE_ARRAY or candidate.size() != SELECT_CHAIN_WIDTH:
				return {"player": viewer_seat, "kind": "invalid_prompt"}
			var safe_candidate: PackedByteArray = candidate.duplicate()
			var entry := _decode_entry(safe_candidate, SELECT_CHAIN_WIDTH)
			if _entry_hidden_from_viewer(entry, viewer_seat):
				safe_candidate.encode_u32(0, 0)
				safe_candidate.encode_u64(14, 0)
			safe_chains.append(safe_candidate)
		safe_prompt["chains"] = safe_chains
	elif prompt_kind == "effectyn":
		var entry_value: Variant = safe_prompt.get("entry", {})
		if typeof(entry_value) != TYPE_DICTIONARY:
			return {"player": viewer_seat, "kind": "invalid_prompt"}
		if _entry_hidden_from_viewer(entry_value, viewer_seat):
			safe_prompt.erase("code")
			safe_prompt.erase("description")
	elif prompt_kind == "position":
		# SELECT_POSITION carries no loc_info, so visibility cannot be proven.
		safe_prompt.erase("code")
	elif prompt_kind == "idle" or prompt_kind == "battle":
		# Raw packed lists/chains/attacks contain card codes and descriptions.
		# The viewer receives separately projected safe options instead.
		safe_prompt.erase("lists")
		safe_prompt.erase("chains")
		safe_prompt.erase("attacks")
	return safe_prompt

func _viewer_safe_options(viewer_seat: int) -> Array[Dictionary]:
	var safe_options: Array[Dictionary] = []
	for source_option in _options:
		safe_options.append(_viewer_safe_option(source_option, viewer_seat))
	return safe_options

func _viewer_safe_option(source_option: Dictionary, viewer_seat: int) -> Dictionary:
	var safe_option: Dictionary = source_option.duplicate(true)
	var entry_value: Variant = safe_option.get("entry", {})
	if typeof(entry_value) == TYPE_DICTIONARY and _entry_hidden_from_viewer(entry_value, viewer_seat):
		var safe_entry: Dictionary = entry_value.duplicate(true)
		safe_entry.erase("code")
		safe_entry.erase("description")
		safe_option["entry"] = safe_entry
	return safe_option

func _entry_hidden_from_viewer(entry: Dictionary, viewer_seat: int) -> bool:
	# Missing or malformed ownership metadata is not proof of visibility.
	if not entry.has("controller"):
		return true
	var controller_value: Variant = entry.get("controller")
	if typeof(controller_value) != TYPE_INT or not SeatRouter.is_valid_seat(controller_value):
		return true
	if int(controller_value) == viewer_seat:
		return false
	var location_value: Variant = entry.get("location", 0)
	if typeof(location_value) != TYPE_INT:
		return true
	var location := int(location_value)
	# Overlay loc_info stores material index in its fourth field, not position.
	if location & LOCATION_OVERLAY:
		return false
	if not entry.has("position") or typeof(entry.get("position")) != TYPE_INT:
		# Without a valid position field, visibility cannot be established.
		return true
	return (int(entry.get("position", 0)) & POSITION_FACEDOWN_MASK) != 0

## The messages this seat was handed in the last poll, already filtered for that
## seat by the extension. The board reads these; it never queries the engine.
func events_for(seat: int) -> Array:
	if seat < 0 or seat > 1:
		return []
	return _seat_events[seat]


## The prompt frame this controller is holding, type byte first, exactly as the
## seat surface handed it over. It exists so a caller can hand the same prompt to
## a separate responder (the duel AI on the other seat) without re-deriving it.
func raw_prompt() -> PackedByteArray:
	return _prompt_raw


func prompt_is_retry() -> bool:
	return _prompt_is_retry


## Submit response bytes that this controller did not encode, for the seat that
## owns the current prompt. The controller still owns the prompt id and the
## submission, so the seat surface stays the only way into the engine.
func submit_raw(seat: int, response: PackedByteArray) -> Dictionary:
	if response.is_empty():
		return _choice_failure("A raw answer needs at least one byte.")
	if not SeatRouter.is_valid_seat(seat):
		return _choice_failure("Seat must be 0 or 1.")
	if _message_owner_seat >= 0 and seat != _message_owner_seat:
		return _choice_failure("The prompt belongs to seat %d, not seat %d." % [_message_owner_seat, seat])
	return _submit_response(response, {}, "raw:%d" % seat, seat)


func is_awaiting_choice() -> bool:
	return state == STATE_AWAITING_CHOICE

func option_ids(viewer_seat: Variant = SeatRouter.HUMAN_SEAT) -> Array[String]:
	var ids: Array[String] = []
	if not SeatRouter.is_valid_seat(viewer_seat) or int(_prompt.get("player", -1)) != viewer_seat:
		return ids
	for option in _options:
		ids.append(str(option.get("id", "")))
	return ids

func choose(option_id: String) -> Dictionary:
	return choose_for_seat(SeatRouter.HUMAN_SEAT, option_id)

func choose_for_seat(seat: Variant, option_id: String) -> Dictionary:
	if not SeatRouter.is_valid_seat(seat):
		return _choice_failure("The requesting seat is invalid.")
	if int(_prompt.get("player", -1)) != seat:
		return _choice_failure("The requesting seat does not own the active engine prompt.")
	if state != STATE_AWAITING_CHOICE:
		return _choice_failure("No prompt is awaiting a choice.")
	if not _option_index.has(option_id):
		return _choice_failure("That option is not offered by the current prompt.")
	var option: Dictionary = _option_index[option_id]
	var prompt_kind := str(_prompt.get("kind", ""))
	if prompt_kind == "select_card" and bool(_prompt.get("multi", false)):
		if str(option.get("kind", "")) == "card":
			return _toggle_selection(int(option["index"]))
		if str(option.get("kind", "")) == "submit":
			return _submit_selection(int(seat))
	var encoded: Dictionary
	if prompt_kind == "idle":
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
	return _submit_response(encoded.get("response", PackedByteArray()), option, option_id, int(seat))

func _submit_response(response: PackedByteArray, option: Dictionary, option_id: String, seat: int) -> Dictionary:
	if _duel == null or not _duel.has_method("seat_answer"):
		state = STATE_UNAVAILABLE
		message = "The OCG duel extension is no longer available."
		return _choice_failure("The OCG duel extension is no longer available.")
	if _prompt_id == 0:
		return _choice_failure("There is no prompt id to answer.")
	var answered: Dictionary = _session.answer(_duel, seat, _prompt_id, response)
	if not bool(answered.get("ok", false)):
		state = STATE_ERROR
		message = "The seat host refused the answer: %s" % str(answered.get("error", "unknown"))
		return _choice_failure(str(answered.get("error", "the seat host refused the answer")))
	_prompt_id = 0
	_message_owner_seat = seat
	# Never return the private engine option dictionary to a caller.
	var submitted: Dictionary = _viewer_safe_option(option, seat)
	_reset_prompt()
	state = STATE_READY
	message = "Choice submitted: %s. Poll for the engine's next message." % option_id
	return {"ok": true, "option": submitted, "response": response, "error": ""}

func _refresh_select_card_options() -> void:
	_options.clear()
	_option_index.clear()
	var cards: Array = _prompt.get("cards", [])
	for card_index in range(cards.size()):
		_add_select_card_option(card_index, cards[card_index])
	var minimum := int(_prompt.get("min", 1))
	var maximum := int(_prompt.get("max", 1))
	if _selection.size() >= minimum and _selection.size() <= maximum:
		_add_submit_selection_option()
	if bool(_prompt.get("cancelable", false)):
		_add_cancel_option()

func _add_submit_selection_option() -> void:
	var option := {"id": "select_card:submit", "kind": "submit", "action_type": -1, "index": -1, "entry": {}}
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
	return {"ok": true, "toggled": true, "submitted": false, "selected": _selection.duplicate(), "option": {}, "response": PackedByteArray(), "error": ""}

func _submit_selection(seat: int) -> Dictionary:
	var minimum := int(_prompt.get("min", 1))
	var maximum := int(_prompt.get("max", 1))
	if _selection.size() < minimum or _selection.size() > maximum:
		return _choice_failure("The selection holds %d cards, outside the %d to %d the engine asked for." % [_selection.size(), minimum, maximum])
	var response := PackedByteArray()
	response.resize(8 + 4 * _selection.size())
	response.encode_s32(0, 0)
	response.encode_u32(4, _selection.size())
	for index in range(_selection.size()):
		response.encode_u32(8 + 4 * index, _selection[index])
	var submitted := {"id": "select_card:submit", "kind": "submit", "indices": _selection.duplicate()}
	return _submit_response(response, submitted, "select_card:submit", seat)

func reset() -> void:
	_session.reset()
	_reset_prompt()
	_message_owner_seat = -1
	_events.clear()

func _set_prompt(prompt: Dictionary) -> void:
	_prompt = prompt.duplicate(true)
	_message_owner_seat = int(_prompt.get("player", -1))
	_options.clear()
	_option_index.clear()
	_selection.clear()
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
		if bool(_prompt.get("multi", false)):
			_refresh_select_card_options()
		else:
			var cards: Array = _prompt.get("cards", [])
			for card_index in range(cards.size()):
				_add_select_card_option(card_index, cards[card_index], int(_prompt.get("entry_width", 14)))
			if bool(_prompt.get("cancelable", false)):
				_add_cancel_option()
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

func _add_select_card_option(card_index: int, entry: PackedByteArray, entry_width: int = 14) -> void:
	# The core reads a card selection as an int32 selection type, a uint32
	# count and then the indices; type 0 uses 32-bit indices. A single card is
	# therefore type 0, count 1, index card_index.
	var response := PackedByteArray()
	response.resize(12)
	response.encode_s32(0, 0)
	response.encode_u32(4, 1)
	response.encode_u32(8, card_index)
	var option := {
		"id": "select_card:%d" % card_index,
		"kind": "card",
		"action_type": -1,
		"index": card_index,
		# The prompt owner may see eligible candidate identities, but never
		# their deck sequence. Hidden opponent candidates remain redacted.
		"entry": _select_card_view_entry(_decode_entry(entry, entry_width), int(_prompt.get("player", -1))),
		"selected": _selection.has(card_index),
		"response_bytes": response,
	}
	_options.append(option)
	_option_index[str(option["id"])] = option

func _select_card_view_entry(entry: Dictionary, viewer_seat: int) -> Dictionary:
	var safe_entry := entry.duplicate(true)
	if _entry_hidden_from_viewer(safe_entry, viewer_seat):
		safe_entry.erase("code")
	# Candidate order is private deck information; response indices remain
	# internal and are retained only in the controller's private option.
	safe_entry.erase("sequence")
	return safe_entry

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
		20:
			return _decode_select_tribute(body)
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
	var entries: Array[PackedByteArray] = []
	for index in range(count):
		var start := 14 + index * 14
		entries.append(body.slice(start, start + 14))
	return {
		"player": int(body[0]),
		"kind": "select_card",
		"cancelable": int(body[1]) != 0,
		"min": body.decode_u32(2),
		"max": body.decode_u32(6),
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

func _decode_select_tribute(body: PackedByteArray) -> Dictionary:
	# MSG_SELECT_TRIBUTE, playerop.cpp field::process(SelectTribute): playerid,
	# cancelable, min, max, count, then count entries of a card code, controller,
	# location, sequence and release parameter (4 + 1 + 1 + 4 + 1 = 11 bytes).
	# It is answered like a card selection: an int32 selection type, a uint32
	# count and the chosen indices (playerop.cpp parse_response_cards).
	if body.size() < 14 or int(body[0]) > 1:
		return {}
	var count := body.decode_u32(10)
	if count == 0 or count > 4096:
		return {}
	if 14 + count * 11 != body.size():
		return {}
	var entries: Array[PackedByteArray] = []
	for index in range(count):
		var start := 14 + index * 11
		entries.append(body.slice(start, start + 11))
	return {
		"player": int(body[0]),
		"kind": "select_card",
		"tribute": true,
		"entry_width": 11,
		"cancelable": int(body[1]) != 0,
		"min": body.decode_u32(2),
		"max": body.decode_u32(6),
		"cards": entries,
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
	_prompt_raw = PackedByteArray()
	_options.clear()
	_option_index.clear()
	_selection.clear()

func _choice_failure(reason: String) -> Dictionary:
	return {"ok": false, "option": {}, "response": PackedByteArray(), "error": reason}
