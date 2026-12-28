extends SceneTree
## Verifies fixed seat ownership independently of turn order / coin toss.

const Seats = preload("res://scripts/duel_seat_router.gd")

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	_expect(Seats.owner_for_seat(0) == Seats.OWNER_HUMAN, "engine seat 0 is always the human")
	_expect(Seats.owner_for_seat(1) == Seats.OWNER_OPPONENT, "engine seat 1 is always the opponent")
	_expect(Seats.owner_for_seat(-1) == Seats.OWNER_INVALID, "negative seat ids are rejected")
	_expect(Seats.owner_for_seat(2) == Seats.OWNER_INVALID, "seat ids above 1 are rejected")
	_expect(Seats.is_valid_seat(0) and Seats.is_valid_seat(1), "both duel seats are valid")
	_expect(not Seats.is_valid_seat(2), "an unknown seat is not valid")
	_expect(not Seats.is_valid_seat(0.0), "a float seat id is rejected without coercion")
	_expect(not Seats.is_valid_seat("0"), "a string seat id is rejected without coercion")
	_expect(not Seats.is_valid_seat(false), "a boolean seat id is rejected without coercion")
	_expect(not Seats.is_valid_seat(null), "a null seat id is rejected")
	_expect(Seats.is_human_prompt({"player": 0}), "only seat 0 prompts are human prompts")
	_expect(not Seats.is_human_prompt({"player": 1}), "seat 1 prompts are never exposed as human choices")
	_expect(Seats.is_opponent_prompt({"player": 1}), "seat 1 prompts belong to the opponent")
	_expect(not Seats.is_opponent_prompt({"player": 0}), "seat 0 prompts do not belong to the opponent")
	_expect(not Seats.is_human_prompt({}), "a prompt without a player id fails closed")
	_expect(not Seats.is_human_prompt({"player": "0"}), "a string player id fails closed")
	_expect(not Seats.is_human_prompt({"player": 2}), "an unknown player id fails closed")

	if failures == 0:
		print("DUEL SEAT ROUTER TESTS PASSED")
		quit(0)
	else:
		push_error("DUEL SEAT ROUTER TESTS FAILED: %d failure(s)" % failures)
		quit(1)

func _expect(condition: bool, description: String) -> void:
	if condition:
		print("PASS: " + description)
	else:
		failures += 1
		push_error("FAIL: " + description)
