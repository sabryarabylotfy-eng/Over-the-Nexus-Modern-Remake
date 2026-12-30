extends RefCounted
## A scripted duel driver for mission-layer tests. It is a stand-in, not a
## second implementation, and it is only as good as the assumptions listed
## below.
##
## EVERY ASSUMPTION THIS FAKE MAKES ABOUT THE REAL ENGINE IS LISTED HERE, and
## each one has to be confirmed against the real driver before the loop is
## called done. A fake that quietly disagrees with the engine gives us tests
## that pass and a game that does not work.
##
## ENGINE ASSUMPTIONS
## A1. A duel starts only after both decks are accepted, so a start failure is
##     reported before any prompt appears.
## A2. The first state after start is a prompt the human seat owns; the engine
##     does not begin by asking the opponent to act.
## A3. An idle prompt always offers at least one legal action, so the driver can
##     always hand the mission layer a non-empty option list. The real core does
##     offer the end phase on a fresh duel's first idle prompt.
## A4. Choosing an offered option id always succeeds. The real controller can
##     still refuse a stale id, so the mission layer must treat a refusal as a
##     recoverable state rather than a crash.
## A5. The duel ends only after a message that ends it, never mid-batch, so
##     `result()` is stable once `state()` reports ended.
## A6. The outcome is one of win, loss or unfinished for the human seat.
##     Anything else is a bug in the driver, not a value to pass through.
## A7. No player-visible state depends on hidden information. The fake never
##     produces a field the real controller could not fill without touching the
##     opponent's hand or deck.

const Seam = preload("res://scripts/duel_seam.gd")

var _state := Seam.STATE_UNAVAILABLE
var _message := "No duel has started."
var _player := -1
var _prompt_kind := ""
var _options: Array = []
var _outcome := Seam.OUTCOME_UNFINISHED
var _detail := ""
var _started := false
var _chosen := 0

## Set by tests: how many prompts the scripted duel asks before it ends, and
## whether the human wins.
var prompts_before_end := 1
var human_wins := true
var start_fails := false

func start(challenge: Dictionary) -> Dictionary:
	if start_fails:
		_state = Seam.STATE_ERROR
		_message = "The scripted driver was told to fail this start."
		return {"ok": false, "error": _message}
	if not challenge.has("seed"):
		_state = Seam.STATE_ERROR
		_message = "The challenge carries no seed."
		return {"ok": false, "error": _message}
	_started = true
	_chosen = 0
	_outcome = Seam.OUTCOME_PENDING
	_enter_prompt()
	return {"ok": true, "error": ""}

func state() -> Dictionary:
	return {
		"state": _state,
		"message": _message,
		"player": _player,
		"prompt_kind": _prompt_kind,
		"options": _options.duplicate(true),
		"awaiting_player_input": _state == Seam.STATE_AWAITING_CHOICE,
		"engine_actions_available": _state == Seam.STATE_AWAITING_CHOICE and not _options.is_empty(),
		"prompt": {"kind": _prompt_kind, "player": _player},
	}

func choose(option_id: String) -> Dictionary:
	if _state != Seam.STATE_AWAITING_CHOICE:
		return {"ok": false, "error": "No prompt is awaiting a choice."}
	var offered := false
	for option in _options:
		if str(option.get("id", "")) == option_id:
			offered = true
			break
	if not offered:
		return {"ok": false, "error": "That option is not offered by this prompt."}
	_chosen += 1
	if _chosen >= prompts_before_end:
		_end_duel()
	else:
		_enter_prompt()
	return {"ok": true, "error": ""}

func result() -> Dictionary:
	return {"outcome": _outcome, "detail": _detail}

func _enter_prompt() -> void:
	_state = Seam.STATE_AWAITING_CHOICE
	_player = 0
	_prompt_kind = "idle"
	_options = [
		{"id": "idle:end", "label": "End phase"},
		{"id": "idle:summon:0", "label": "Summon the first monster"},
	]
	_message = "Your move."

func _end_duel() -> void:
	_state = Seam.STATE_ENDED
	_options = []
	_player = -1
	_prompt_kind = ""
	if human_wins:
		_outcome = Seam.OUTCOME_WIN
		_detail = "The opponent's life points reached zero."
		_message = "You won the duel."
	else:
		_outcome = Seam.OUTCOME_LOSS
		_detail = "Your life points reached zero."
		_message = "You lost the duel."
