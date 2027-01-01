extends SceneTree
## Seat 1's decision layer, without a duel and without the native extension.
##
## The property this file exists to prove is narrow: the opponent may only ever
## name an option id the prompt it was handed actually offered, and it refuses a
## prompt family it has no rule for instead of guessing. Everything else here
## checks the preference order, not whether the preference is good.
##
## Run: godot --headless --path . --script res://tests/duel_opponent_smoke.gd

const Opponent = preload("res://scripts/duel_opponent.gd")

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _fail(reason: String) -> void:
	push_error("OPPONENT TEST FAILED: " + reason)
	print("RESULT: opponent failed — " + reason)
	quit(1)

func _expect(condition: bool, label: String) -> void:
	if condition:
		print("PASS: " + label)
		return
	failures += 1
	print("FAIL: " + label)

# ---------------------------------------------------------------- fake host

## A stand-in controller with its own copy of the rule that matters: an id is
## accepted only when the current prompt offered it and the prompt id matches.
## It is written independently of DuelController so the opponent is checked
## against the rule, not against the same code twice.
class FakeController:
	extends RefCounted
	var current: Dictionary = {}
	var answers: Array[String] = []
	var toggles: Array[String] = []
	var toggle_views: Dictionary = {}
	var refused: Array[String] = []

	func ui_state() -> Dictionary:
		return current

	func choose(option_id: String, prompt_id: int) -> Dictionary:
		var offered: Array[String] = []
		for option in current.get("options", []):
			offered.append(str(option.get("id", "")))
		if int(prompt_id) != int(current.get("prompt_id", 0)) or not offered.has(option_id):
			refused.append(option_id)
			return {"ok": false, "error": "%s is not offered by prompt %d" % [option_id, int(prompt_id)]}
		if toggle_views.has(option_id):
			toggles.append(option_id)
			current = toggle_views[option_id]
			return {"ok": true, "toggled": true}
		answers.append(option_id)
		current = {"state": "ready", "prompt_id": 0, "options": []}
		return {"ok": true, "toggled": false}

# ---------------------------------------------------------------- fixtures

func _option(id: String, kind: String, code: int = 0, index: int = 0, release: int = 0) -> Dictionary:
	var entry := {}
	if code > 0:
		entry["code"] = code
	if release > 0:
		entry["release"] = release
	return {"id": id, "kind": kind, "action_type": -1, "index": index, "entry": entry}

func _view(kind: String, options: Array, flags: Dictionary = {}, prompt_id: int = 41, selection: Array = []) -> Dictionary:
	return {
		"state": "awaiting_choice",
		"prompt_id": prompt_id,
		"prompt_kind": kind,
		"options": options,
		"flags": flags,
		"selection": selection,
		"prompt": {"kind": kind},
	}

func _ids(view: Dictionary) -> Array[String]:
	var ids: Array[String] = []
	for option in view.get("options", []):
		ids.append(str(option.get("id", "")))
	return ids

# ---------------------------------------------------------------- the guard

## The one check every decision has to survive. Isolated so a fabricated id can
## be fed to it on purpose: if this ever stops reporting the injection, the
## whole file has stopped testing anything.
func _offered(view: Dictionary, option_id: String) -> bool:
	return _ids(view).has(option_id)

func _run_self_checks() -> void:
	var view := _view("battle", [_option("battle:attack:0", "attack", 46986414)])
	if not _offered(view, "battle:attack:0"):
		_fail("the offer guard rejected an id the prompt offered")
		return
	if _offered(view, "battle:attack:1"):
		_fail("the offer guard accepted an id the prompt never offered")
		return
	print("SELF-CHECK OFFER GUARD: an offered id passes, a fabricated one is reported")

	# The fake host must refuse a fabricated id too, or a fabrication test below
	# would pass for the wrong reason.
	var fake := FakeController.new()
	fake.current = view
	var refused: Dictionary = fake.choose("battle:attack:1", 41)
	if bool(refused.get("ok", true)) or fake.refused.size() != 1:
		_fail("the fake host accepted an id its prompt never offered")
		return
	var stale: Dictionary = fake.choose("battle:attack:0", 40)
	if bool(stale.get("ok", true)):
		_fail("the fake host accepted an action for a different prompt id")
		return
	print("SELF-CHECK FAKE HOST: a fabricated id and a stale prompt id are both refused")

# ---------------------------------------------------------------- preference

func _run_preference_checks() -> void:
	var opponent = Opponent.new()

	# Board development before battle.
	var idle := _view("idle", [
		_option("idle:to_battle:0", "to_battle"),
		_option("idle:set_monster:0", "set_monster", 100, 0),
		_option("idle:summon:0", "summon", 46986414, 0),
	], {"to_battle": true, "to_end": true})
	_expect(str(opponent.decide(idle).get("option_id", "")) == "idle:summon:0", "an idle prompt summons before it sets or attacks")

	var set_only := _view("idle", [
		_option("idle:to_end:0", "to_end"),
		_option("idle:set_spell_trap:0", "set_spell_trap", 55144522, 0),
	], {"to_end": true})
	_expect(str(opponent.decide(set_only).get("option_id", "")) == "idle:set_spell_trap:0", "an idle prompt sets a card when it cannot summon")

	var end_only := _view("idle", [_option("idle:to_end:0", "to_end")], {"to_end": true})
	_expect(str(opponent.decide(end_only).get("option_id", "")) == "idle:to_end:0", "an idle prompt with nothing to develop ends the phase")

	var battle := _view("battle", [
		_option("battle:to_end:0", "to_end"),
		_option("battle:attack:0", "attack", 46986414, 0),
	], {"to_main2": false, "to_end": true})
	_expect(str(opponent.decide(battle).get("option_id", "")) == "battle:attack:0", "a battle prompt attacks before it ends")

	var no_attacker := _view("battle", [_option("battle:to_main2:0", "to_main2")], {"to_main2": true})
	_expect(str(opponent.decide(no_attacker).get("option_id", "")) == "battle:to_main2:0", "a battle prompt with no attacker advances to main 2")

	var chain := _view("chain", [
		_option("chain:activate:0", "activate", 83764718, 0),
		_option("chain:pass", "pass"),
	], {"forced": false})
	_expect(str(opponent.decide(chain).get("option_id", "")) == "chain:pass", "a free chain is declined")

	var forced := _view("chain", [_option("chain:activate:0", "activate", 83764718, 0)], {"forced": true})
	_expect(str(opponent.decide(forced).get("option_id", "")) == "chain:activate:0", "a forced chain takes its first link")

	var effect := _view("effectyn", [_option("effectyn:yes", "yes"), _option("effectyn:no", "no")])
	_expect(str(opponent.decide(effect).get("option_id", "")) == "effectyn:no", "an optional effect is declined")

	var option_prompt := _view("option", [_option("option:select:0", "select", 0, 0), _option("option:select:1", "select", 0, 1)])
	_expect(str(opponent.decide(option_prompt).get("option_id", "")) == "option:select:0", "an option prompt takes the first option")

	var place := _view("place", [
		_option("place:0_szone_0", "szone", 0, 0),
		_option("place:0_mzone_0", "mzone", 0, 0),
	])
	_expect(str(opponent.decide(place).get("option_id", "")) == "place:0_mzone_0", "a placement prompt uses a monster zone first")

	var position := _view("position", [
		_option("position:facedown_defense", "facedown_defense"),
		_option("position:faceup_attack", "faceup_attack"),
	])
	_expect(str(opponent.decide(position).get("option_id", "")) == "position:faceup_attack", "a position prompt attacks face up")

	# Determinism: the same prompt must produce the same action every time.
	var first := str(opponent.decide(idle).get("option_id", ""))
	var second := str(opponent.decide(idle).get("option_id", ""))
	_expect(first == second and not first.is_empty(), "the same prompt produces the same action twice")

# ---------------------------------------------------------------- selections

func _run_selection_checks() -> void:
	var opponent = Opponent.new()

	# A card selection picks by card code, not by the randomized display order.
	var cards := _view("select_card", [
		_option("select_card:0", "card", 55144522, 0),
		_option("select_card:1", "card", 46986414, 1),
		_option("select_card:2", "card", 89631139, 2),
	], {"min": 2, "max": 2, "cancelable": false})
	var first := opponent.decide(cards)
	_expect(str(first.get("option_id", "")) == "select_card:1", "a card selection starts with the lowest card code")

	# min 0 means the selection can be declined outright.
	var optional := _view("select_card", [
		_option("select_card:0", "card", 46986414, 0),
		_option("select_card:submit", "submit"),
		_option("select_card:cancel", "cancel"),
	], {"min": 0, "max": 1, "cancelable": true})
	_expect(str(opponent.decide(optional).get("option_id", "")) == "select_card:submit", "a min-0 card selection submits without picking a card")

	# A selection the prompt cannot satisfy cancels when cancelling is offered.
	var impossible := _view("select_card", [
		_option("select_card:0", "card", 46986414, 0),
		_option("select_card:cancel", "cancel"),
	], {"min": 2, "max": 2, "cancelable": true}, 42, [0])
	var cancelled := opponent.decide(impossible)
	_expect(str(cancelled.get("option_id", "")) == "select_card:cancel", "an unsatisfiable selection cancels when the prompt allows it")

	# And it is refused outright when there is no cancel to take.
	var no_cancel := _view("select_card", [
		_option("select_card:0", "card", 46986414, 0),
	], {"min": 2, "max": 2, "cancelable": false}, 42, [0])
	var refused := opponent.decide(no_cancel)
	_expect(not bool(refused.get("ok", true)) and str(refused.get("reason", "")).find("offered no further card") != -1, "a selection with no legal way to complete is refused with a reason")

	# A refinement: it adds a card it is offered before it finishes, drops one
	# when there is nothing to add, and finishes when neither list has anything.
	var refine := _view("select_unselect", [
		_option("select_unselect:card:0", "card", 55144522, 0),
		_option("select_unselect:card:1", "card", 46986414, 1),
		_option("select_unselect:unselect:0", "unselect", 83764718, 2),
		_option("select_unselect:finish", "finish"),
	], {"min": 1, "max": 2, "finishable": true, "cancelable": false})
	_expect(str(opponent.decide(refine).get("option_id", "")) == "select_unselect:card:1", "a refinement adds the lowest card it is offered")

	var refine_drop := _view("select_unselect", [
		_option("select_unselect:unselect:0", "unselect", 83764718, 0),
		_option("select_unselect:finish", "finish"),
	], {"min": 0, "max": 2, "finishable": true, "cancelable": false})
	_expect(str(opponent.decide(refine_drop).get("option_id", "")) == "select_unselect:unselect:0", "a refinement with nothing to add drops the lowest card it is offered")

	var refine_finish := _view("select_unselect", [
		_option("select_unselect:finish", "finish"),
		_option("select_unselect:cancel", "cancel"),
	], {"min": 0, "max": 2, "finishable": true, "cancelable": true})
	_expect(str(opponent.decide(refine_finish).get("option_id", "")) == "select_unselect:finish", "a refinement with nothing to change finishes")

	var refine_none := _view("select_unselect", [], {"min": 0, "max": 1, "finishable": false, "cancelable": false})
	_expect(not bool(opponent.decide(refine_none).get("ok", true)), "a refinement that offered nothing is refused")

	# Tribute selection counts release value, not cards: one two-release card is
	# enough for a min of 2, so it goes first.
	var tributes := _view("select_tribute", [
		_option("select_tribute:0", "card", 100, 0, 1),
		_option("select_tribute:1", "card", 200, 1, 2),
		_option("select_tribute:2", "card", 300, 2, 1),
	], {"min": 2, "max": 2, "cancelable": false})
	var tribute_first := opponent.decide(tributes)
	_expect(str(tribute_first.get("option_id", "")) == "select_tribute:1", "a tribute selection takes the highest release value first")

	var tribute_after := _view("select_tribute", [
		_option("select_tribute:0", "card", 100, 0, 1),
		_option("select_tribute:1", "card", 200, 1, 2),
		_option("select_tribute:2", "card", 300, 2, 1),
		_option("select_tribute:submit", "submit"),
	], {"min": 2, "max": 2, "cancelable": false}, 41, [1])
	_expect(str(opponent.decide(tribute_after).get("option_id", "")) == "select_tribute:submit", "a tribute selection submits once the release total is met")

# ------------------------------------------------- engine prompt families

## The families the controller now decodes. A decoder that works and an opponent
## that still declines by name is the same stall with a better message, so each
## one gets a rule here and is checked against it.
func _run_engine_family_checks() -> void:
	var opponent = Opponent.new()

	var sort_prompt := _view("sort", [
		_option("sort:next:0", "next", 111, 0),
		_option("sort:next:1", "next", 222, 1),
		_option("sort:keep", "keep"),
	], {"count": 2, "placed": 0, "sort_kind": "chain"})
	_expect(str(opponent.decide(sort_prompt).get("option_id", "")) == "sort:keep", "a sort prompt keeps the engine's own order")

	var sort_ready := _view("sort", [
		_option("sort:keep", "keep"),
		_option("sort:submit", "submit"),
	], {"count": 2, "placed": 2, "sort_kind": "card"})
	_expect(str(opponent.decide(sort_ready).get("option_id", "")) == "sort:submit", "a finished order is submitted")

	var counter := _view("select_counter", [
		_option("select_counter:add:1", "add", 222, 1),
		_option("select_counter:add:0", "add", 111, 0),
	], {"count": 2, "placed": 0})
	_expect(str(opponent.decide(counter).get("option_id", "")) == "select_counter:add:0", "a counter prompt fills the lowest-indexed card first")

	var counter_ready := _view("select_counter", [
		_option("select_counter:add:1", "add", 222, 1),
		_option("select_counter:submit", "submit"),
	], {"count": 2, "placed": 2})
	_expect(str(opponent.decide(counter_ready).get("option_id", "")) == "select_counter:submit", "a counter split that adds up is submitted")

	var sum_prompt := _view("select_sum", [
		_option("select_sum:card:0", "card", 333, 0),
		_option("select_sum:card:1", "card", 111, 1),
	], {"min": 1, "max": 2, "acc": 5, "mode": 0})
	_expect(str(opponent.decide(sum_prompt).get("option_id", "")) == "select_sum:card:1", "a card sum adds the lowest card code first")

	var sum_ready := _view("select_sum", [
		_option("select_sum:card:0", "card", 333, 0),
		_option("select_sum:submit", "submit"),
	], {"min": 1, "max": 2, "acc": 5, "mode": 0}, 41, [1])
	_expect(str(opponent.decide(sum_ready).get("option_id", "")) == "select_sum:submit", "a card sum the engine accepts is submitted")

	var race := _view("announce_race", [
		_option("announce_race:dragon", "race", 0, 0x2000),
		_option("announce_race:warrior", "race", 0, 0x1),
	], {"count": 1, "available": 0x2001})
	_expect(str(opponent.decide(race).get("option_id", "")) == "announce_race:warrior", "a race declaration takes the lowest bit")

	var attrib := _view("announce_attrib", [
		_option("announce_attrib:dark", "attrib", 0, 0x20),
		_option("announce_attrib:earth", "attrib", 0, 0x1),
	], {"count": 1, "available": 0x21})
	_expect(str(opponent.decide(attrib).get("option_id", "")) == "announce_attrib:earth", "an attribute declaration takes the lowest bit")

	var number := _view("announce_number", [
		_option("announce_number:0", "number", 0, 0),
		_option("announce_number:1", "number", 0, 1),
	], {"count": 2})
	_expect(str(opponent.decide(number).get("option_id", "")) == "announce_number:0", "a number declaration takes the first offered value")

	var rps := _view("rps", [
		_option("rps:rock", "hand", 0, 1),
		_option("rps:scissors", "hand", 0, 2),
		_option("rps:paper", "hand", 0, 3),
	])
	_expect(str(opponent.decide(rps).get("option_id", "")) == "rps:rock", "rock-paper-scissors plays the first hand, deterministically")

	var announce_card := _view("announce_card", [], {}, 47)
	var card_decision: Dictionary = opponent.decide(announce_card)
	_expect(not bool(card_decision.get("ok", true)), "a card-name announcement is refused rather than guessed")
	_expect(str(card_decision.get("reason", "")).find("card name") != -1, "the refusal says it is about a card name")

# ---------------------------------------------------------------- refusals

func _run_refusal_checks() -> void:
	var opponent = Opponent.new()
	var unsupported := _view("unsupported", [], {}, 43)
	var first := opponent.decide(unsupported)
	_expect(not bool(first.get("ok", true)), "an unsupported prompt is refused")
	_expect(str(first.get("reason", "")).find("unsupported") != -1, "the refusal names the unsupported family")

	var counter := _view("counter", [_option("counter:select:0", "select")], {}, 44)
	var second := opponent.decide(counter)
	_expect(not bool(second.get("ok", true)), "a prompt family with no rule is refused rather than guessed")
	_expect(str(second.get("reason", "")).find("counter") != -1, "the refusal names the family it has no rule for")

	var empty := _view("idle", [], {"to_end": true}, 45)
	_expect(not bool(opponent.decide(empty).get("ok", true)), "a prompt that offered nothing is refused")

	var no_prompt_id := _view("idle", [_option("idle:to_end:0", "to_end")], {"to_end": true}, 0)
	_expect(not bool(opponent.decide(no_prompt_id).get("ok", true)), "a prompt with no host prompt id is refused")

	var not_awaiting := {"state": "ready", "prompt_id": 0, "options": []}
	_expect(not bool(opponent.decide(not_awaiting).get("ok", true)), "a view with no pending prompt is refused")

# ---------------------------------------------------------------- full turn

func _run_turn_checks() -> void:
	var opponent = Opponent.new()

	# A plain single-action prompt: one answer, no toggle.
	var fake := FakeController.new()
	fake.current = _view("battle", [_option("battle:attack:0", "attack", 46986414, 0)], {"to_end": true})
	var result: Dictionary = opponent.take_turn(fake)
	_expect(bool(result.get("ok", false)) and bool(result.get("submitted", false)), "a single-action turn submits one answer")
	_expect(fake.answers == ["battle:attack:0"], "the submitted answer is the option the prompt offered")
	_expect(fake.refused.is_empty(), "no fabricated id reached the controller")

	# A two-card selection: toggles then a submit, in that order.
	var select := FakeController.new()
	var start := _view("select_card", [
		_option("select_card:0", "card", 55144522, 0),
		_option("select_card:1", "card", 46986414, 1),
	], {"min": 2, "max": 2, "cancelable": false})
	var after_first := _view("select_card", [
		_option("select_card:0", "card", 55144522, 0),
		_option("select_card:1", "card", 46986414, 1),
	], {"min": 2, "max": 2, "cancelable": false}, 41, [1])
	var after_second := _view("select_card", [
		_option("select_card:0", "card", 55144522, 0),
		_option("select_card:1", "card", 46986414, 1),
		_option("select_card:submit", "submit"),
	], {"min": 2, "max": 2, "cancelable": false}, 41, [1, 0])
	select.current = start
	select.toggle_views["select_card:1"] = after_first
	select.toggle_views["select_card:0"] = after_second
	var selection_result: Dictionary = opponent.take_turn(select)
	_expect(bool(selection_result.get("ok", false)) and bool(selection_result.get("submitted", false)), "a card selection reaches a submit")
	_expect(select.toggles == ["select_card:1", "select_card:0"], "both cards are toggled in code order")
	_expect(select.answers == ["select_card:submit"], "the submit is the only dispatched answer")
	_expect(select.refused.is_empty(), "the selection named no id the prompt had not offered")

	# A refusal stops the turn instead of guessing.
	var blocked := FakeController.new()
	blocked.current = _view("counter", [_option("counter:select:0", "select")], {}, 46)
	var blocked_result: Dictionary = opponent.take_turn(blocked)
	_expect(not bool(blocked_result.get("ok", true)), "a turn on an unhandled family stops")
	_expect(blocked.answers.is_empty() and blocked.refused.is_empty(), "a stopped turn submits nothing at all")

	# The step budget cannot loop for ever.
	var stuck := FakeController.new()
	stuck.current = start
	for option_id in ["select_card:1", "select_card:0"]:
		stuck.toggle_views[option_id] = start
	var stuck_result: Dictionary = opponent.take_turn(stuck, 4)
	_expect(int(stuck_result.get("actions", 0)) <= 4, "the step budget bounds a prompt that never advances")

func _run() -> void:
	_run_self_checks()
	_run_preference_checks()
	_run_selection_checks()
	_run_engine_family_checks()
	_run_refusal_checks()
	_run_turn_checks()
	if failures > 0:
		_fail("%d assertion(s) failed" % failures)
		return
	print("OPPONENT TESTS PASSED: every chosen action was offered by its own prompt, and unhandled families were refused.")
	quit(0)
