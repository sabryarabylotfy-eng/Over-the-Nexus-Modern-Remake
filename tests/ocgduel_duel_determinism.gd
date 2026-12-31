extends SceneTree
## One seed, two runs, one duel.
##
## The controller shuffles the presented candidate order so the field cannot
## infer deck order from it, which means a policy sees a list that is not the
## engine's own order. This test plays the same seed twice with fresh
## controllers - each run gets its own permutation - and compares the bytes the
## seats actually submitted, prompt by prompt. If a choice is resolved by
## presented position instead of by card, the two streams diverge here even when
## every chosen card code looks identical; that is exactly the gap the earlier
## comparison of chosen codes missed.
##
## Needs the built extension and the ignored res://ocg/ data staged, exactly like
## tests/ocgduel_opponent_duel_in_project.gd.
##
## Run: godot --headless --path . --script res://tests/ocgduel_duel_determinism.gd -- --seed=11

const Controller = preload("res://scripts/duel_controller.gd")
const Opponent = preload("res://scripts/duel_opponent.gd")
const DuelStatus = preload("res://scripts/ocg_duel_status.gd")

const DECK := [46986414,46986414,46986414,46986414,46986414, 55144522,55144522,55144522, 83764718,83764718, 26202165,26202165,26202165, 54652250,54652250, 89631139,89631139,89631139,89631139,89631139, 46986414,46986414,46986414,46986414,46986414, 55144522,55144522, 26202165,26202165,26202165, 54652250,54652250,54652250, 89631139,89631139,89631139, 46986414,46986414,46986414, 55144522,55144522,55144522]

const MAX_CYCLES := 20000
const STALL_LIMIT := 400

func _initialize() -> void:
	call_deferred("_run")

func _fail(reason: String) -> void:
	push_error("DUEL DETERMINISM TEST FAILED: " + reason)
	print("RESULT: duel determinism failed — " + reason)
	quit(1)

func _seed_from_args() -> int:
	var value := 11
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="):
			value = int(arg.substr(7))
	return value

## Seat 0's policy for this test: keyed on card code and option id, never on a
## position in the presented list, so the harness cannot add variance of its own.
func _seat_zero_choice(controller: Object) -> Dictionary:
	var view: Dictionary = controller.ui_state()
	var options: Array = view.get("options", [])
	if options.is_empty():
		return {"ok": false, "reason": "the prompt offered nothing"}
	var kind := str(view.get("prompt_kind", ""))
	var prompt_id := int(view.get("prompt_id", 0))
	if kind == "select_card" or kind == "select_tribute" or kind == "select_unselect":
		var flags: Dictionary = view.get("flags", {})
		var minimum := int(flags.get("min", 1))
		var maximum := int(flags.get("max", 1))
		var selection: Array = view.get("selection", [])
		var submit := ""
		var cancel := ""
		var candidates: Array = []
		for option in options:
			match str(option.get("kind", "")):
				"submit": submit = str(option["id"])
				"cancel": cancel = str(option["id"])
				"card", "unselect": candidates.append(option)
		if kind == "select_card" and selection.size() >= minimum and not submit.is_empty():
			return controller.choose(submit, prompt_id)
		if kind == "select_tribute":
			var released := 0
			for option in candidates:
				if selection.has(int(option.get("index", -1))):
					released += int(option.get("entry", {}).get("release", 0))
			if released >= minimum and not submit.is_empty():
				return controller.choose(submit, prompt_id)
		if selection.size() >= maximum and not submit.is_empty():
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
	var best_id := ""
	for option in options:
		var candidate_id := str(option.get("id", ""))
		if candidate_id > best_id:
			best_id = candidate_id
	return controller.choose(best_id, prompt_id)

## Play one full duel and return the bytes each seat submitted.
func _play(seed_value: int) -> Dictionary:
	if not ClassDB.class_exists("OCGDuel"):
		return {"ok": false, "error": "the OCGDuel extension class is not registered in this project"}
	var scripts_path := ProjectSettings.globalize_path("res://ocg/scripts")
	var cards_path := ProjectSettings.globalize_path("res://ocg/cards.bin")
	if not DirAccess.dir_exists_absolute(scripts_path) or not FileAccess.file_exists(cards_path):
		return {"ok": false, "error": "the pinned OCG data is not staged under res://ocg/"}
	var duel: Object = ClassDB.instantiate("OCGDuel")
	if duel == null or not bool(duel.call("open", seed_value, scripts_path, cards_path)):
		return {"ok": false, "error": "the native duel failed to open"}
	var deck := PackedInt32Array(DECK)
	if not bool(duel.call("add_deck", 0, deck)) or not bool(duel.call("add_deck", 1, deck)):
		return {"ok": false, "error": "the native core rejected the test deck"}
	duel.call("start")
	if not bool(duel.call("seat_open", seed_value)):
		return {"ok": false, "error": "the native seat host failed to open"}

	var shared_status = DuelStatus.new()
	var controllers: Array = [Controller.new(), Controller.new()]
	for seat in range(2):
		if not bool(controllers[seat].attach(duel, seat, shared_status)):
			return {"ok": false, "error": "seat %d controller could not attach: %s" % [seat, controllers[seat].message]}
	var opponent = Opponent.new()
	var answered: Array[int] = [0, 0]
	var presented: Array[String] = []
	var stall := 0
	var cycles := 0
	var ended := false
	var stop_reason := ""
	while cycles < MAX_CYCLES:
		cycles += 1
		var progressed := false
		for seat in range(2):
			var controller = controllers[seat]
			var view: Dictionary = controller.poll()
			var state_name := str(view.get("state", ""))
			if state_name == Controller.STATE_ERROR or state_name == Controller.STATE_UNAVAILABLE:
				return {"ok": false, "error": "seat %d stopped safely instead of playing: %s" % [seat, str(view.get("message", ""))]}
			if state_name == Controller.STATE_ENDED:
				ended = true
				break
			if state_name == Controller.STATE_UNSUPPORTED:
				return {"ok": false, "error": "seat %d met an unsupported prompt family: %s" % [seat, str(view.get("message", ""))]}
			if state_name != Controller.STATE_AWAITING_CHOICE:
				continue
			progressed = true
			if str(view.get("prompt_kind", "")) == "select_card":
				var signature: Array = []
				for option in view.get("options", []):
					if str(option.get("kind", "")) == "card":
						signature.append(str(int(option.get("entry", {}).get("code", 0))))
				presented.append("|".join(signature))
			if seat == 1:
				var turn: Dictionary = opponent.take_turn(controller)
				if not bool(turn.get("ok", false)):
					return {"ok": false, "error": "the opponent refused a %s prompt: %s" % [str(view.get("prompt_kind", "")), str(turn.get("reason", ""))]}
				answered[1] += int(turn.get("actions", 0))
			else:
				var choice: Dictionary = _seat_zero_choice(controller)
				if not bool(choice.get("ok", false)):
					return {"ok": false, "error": "seat 0 could not answer a %s prompt: %s" % [str(view.get("prompt_kind", "")), str(choice.get("error", choice.get("reason", "")))]}
				answered[0] += 1
		if ended:
			break
		if progressed:
			stall = 0
		else:
			stall += 1
			if stall >= STALL_LIMIT:
				stop_reason = "the engine stopped asking either seat for %d cycles" % STALL_LIMIT
				break
	if not ended:
		return {"ok": false, "error": stop_reason if not stop_reason.is_empty() else "the duel did not reach a terminal state"}
	var status: Dictionary = shared_status.to_ui()
	return {
		"ok": true,
		"error": "",
		"seat0": controllers[0].response_log.duplicate(),
		"seat1": controllers[1].response_log.duplicate(),
		"presented": presented,
		"cycles": cycles,
		"answers": answered,
		"winner": int(status.get("winner", -1)),
		"turn": int(status.get("turn", 0)),
	}

func _first_difference(left: Array, right: Array) -> int:
	for index in range(mini(left.size(), right.size())):
		if str(left[index]) != str(right[index]):
			return index
	return -1 if left.size() == right.size() else mini(left.size(), right.size())

func _run() -> void:
	var seed_value := _seed_from_args()
	var first: Dictionary = _play(seed_value)
	if not bool(first.get("ok", false)):
		_fail("the first run did not finish: " + str(first.get("error", "")))
		return
	# The controller seeds its presentation shuffle from the clock, so the second
	# run needs a moment to get a different permutation - otherwise both runs are
	# shown the same order and this test proves nothing.
	await create_timer(0.05).timeout
	var second: Dictionary = _play(seed_value)
	if not bool(second.get("ok", false)):
		_fail("the second run did not finish: " + str(second.get("error", "")))
		return

	var seat0_difference := _first_difference(first["seat0"], second["seat0"])
	var seat1_difference := _first_difference(first["seat1"], second["seat1"])
	var shuffled := 0
	var first_presented: Array = first["presented"]
	var second_presented: Array = second["presented"]
	for index in range(mini(first_presented.size(), second_presented.size())):
		if str(first_presented[index]) != str(second_presented[index]):
			shuffled += 1

	print("RUN A: cycles=%d answered=%s winner=%d turn=%d submitted=%d/%d" % [int(first["cycles"]), str(first["answers"]), int(first["winner"]), int(first["turn"]), first["seat0"].size(), first["seat1"].size()])
	print("RUN B: cycles=%d answered=%s winner=%d turn=%d submitted=%d/%d" % [int(second["cycles"]), str(second["answers"]), int(second["winner"]), int(second["turn"]), second["seat0"].size(), second["seat1"].size()])
	print("PRESENTED: %d of %d card prompts were shown in a different order" % [shuffled, mini(first_presented.size(), second_presented.size())])
	print("SUBMITTED: seat0 first difference=%d seat1 first difference=%d" % [seat0_difference, seat1_difference])

	if shuffled == 0:
		_fail("the two runs were shown identical candidate orders, so this run proves nothing")
		return
	if seat0_difference != -1:
		_fail("seat 0 submitted different bytes on the same seed at index %d (%s vs %s)" % [seat0_difference, str(first["seat0"][seat0_difference]), str(second["seat0"][seat0_difference])])
		return
	if seat1_difference != -1:
		_fail("seat 1 submitted different bytes on the same seed at index %d (%s vs %s)" % [seat1_difference, str(first["seat1"][seat1_difference]), str(second["seat1"][seat1_difference])])
		return
	if int(first["cycles"]) != int(second["cycles"]) or str(first["answers"]) != str(second["answers"]):
		_fail("the two runs played different duels: %d/%s against %d/%s" % [int(first["cycles"]), str(first["answers"]), int(second["cycles"]), str(second["answers"])])
		return
	if int(first["winner"]) != int(second["winner"]) or int(first["turn"]) != int(second["turn"]):
		_fail("the two runs ended differently: winner %d turn %d against winner %d turn %d" % [int(first["winner"]), int(first["turn"]), int(second["winner"]), int(second["turn"])])
		return
	print("DETERMINISM PASSED: seed=%d cycles=%d answered=%s winner=%d seat0_submits=%d seat1_submits=%d shuffled_prompts=%d" % [seed_value, int(first["cycles"]), str(first["answers"]), int(first["winner"]), first["seat0"].size(), first["seat1"].size(), shuffled])
	quit(0)
