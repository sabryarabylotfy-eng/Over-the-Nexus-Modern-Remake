extends RefCounted
class_name DuelSeam
## The single boundary between the mission layer and whatever drives a duel.
##
## The mission layer talks to a driver and never to the engine. Three rules are
## enforced here rather than merely written down:
##
## 1. A driver reports typed state. It never hands the mission layer engine
##    bytes, a raw message batch, or an undecoded prompt payload, so the seam
##    cannot grow a second decoder.
## 2. A driver's state carries only what the player may see, in the same
##    vocabulary the duel controller uses. If a field cannot be filled without
##    touching hidden information, it does not belong in the seam.
## 3. A driver cannot widen the seam by adding a field. `sanitize()` keeps the
##    allowed keys and reports every key it dropped, so an unexpected field is
##    visible instead of silently travelling into the mission layer.

const STATE_UNAVAILABLE := "unavailable"
const STATE_READY := "ready"
const STATE_AWAITING_CHOICE := "awaiting_choice"
const STATE_ENDED := "ended"
const STATE_UNSUPPORTED := "unsupported"
const STATE_ERROR := "error"

const VALID_STATES := [
	STATE_UNAVAILABLE,
	STATE_READY,
	STATE_AWAITING_CHOICE,
	STATE_ENDED,
	STATE_UNSUPPORTED,
	STATE_ERROR,
]

## Everything a player may see. Anything else is dropped and reported.
const ALLOWED_STATE_KEYS := [
	"state",
	"message",
	"player",
	"prompt_kind",
	"options",
	"awaiting_player_input",
	"engine_actions_available",
	"prompt",
]

## Names that must never appear in seam state, whatever a driver thinks they
## are for. `events` is the raw message batch the controller keeps private; the
## rest are the shapes a decoder would need, which belong inside a driver.
const FORBIDDEN_STATE_KEYS := [
	"events",
	"raw",
	"body",
	"batch",
	"bytes",
	"data",
]

const OUTCOME_PENDING := "pending"
const OUTCOME_WIN := "win"
const OUTCOME_LOSS := "loss"
const OUTCOME_UNFINISHED := "unfinished"

const VALID_OUTCOMES := [OUTCOME_PENDING, OUTCOME_WIN, OUTCOME_LOSS, OUTCOME_UNFINISHED]

## The driver contract, in the order the mission layer calls it.
##   start(challenge: Dictionary) -> {ok: bool, error: String}
##   state() -> Dictionary, sanitized by this class before the mission layer sees it
##   choose(option_id: String) -> {ok: bool, error: String}
##   result() -> {outcome: String, detail: String}
## A driver that cannot honour one of these must say so in `state()` with
## STATE_UNAVAILABLE and a message, rather than returning something plausible.

static func is_valid_state_name(value: Variant) -> bool:
	return typeof(value) == TYPE_STRING and VALID_STATES.has(value)

static func is_valid_outcome(value: Variant) -> bool:
	return typeof(value) == TYPE_STRING and VALID_OUTCOMES.has(value)

static func violations(state: Variant) -> Array[String]:
	var problems: Array[String] = []
	if typeof(state) != TYPE_DICTIONARY:
		problems.append("driver state is not a dictionary")
		return problems
	var typed: Dictionary = state
	if not is_valid_state_name(typed.get("state", null)):
		problems.append("driver state has no recognised state name")
	for key in typed.keys():
		var name := str(key)
		if FORBIDDEN_STATE_KEYS.has(name):
			problems.append("driver state carries a forbidden key: " + name)
		elif not ALLOWED_STATE_KEYS.has(name):
			problems.append("driver state carries a key the seam does not define: " + name)
	return problems

## Returns the part of a driver's state the mission layer may see, plus the
## list of keys that were dropped. The returned dictionary always has every
## allowed key, so callers never have to test for presence.
static func sanitize(state: Variant) -> Dictionary:
	var clean := {
		"state": STATE_UNAVAILABLE,
		"message": "",
		"player": -1,
		"prompt_kind": "",
		"options": [],
		"awaiting_player_input": false,
		"engine_actions_available": false,
		"prompt": {},
		"dropped": [],
	}
	if typeof(state) != TYPE_DICTIONARY:
		clean["dropped"] = ["state was not a dictionary"]
		return clean
	var typed: Dictionary = state

	if is_valid_state_name(typed.get("state", null)):
		clean["state"] = str(typed["state"])
	if typeof(typed.get("message", null)) == TYPE_STRING:
		clean["message"] = str(typed["message"])
	if typeof(typed.get("player", null)) == TYPE_INT:
		clean["player"] = int(typed["player"])
	if typeof(typed.get("prompt_kind", null)) == TYPE_STRING:
		clean["prompt_kind"] = str(typed["prompt_kind"])
	if typeof(typed.get("options", null)) == TYPE_ARRAY:
		var options: Array = []
		for entry in typed["options"]:
			if typeof(entry) != TYPE_DICTIONARY:
				continue
			var option: Dictionary = entry
			var id := str(option.get("id", ""))
			if id.is_empty():
				continue
			options.append({"id": id, "label": str(option.get("label", ""))})
		clean["options"] = options
	if typeof(typed.get("awaiting_player_input", null)) == TYPE_BOOL:
		clean["awaiting_player_input"] = bool(typed["awaiting_player_input"])
	if typeof(typed.get("engine_actions_available", null)) == TYPE_BOOL:
		clean["engine_actions_available"] = bool(typed["engine_actions_available"])
	if typeof(typed.get("prompt", null)) == TYPE_DICTIONARY:
		var prompt: Dictionary = typed["prompt"]
		var safe := {
			"kind": str(prompt.get("kind", "")),
			"player": int(prompt.get("player", -1)) if typeof(prompt.get("player", null)) == TYPE_INT else -1,
		}
		clean["prompt"] = safe

	var dropped: Array = []
	for key in typed.keys():
		var name := str(key)
		if not ALLOWED_STATE_KEYS.has(name):
			dropped.append(name)
	clean["dropped"] = dropped
	return clean

## The one thing the mission layer needs from a driver's result.
static func sanitize_result(result: Variant) -> Dictionary:
	var clean := {"outcome": OUTCOME_UNFINISHED, "detail": ""}
	if typeof(result) != TYPE_DICTIONARY:
		return clean
	var typed: Dictionary = result
	if is_valid_outcome(typed.get("outcome", null)):
		clean["outcome"] = str(typed["outcome"])
	if typeof(typed.get("detail", null)) == TYPE_STRING:
		clean["detail"] = str(typed["detail"])
	return clean
