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
var _save: Object = null
var _save_slot := ""

## The places a pending duel may send the player back to, and the challenges this
## build knows about. A marker comes off disk, and a save file is not a trusted
## source of scene targets: a spawn or a challenge that is not on these lists is
## refused rather than used. Both lists are the seed of a data-driven registry;
## until then they are the whole allowlist and they are meant to be edited by
## hand.
const TRUSTED_RETURN_SPAWNS := ["spawn_crash_town_garage_door"]
const KNOWN_CHALLENGES := ["crash_town_garage_01"]

## Binds the save manager the flow records a pending duel in. Without it the
## flow still runs a duel, and says plainly that the duel will not survive a
## restart. The slot is the one the mission layer saves to; empty means the
## save manager's own default.
func bind_save(save: Object, slot_name: String = "") -> void:
	_save = save
	_save_slot = slot_name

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
	# The flow writes the marker, not its caller. A duel the player accepted in
	# play is the thing that has to survive a restart, so the code that accepts
	# it is the code that records it.
	var durable := false
	var durability_error := ""
	if _save == null:
		durability_error = "No save manager is bound, so this duel will not survive a restart."
	else:
		_save.set("pending_duel", pending_marker())
		if _write_save() != OK:
			durability_error = "The duel started, but the save could not record it, so it will not survive a restart."
		else:
			durable = true
	message = "The duel has started." if durable else "The duel has started. " + durability_error
	return {"ok": true, "error": "", "durable": durable, "durability_error": durability_error}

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
	# The duel is finished, so the marker goes. Clearing it here is what stops a
	# later load from recovering a duel that already has an outcome.
	var cleared := _clear_pending_marker()
	return {
		"ok": true,
		"error": "",
		"outcome": _outcome,
		"hooks": _hooks_for(_outcome),
		"challenge_id": str(_challenge.get("challenge_id", "")),
		"quest_id": str(_challenge.get("quest_id", "")),
		"durable": bool(cleared.get("ok", false)),
		"durability_error": str(cleared.get("error", "")),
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

## Resolves a marker loaded from disk into the place the player returns to.
##
## One shot: a successful recovery clears the marker and writes the save, so the
## same duel is never recovered twice and an old duel is never resumed or read as
## an outcome. A refused recovery leaves the marker exactly as it was, so the
## player can still be returned once the build knows where to send them.
func recover_pending_duel(known_spawns: Array = TRUSTED_RETURN_SPAWNS, known_challenges: Array = KNOWN_CHALLENGES) -> Dictionary:
	if _save == null:
		return _refuse("No save manager is bound, so there is no pending duel to recover.")
	var marker: Variant = _save.get("pending_duel")
	if typeof(marker) != TYPE_DICTIONARY:
		return _refuse("The pending duel marker is not a dictionary.")
	var typed: Dictionary = marker
	if typed.is_empty():
		return _refuse("No duel is pending.")
	var challenge_id := str(typed.get("challenge_id", ""))
	if challenge_id.is_empty():
		return _refuse("The pending duel names no challenge.")
	if not known_challenges.has(challenge_id):
		return _refuse("The pending duel names a challenge this build does not know: " + challenge_id)
	var spawn := str(typed.get("return_spawn", ""))
	if spawn.is_empty():
		return _refuse("The pending duel names no return spawn.")
	if not known_spawns.has(spawn):
		return _refuse("The pending duel names a return spawn this build does not know: " + spawn)
	var resolved := {
		"ok": true,
		"error": "",
		"spawn": spawn,
		"challenge_id": challenge_id,
		"quest_id": str(typed.get("quest_id", "")),
	}
	_save.set("pending_duel", {})
	if _write_save() != OK:
		# The player is returned, but the save still says a duel is pending. Put
		# the marker back rather than losing it: the next load tries again.
		_save.set("pending_duel", typed)
		resolved["ok"] = false
		resolved["error"] = "The pending duel was resolved, but the save could not be updated, so it stays pending."
		return resolved
	state = STATE_RETURNED
	message = "Returned to town after an unfinished duel."
	return resolved

func _clear_pending_marker() -> Dictionary:
	if _save == null:
		return {"ok": false, "error": "No save manager is bound, so no marker was cleared."}
	_save.set("pending_duel", {})
	if _write_save() != OK:
		return {"ok": false, "error": "The duel is finished in memory, but the save could not be updated."}
	return {"ok": true, "error": ""}

func _write_save() -> int:
	if _save == null:
		return ERR_UNAVAILABLE
	if _save_slot.is_empty():
		return int(_save.call("save_game"))
	return int(_save.call("save_game", _save_slot))

func _hooks_for(result: String) -> Dictionary:
	var key := "on_win" if result == Seam.OUTCOME_WIN else "on_loss"
	var hooks: Variant = _challenge.get(key, {})
	return hooks.duplicate(true) if typeof(hooks) == TYPE_DICTIONARY else {}

func _refuse(reason: String) -> Dictionary:
	return {"ok": false, "error": reason}
