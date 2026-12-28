extends RefCounted
class_name MissionDuelFlow
## The mission-side state machine for one challenge: offered, duel, outcome,
## return. It drives a duel only through the seam, so it never sees engine bytes
## and cannot depend on a driver's private state.
##
## The states exist to make the awkward moments explicit rather than implied:
## a challenge that is offered but not accepted, a duel that is still running
## when the player tries to leave, and an outcome the driver reports before the
## engine has actually finished. Each of those has a defined answer here.

const Seam = preload("res://scripts/duel_seam.gd")

const STATE_IDLE := "idle"
const STATE_OFFERED := "offered"
const STATE_DUEL_PENDING := "duel_pending"
const STATE_WON := "won"
const STATE_LOST := "lost"
const STATE_RETURNED := "returned"
const STATE_ERROR := "error"

var state := STATE_IDLE
var message := ""
var _challenge := {}
var _driver: Object = null
var _outcome := Seam.OUTCOME_UNFINISHED

## Offers a challenge. Nothing starts here; a mission offers and the player
## accepts, so the flow can be entered and left without touching a driver.
func offer(challenge: Dictionary) -> Dictionary:
	if state == STATE_DUEL_PENDING:
		return _refuse("A duel is already running; this challenge was not offered.")
	if typeof(challenge) != TYPE_DICTIONARY or not challenge.has("challenge_id"):
		return _refuse("The challenge has no id, so it cannot be offered.")
	_challenge = challenge.duplicate(true)
	_outcome = Seam.OUTCOME_UNFINISHED
	state = STATE_OFFERED
	message = "Challenge offered."
	return {"ok": true, "error": ""}

## Accepts the offered challenge and starts the driver.
func accept(driver: Object) -> Dictionary:
	if state != STATE_OFFERED:
		return _refuse("There is no offered challenge to accept.")
	if driver == null or not driver.has_method("start") or not driver.has_method("state"):
		return _refuse("The driver cannot start or report a duel.")
	var started: Dictionary = driver.call("start", _challenge)
	if not bool(started.get("ok", false)):
		state = STATE_ERROR
		message = "The duel could not start: " + str(started.get("error", ""))
		return {"ok": false, "error": message}
	_driver = driver
	state = STATE_DUEL_PENDING
	message = "The duel has started."
	return {"ok": true, "error": ""}

## What the mission layer may show. The driver's part is sanitized by the seam
## on every read, so a driver cannot hand the mission layer a field the seam
## does not define.
func view() -> Dictionary:
	var driver_view: Dictionary = Seam.sanitize({}) if _driver == null else Seam.sanitize(_driver.call("state"))
	var clean := {
		"flow_state": state,
		"flow_message": message,
		"challenge_id": str(_challenge.get("challenge_id", "")),
		"duel": driver_view,
		"outcome": _outcome,
	}
	return clean

func choose(option_id: String) -> Dictionary:
	if state != STATE_DUEL_PENDING or _driver == null:
		return _refuse("No duel is running, so there is nothing to choose.")
	var chosen: Dictionary = _driver.call("choose", option_id)
	if not bool(chosen.get("ok", false)):
		# A refusal is recoverable: the duel is still running and the player can
		# pick something that is offered.
		message = "That choice was refused: " + str(chosen.get("error", ""))
		return {"ok": false, "error": message}
	return {"ok": true, "error": ""}

## Closes the duel once the driver reports it has ended, and applies nothing but
## the outcome. The mission layer reads the hooks and does the quest work.
func finish() -> Dictionary:
	if state != STATE_DUEL_PENDING or _driver == null:
		return _refuse("No duel is running, so there is no result to close.")
	var driver_view: Dictionary = Seam.sanitize(_driver.call("state"))
	if str(driver_view.get("state", "")) != Seam.STATE_ENDED:
		return _refuse("The duel has not ended, so there is no result yet.")
	var result: Dictionary = Seam.sanitize_result(_driver.call("result"))
	_outcome = str(result["outcome"])
	match _outcome:
		Seam.OUTCOME_WIN:
			state = STATE_WON
			message = "You won the duel."
		Seam.OUTCOME_LOSS:
			state = STATE_LOST
			message = "You lost the duel."
		_:
			state = STATE_ERROR
			message = "The duel ended without a result the flow can act on."
			return {"ok": false, "error": message}
	return {
		"ok": true,
		"error": "",
		"outcome": _outcome,
		"hooks": _hooks_for(_outcome),
		"challenge_id": str(_challenge.get("challenge_id", "")),
		"quest_id": str(_challenge.get("quest_id", "")),
	}

## Leaving mid-duel is refused rather than allowed to write half a result. The
## caller keeps the duel pending, which is a state the save can record.
func leave() -> Dictionary:
	if state == STATE_DUEL_PENDING:
		return _refuse("The duel is still running; finish it before returning to town.")
	if state != STATE_WON and state != STATE_LOST:
		return _refuse("There is no finished duel to leave.")
	state = STATE_RETURNED
	message = "Returned to town."
	return {"ok": true, "error": ""}

func outcome() -> String:
	return _outcome

## The marker the save keeps while a duel is unfinished: the challenge, its
## quest, and the spawn the player returns to. Empty when nothing is pending.
func pending_marker() -> Dictionary:
	if state != STATE_DUEL_PENDING:
		return {}
	return {
		"challenge_id": str(_challenge.get("challenge_id", "")),
		"quest_id": str(_challenge.get("quest_id", "")),
		"return_spawn": str(_challenge.get("return_spawn", "")),
	}

func _hooks_for(result: String) -> Dictionary:
	var key := "on_win" if result == Seam.OUTCOME_WIN else "on_loss"
	var hooks: Variant = _challenge.get(key, {})
	return hooks.duplicate(true) if typeof(hooks) == TYPE_DICTIONARY else {}

func _refuse(reason: String) -> Dictionary:
	return {"ok": false, "error": reason}
