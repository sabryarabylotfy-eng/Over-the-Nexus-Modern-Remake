extends RefCounted
## Seat-aware interaction lifecycle on top of OCGDuelSession.
## Every read and answer is bound to one fixed seat and a native prompt_id.
## Only verified prompt layouts become choices; unsupported data fails closed.

const Session = preload("res://scripts/ocg_duel_session.gd")
const Status = preload("res://scripts/ocg_duel_status.gd")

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
const VERIFIED_EXTRA_PROMPT_TYPES := [
	12, 13, 14, 15, 16, 18, 19, 20, 24, 26,
	21, 22, 23, 25, 132, 140, 141, 142, 143,
]

## Message types the pinned core waits on a response for, which this controller
## decodes but cannot answer. 142 (MSG_ANNOUNCE_CARD) asks the player to name a
## card: playerop.cpp:1078 writes the constraint program and playerop.cpp:980
## is_declarable() accepts only a card code that satisfies it against the core's
## own card database. That database is not in this project and the evaluator is
## not ported, so the prompt is named and refused rather than guessed at.
const UNANSWERABLE_PROMPT_TYPES := [142]

## Message types with no writer in the pinned core, so no layout can be
## established for them. 8 (MSG_REQUEST_DECK) is defined in
## ocgapi_constants.h:214 and emitted nowhere in that revision: decks are added
## before the duel starts through OCG_DuelNewCard (ocgapi.cpp:62), which the
## bridge calls as ocg_duel_add_deck. A type 8 frame is not a core prompt.
const UNVERIFIED_PROMPT_TYPES := [8]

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

## Race and attribute bits from the pinned ocgapi_constants.h. RACE_YOKAI is
## 0x4000000000000000 in that revision, so a race mask is read and written 64
## bits wide; an attribute mask is 32.
const RACE_NAMES := {
	0x1: "warrior", 0x2: "spellcaster", 0x4: "fairy", 0x8: "fiend",
	0x10: "zombie", 0x20: "machine", 0x40: "aqua", 0x80: "pyro",
	0x100: "rock", 0x200: "winged_beast", 0x400: "plant", 0x800: "insect",
	0x1000: "thunder", 0x2000: "dragon", 0x4000: "beast",
	0x8000: "beast_warrior", 0x10000: "dinosaur", 0x20000: "fish",
	0x40000: "sea_serpent", 0x80000: "reptile", 0x100000: "psychic",
	0x200000: "divine", 0x400000: "creator_god", 0x800000: "wyrm",
	0x1000000: "cyberse", 0x2000000: "illusion", 0x4000000: "cyborg",
	0x8000000: "magical_knight", 0x10000000: "high_dragon",
	0x20000000: "omega_psychic", 0x40000000: "celestial_warrior",
	0x80000000: "galaxy", 0x4000000000000000: "yokai",
}
const ATTRIBUTE_NAMES := {
	0x1: "earth", 0x2: "water", 0x4: "fire", 0x8: "wind",
	0x10: "light", 0x20: "dark", 0x40: "divine",
}
## MSG_ROCK_PAPER_SCISSORS hands. The core writes no names for them: its toss at
## playerop.cpp:1167 is decided by 1 beating 2, 2 beating 3 and 3 beating 1,
## which is the standard cycle only as 1 = rock, 2 = scissors, 3 = paper.
const RPS_HANDS := {1: "rock", 2: "scissors", 3: "paper"}
## Entry widths read off the pinned writers: SORT_CHAIN/SORT_CARD write code u32,
## controller u8, location u32 and sequence u32 (playerop.cpp:895, 13 bytes),
## SELECT_COUNTER writes code u32, controller u8, location u8, sequence u8 and
## the counter amount u16 (playerop.cpp:749, 9 bytes), and SELECT_SUM writes
## code u32, loc_info (10 bytes) and the sum parameter u32 (playerop.cpp:812,
## 18 bytes).
const SORT_ENTRY_WIDTH := 13
const COUNTER_ENTRY_WIDTH := 9
const SUM_ENTRY_WIDTH := 18

var state := STATE_UNAVAILABLE
var message := ""

var _session = Session.new()
var _status = Status.new()
var _duel: Object = null
var _seat := 0
var _prompt_id := 0
var _is_retry := false
var _select_card_rng := RandomNumberGenerator.new()
var _prompt: Dictionary = {}
var _options: Array[Dictionary] = []
var _option_index: Dictionary = {}
var _events: Array = []
## Every message type this seat has actually received, counted at read time.
## Read-time counts are the only ones that separate families sharing a decoder.
var message_type_counts: Dictionary = {}
var _selection: Array[int] = []
## The order the player has built for a SORT_CHAIN/SORT_CARD prompt, as
## candidate indexes in the order they should end up in.
var _sort_order: Array[int] = []
## Counters placed on each SELECT_COUNTER candidate, in candidate order.
var _counter_allocation: Array[int] = []
## Bits chosen so far for an ANNOUNCE_RACE or ANNOUNCE_ATTRIB prompt.
var _announce_selection: Array[int] = []
## Every answer this seat submitted, in order, as "prompt_id:hex". The
## determinism test compares these across two runs of one seed; the field never
## reads it, and nothing here depends on it.
var response_log: Array[String] = []

## A duel has one public status, shared by both seats: the native seat view
## delivers each public notification once, to whichever seat asked for the
## pumped batch, so two private readers would each see half the duel. Pass the
## same status object to both seats.
func attach(duel: Object, seat: int, shared_status: Variant = null) -> bool:
	_duel = null
	_seat = seat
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
	if shared_status != null and shared_status.has_method("apply"):
		_status = shared_status
	else:
		_status = Status.new()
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
	if state != STATE_READY:
		return ui_state()

	var result: Dictionary = _session.poll_seat(_duel, _seat)
	if not bool(result.get("ok", false)):
		_reset_prompt()
		state = STATE_ERROR
		var detail := str(result.get("error", "unknown error"))
		# The audience layer names the frame it refused. Without it a refusal is
		# a number, and the frame that caused it cannot be told from the seat view.
		var refused_type := int(result.get("refused_type", 0))
		if refused_type != 0:
			detail += " (refused frame type %d)" % refused_type
		message = "The seat session rejected the view: %s" % detail
		return ui_state()
	if int(result.get("seat", -1)) != _seat:
		_reset_prompt()
		state = STATE_ERROR
		message = "The session returned a view for a different seat than the controller requested."
		return ui_state()

	var batch_prompt_id := int(result.get("prompt_id", 0))
	var batch_is_retry := bool(result.get("is_retry", false))
	_events = result.get("events", [])
	if _events.is_empty():
		if batch_prompt_id != 0:
			_reset_prompt()
			state = STATE_ERROR
			message = "The native host supplied prompt_id %d without a decodable prompt frame." % batch_prompt_id
		return ui_state()

	var prompt_seen := false
	for event in _events:
		var message_type: int = int(event.get("type", -1))
		# Count every message type where it is read, not where it is decoded: several
		# families share one decoder, so a per-decoder count cannot tell them apart.
		message_type_counts[message_type] = int(message_type_counts.get(message_type, 0)) + 1
		var body_value: Variant = event.get("body", PackedByteArray())
		var body: PackedByteArray = PackedByteArray()
		if typeof(body_value) == TYPE_PACKED_BYTE_ARRAY:
			body = body_value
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

		# Public notifications feed the LP/turn/phase/result view. A frame this
		# reader claims to understand and cannot parse is a fault, not noise.
		if not _status.apply(message_type, body):
			_reset_prompt()
			state = STATE_ERROR
			message = "Seat %d received a malformed public notification: %s" % [_seat, _status.last_error]
			return ui_state()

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
			if prompt_seen:
				_reset_prompt()
				state = STATE_ERROR
				message = "Multiple actionable prompts reached seat %d in one view." % _seat
				return ui_state()
			if not _accept_prompt(decoded, batch_prompt_id, batch_is_retry):
				return ui_state()
			if not _validate_decoded_prompt(decoded):
				return ui_state()
			prompt_seen = true
			continue

		if message_type == MSG_WIN:
			if prompt_seen:
				_reset_prompt()
				state = STATE_ERROR
				message = "A win notification arrived beside an outstanding prompt."
				return ui_state()
			_reset_prompt()
			state = STATE_ENDED
			message = "The duel has ended: %s." % _status.result_line(_seat).to_lower()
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

	if prompt_seen and _options.is_empty():
		_reset_prompt()
		state = STATE_UNSUPPORTED
		message = "The engine requested a choice, but this controller found no legal UI action for the prompt."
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

## Per-family satisfiability, checked once the prompt is accepted and before
## any option is offered. Each refusal names its own reason: a prompt whose
## numbers cannot be satisfied would otherwise either offer an answer the engine
## rejects or offer nothing at all, and both look the same to a player.
func _validate_decoded_prompt(prompt: Dictionary) -> bool:
	var kind := str(prompt.get("kind", ""))
	if kind == "announce_card":
		# playerop.cpp:1078 writes a constraint program, not a list of cards.
		# A valid answer is a card code that passes is_declarable()
		# (playerop.cpp:980) against the core's own card database, which this
		# project does not have at runtime. Naming the prompt and refusing it is
		# the only honest option; a plausible code would be silently retried.
		_options.clear()
		_option_index.clear()
		state = STATE_UNSUPPORTED
		message = "Seat %d was asked to declare a card name (%d constraint opcode(s)). A valid answer is a card code that satisfies the core's declarability program over its own card database, which this controller cannot evaluate, so no response was submitted." % [_seat, (prompt.get("opcodes", []) as Array).size()]
		return false
	if kind == "select_card":
		var select_minimum := int(prompt.get("min", 0))
		var select_maximum := int(prompt.get("max", 0))
		var select_candidates: Array = prompt.get("cards", [])
		if select_maximum < 1 or select_minimum > select_maximum or select_minimum > select_candidates.size():
			_options.clear()
			_option_index.clear()
			state = STATE_UNSUPPORTED
			message = "The engine sent an unsatisfiable card-selection range (%d to %d) for %d candidates." % [select_minimum, select_maximum, select_candidates.size()]
			return false
	if kind == "select_tribute":
		# min is the total release value the summon needs, not a card count.
		var tribute_minimum := int(prompt.get("min", 0))
		var tribute_maximum := int(prompt.get("max", 0))
		var tribute_candidates: Array = prompt.get("cards", [])
		if tribute_maximum < 1 or tribute_minimum < 0 or tribute_candidates.is_empty():
			_options.clear()
			_option_index.clear()
			state = STATE_UNSUPPORTED
			message = "The engine sent an unsatisfiable tribute range (%d release for at most %d card(s)) for %d candidates." % [tribute_minimum, tribute_maximum, tribute_candidates.size()]
			return false
	if kind == "place" and int(prompt.get("count", 0)) != 1:
		_options.clear()
		_option_index.clear()
		state = STATE_UNSUPPORTED
		message = "The engine requested %d placements; this controller supports one placement only." % int(prompt.get("count", 0))
		return false
	if kind == "sort":
		if (prompt.get("entries", []) as Array).is_empty():
			_options.clear()
			_option_index.clear()
			state = STATE_UNSUPPORTED
			message = "The engine asked for an order but listed no cards to order."
			return false
	if kind == "select_counter":
		# The core requires the placed counters to sum to exactly count and no
		# card to exceed what it holds (playerop.cpp:769-782). A seat view can
		# hide an opponent card's amount, so the visible total is the ceiling.
		var counter_needed := int(prompt.get("count", 0))
		var counter_capacity := _counter_capacity_total(prompt)
		if counter_needed < 1 or counter_capacity < counter_needed:
			_options.clear()
			_option_index.clear()
			state = STATE_UNSUPPORTED
			message = "The engine asked for %d counter(s) but the cards it showed this seat hold %d." % [counter_needed, counter_capacity]
			return false
	if kind == "select_sum":
		var sum_minimum := int(prompt.get("min", 0))
		var sum_maximum := int(prompt.get("max", 0))
		if int(prompt.get("mode", 0)) == 0 and (sum_maximum < 1 or sum_minimum > sum_maximum):
			_options.clear()
			_option_index.clear()
			state = STATE_UNSUPPORTED
			message = "The engine sent an unsatisfiable card-sum range (%d to %d cards)." % [sum_minimum, sum_maximum]
			return false
	if kind == "announce_race" or kind == "announce_attrib":
		var announced := int(prompt.get("count", 0))
		var offered := _popcount(int(prompt.get("available", 0)))
		if announced < 1 or offered < announced:
			_options.clear()
			_option_index.clear()
			state = STATE_UNSUPPORTED
			message = "The engine asked for %d declaration(s) out of %d the mask offers." % [announced, offered]
			return false
	if kind == "announce_number":
		if (prompt.get("values", []) as Array).is_empty():
			_options.clear()
			_option_index.clear()
			state = STATE_UNSUPPORTED
			message = "The engine asked for a number but offered none."
			return false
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
		"status": _status.to_ui(),
	}

func _visible_entry(value: Variant) -> Dictionary:
	if not value is Dictionary:
		return {}
	var safe: Dictionary = {}
	if value.has("code"):
		safe["code"] = int(value["code"])
	if value.has("direct_attackable"):
		safe["direct_attackable"] = int(value["direct_attackable"])
	if value.has("release"):
		safe["release"] = int(value["release"])
	if value.has("counter"):
		safe["counter"] = int(value["counter"])
	if value.has("sum_param"):
		safe["sum_param"] = int(value["sum_param"])
	if value.has("label"):
		safe["label"] = str(value["label"])
	if value.has("value"):
		safe["value"] = int(value["value"])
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
	for key in ["min", "max", "cancelable", "multi", "forced", "spe_count", "count", "mask", "description", "to_battle", "to_end", "can_shuffle", "to_main2", "sort_kind", "countertype", "acc", "mode", "disables", "available"]:
		if _prompt.has(key):
			var value: Variant = _prompt[key]
			visible[key] = value.duplicate(true) if value is Dictionary or value is Array else value
	if _prompt.has("select"):
		visible["select"] = _visible_codes(_prompt["select"])
		visible["unselect"] = _visible_codes(_prompt.get("unselect", []))
	if _prompt.has("entries"):
		visible["entries"] = _visible_codes(_prompt["entries"])
	if _prompt.has("must"):
		visible["must"] = _visible_sum_entries(_prompt["must"])
	if _prompt.has("values"):
		visible["values"] = (_prompt["values"] as Array).duplicate()
	if _prompt.has("cards"):
		var visible_cards: Array[Dictionary] = []
		for candidate in _prompt.cards:
			if candidate is Dictionary and candidate.get("entry", null) is PackedByteArray:
				var raw_entry: PackedByteArray = candidate["entry"]
				if raw_entry.size() == 14:
					# Candidate identities are authorized to the selecting seat;
					# source ordering, sequence and position are not UI data.
					visible_cards.append({"code": raw_entry.decode_u32(0)})
				elif raw_entry.size() == 11:
					# A tribute candidate also carries the release value the
					# summon is counting, which the choice depends on.
					visible_cards.append({"code": raw_entry.decode_u32(0), "release": int(raw_entry[10])})
				elif raw_entry.size() == COUNTER_ENTRY_WIDTH:
					# A counter candidate carries how many of that counter it
					# already holds, which is what caps the placement.
					visible_cards.append({"code": raw_entry.decode_u32(0), "counter": int(raw_entry.decode_u16(7))})
				elif raw_entry.size() == SUM_ENTRY_WIDTH:
					# A sum candidate carries the parameter the engine totals.
					visible_cards.append({"code": raw_entry.decode_u32(0), "sum_param": raw_entry.decode_s32(14)})
		visible["cards"] = visible_cards
	return visible

func is_awaiting_choice() -> bool:
	return state == STATE_AWAITING_CHOICE

func option_ids() -> Array[String]:
	var ids: Array[String] = []
	for option in _options:
		ids.append(str(option.get("id", "")))
	return ids

func current_prompt_id() -> int:
	return _prompt_id

## LP, turn, phase and result, as the engine last reported them.
func status_view() -> Dictionary:
	return _status.to_ui()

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
	if prompt_kind == "select_card":
		# Submit uses the count-prefixed SELECT_CARD format even for an empty
		# optional single-card choice (min=0, max=1). Only multi-card card
		# entries are toggles; a single-card entry keeps its 12-byte response.
		if bool(_prompt.get("multi", false)) and str(option.get("kind", "")) == "card":
			return _toggle_selection(int(option["index"]))
		if str(option.get("kind", "")) == "submit":
			return _submit_selection()
	if prompt_kind == "select_tribute":
		# Every tribute is a toggle and the submit carries the whole set: the
		# engine reads one response per prompt, and the release total is only
		# known once the cards have been picked.
		if str(option.get("kind", "")) == "card":
			return _toggle_selection(int(option["index"]))
		if str(option.get("kind", "")) == "submit":
			return _submit_tribute_selection()
	if prompt_kind == "sort":
		if str(option.get("kind", "")) == "next":
			return _advance_sort_order(int(option["index"]))
		if str(option.get("kind", "")) == "submit":
			return _submit_sort_order()
	if prompt_kind == "select_counter":
		if str(option.get("kind", "")) == "add":
			return _add_counter(int(option["index"]))
		if str(option.get("kind", "")) == "submit":
			return _submit_counters()
	if prompt_kind == "select_sum":
		if str(option.get("kind", "")) == "card":
			return _toggle_sum_card(int(option["index"]))
		if str(option.get("kind", "")) == "submit":
			return _submit_sum_selection()
	if (prompt_kind == "announce_race" or prompt_kind == "announce_attrib") and not option.has("response_bytes"):
		return _toggle_announce(int(option.get("index", 0)))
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
	return _submit_response(encoded.get("response", PackedByteArray()), option, option_id)

func _submit_response(response: PackedByteArray, option: Dictionary, option_id: String) -> Dictionary:
	if _duel == null or not _duel.has_method("seat_answer"):
		state = STATE_UNAVAILABLE
		message = "The seat-capable OCG duel is no longer available."
		return _choice_failure(message)
	var used_prompt_id := _prompt_id
	response_log.append("%d:%s" % [used_prompt_id, response.hex_encode()])
	var result: Dictionary = _session.answer(_duel, _seat, used_prompt_id, response)
	if not bool(result.get("ok", false)):
		var reason := str(result.get("error", "the native seat host refused the answer"))
		_reset_prompt()
		state = STATE_ERROR
		message = "The seat host refused seat %d prompt %d: %s" % [_seat, used_prompt_id, reason]
		return _choice_failure(message)
	var submitted := _visible_option(option)
	_reset_prompt()
	state = STATE_READY
	message = "Response dispatched for seat %d prompt %d. Poll to observe the engine's next state." % [_seat, used_prompt_id]
	return {
		"ok": true,
		"option": submitted,
		"seat": _seat,
		"prompt_id": used_prompt_id,
		"error": "",
	}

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
	# The response index stays private. The UI sees only the randomized order,
	# and two options carrying one code answer with the same canonical instance.
	var response := PackedByteArray()
	response.resize(12)
	response.encode_s32(0, 0)
	response.encode_u32(4, 1)
	response.encode_u32(8, _canonical_response_index(int(entry.decode_u32(0))))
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

func _add_submit_selection_option(prefix: String = "select_card") -> void:
	var option := {
		"id": "%s:submit" % prefix,
		"kind": "submit",
		"action_type": -1,
		"index": -1,
		"entry": {},
	}
	_options.append(option)
	_option_index[str(option["id"])] = option

## The visible half of a sum prompt's mandatory list: identity and parameter,
## no locations. Mandatory cards are already counted by the engine and are not
## answerable, so they are shown for context only.
func _visible_sum_entries(entries: Variant) -> Array[Dictionary]:
	var visible: Array[Dictionary] = []
	if typeof(entries) != TYPE_ARRAY:
		return visible
	for entry in entries:
		if entry is PackedByteArray and (entry as PackedByteArray).size() == SUM_ENTRY_WIDTH:
			visible.append({"code": (entry as PackedByteArray).decode_u32(0), "sum_param": (entry as PackedByteArray).decode_s32(14)})
	return visible

## The visible half of a card list: identity only. Source ordering, sequence and
## position stay out of the UI, as they do for a card selection.
func _visible_codes(entries: Variant) -> Array[Dictionary]:
	var codes: Array[Dictionary] = []
	if typeof(entries) != TYPE_ARRAY:
		return codes
	for entry in entries:
		if entry is PackedByteArray and entry.size() == 14:
			codes.append({"code": entry.decode_u32(0)})
	return codes

func _refresh_select_unselect_options() -> void:
	_options.clear()
	_option_index.clear()
	var select_cards: Array = _prompt.get("select", [])
	var unselect_cards: Array = _prompt.get("unselect", [])
	for index in range(select_cards.size()):
		_add_select_unselect_option(index, select_cards[index], "card", index, "select_unselect:card:%d" % index)
	for index in range(unselect_cards.size()):
		_add_select_unselect_option(index, unselect_cards[index], "unselect", select_cards.size() + index, "select_unselect:unselect:%d" % index)
	if bool(_prompt.get("finishable", false)):
		_add_unselect_finish_option("finish")
	if bool(_prompt.get("cancelable", false)):
		_add_unselect_finish_option("cancel")

func _add_select_unselect_option(display_index: int, entry: Variant, kind_name: String, combined_index: int, id: String) -> void:
	if not entry is PackedByteArray or entry.size() != 14:
		return
	# The core reads two int32s back: a selector of 1 and the index into the
	# combined list, select cards first and then unselect cards.
	var response := PackedByteArray()
	response.resize(8)
	response.encode_s32(0, 1)
	response.encode_s32(4, combined_index)
	var option := {
		"id": id,
		"kind": kind_name,
		"action_type": -1,
		"index": display_index,
		"entry": {"code": entry.decode_u32(0)},
		"response_bytes": response,
	}
	_options.append(option)
	_option_index[id] = option

func _add_unselect_finish_option(kind_name: String) -> void:
	# -1 in the first int32 ends the selection: the core accepts it when the
	# prompt is finishable or cancelable.
	var response := PackedByteArray()
	response.resize(8)
	response.encode_s32(0, -1)
	response.encode_s32(4, 0)
	var option := {
		"id": "select_unselect:%s" % kind_name,
		"kind": kind_name,
		"action_type": -1,
		"index": -1,
		"entry": {},
		"response_bytes": response,
	}
	_options.append(option)
	_option_index[str(option["id"])] = option

func _refresh_select_tribute_options() -> void:
	_options.clear()
	_option_index.clear()
	var cards: Array = _prompt.get("cards", [])
	for display_index in range(cards.size()):
		_add_select_tribute_option(display_index, cards[display_index])
	# The engine counts release value, not cards: one tribute of two releases
	# can satisfy a min of 2 on its own.
	var needed := int(_prompt.get("min", 1))
	var maximum := int(_prompt.get("max", 1))
	if _tribute_release_total() >= needed and _selection.size() <= maximum:
		_add_submit_selection_option("select_tribute")
	if bool(_prompt.get("cancelable", false)) or needed == 0:
		_add_cancel_option()

func _tribute_release_total() -> int:
	var cards: Array = _prompt.get("cards", [])
	var total := 0
	for display_index in _selection:
		if display_index < 0 or display_index >= cards.size():
			continue
		var candidate: Variant = cards[display_index]
		if candidate is Dictionary and candidate.get("entry", null) is PackedByteArray:
			var entry: PackedByteArray = candidate["entry"]
			if entry.size() == 11:
				total += int(entry[10])
	return total

func _add_select_tribute_option(display_index: int, candidate: Variant) -> void:
	if not candidate is Dictionary:
		return
	var entry: Variant = candidate.get("entry", null)
	var response_index := int(candidate.get("response_index", -1))
	if not entry is PackedByteArray or entry.size() != 11 or response_index < 0:
		return
	var response := PackedByteArray()
	response.resize(12)
	response.encode_s32(0, 0)
	response.encode_u32(4, 1)
	response.encode_u32(8, response_index)
	var option := {
		"id": "select_tribute:%d" % display_index,
		"kind": "card",
		"action_type": -1,
		"index": display_index,
		"response_index": response_index,
		"entry": {"code": entry.decode_u32(0), "release": int(entry[10])},
		"selected": _selection.has(display_index),
		"response_bytes": response,
	}
	_options.append(option)
	_option_index[str(option["id"])] = option

func _submit_tribute_selection() -> Dictionary:
	var needed := int(_prompt.get("min", 1))
	var maximum := int(_prompt.get("max", 1))
	var released := _tribute_release_total()
	if released < needed or _selection.size() > maximum:
		return _choice_failure("The tributes are worth %d release of the %d the engine asked for, in %d card(s) of at most %d." % [released, needed, _selection.size(), maximum])
	var built := _build_selection_response()
	if not bool(built.get("ok", false)):
		return _choice_failure(str(built.get("error", "the tribute response could not be built")))
	var submitted := {"id": "select_tribute:submit", "kind": "submit", "indices": _selection.duplicate()}
	return _submit_response(built.get("response", PackedByteArray()), submitted, "select_tribute:submit")

## The count-prefixed response both card selections submit: an int32 zero, the
## number of chosen cards, then one response index per chosen card.
## The engine's candidate order is private: the UI is shown a shuffled list.
## Two candidates carrying the same code are the same card to the player, so a
## choice among them is resolved to the lowest engine index carrying that code,
## and for a multi-card selection the k-th pick of one code to the k-th lowest.
## This lives in the controller rather than in a policy on purpose: the policy
## never sees an index, so the shuffle can stay random - and therefore
## non-invertible - while one seed still plays one duel.
func _canonical_response_indices(cards: Array) -> Dictionary:
	var by_code: Dictionary = {}
	for candidate in cards:
		if not candidate is Dictionary:
			continue
		var entry: Variant = candidate.get("entry", null)
		var response_index := int(candidate.get("response_index", -1))
		if not entry is PackedByteArray or entry.size() < 4 or response_index < 0:
			continue
		var code := int(entry.decode_u32(0))
		if not by_code.has(code):
			by_code[code] = []
		(by_code[code] as Array).append(response_index)
	for code in by_code.keys():
		(by_code[code] as Array).sort()
	return by_code

func _canonical_response_index(code: int) -> int:
	var instances: Array = _canonical_response_indices(_prompt.get("cards", [])).get(code, [])
	return int(instances[0]) if not instances.is_empty() else -1

func _build_selection_response() -> Dictionary:
	var response := PackedByteArray()
	response.resize(8 + 4 * _selection.size())
	response.encode_s32(0, 0)
	response.encode_u32(4, _selection.size())
	var cards: Array = _prompt.get("cards", [])
	var canonical := _canonical_response_indices(cards)
	var used: Dictionary = {}
	for selected_index in range(_selection.size()):
		var display_index := _selection[selected_index]
		if display_index < 0 or display_index >= cards.size():
			return _choice_failure("The selected display item no longer maps to a current candidate.")
		var candidate: Variant = cards[display_index]
		if not candidate is Dictionary:
			return _choice_failure("The selected candidate has no valid private response mapping.")
		var entry: Variant = candidate.get("entry", null)
		if not entry is PackedByteArray or entry.size() < 4:
			return _choice_failure("The selected candidate has no valid private response mapping.")
		var code := int(entry.decode_u32(0))
		var instances: Array = canonical.get(code, [])
		var taken := int(used.get(code, 0))
		if taken >= instances.size():
			return _choice_failure("The selected candidate has no valid private response mapping.")
		response.encode_u32(8 + 4 * selected_index, int(instances[taken]))
		used[code] = taken + 1
	return {"ok": true, "response": response, "packed_value": 0, "error": ""}

func _toggle_selection(card_index: int) -> Dictionary:
	var existing := _selection.find(card_index)
	if existing == -1:
		if _selection.size() >= int(_prompt.get("max", 1)):
			return _choice_failure("That many cards is already the maximum this prompt accepts.")
		_selection.append(card_index)
	else:
		_selection.remove_at(existing)
	# A tribute prompt is rebuilt by its own rules: its entries are 11 bytes and
	# its minimum counts release value, so the card-selection rebuild would drop
	# every option and never offer a submit.
	if str(_prompt.get("kind", "")) == "select_tribute":
		_refresh_select_tribute_options()
	else:
		_refresh_select_card_options()
	message = "Selected %d card(s) of the %d to %d the engine asked for. Submit when the selection is complete." % [_selection.size(), int(_prompt.get("min", 1)), int(_prompt.get("max", 1))]
	return {
		"ok": true,
		"toggled": true,
		"submitted": false,
		"seat": _seat,
		"prompt_id": _prompt_id,
		"selected": _selection.duplicate(),
		"option": {},
		"error": "",
	}

func _submit_selection() -> Dictionary:
	var minimum := int(_prompt.get("min", 1))
	var maximum := int(_prompt.get("max", 1))
	if _selection.size() < minimum or _selection.size() > maximum:
		return _choice_failure("The selection holds %d cards, outside the %d to %d the engine asked for." % [_selection.size(), minimum, maximum])
	var built := _build_selection_response()
	if not bool(built.get("ok", false)):
		return _choice_failure(str(built.get("error", "the selection response could not be built")))
	var submitted := {"id": "select_card:submit", "kind": "submit", "indices": _selection.duplicate()}
	return _submit_response(built.get("response", PackedByteArray()), submitted, "select_card:submit")

func reset() -> void:
	_session.reset()
	_reset_prompt()
	_events.clear()
	state = STATE_READY if _duel != null else STATE_UNAVAILABLE
	message = "Controller state reset."

func _set_prompt(prompt: Dictionary) -> void:
	_prompt = prompt.duplicate(true)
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
	elif str(_prompt.get("kind", "")) == "select_tribute":
		_refresh_select_tribute_options()
	elif str(_prompt.get("kind", "")) == "select_unselect":
		_refresh_select_unselect_options()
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
	elif str(_prompt.get("kind", "")) == "sort":
		_sort_order.clear()
		_refresh_sort_options()
	elif str(_prompt.get("kind", "")) == "select_counter":
		_counter_allocation.clear()
		for _i in range((_prompt.get("cards", []) as Array).size()):
			_counter_allocation.append(0)
		_refresh_select_counter_options()
	elif str(_prompt.get("kind", "")) == "select_sum":
		_refresh_select_sum_options()
	elif str(_prompt.get("kind", "")) == "announce_race" or str(_prompt.get("kind", "")) == "announce_attrib":
		_announce_selection.clear()
		_refresh_announce_options(str(_prompt.get("kind", "")), int(_prompt.get("available", 0)))
	elif str(_prompt.get("kind", "")) == "announce_number":
		_refresh_announce_number_options()
	elif str(_prompt.get("kind", "")) == "rps":
		_refresh_rps_options()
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
		20:
			return _decode_select_tribute(body)
		26:
			return _decode_select_unselect(body)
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
		24:
			return _decode_select_disfield(body)
		19:
			return _decode_select_position(body)
		21:
			return _decode_sort(body, 21)
		25:
			return _decode_sort(body, 25)
		22:
			return _decode_select_counter(body)
		23:
			return _decode_select_sum(body)
		132:
			return _decode_rps(body)
		140:
			return _decode_announce_race(body)
		141:
			return _decode_announce_attrib(body)
		142:
			return _decode_announce_card(body)
		143:
			return _decode_announce_number(body)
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

func _decode_select_tribute(body: PackedByteArray) -> Dictionary:
	# playerid, cancelable, min, max, count, then count entries of a card code,
	# a loc_info (controller, location, sequence) and the release value the
	# summon counts: 11 bytes per entry. Verified against playerop.cpp
	# field::process(SelectTributeP). min is the total release value needed, not
	# a card count. Unlike a card selection the candidates are face-up field
	# cards sorted by the core rather than a draw order, so the order is kept.
	if body.size() < 14 or int(body[0]) > 1:
		return {}
	var count := body.decode_u32(10)
	if count == 0 or count > 4096:
		return {}
	if 14 + count * 11 != body.size():
		return {}
	var entries: Array[Dictionary] = []
	for response_index in range(count):
		var start := 14 + response_index * 11
		entries.append({"entry": body.slice(start, start + 11), "response_index": response_index})
	return {
		"player": int(body[0]),
		"kind": "select_tribute",
		"cancelable": int(body[1]) != 0,
		"min": body.decode_u32(2),
		"max": body.decode_u32(6),
		"cards": entries,
	}

func _decode_select_unselect(body: PackedByteArray) -> Dictionary:
	# playerid, finishable, cancelable, min, max, then a select list and an
	# unselect list: each is a u32 count followed by count entries of a card code
	# and a loc_info (controller, location, u32 sequence, u32 position), the same
	# 14-byte entry a card selection uses. Verified against playerop.cpp
	# field::process(SelectUnselectCard). This is a refinement of an existing
	# selection rather than a fresh one: the answer names ONE card, either one to
	# add from the select list or one to drop from the unselect list.
	if body.size() < 15 or int(body[0]) > 1:
		return {}
	if int(body[1]) > 1 or int(body[2]) > 1:
		return {}
	var minimum := body.decode_u32(3)
	var maximum := body.decode_u32(7)
	if maximum < 1 or minimum > maximum:
		return {}
	var cursor := 11
	var select_parsed := _read_card_list(body, cursor)
	if not bool(select_parsed.get("ok", false)):
		return {}
	cursor = int(select_parsed["next"])
	var unselect_parsed := _read_card_list(body, cursor)
	if not bool(unselect_parsed.get("ok", false)):
		return {}
	cursor = int(unselect_parsed["next"])
	if cursor != body.size():
		return {}
	var select_cards: Array = select_parsed["items"]
	var unselect_cards: Array = unselect_parsed["items"]
	if select_cards.is_empty() and unselect_cards.is_empty():
		return {}
	return {
		"player": int(body[0]),
		"kind": "select_unselect",
		"finishable": int(body[1]) != 0,
		"cancelable": int(body[2]) != 0,
		"min": minimum,
		"max": maximum,
		"select": select_cards,
		"unselect": unselect_cards,
	}

## A u32 count followed by that many 14-byte card entries.
func _read_card_list(body: PackedByteArray, cursor: int) -> Dictionary:
	if cursor + 4 > body.size():
		return {"ok": false}
	var count := body.decode_u32(cursor)
	cursor += 4
	if count > 4096 or cursor + count * 14 != body.size() and count * 14 > body.size():
		return {"ok": false}
	if cursor + count * 14 > body.size():
		return {"ok": false}
	var items: Array[PackedByteArray] = []
	for index in range(count):
		var start := cursor + index * 14
		items.append(body.slice(start, start + 14))
	return {"ok": true, "items": items, "next": cursor + count * 14}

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

func _decode_sort(body: PackedByteArray, message_type: int) -> Dictionary:
	# playerop.cpp:887 writes one layout for both SORT_CHAIN (21) and SORT_CARD
	# (25): player u8, count u32, then count entries of code u32, controller u8,
	# location u32 and sequence u32. The type decides what is being ordered, not
	# how the frame is shaped.
	if body.size() < 5 or int(body[0]) > 1:
		return {}
	var count := body.decode_u32(1)
	if count == 0 or count > 4096 or 5 + count * SORT_ENTRY_WIDTH != body.size():
		return {}
	var entries: Array[PackedByteArray] = []
	for index in range(count):
		var start := 5 + index * SORT_ENTRY_WIDTH
		entries.append(body.slice(start, start + SORT_ENTRY_WIDTH))
	return {
		"player": int(body[0]),
		"kind": "sort",
		"sort_kind": "chain" if message_type == 21 else "card",
		"entries": entries,
	}

func _decode_select_counter(body: PackedByteArray) -> Dictionary:
	# playerop.cpp:741: player u8, counter type u16, count u16, candidate count
	# u32, then 10-byte entries of code u32, controller u8, location u8,
	# sequence u8 and the amount of that counter the card holds u16.
	if body.size() < 9 or int(body[0]) > 1:
		return {}
	var needed := body.decode_u16(3)
	var candidates := body.decode_u32(5)
	if candidates == 0 or candidates > 4096 or 9 + candidates * COUNTER_ENTRY_WIDTH != body.size():
		return {}
	var entries: Array[Dictionary] = []
	for index in range(candidates):
		var start := 9 + index * COUNTER_ENTRY_WIDTH
		entries.append({"entry": body.slice(start, start + COUNTER_ENTRY_WIDTH), "response_index": index})
	return {
		"player": int(body[0]),
		"kind": "select_counter",
		"countertype": body.decode_u16(1),
		"count": needed,
		"cards": entries,
	}

## A u32 count followed by that many 18-byte sum entries: code u32, loc_info 10
## and the sum parameter u32.
func _read_sum_list(body: PackedByteArray, cursor: int) -> Dictionary:
	if cursor + 4 > body.size():
		return {"ok": false}
	var count := body.decode_u32(cursor)
	cursor += 4
	if count > 4096 or cursor + count * SUM_ENTRY_WIDTH > body.size():
		return {"ok": false}
	var items: Array[PackedByteArray] = []
	for index in range(count):
		var start := cursor + index * SUM_ENTRY_WIDTH
		items.append(body.slice(start, start + SUM_ENTRY_WIDTH))
	return {"ok": true, "items": items, "next": cursor + count * SUM_ENTRY_WIDTH}

func _decode_select_sum(body: PackedByteArray) -> Dictionary:
	# playerop.cpp:796: player u8, a mode byte (0 when max is non-zero, 1 when
	# max is zero), acc u32, min u32, max u32 already raised to min, the mandatory
	# list, then the selectable list. Only the selectable list is answerable.
	if body.size() < 14 or int(body[0]) > 1 or int(body[1]) > 1:
		return {}
	var acc := body.decode_u32(2)
	var minimum := body.decode_u32(6)
	var maximum := body.decode_u32(10)
	var mandatory := _read_sum_list(body, 14)
	if not bool(mandatory.get("ok", false)):
		return {}
	var selectable := _read_sum_list(body, int(mandatory["next"]))
	if not bool(selectable.get("ok", false)):
		return {}
	if int(selectable["next"]) != body.size():
		return {}
	var selectable_entries: Array = selectable["items"]
	if selectable_entries.is_empty():
		return {}
	var cards: Array[Dictionary] = []
	for index in range(selectable_entries.size()):
		cards.append({"entry": selectable_entries[index], "response_index": index})
	return {
		"player": int(body[0]),
		"kind": "select_sum",
		"mode": int(body[1]),
		"acc": acc,
		"min": minimum,
		"max": maximum,
		"must": mandatory["items"],
		"cards": cards,
	}

func _decode_select_disfield(body: PackedByteArray) -> Dictionary:
	# MSG_SELECT_DISFIELD (24) has no writer of its own: playerop.cpp:562 writes
	# it, or MSG_SELECT_PLACE (18), from the same function, and one reader
	# (playerop.cpp:595-620) serves both. So the shape and the answer rules are
	# the placement rules. What differs is what the player is being told: the
	# mask holds the zones already used or disabled (processor.cpp:4572-4580)
	# and the player is choosing zones to switch off as a cost.
	var decoded := _decode_select_place(body)
	if decoded.is_empty():
		return {}
	decoded["disables"] = true
	return decoded

func _decode_rps(body: PackedByteArray) -> Dictionary:
	# playerop.cpp:1134: the body is one byte, the player who must answer.
	if body.size() != 1 or int(body[0]) > 1:
		return {}
	return {"player": int(body[0]), "kind": "rps"}

func _decode_announce_race(body: PackedByteArray) -> Dictionary:
	# playerop.cpp:926: player u8, count u8, available u64.
	if body.size() != 10 or int(body[0]) > 1:
		return {}
	var count := int(body[1])
	if count < 1 or count > 64:
		return {}
	return {
		"player": int(body[0]),
		"kind": "announce_race",
		"count": count,
		"available": body.decode_u64(2),
	}

func _decode_announce_attrib(body: PackedByteArray) -> Dictionary:
	# playerop.cpp:961: player u8, count u8, available u32.
	if body.size() != 6 or int(body[0]) > 1:
		return {}
	var count := int(body[1])
	if count < 1 or count > 32:
		return {}
	return {
		"player": int(body[0]),
		"kind": "announce_attrib",
		"count": count,
		"available": body.decode_u32(2),
	}

func _decode_announce_card(body: PackedByteArray) -> Dictionary:
	# playerop.cpp:1078: player u8, count u8, then count u64 opcodes. Decoded so
	# the engine's question can be named, and refused by
	# _validate_decoded_prompt because a valid answer needs the core's own card
	# database and its declarability program.
	if body.size() < 2 or int(body[0]) > 1:
		return {}
	var count := int(body[1])
	if count == 0 or 2 + count * 8 != body.size():
		return {}
	var opcodes: Array[int] = []
	for index in range(count):
		opcodes.append(body.decode_u64(2 + index * 8))
	return {"player": int(body[0]), "kind": "announce_card", "opcodes": opcodes}

func _decode_announce_number(body: PackedByteArray) -> Dictionary:
	# playerop.cpp:1102: player u8, count u8, then count u64 values. The answer
	# is the int32 index into that list, not the value.
	if body.size() < 2 or int(body[0]) > 1:
		return {}
	var count := int(body[1])
	if count == 0 or 2 + count * 8 != body.size():
		return {}
	var values: Array[int] = []
	for index in range(count):
		values.append(body.decode_u64(2 + index * 8))
	return {"player": int(body[0]), "kind": "announce_number", "values": values}

# ---------------------------------------------------------------- sort prompts

## SORT_CHAIN (21) and SORT_CARD (25) share one writer (playerop.cpp:887) and
## one reader.
##
## The answer is NOT "the new order as a list of indexes". The core reads
## returns[i] as the new POSITION of candidate i, in the candidate order it
## wrote: processor.cpp:5074 does `tc[returns[i]] = core.select_cards[i]` for the
## deck sort, and processor.cpp:3992-3993 stores `sort_map[chain] = returns[i]`
## as that chain's rank. The reader only checks that the answer is a permutation
## of 0..count-1 (playerop.cpp:870-880), so the reversed reading is accepted
## silently and reorders the wrong way, with no MSG_RETRY to show for it. That
## is why the encoder below maps each candidate to its chosen position instead
## of sending the order itself.
func _refresh_sort_options() -> void:
	_options.clear()
	_option_index.clear()
	var entries: Array = _prompt.get("entries", [])
	for index in range(entries.size()):
		if _sort_order.has(index):
			continue
		var raw: Variant = entries[index]
		if not raw is PackedByteArray or (raw as PackedByteArray).size() != SORT_ENTRY_WIDTH:
			continue
		var option := {
			"id": "sort:next:%d" % index,
			"kind": "next",
			"action_type": -1,
			"index": index,
			"entry": {"code": (raw as PackedByteArray).decode_u32(0)},
			"selected": false,
		}
		_options.append(option)
		_option_index[str(option["id"])] = option
	if not entries.is_empty() and _sort_order.size() == entries.size():
		_add_submit_selection_option("sort")
	# A single -1 byte is accepted at any point as "keep this order"
	# (playerop.cpp:876). It is the answer that is always legal.
	var keep := PackedByteArray()
	keep.resize(1)
	keep.encode_s8(0, -1)
	var keep_option := {
		"id": "sort:keep",
		"kind": "keep",
		"action_type": -1,
		"index": -1,
		"entry": {},
		"response_bytes": keep,
	}
	_options.append(keep_option)
	_option_index["sort:keep"] = keep_option

func _advance_sort_order(candidate_index: int) -> Dictionary:
	var entries: Array = _prompt.get("entries", [])
	if candidate_index < 0 or candidate_index >= entries.size():
		return _choice_failure("That card is not one of the cards the engine asked to order.")
	if _sort_order.has(candidate_index):
		return _choice_failure("That card is already placed in the order.")
	_sort_order.append(candidate_index)
	_refresh_sort_options()
	message = "Placed %d of %d cards. Pick the next one, or keep the engine's own order." % [_sort_order.size(), entries.size()]
	return {
		"ok": true,
		"toggled": true,
		"submitted": false,
		"seat": _seat,
		"prompt_id": _prompt_id,
		"selected": _sort_order.duplicate(),
		"option": {},
		"error": "",
	}

func _submit_sort_order() -> Dictionary:
	var entries: Array = _prompt.get("entries", [])
	if entries.is_empty() or _sort_order.size() != entries.size():
		return _choice_failure("The order is not complete: %d of %d cards placed." % [_sort_order.size(), entries.size()])
	var response := PackedByteArray()
	response.resize(entries.size())
	for candidate_index in range(entries.size()):
		var position := _sort_order.find(candidate_index)
		if position < 0 or position > 127:
			return _choice_failure("The order does not name every card exactly once.")
		response.encode_s8(candidate_index, position)
	var submitted := {"id": "sort:submit", "kind": "submit", "indices": _sort_order.duplicate()}
	return _submit_response(response, submitted, "sort:submit")

# ------------------------------------------------------------- counter prompts

## SELECT_COUNTER (22). playerop.cpp:741 writes player, counter type, count,
## the candidate count, then 10-byte entries. The answer is one int16 per
## candidate, in candidate order, each no more than that card holds and summing
## to exactly count (playerop.cpp:769-782).
func _counter_capacity_total(prompt: Dictionary) -> int:
	var total := 0
	for candidate in prompt.get("cards", []):
		if candidate is Dictionary:
			var entry: Variant = candidate.get("entry", null)
			if entry is PackedByteArray and (entry as PackedByteArray).size() == COUNTER_ENTRY_WIDTH:
				total += int((entry as PackedByteArray).decode_u16(7))
	return total

func _counter_total() -> int:
	var total := 0
	for placed in _counter_allocation:
		total += int(placed)
	return total

func _refresh_select_counter_options() -> void:
	_options.clear()
	_option_index.clear()
	var cards: Array = _prompt.get("cards", [])
	for index in range(cards.size()):
		var candidate: Variant = cards[index]
		if not candidate is Dictionary:
			continue
		var entry: Variant = candidate.get("entry", null)
		if not entry is PackedByteArray or (entry as PackedByteArray).size() != COUNTER_ENTRY_WIDTH:
			continue
		var capacity := int((entry as PackedByteArray).decode_u16(7))
		var placed := int(_counter_allocation[index]) if index < _counter_allocation.size() else 0
		if placed >= capacity:
			continue
		var option := {
			"id": "select_counter:add:%d" % index,
			"kind": "add",
			"action_type": -1,
			"index": index,
			"entry": {"code": (entry as PackedByteArray).decode_u32(0), "counter": capacity, "placed": placed},
			"selected": placed > 0,
		}
		_options.append(option)
		_option_index[str(option["id"])] = option
	if _counter_total() >= int(_prompt.get("count", 0)):
		_add_submit_selection_option("select_counter")

func _add_counter(candidate_index: int) -> Dictionary:
	var cards: Array = _prompt.get("cards", [])
	if candidate_index < 0 or candidate_index >= cards.size() or candidate_index >= _counter_allocation.size():
		return _choice_failure("That card is not one of the counter candidates.")
	var candidate: Variant = cards[candidate_index]
	if not candidate is Dictionary:
		return _choice_failure("That counter candidate is malformed.")
	var entry: Variant = candidate.get("entry", null)
	if not entry is PackedByteArray or (entry as PackedByteArray).size() != COUNTER_ENTRY_WIDTH:
		return _choice_failure("That candidate has no readable counter amount.")
	var capacity := int((entry as PackedByteArray).decode_u16(7))
	if _counter_allocation[candidate_index] >= capacity:
		return _choice_failure("That card already holds all the counters it can take.")
	var needed := int(_prompt.get("count", 0))
	if _counter_total() >= needed:
		return _choice_failure("All %d counters the engine asked for are already placed." % needed)
	_counter_allocation[candidate_index] += 1
	_refresh_select_counter_options()
	message = "Placed %d of the %d counters the engine asked for." % [_counter_total(), needed]
	return {
		"ok": true,
		"toggled": true,
		"submitted": false,
		"seat": _seat,
		"prompt_id": _prompt_id,
		"selected": _counter_allocation.duplicate(),
		"option": {},
		"error": "",
	}

## Reachable only through the submit option, which
## _refresh_select_counter_options offers only once the placed total equals the
## requested count, so the total is already known to be exact here.
func _submit_counters() -> Dictionary:
	var cards: Array = _prompt.get("cards", [])
	var response := PackedByteArray()
	response.resize(cards.size() * 2)
	for index in range(cards.size()):
		var placed := int(_counter_allocation[index]) if index < _counter_allocation.size() else 0
		response.encode_s16(index * 2, placed)
	var submitted := {"id": "select_counter:submit", "kind": "submit", "indices": _counter_allocation.duplicate()}
	return _submit_response(response, submitted, "select_counter:submit")

# ----------------------------------------------------------------- sum prompts

## SELECT_SUM (23). playerop.cpp:796 writes player, a mode byte (0 when max is
## non-zero, 1 when max is zero), acc, min, max (already raised to min), the
## mandatory list and the selectable list. Only the selectable list is
## answerable; the mandatory cards are already counted. The answer is the
## ordinary card response indexing the selectable list.
##
## The core then re-checks the arithmetic (playerop.cpp:815-845) and answers a
## wrong set with MSG_RETRY, so the controller mirrors both checks before it
## offers a submit: an answer the engine will reject is not an option.
func _sum_param_of(entry: Variant) -> int:
	if not entry is PackedByteArray or (entry as PackedByteArray).size() != SUM_ENTRY_WIDTH:
		return 0
	return (entry as PackedByteArray).decode_s32(14)

func _refresh_select_sum_options() -> void:
	_options.clear()
	_option_index.clear()
	var cards: Array = _prompt.get("cards", [])
	for index in range(cards.size()):
		var candidate: Variant = cards[index]
		if not candidate is Dictionary:
			continue
		var entry: Variant = candidate.get("entry", null)
		if not entry is PackedByteArray or (entry as PackedByteArray).size() != SUM_ENTRY_WIDTH:
			continue
		var option := {
			"id": "select_sum:card:%d" % index,
			"kind": "card",
			"action_type": -1,
			"index": index,
			"entry": {"code": (entry as PackedByteArray).decode_u32(0), "sum_param": (entry as PackedByteArray).decode_s32(14)},
			"selected": _selection.has(index),
		}
		_options.append(option)
		_option_index[str(option["id"])] = option
	if _sum_selection_is_valid():
		_add_submit_selection_option("select_sum")

func _toggle_sum_card(candidate_index: int) -> Dictionary:
	var cards: Array = _prompt.get("cards", [])
	if candidate_index < 0 or candidate_index >= cards.size():
		return _choice_failure("That card is not one of the cards the engine offered for this sum.")
	var existing := _selection.find(candidate_index)
	if existing == -1:
		_selection.append(candidate_index)
	else:
		_selection.remove_at(existing)
	_refresh_select_sum_options()
	message = "Selected %d card(s). Submit when the total is the one the engine asked for." % _selection.size()
	return {
		"ok": true,
		"toggled": true,
		"submitted": false,
		"seat": _seat,
		"prompt_id": _prompt_id,
		"selected": _selection.duplicate(),
		"option": {},
		"error": "",
	}

func _sum_selection_is_valid() -> bool:
	var cards: Array = _prompt.get("cards", [])
	var mode := int(_prompt.get("mode", 0))
	var acc := int(_prompt.get("acc", 0))
	var params: Array[int] = []
	for entry in _prompt.get("must", []):
		params.append(_sum_param_of(entry))
	for display_index in _selection:
		if display_index < 0 or display_index >= cards.size():
			return false
		params.append(_sum_param_of((cards[display_index] as Dictionary).get("entry", null)))
	if mode == 0:
		var minimum := int(_prompt.get("min", 0))
		var maximum := int(_prompt.get("max", 0))
		if _selection.size() < minimum or _selection.size() > maximum:
			return false
		return _select_sum_check(params, 0, acc)
	# max == 0: the core accepts a set whose smallest reading stays under acc and
	# whose largest reading reaches it (playerop.cpp:832-845).
	if params.is_empty():
		return false
	var smallest_total := 0
	var largest_total := 0
	var least := 0x7fffffff
	for op in params:
		var low := op & 0xffff
		var high := op >> 16
		var chosen_low := high if (high != 0 and high < low) else low
		smallest_total += chosen_low
		largest_total += high if high > low else low
		if chosen_low < least:
			least = chosen_low
	return not (largest_total < acc or smallest_total - least >= acc)

## playerop.cpp:790 select_sum_check1, one recursive step at a time: every card
## in the list contributes one of its two 16-bit values, and the total has to
## land exactly on acc.
func _select_sum_check(params: Array[int], index: int, acc: int) -> bool:
	if acc == 0 or index >= params.size():
		return false
	var low := params[index] & 0xffff
	var high := params[index] >> 16
	if index == params.size() - 1:
		return acc == low or acc == high
	if acc > low and _select_sum_check(params, index + 1, acc - low):
		return true
	if high > 0 and acc > high and _select_sum_check(params, index + 1, acc - high):
		return true
	return false

## Reachable only through the submit option, which _refresh_select_sum_options
## offers only when _sum_selection_is_valid() holds.
func _submit_sum_selection() -> Dictionary:
	var built := _build_selection_response()
	if not bool(built.get("ok", false)):
		return _choice_failure(str(built.get("error", "the card-sum response could not be built")))
	var submitted := {"id": "select_sum:submit", "kind": "submit", "indices": _selection.duplicate()}
	return _submit_response(built.get("response", PackedByteArray()), submitted, "select_sum:submit")

# ------------------------------------------------------------ announce prompts

## ANNOUNCE_RACE (140) and ANNOUNCE_ATTRIB (141). playerop.cpp:926 writes
## player, count and a 64-bit race mask; playerop.cpp:961 writes player, count
## and a 32-bit attribute mask. The answer is a mask with exactly count bits set
## and no bit outside the offered mask (playerop.cpp:934-941, :969-976).
func _mask_bits(mask: int) -> Array[int]:
	var bits: Array[int] = []
	var bit := 1
	while bit > 0:
		if mask & bit:
			bits.append(bit)
		bit <<= 1
	return bits

func _popcount(value: int) -> int:
	var count := 0
	var bit := 1
	while bit > 0:
		if value & bit:
			count += 1
		bit <<= 1
	if value < 0:
		count += 1
	return count

func _mask_response(kind_name: String, mask: int) -> PackedByteArray:
	var response := PackedByteArray()
	if kind_name == "announce_race":
		response.resize(8)
		response.encode_u64(0, mask)
	else:
		response.resize(4)
		response.encode_u32(0, mask)
	return response

func _announce_mask_of_selection() -> int:
	var mask := 0
	for bit in _announce_selection:
		mask |= int(bit)
	return mask

func _refresh_announce_options(kind_name: String, available: int) -> void:
	_options.clear()
	_option_index.clear()
	var names: Dictionary = RACE_NAMES if kind_name == "announce_race" else ATTRIBUTE_NAMES
	var needed := int(_prompt.get("count", 1))
	for bit in _mask_bits(available):
		if _announce_selection.has(bit):
			continue
		var label := str(names.get(bit, "0x%x" % bit))
		var option := {
			"id": "%s:%s" % [kind_name, label],
			"kind": "race" if kind_name == "announce_race" else "attrib",
			"action_type": -1,
			"index": bit,
			"entry": {"label": label, "value": bit},
			"selected": false,
		}
		if needed == 1:
			# One declaration is the whole answer: no second click.
			option["response_bytes"] = _mask_response(kind_name, bit)
		_options.append(option)
		_option_index[str(option["id"])] = option
	if needed > 1 and _announce_selection.size() == needed:
		var submit := {
			"id": "%s:submit" % kind_name,
			"kind": "submit",
			"action_type": -1,
			"index": -1,
			"entry": {},
			"response_bytes": _mask_response(kind_name, _announce_mask_of_selection()),
		}
		_options.append(submit)
		_option_index[str(submit["id"])] = submit

func _toggle_announce(bit: int) -> Dictionary:
	var kind_name := str(_prompt.get("kind", ""))
	var needed := int(_prompt.get("count", 1))
	if not (int(_prompt.get("available", 0)) & bit):
		return _choice_failure("That value is not in the mask the engine offered.")
	if _announce_selection.has(bit):
		_announce_selection.erase(bit)
	else:
		if _announce_selection.size() >= needed:
			return _choice_failure("The engine asked for exactly %d declaration(s); that many are already chosen." % needed)
		_announce_selection.append(bit)
	_refresh_announce_options(kind_name, int(_prompt.get("available", 0)))
	message = "Declared %d of %d." % [_announce_selection.size(), needed]
	return {
		"ok": true,
		"toggled": true,
		"submitted": false,
		"seat": _seat,
		"prompt_id": _prompt_id,
		"selected": _announce_selection.duplicate(),
		"option": {},
		"error": "",
	}

## ANNOUNCE_NUMBER (143). playerop.cpp:1102 writes player, count and count
## u64 values; the answer is the int32 INDEX into that list, not the value
## (playerop.cpp:1114-1120).
func _refresh_announce_number_options() -> void:
	_options.clear()
	_option_index.clear()
	var values: Array = _prompt.get("values", [])
	for index in range(values.size()):
		var response := PackedByteArray()
		response.resize(4)
		response.encode_s32(0, index)
		var option := {
			"id": "announce_number:%d" % index,
			"kind": "number",
			"action_type": -1,
			"index": index,
			"entry": {"label": str(int(values[index])), "value": int(values[index])},
			"response_bytes": response,
		}
		_options.append(option)
		_option_index[str(option["id"])] = option

## ROCK_PAPER_SCISSORS (132). playerop.cpp:1134 writes one byte, the player who
## must answer, and the toss is repeated for the other seat. The answer is an
## int32 of 1, 2 or 3; anything else is MSG_RETRY (playerop.cpp:1145-1152).
func _refresh_rps_options() -> void:
	_options.clear()
	_option_index.clear()
	for hand in [1, 2, 3]:
		var response := PackedByteArray()
		response.resize(4)
		response.encode_s32(0, hand)
		var option := {
			"id": "rps:%s" % str(RPS_HANDS[hand]),
			"kind": "hand",
			"action_type": -1,
			"index": hand,
			"entry": {"label": str(RPS_HANDS[hand]), "value": hand},
			"response_bytes": response,
		}
		_options.append(option)
		_option_index[str(option["id"])] = option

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
	if str(_prompt.get("kind", "")) == "select_tribute":
		return {"min": int(_prompt.get("min", 0)), "max": int(_prompt.get("max", 0)), "cancelable": bool(_prompt.get("cancelable", false))}
	if str(_prompt.get("kind", "")) == "select_unselect":
		return {
			"min": int(_prompt.get("min", 0)),
			"max": int(_prompt.get("max", 0)),
			"cancelable": bool(_prompt.get("cancelable", false)),
			"finishable": bool(_prompt.get("finishable", false)),
		}
	if str(_prompt.get("kind", "")) == "place":
		return {"count": int(_prompt.get("count", 0)), "mask": int(_prompt.get("mask", 0)), "disables": bool(_prompt.get("disables", false))}
	if str(_prompt.get("kind", "")) == "sort":
		return {"count": (_prompt.get("entries", []) as Array).size(), "placed": _sort_order.size(), "sort_kind": str(_prompt.get("sort_kind", ""))}
	if str(_prompt.get("kind", "")) == "select_counter":
		return {"count": int(_prompt.get("count", 0)), "placed": _counter_total(), "countertype": int(_prompt.get("countertype", 0))}
	if str(_prompt.get("kind", "")) == "select_sum":
		return {
			"min": int(_prompt.get("min", 0)),
			"max": int(_prompt.get("max", 0)),
			"acc": int(_prompt.get("acc", 0)),
			"mode": int(_prompt.get("mode", 0)),
		}
	if str(_prompt.get("kind", "")) == "announce_race" or str(_prompt.get("kind", "")) == "announce_attrib":
		return {"count": int(_prompt.get("count", 0)), "available": int(_prompt.get("available", 0))}
	if str(_prompt.get("kind", "")) == "announce_number":
		return {"count": (_prompt.get("values", []) as Array).size()}
	if str(_prompt.get("kind", "")) == "rps":
		return {}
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
	_options.clear()
	_option_index.clear()
	_selection.clear()
	_sort_order.clear()
	_counter_allocation.clear()
	_announce_selection.clear()
	_prompt_id = 0
	_is_retry = false

func _choice_failure(reason: String) -> Dictionary:
	return {"ok": false, "option": {}, "seat": _seat, "prompt_id": _prompt_id, "error": reason}
