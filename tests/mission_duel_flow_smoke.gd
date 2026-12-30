extends SceneTree
## Tests the mission-side flow around a duel: offer, accept, choose, finish,
## leave. The fake driver stands in for the engine, and the seam sanitizes what
## it reports, so this file tests the flow and not the engine.

const Flow = preload("res://scripts/mission_duel_flow.gd")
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

func _challenge() -> Dictionary:
	return {
		"challenge_id": "crash_town_garage_01",
		"opponent_id": "npc_garage_keeper",
		"quest_id": "quest_crash_town_garage",
		"seed": 11,
		"on_win": {"complete_quest": "quest_crash_town_garage"},
		"on_loss": {"keep_quest_open": true},
	}

func _run() -> void:
	_test_a_win_flows_through()
	_test_a_loss_keeps_the_quest_open()
	_test_a_second_challenge_is_refused_mid_duel()
	_test_leaving_mid_duel_is_refused()
	_test_finishing_before_the_duel_ends_is_refused()
	_test_choosing_outside_a_duel_is_refused()
	_test_a_refused_choice_keeps_the_duel_running()
	_test_an_unfinished_result_is_not_a_win()
	_test_the_view_carries_no_raw_engine_state()
	print("----")
	if failures == 0:
		print("MISSION DUEL FLOW TESTS PASSED")
	else:
		print("MISSION DUEL FLOW TESTS FAILED: %d failure(s)" % failures)
	print("EXIT=" + str(1 if failures > 0 else 0))
	quit(1 if failures > 0 else 0)

func _test_a_win_flows_through() -> void:
	var flow = Flow.new()
	var driver = FakeDriver.new()
	_expect(bool(flow.offer(_challenge()).get("ok", false)), "a challenge can be offered")
	_expect(bool(flow.accept(driver).get("ok", false)), "an offered challenge can be accepted and starts the duel")
	var view: Dictionary = flow.view()
	_expect(view["flow_state"] == Flow.STATE_DUEL_PENDING, "the flow reports the duel as pending")
	_expect(view["duel"]["awaiting_player_input"], "the mission layer is told the player may act")
	_expect(bool(flow.choose(str(view["duel"]["options"][0]["id"])).get("ok", false)), "an offered action can be chosen")
	var finished: Dictionary = flow.finish()
	_expect(bool(finished.get("ok", false)), "a finished duel closes with a result")
	_expect(str(finished.get("outcome", "")) == Seam.OUTCOME_WIN, "the win outcome reaches the mission layer")
	_expect(finished.get("hooks", {}).get("complete_quest", "") == "quest_crash_town_garage", "the win hook is handed to the mission layer")
	_expect(finished.get("quest_id", "") == "quest_crash_town_garage", "the result names the quest it belongs to")
	_expect(flow.state == Flow.STATE_WON, "the flow reports a win")
	_expect(bool(flow.leave().get("ok", false)), "the player can return to town after a win")
	_expect(flow.state == Flow.STATE_RETURNED, "the flow reports the return")

func _test_a_loss_keeps_the_quest_open() -> void:
	var flow = Flow.new()
	var driver = FakeDriver.new()
	driver.human_wins = false
	flow.offer(_challenge())
	flow.accept(driver)
	flow.choose(str(flow.view()["duel"]["options"][0]["id"]))
	var finished: Dictionary = flow.finish()
	_expect(str(finished.get("outcome", "")) == Seam.OUTCOME_LOSS, "the loss outcome reaches the mission layer")
	_expect(finished.get("hooks", {}).get("keep_quest_open", false), "the loss hook is handed to the mission layer")
	_expect(not finished.get("hooks", {}).has("complete_quest"), "a loss does not carry the win hook")

func _test_a_second_challenge_is_refused_mid_duel() -> void:
	var flow = Flow.new()
	flow.offer(_challenge())
	flow.accept(FakeDriver.new())
	var second: Dictionary = flow.offer({"challenge_id": "another"})
	_expect(not bool(second.get("ok", true)), "a second challenge cannot be offered while a duel runs")
	_expect(str(second.get("error", "")).contains("already running"), "the refusal says a duel is already running")

func _test_leaving_mid_duel_is_refused() -> void:
	var flow = Flow.new()
	flow.offer(_challenge())
	flow.accept(FakeDriver.new())
	var left: Dictionary = flow.leave()
	_expect(not bool(left.get("ok", true)), "the player cannot leave while the duel is running")
	_expect(flow.state == Flow.STATE_DUEL_PENDING, "the flow stays in the duel state after a refused leave")

func _test_finishing_before_the_duel_ends_is_refused() -> void:
	var flow = Flow.new()
	var driver = FakeDriver.new()
	driver.prompts_before_end = 3
	flow.offer(_challenge())
	flow.accept(driver)
	var early: Dictionary = flow.finish()
	_expect(not bool(early.get("ok", true)), "a duel that has not ended cannot be closed")
	_expect(flow.state == Flow.STATE_DUEL_PENDING, "the flow stays in the duel state after an early finish")

func _test_choosing_outside_a_duel_is_refused() -> void:
	var flow = Flow.new()
	_expect(not bool(flow.choose("idle:end").get("ok", true)), "choosing with no duel running is refused")
	flow.offer(_challenge())
	_expect(not bool(flow.choose("idle:end").get("ok", true)), "choosing before the challenge is accepted is refused")

func _test_a_refused_choice_keeps_the_duel_running() -> void:
	var flow = Flow.new()
	flow.offer(_challenge())
	flow.accept(FakeDriver.new())
	var refused: Dictionary = flow.choose("idle:set:9")
	_expect(not bool(refused.get("ok", true)), "a choice the prompt does not offer is refused")
	_expect(flow.state == Flow.STATE_DUEL_PENDING, "a refused choice leaves the duel running")

func _test_an_unfinished_result_is_not_a_win() -> void:
	# A driver that reports ended without an outcome must not be read as a win.
	var flow = Flow.new()
	var driver = FakeDriver.new()
	driver.prompts_before_end = 1
	flow.offer(_challenge())
	flow.accept(driver)
	driver.choose("idle:end")
	driver._outcome = Seam.OUTCOME_UNFINISHED
	var finished: Dictionary = flow.finish()
	_expect(not bool(finished.get("ok", true)), "an ended duel with no outcome is refused rather than counted")
	_expect(flow.state == Flow.STATE_ERROR, "the flow reports an error rather than a win")

func _test_the_view_carries_no_raw_engine_state() -> void:
	var flow = Flow.new()
	flow.offer(_challenge())
	flow.accept(FakeDriver.new())
	var view: Dictionary = flow.view()
	var duel: Dictionary = view["duel"]
	_expect(not duel.has("events"), "the mission layer's view carries no raw engine events")
	_expect(duel.get("dropped", []) == [], "the driver stayed inside the seam")
	_expect(view["flow_state"] == Flow.STATE_DUEL_PENDING, "the flow state is reported alongside the duel state")
