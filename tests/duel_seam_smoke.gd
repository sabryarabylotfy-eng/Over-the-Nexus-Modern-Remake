extends SceneTree
## Tests the duel seam: what a driver may report, what the mission layer may
## see, and what happens when a driver tries to report something else.
##
## No engine, no controller, no card data. The point of this file is the
## boundary itself, so a driver that leaks a raw batch, widens the state
## dictionary, or reports an outcome it did not observe must fail here.

const Seam = preload("res://scripts/duel_seam.gd")
const FakeDriver = preload("res://tests/fake_duel_driver.gd")

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _expect(condition: bool, description: String) -> void:
	if condition:
		print("PASS: " + description)
	else:
		failures += 1
		push_error("FAIL: " + description)

func _run() -> void:
	_test_sanitize_keeps_only_seam_fields()
	_test_forbidden_keys_are_reported()
	_test_state_names_are_checked()
	_test_results_are_checked()
	_test_fake_driver_drives_a_win()
	_test_fake_driver_drives_a_loss()
	_test_fake_driver_refuses_an_unoffered_choice()
	_test_fake_driver_reports_a_failed_start()
	_test_every_engine_assumption_is_listed()
	print("----")
	if failures == 0:
		print("DUEL SEAM TESTS PASSED")
	else:
		print("DUEL SEAM TESTS FAILED: %d failure(s)" % failures)
	print("EXIT=" + str(1 if failures > 0 else 0))
	quit(1 if failures > 0 else 0)

func _test_sanitize_keeps_only_seam_fields() -> void:
	var clean: Dictionary = Seam.sanitize({
		"state": Seam.STATE_AWAITING_CHOICE,
		"message": "Your move.",
		"player": 0,
		"prompt_kind": "idle",
		"options": [{"id": "idle:end", "label": "End phase", "extra": 1}],
		"awaiting_player_input": true,
		"engine_actions_available": true,
		"prompt": {"kind": "idle", "player": 0, "lists": [[46986414]]},
	})
	_expect(clean["state"] == Seam.STATE_AWAITING_CHOICE, "a recognised state name survives sanitizing")
	_expect(clean["options"].size() == 1 and clean["options"][0].keys().size() == 2, "an option keeps its id and label and nothing else")
	_expect(clean["prompt"].keys().size() == 2, "a prompt keeps its kind and owner and nothing else")
	_expect(not str(clean).contains("46986414"), "a card identity inside a prompt payload does not survive sanitizing")
	_expect(clean["dropped"] == [], "nothing is reported as dropped when the driver stayed inside the seam")

func _test_forbidden_keys_are_reported() -> void:
	var state := {
		"state": Seam.STATE_READY,
		"events": [{"type": 90, "body": PackedByteArray([0, 0, 0, 0])}],
		"raw": PackedByteArray([1, 2, 3]),
	}
	var clean: Dictionary = Seam.sanitize(state)
	_expect(not clean.has("events") and not clean.has("raw"), "a driver's raw batch is dropped at the seam")
	_expect(clean["dropped"].has("events") and clean["dropped"].has("raw"), "dropped keys are named rather than silently lost")
	var problems := Seam.violations(state)
	var mentions_events := false
	for problem in problems:
		if problem.contains("events"):
			mentions_events = true
	_expect(mentions_events, "a forbidden key is reported as a violation, not only dropped")

func _test_state_names_are_checked() -> void:
	_expect(not Seam.is_valid_state_name("finished"), "an invented state name is rejected")
	_expect(Seam.is_valid_state_name(Seam.STATE_UNSUPPORTED), "a state the seam defines is accepted")
	var clean: Dictionary = Seam.sanitize({"state": "finished"})
	_expect(clean["state"] == Seam.STATE_UNAVAILABLE, "an invented state name falls back to unavailable rather than passing through")

func _test_results_are_checked() -> void:
	_expect(Seam.sanitize_result({"outcome": "victory"})["outcome"] == Seam.OUTCOME_UNFINISHED, "an invented outcome is not passed through")
	_expect(Seam.sanitize_result({"outcome": Seam.OUTCOME_WIN})["outcome"] == Seam.OUTCOME_WIN, "a real outcome survives")
	_expect(Seam.sanitize_result("win")["outcome"] == Seam.OUTCOME_UNFINISHED, "a non-dictionary result is refused")

func _test_fake_driver_drives_a_win() -> void:
	var driver = FakeDriver.new()
	driver.prompts_before_end = 2
	var started: Dictionary = driver.start({"seed": 11, "challenge_id": "crash_town_garage_01"})
	_expect(bool(started.get("ok", false)), "the scripted driver starts a challenge")
	var view: Dictionary = Seam.sanitize(driver.state())
	_expect(view["state"] == Seam.STATE_AWAITING_CHOICE, "the first state is a prompt the human owns")
	_expect(view["awaiting_player_input"], "the mission layer is told the player may act")
	_expect(view["options"].size() >= 1, "the player is offered at least one legal action")
	_expect(view["dropped"] == [], "the scripted driver stays inside the seam")
	var first: Dictionary = driver.choose(str(view["options"][0]["id"]))
	_expect(bool(first.get("ok", false)), "an offered option is accepted")
	var second_view: Dictionary = Seam.sanitize(driver.state())
	_expect(second_view["state"] == Seam.STATE_AWAITING_CHOICE, "a second prompt follows while the duel is unfinished")
	driver.choose(str(second_view["options"][0]["id"]))
	var ended: Dictionary = Seam.sanitize(driver.state())
	_expect(ended["state"] == Seam.STATE_ENDED, "the duel reports ended after the last scripted prompt")
	_expect(Seam.sanitize_result(driver.result())["outcome"] == Seam.OUTCOME_WIN, "the outcome is a win the driver observed")

func _test_fake_driver_drives_a_loss() -> void:
	var driver = FakeDriver.new()
	driver.human_wins = false
	driver.start({"seed": 11})
	driver.choose("idle:end")
	_expect(Seam.sanitize_result(driver.result())["outcome"] == Seam.OUTCOME_LOSS, "a loss is reported as a loss")

func _test_fake_driver_refuses_an_unoffered_choice() -> void:
	var driver = FakeDriver.new()
	driver.start({"seed": 11})
	var refused: Dictionary = driver.choose("idle:set:7")
	_expect(not bool(refused.get("ok", true)), "an option that was never offered is refused")
	_expect(str(refused.get("error", "")).contains("not offered"), "the refusal says why")

func _test_fake_driver_reports_a_failed_start() -> void:
	var driver = FakeDriver.new()
	driver.start_fails = true
	var started: Dictionary = driver.start({"seed": 11})
	_expect(not bool(started.get("ok", true)), "a failed start is reported as a failure")
	_expect(Seam.sanitize(driver.state())["state"] == Seam.STATE_ERROR, "a failed start leaves the driver in a reported error state")
	var no_seed: Dictionary = FakeDriver.new().start({})
	_expect(not bool(no_seed.get("ok", true)), "a challenge without a seed is refused")

func _test_every_engine_assumption_is_listed() -> void:
	# The fake's assumptions are the only bridge between these tests and the
	# real engine. They are read from the file so the check fails if someone
	# edits the fake without the list.
	var source := FileAccess.get_file_as_string("res://tests/fake_duel_driver.gd")
	_expect(source.contains("ENGINE ASSUMPTIONS"), "the fake states where its engine assumptions live")
	for index in range(1, 8):
		_expect(source.contains("A" + str(index) + "."), "assumption A" + str(index) + " is written down")
