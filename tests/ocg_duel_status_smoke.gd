extends SceneTree
## The public duel status: LP, turn, phase and result.
##
## Two things are checked here, and the second one is the reason this file
## exists. First, each notification shape is read correctly and a malformed one
## fails closed. Second, ONE status object is shared by both seats, because the
## native seat view hands each public notification to whichever seat asked for
## the pumped batch - a public notification is delivered once, to one seat. Two
## independent readers each see half the duel, which is exactly what the first
## real run reported: no LP and no winner, in a duel that had plainly ended.
##
## Run: godot --headless --path . --script res://tests/ocg_duel_status_smoke.gd

const Status = preload("res://scripts/ocg_duel_status.gd")
const Controller = preload("res://scripts/duel_controller.gd")

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _fail(reason: String) -> void:
	push_error("DUEL STATUS TEST FAILED: " + reason)
	print("RESULT: duel status failed — " + reason)
	quit(1)

func _expect(condition: bool, label: String) -> void:
	if condition:
		print("PASS: " + label)
		return
	failures += 1
	print("FAIL: " + label)

func _frame(message_type: int, body: PackedByteArray) -> PackedByteArray:
	var payload := PackedByteArray([message_type])
	payload.append_array(body)
	var frame := PackedByteArray()
	frame.resize(4)
	frame.encode_u32(0, payload.size())
	frame.append_array(payload)
	return frame

func _u32(value: int) -> PackedByteArray:
	var bytes := PackedByteArray()
	bytes.resize(4)
	bytes.encode_u32(0, value)
	return bytes

## A stand-in duel that hands back queued batches, so a controller can be fed
## one seat's half of a real notification stream.
class FakeDuel:
	extends RefCounted
	var batches: Array[PackedByteArray] = []
	var pending_prompt_id := 0
	var pending_prompt_seat := -1
	var next_prompt_id := 100

	func seat_view(seat: int) -> Dictionary:
		var batch: PackedByteArray = batches.pop_front() if not batches.is_empty() else PackedByteArray()
		var prompt_id := 0
		if batch.size() >= 6:
			var message_type := int(batch[4])
			var prompt_types := [8, 10, 11, 12, 13, 14, 15, 16, 18, 19, 20, 21, 22, 23, 24, 25, 26, 132, 140, 141, 142, 143]
			if prompt_types.has(message_type):
				prompt_id = next_prompt_id
				next_prompt_id += 1
				pending_prompt_id = prompt_id
				pending_prompt_seat = int(batch[5])
		return {"ok": true, "bytes": batch, "prompt_id": prompt_id, "is_retry": false, "seat": seat, "error": ""}

	func seat_answer(seat: int, prompt_id: int, data: PackedByteArray) -> int:
		if seat != pending_prompt_seat or prompt_id != pending_prompt_id:
			return 3
		pending_prompt_id = 0
		pending_prompt_seat = -1
		return 0

# ---------------------------------------------------------------- shapes

func _run_shape_checks() -> void:
	var status = Status.new()
	_expect(status.lp == [8000, 8000] and status.lp_reported == [false, false], "LP starts at the host's documented 8000 and is not reported yet")
	_expect(status.turn == 0 and status.phase.is_empty() and not status.ended, "a fresh status claims nothing")

	_expect(status.apply(40, PackedByteArray([0])), "a new-turn notification is accepted")
	_expect(status.turn == 1 and status.turn_player == 0, "a new-turn notification counts the turn and names the turn player")
	_expect(status.apply(40, PackedByteArray([1])) and status.turn == 2, "a second new-turn notification advances the count")

	_expect(status.apply(41, PackedByteArray([0x04, 0x00])), "a new-phase notification is accepted")
	_expect(status.phase == "main1", "the phase name comes from the engine's own phase bit")
	_expect(status.apply(41, PackedByteArray([0x00, 0x01])) and status.phase == "main2", "a later phase replaces the earlier one")

	# Damage is a delta: the engine already subtracted it from its own state.
	_expect(status.apply(91, _damage_body(1, 1200)), "a damage notification is accepted")
	_expect(status.lp[1] == 6800 and status.lp_reported[1], "damage is subtracted from the named player's LP")
	_expect(status.lp[0] == 8000 and not status.lp_reported[0], "the other player's LP is untouched")

	_expect(status.apply(92, _damage_body(1, 500)), "a recover notification is accepted")
	_expect(status.lp[1] == 7300, "a recovery is added to the named player's LP")

	_expect(status.apply(100, _damage_body(0, 300)), "a cost notification is accepted")
	_expect(status.lp[0] == 7700, "a paid cost is subtracted from the named player's LP")

	# LPUPDATE is the engine's exact resulting value, not a delta.
	_expect(status.apply(94, _damage_body(0, 100)), "an exact LP update is accepted")
	_expect(status.lp[0] == 100, "an exact LP update replaces the tracked value instead of adding to it")
	_expect(status.apply(91, _damage_body(0, 5000)) and status.lp[0] == 0, "LP is floored at zero rather than going negative")

	_expect(status.apply(5, PackedByteArray([0, 1])), "a win notification is accepted")
	_expect(status.ended and status.winner == 1, "the winner comes from the engine's own win notification")
	_expect(status.result_line(0) == "DUEL OVER — RIVAL WINS" and status.result_line(1) == "DUEL OVER — YOU WIN", "the result line is written from the viewer's side")
	_expect(status.summary(0).find("Turn 2") >= 0, "the summary line carries the turn and phase")

	var draw = Status.new()
	draw.apply(5, PackedByteArray([0, 2]))
	_expect(draw.result_line(0) == "DUEL OVER — DRAW", "a drawn duel says so")

	var unrelated = Status.new()
	_expect(unrelated.apply(90, PackedByteArray([0, 1, 2, 3])), "a frame this reader does not own is ignored, not refused")
	_expect(unrelated.frames_applied == 0, "an ignored frame changes nothing")

# ---------------------------------------------------------------- malformed

func _damage_body(player: int, amount: int) -> PackedByteArray:
	var body := PackedByteArray([player])
	body.append_array(_u32(amount))
	return body

func _run_malformed_checks() -> void:
	var status = Status.new()
	_expect(not status.apply(91, PackedByteArray([0, 1, 2])), "a short damage frame is refused")
	_expect(status.last_error.find("MSG_DAMAGE") >= 0, "the refusal names the frame it could not read")
	_expect(not status.apply(94, PackedByteArray([2, 0, 0, 0, 0])), "an LP update for a player other than 0 or 1 is refused")
	_expect(not status.apply(40, PackedByteArray()), "an empty new-turn frame is refused")
	_expect(not status.apply(41, PackedByteArray([0x03, 0x00])), "an unknown phase bit is refused rather than named")
	_expect(not status.apply(5, PackedByteArray([0])), "a win frame without a winner is refused")
	_expect(not status.apply(5, PackedByteArray([0, 3])), "a win frame naming a player other than 0, 1 or 2 is refused")
	_expect(not status.apply(92, _damage_body(0, 0)), "a zero recovery is refused")

# ------------------------------------------------- the split-delivery fix

func _run_sharing_checks() -> void:
	# What the real seat surface does: one seat's view carries the damage, the
	# other's carries the win. A shared status has both; two private ones do not.
	var seat0_duel := FakeDuel.new()
	seat0_duel.batches.append(_frame(91, _damage_body(0, 1500)))
	seat0_duel.batches.append(_frame(40, PackedByteArray([0])))
	var seat1_duel := FakeDuel.new()
	seat1_duel.batches.append(_frame(94, _damage_body(0, 6500)))
	seat1_duel.batches.append(_frame(5, PackedByteArray([0, 1])))

	var shared = Status.new()
	var shared0 = Controller.new()
	var shared1 = Controller.new()
	shared0.attach(seat0_duel, 0, shared)
	shared1.attach(seat1_duel, 1, shared)
	shared0.poll()
	shared0.poll()
	shared1.poll()
	shared1.poll()
	_expect(shared.lp_reported[0] and shared.lp[0] == 6500, "a shared status keeps the LP that only one seat's view carried")
	_expect(shared.ended and shared.winner == 1, "a shared status keeps the result that only the other seat's view carried")
	_expect(shared.turn == 1, "a shared status keeps the turn that the first seat's view carried")

	# The bug this replaces, kept as a check so the sharing assertion above is
	# not vacuous: two private statuses are each missing the other's half.
	var private0_duel := FakeDuel.new()
	private0_duel.batches.append(_frame(91, _damage_body(0, 1500)))
	var private1_duel := FakeDuel.new()
	private1_duel.batches.append(_frame(5, PackedByteArray([0, 1])))
	var private0 = Controller.new()
	var private1 = Controller.new()
	private0.attach(private0_duel, 0)
	private1.attach(private1_duel, 1)
	private0.poll()
	private1.poll()
	var first: Dictionary = private0.status_view()
	var second: Dictionary = private1.status_view()
	_expect(not bool(first.get("ended", true)), "a private seat-0 status alone never sees the result")
	_expect(not bool(second.get("lp_reported", [true, true])[0]), "a private seat-1 status alone never sees the damage")
	print("SELF-CHECK SPLIT DELIVERY: two private readers each miss the other seat's half, which is what the real run reported")

func _run() -> void:
	_run_shape_checks()
	_run_malformed_checks()
	_run_sharing_checks()
	if failures > 0:
		_fail("%d assertion(s) failed" % failures)
		return
	print("DUEL STATUS TESTS PASSED: LP, turn, phase and result are read from the engine's own notifications, and both seats feed one status.")
	quit(0)
