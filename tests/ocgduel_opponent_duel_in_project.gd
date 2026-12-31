extends SceneTree
## A real duel, played to a result, with both seats acting.
##
## Seat 0 is driven by a deliberately different policy from seat 1's: it takes
## the last legal action and the highest-code cards, so a defect in the
## opponent's preference order cannot hide behind the same code running twice.
## Seat 1 is driven by DuelOpponent through DuelController, which is the path the
## field uses.
##
## What this asserts, and nothing more:
##   1. the duel reaches a terminal engine state with both seats answering;
##   2. the result and the LP are read from the engine's own notifications, not
##      from the board;
##   3. seat 0's projection never learns a seat-1 hand identity while the
##      opponent is playing.
##
## Needs the built extension and the ignored res://ocg/ data staged, exactly like
## tests/ocgduel_full_duel_in_project.gd.
##
## Run: godot --headless --path . --script res://tests/ocgduel_opponent_duel_in_project.gd -- --seed=11

const Controller = preload("res://scripts/duel_controller.gd")
const Opponent = preload("res://scripts/duel_opponent.gd")
const FieldProjection = preload("res://scripts/ocg_field_projection.gd")
const DuelStatus = preload("res://scripts/ocg_duel_status.gd")

const DECK := [46986414,46986414,46986414,46986414,46986414, 55144522,55144522,55144522, 83764718,83764718, 26202165,26202165,26202165, 54652250,54652250, 89631139,89631139,89631139,89631139,89631139, 46986414,46986414,46986414,46986414,46986414, 55144522,55144522, 26202165,26202165,26202165, 54652250,54652250,54652250, 89631139,89631139,89631139, 46986414,46986414,46986414, 55144522,55144522,55144522]

const MAX_CYCLES := 20000
const STALL_LIMIT := 400

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _fail(reason: String) -> void:
	push_error("OPPONENT DUEL TEST FAILED: " + reason)
	print("RESULT: opponent duel failed — " + reason)
	quit(1)

func _expect(condition: bool, label: String) -> void:
	if condition:
		print("PASS: " + label)
		return
	failures += 1
	print("FAIL: " + label)

func _seed_from_args() -> int:
	var value := 11
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="):
			value = int(arg.substr(7))
	return value

## Seat 0's policy: the last offered option, and the highest card codes. It is
## intentionally the opposite end of DuelOpponent's rules.
func _human_side_choice(controller: Object) -> Dictionary:
	var view: Dictionary = controller.ui_state()
	var options: Array = view.get("options", [])
	if options.is_empty():
		return {"ok": false, "reason": "the prompt offered nothing"}
	var kind := str(view.get("prompt_kind", ""))
	var prompt_id := int(view.get("prompt_id", 0))
	if kind == "select_card" or kind == "select_tribute":
		var flags: Dictionary = view.get("flags", {})
		var minimum := int(flags.get("min", 1))
		var selection: Array = view.get("selection", [])
		var submit := ""
		var cancel := ""
		var candidates: Array = []
		for option in options:
			match str(option.get("kind", "")):
				"submit": submit = str(option["id"])
				"cancel": cancel = str(option["id"])
				"card": candidates.append(option)
		if kind == "select_card" and selection.size() >= minimum and not submit.is_empty():
			return controller.choose(submit, prompt_id)
		if kind == "select_tribute":
			var released := 0
			for option in candidates:
				if selection.has(int(option.get("index", -1))):
					released += int(option.get("entry", {}).get("release", 0))
			if released >= minimum and not submit.is_empty():
				return controller.choose(submit, prompt_id)
		if selection.size() >= int(flags.get("max", 1)) and not submit.is_empty():
			return controller.choose(submit, prompt_id)
		var best := {}
		for option in candidates:
			if selection.has(int(option.get("index", -1))):
				continue
			if best.is_empty() or int(option.get("entry", {}).get("code", 0)) > int(best.get("entry", {}).get("code", 0)):
				best = option
		if best.is_empty():
			if not cancel.is_empty():
				return controller.choose(cancel, prompt_id)
			return {"ok": false, "reason": "no further card could be chosen"}
		return controller.choose(str(best["id"]), prompt_id)
	# Keyed on the option id rather than its position: this policy is deliberately
	# the opposite end of the opponent's rules, but it must not introduce variance
	# of its own into a duel that is supposed to be reproducible from its seed.
	var best_id := ""
	for option in options:
		var candidate_id := str(option.get("id", ""))
		if candidate_id > best_id:
			best_id = candidate_id
	if best_id.is_empty():
		return {"ok": false, "reason": "the prompt offered nothing"}
	return controller.choose(best_id, prompt_id)

func _run() -> void:
	var seed_value := _seed_from_args()
	if not ClassDB.class_exists("OCGDuel"):
		print("SKIPPED: the OCGDuel extension class is not registered in this project")
		quit(0)
		return
	var scripts_path := ProjectSettings.globalize_path("res://ocg/scripts")
	var cards_path := ProjectSettings.globalize_path("res://ocg/cards.bin")
	if not DirAccess.dir_exists_absolute(scripts_path) or not FileAccess.file_exists(cards_path):
		print("SKIPPED: the pinned OCG data is not staged under res://ocg/")
		quit(0)
		return

	var duel: Object = ClassDB.instantiate("OCGDuel")
	if duel == null or not bool(duel.call("open", seed_value, scripts_path, cards_path)):
		_fail("the native duel failed to open")
		return
	var deck := PackedInt32Array(DECK)
	if not bool(duel.call("add_deck", 0, deck)) or not bool(duel.call("add_deck", 1, deck)):
		_fail("the native core rejected the test deck")
		return
	duel.call("start")
	if not bool(duel.call("seat_open", seed_value)):
		_fail("the native seat host failed to open")
		return

	# One status shared by both seats, because the native seat view delivers a
	# public notification once, to whichever seat asked for the pumped batch.
	var shared_status = DuelStatus.new()
	var controllers: Array = [Controller.new(), Controller.new()]
	for seat in range(2):
		if not bool(controllers[seat].attach(duel, seat, shared_status)):
			_fail("seat %d controller could not attach: %s" % [seat, controllers[seat].message])
			return
	var opponent = Opponent.new()
	var projection = FieldProjection.new()

	var answered: Array[int] = [0, 0]
	var refused_choices: Array[int] = [0, 0]
	var families: Dictionary = {}
	var stall := 0
	var cycles := 0
	var ended := false
	var redaction_checks := 0
	var redaction_failures := 0
	var stop_reason := ""
	var result_view: Dictionary = {}

	while cycles < MAX_CYCLES:
		cycles += 1
		var progressed := false
		for seat in range(2):
			var controller = controllers[seat]
			var view: Dictionary = controller.poll()
			var state_name := str(view.get("state", ""))
			if state_name == Controller.STATE_ERROR or state_name == Controller.STATE_UNAVAILABLE:
				_fail("seat %d stopped safely instead of playing: %s" % [seat, str(view.get("message", ""))])
				return
			if state_name == Controller.STATE_ENDED:
				ended = true
				result_view = view
				break
			if state_name == Controller.STATE_UNSUPPORTED:
				stop_reason = "seat %d met an unsupported prompt family: %s" % [seat, str(view.get("message", ""))]
				break
			if state_name != Controller.STATE_AWAITING_CHOICE:
				continue
			progressed = true
			var kind := str(view.get("prompt_kind", ""))
			families[kind] = int(families.get(kind, 0)) + 1
			var choice: Dictionary
			if seat == 1:
				var turn: Dictionary = opponent.take_turn(controller)
				if not bool(turn.get("ok", false)):
					stop_reason = "the opponent refused a %s prompt: %s" % [kind, str(turn.get("reason", ""))]
					break
				choice = {"ok": true}
				answered[1] += int(turn.get("actions", 0))
			else:
				choice = _human_side_choice(controller)
				answered[0] += 1
			if not bool(choice.get("ok", false)):
				refused_choices[seat] += 1
				stop_reason = "seat %d could not answer a %s prompt: %s" % [seat, kind, str(choice.get("error", choice.get("reason", "")))]
				break
		if not stop_reason.is_empty():
			break
		if ended:
			break
		# Seat 0 must never learn a seat-1 hand identity while the opponent plays.
		if cycles % 25 == 0:
			var snapshot: Dictionary = projection.snapshot(duel, 0)
			if bool(snapshot.get("ok", false)):
				redaction_checks += 1
				var rival: Dictionary = snapshot.get("state", {}).get("rival", {})
				for code in rival.get("hand", []):
					if int(code) != 0:
						redaction_failures += 1
						break
		if progressed:
			stall = 0
		else:
			stall += 1
			if stall >= STALL_LIMIT:
				stop_reason = "the engine stopped asking either seat for %d cycles" % STALL_LIMIT
				break

	var status: Dictionary = shared_status.to_ui()
	print("STATUS: turn=%d phase=%s turn_player=%d lp=%s reported=%s winner=%d ended=%s" % [
		int(status.get("turn", 0)), str(status.get("phase", "")), int(status.get("turn_player", -1)),
		str(status.get("lp", [])), str(status.get("lp_reported", [])),
		int(status.get("winner", -1)), str(bool(status.get("ended", false))),
	])
	print("PLAY: cycles=%d answered_seat0=%d answered_seat1=%d families=%s" % [cycles, answered[0], answered[1], str(families)])
	print("REDACTION: seat0 snapshots checked=%d failures=%d" % [redaction_checks, redaction_failures])

	if not stop_reason.is_empty():
		_fail(stop_reason)
		return
	_expect(ended, "the duel reached a terminal engine state with both seats acting")
	_expect(answered[0] > 0 and answered[1] > 0, "both seats answered engine prompts")
	_expect(refused_choices[0] == 0 and refused_choices[1] == 0, "no seat named an action its prompt had not offered")
	_expect(int(status.get("turn", 0)) > 0, "the turn counter came from the engine's own new-turn notifications")
	_expect(not str(status.get("phase", "")).is_empty(), "the phase came from the engine's own new-phase notifications")
	var reported: Array = status.get("lp_reported", [false, false])
	var lp: Array = status.get("lp", [8000, 8000])
	_expect(bool(reported[0]) or bool(reported[1]), "the engine reported a real LP value for at least one player")
	_expect(int(lp[0]) != 8000 or int(lp[1]) != 8000, "the reported LP changed during the duel, so it is not the starting constant")
	var winner := int(status.get("winner", -1))
	_expect(winner >= 0 and winner <= 2, "the winner came from the engine's own win notification")
	_expect(redaction_checks > 0 and redaction_failures == 0, "seat 0 never saw a seat-1 hand identity while the opponent played")

	if failures > 0:
		_fail("%d assertion(s) failed" % failures)
		return
	print("OPPONENT DUEL PASSED: seed=%d winner=%d turns=%d seat1_answers=%d" % [seed_value, winner, int(status.get("turn", 0)), answered[1]])
	quit(0)
