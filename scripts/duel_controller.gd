extends RefCounted
class_name DuelController
## Owns the player-facing duel interaction lifecycle on top of OCGDuelSession.
##
## Scope: this layer renders exactly two prompt types, MSG_SELECT_IDLECMD (11)
## and MSG_SELECT_BATTLECMD (10), whose layouts are verified against the pinned
## core revision e09e644dc833a73aec384355e7d2bc9187c4d329 in
## docs/OCG_MESSAGE_PROTOCOL.md. Every other message the engine can wait on is
## reported as an explicit unsupported state, and nothing is submitted for it.
##
## Legal actions are enumerated one-to-one from decoded prompt entries. The
## controller never adds an action the engine did not offer, and a UI can only
## submit an option id that the controller itself produced for the prompt that
## is currently on screen.

const Session = preload("res://scripts/ocg_duel_session.gd")

const STATE_UNAVAILABLE := "unavailable"
const STATE_READY := "ready"
const STATE_AWAITING_CHOICE := "awaiting_choice"
const STATE_UNSUPPORTED := "unsupported"
const STATE_ENDED := "ended"
const STATE_ERROR := "error"

const MSG_WIN := 5

## Prompt types this layer renders. Verified against playerop.cpp in the pinned
## core revision.
const VERIFIED_PROMPT_TYPES := [10, 11]

## Message types the pinned core waits on a response for. Any of these that is
## not in VERIFIED_PROMPT_TYPES becomes STATE_UNSUPPORTED, and no response is
## submitted for it.
const UNVERIFIED_PROMPT_TYPES := [
	8, 12, 13, 14, 15, 16, 18, 19, 20, 21, 22, 23, 24, 25, 26,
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

var state := STATE_UNAVAILABLE
var message := ""

var _session = Session.new()
var _duel: Object = null
var _prompt: Dictionary = {}
var _options: Array[Dictionary] = []
var _option_index: Dictionary = {}
var _events: Array = []

func attach(duel: Object) -> bool:
	_duel = null
	_reset_prompt()
	_events.clear()
	_session.reset()
	if duel == null or not duel.has_method("process") or not duel.has_method("respond"):
		state = STATE_UNAVAILABLE
		message = "The OCG duel extension is not available: an object exposing process() and respond() is required."
		return false
	_duel = duel
	state = STATE_READY
	message = "Duel attached. Poll to read engine state."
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
	if state == STATE_ENDED:
		return ui_state()

	var result: Dictionary = _session.poll(_duel)
	if not bool(result.get("ok", false)):
		_reset_prompt()
		state = STATE_ERROR
		message = "The session rejected the batch: %s" % str(result.get("error", "unknown error"))
		return ui_state()

	_events = result.get("events", [])
	if _events.is_empty():
		# Nothing new from the engine. Keep whatever is on screen, including a
		# prompt that is still waiting for a choice.
		return ui_state()

	var prompt_seen := false
	for event in _events:
		if str(event.get("kind", "")) == "prompt":
			_set_prompt(event.get("prompt", {}))
			prompt_seen = true
			continue
		var message_type := int(event.get("type", -1))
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

func ui_state() -> Dictionary:
	return {
		"state": state,
		"message": message,
		"player": int(_prompt.get("player", -1)),
		"prompt_kind": str(_prompt.get("kind", "")),
		"options": _options.duplicate(true),
		"flags": _flags(),
		"awaiting_player_input": state == STATE_AWAITING_CHOICE,
		"engine_actions_available": state == STATE_AWAITING_CHOICE and not _options.is_empty(),
		"events": _events.duplicate(true),
		"prompt": _prompt.duplicate(true),
	}

func is_awaiting_choice() -> bool:
	return state == STATE_AWAITING_CHOICE

func option_ids() -> Array[String]:
	var ids: Array[String] = []
	for option in _options:
		ids.append(str(option.get("id", "")))
	return ids

func choose(option_id: String) -> Dictionary:
	if state != STATE_AWAITING_CHOICE:
		return _choice_failure("No prompt is awaiting a choice.")
	if not _option_index.has(option_id):
		return _choice_failure("That option is not offered by the current prompt.")
	var option: Dictionary = _option_index[option_id]
	var encoded: Dictionary
	if str(_prompt.get("kind", "")) == "idle":
		encoded = _session.encode_idle_choice(_prompt, int(option["action_type"]), int(option["index"]))
	else:
		encoded = _session.encode_battle_choice(_prompt, int(option["action_type"]), int(option["index"]))
	if not bool(encoded.get("ok", false)):
		return _choice_failure(str(encoded.get("error", "the session rejected the choice")))
	if _duel == null or not _duel.has_method("respond"):
		state = STATE_UNAVAILABLE
		message = "The OCG duel extension is no longer available."
		return _choice_failure("The OCG duel extension is no longer available.")

	_duel.call("respond", encoded.get("response", PackedByteArray()))
	var submitted: Dictionary = option.duplicate(true)
	_reset_prompt()
	state = STATE_READY
	message = "Choice submitted: %s. Poll for the engine's next message." % option_id
	return {
		"ok": true,
		"option": submitted,
		"response": encoded.get("response", PackedByteArray()),
		"error": "",
	}

func reset() -> void:
	_session.reset()
	_reset_prompt()
	_events.clear()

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
	else:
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
	message = "A verified %s prompt is awaiting a choice from player %d." % [str(_prompt.get("kind", "")), int(_prompt.get("player", -1))]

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
	elif width == CHAIN_WIDTH and bytes.size() >= 19:
		decoded["sequence"] = bytes.decode_u32(6)
		decoded["description"] = bytes.decode_u64(10)
		decoded["client_mode"] = int(bytes[18])
	elif width >= 10 and bytes.size() >= 10:
		decoded["sequence"] = bytes.decode_u32(6)
	elif width == 7 and bytes.size() >= 7:
		decoded["sequence"] = int(bytes[6])
	return decoded

func _flags() -> Dictionary:
	if _prompt.is_empty():
		return {}
	if str(_prompt.get("kind", "")) == "idle":
		return {
			"to_battle": bool(_prompt.get("to_battle", false)),
			"to_end": bool(_prompt.get("to_end", false)),
			"can_shuffle": bool(_prompt.get("can_shuffle", false)),
		}
	return {
		"to_main2": bool(_prompt.get("to_main2", false)),
		"to_end": bool(_prompt.get("to_end", false)),
	}

func _reset_prompt() -> void:
	_prompt = {}
	_options.clear()
	_option_index.clear()

func _choice_failure(reason: String) -> Dictionary:
	return {"ok": false, "option": {}, "response": PackedByteArray(), "error": reason}
