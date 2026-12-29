extends RefCounted
class_name DuelOpponent
## A bounded opponent that plays through the same seat surface a person uses.
##
## Everything it knows comes from its own controller's ui_state(): the prompt it
## was given, the choices that prompt offers, and the public life totals. It
## never reads the other seat's view, never answers a prompt it was not handed,
## and never takes a path a human could not take - it calls the same choose().
##
## Every decision carries a reason, and the reasons are the log: what it saw,
## what it chose, and why. A reason that cannot be justified is a bug, not a
## policy.

var controller = null
var log_lines: Array[String] = []
## Counts and swings, so a duel can be judged by its shape and not only by its
## last line: how many decisions of each kind, how many were passes, and what an
## average hit was worth.
var _by_kind: Dictionary = {}
var _passes := 0
var _hits: Array[int] = []
var _last_lp: Dictionary = {}
var _seat := -1

func _init(seat_controller) -> void:
	controller = seat_controller

## Decide one prompt. Returns {"id": String, "reason": String}; an empty id means
## the prompt offers nothing this opponent can take.
func decide(view: Dictionary) -> Dictionary:
	var ids: Array = controller.option_ids()
	if ids.is_empty():
		return _note(view, "", "the prompt offers nothing it can take")
	var kind := str(view.get("prompt_kind", ""))
	var decision: Dictionary
	match kind:
		"idle":
			decision = _idle(ids)
		"battle":
			decision = _battle(ids)
		"chain":
			decision = _chain(ids)
		"option":
			decision = _option(ids)
		"place":
			decision = _place(ids)
		"select_card":
			decision = _select_card(ids, view)
		_:
			decision = {"id": str(ids[0]), "reason": "the first offered choice is the only one whose effect is known"}
	return _note(view, str(decision.get("id", "")), str(decision.get("reason", "")))

## Main phase: use what is in hand before giving the turn away. Activating first
## is the aggressive order: a spell that resolves now is damage now.
func _idle(ids: Array) -> Dictionary:
	for prefix in ["idle:activate:", "idle:summon:", "idle:set_monster:", "idle:set_spell_trap:"]:
		for candidate in ids:
			if str(candidate).begins_with(prefix):
				return {"id": str(candidate), "reason": "play %s before ending the phase, so the card is used this turn rather than held" % str(candidate)}
	for candidate in ids:
		if str(candidate).begins_with("idle:to_battle"):
			return {"id": str(candidate), "reason": "nothing left to play, so go to the battle phase and use what is on the board"}
	for candidate in ids:
		if str(candidate).begins_with("idle:to_end"):
			return {"id": str(candidate), "reason": "nothing left to play and no battle phase worth entering"}
	return {"id": str(ids[0]), "reason": "no known action matched, so take the first offered"}

## Battle phase: attack with what can attack. Holding back only makes sense when
## the attack would be wasted, and this seat cannot see the other side's
## positions, so it swings and lets the engine decide.
func _battle(ids: Array) -> Dictionary:
	for candidate in ids:
		if str(candidate).begins_with("battle:attack:"):
			return {"id": str(candidate), "reason": "attack with %s: the board is there to be used, and a card that never attacks deals nothing" % str(candidate)}
	for candidate in ids:
		if str(candidate).begins_with("battle:to_main2"):
			return {"id": str(candidate), "reason": "no attacker left, so return to the main phase"}
	for candidate in ids:
		if str(candidate).begins_with("battle:to_end"):
			return {"id": str(candidate), "reason": "no attacker left and nothing to set, so end the phase"}
	return {"id": str(ids[0]), "reason": "no known action matched, so take the first offered"}

## A chain is the other seat's card resolving. This seat has nothing quick to
## answer with in the decks it plays, so it declines rather than spending a card
## on a chain it cannot improve.
func _chain(ids: Array) -> Dictionary:
	var activations: Array[String] = []
	for candidate in ids:
		if str(candidate).begins_with("chain:activate:"):
			activations.append(str(candidate))
	var pass_id := ""
	for candidate in ids:
		if str(candidate).begins_with("chain:pass"):
			pass_id = str(candidate)
	# A chain is worth joining when joining it changes the race: finishing a seat
	# that is one hit from losing, or answering from behind. Otherwise the card
	# is worth more in hand than spent on someone else's resolution. The numbers
	# are printed either way, so a wrong chain is as visible as a wrong pass.
	var totals: Dictionary = controller.own_life_points()
	var own := int(totals.get("player", 0))
	var rival := int(totals.get("rival", 0))
	if not activations.is_empty():
		if rival <= 800:
			return {"id": activations[0], "reason": "chain because the other seat is at %d life and this resolution can finish it (own %d)" % [rival, own]}
		if own < rival:
			return {"id": activations[0], "reason": "chain because this seat is behind on life (%d to %d) and the chain is where the race is changed" % [own, rival]}
	if not pass_id.is_empty():
		return {"id": pass_id, "reason": "decline the chain: at %d life against %d, this seat is not behind and the card is worth more in hand than spent here" % [own, rival]}
	if not activations.is_empty():
		return {"id": activations[0], "reason": "no pass is offered, so take the activation that is"}
	return {"id": str(ids[0]), "reason": "no known action matched, so take the first offered"}

## A card selection. Answering with a card id for ever is a loop, not a decision:
## the toggle selects and then deselects the same card and the prompt never
## moves. Choose cards until the engine's minimum is met, then submit. How many
## are chosen is read from the controller's own selection, so a refused toggle
## cannot make the policy believe it is further along than it is.
func _select_card(ids: Array, view: Dictionary) -> Dictionary:
	var prompt: Dictionary = view.get("prompt", {})
	var minimum := int(prompt.get("min", 1))
	var submit := ""
	var cards: Array[String] = []
	for candidate in ids:
		if str(candidate) == "select_card:submit":
			submit = str(candidate)
		elif str(candidate).begins_with("select_card:"):
			cards.append(str(candidate))
	var chosen := int(controller.selection_size()) if controller.has_method("selection_size") else 0
	if not submit.is_empty() and chosen >= minimum:
		return {"id": submit, "reason": "the %d card(s) the engine asked for are chosen, so submit them" % minimum}
	if cards.is_empty():
		if not submit.is_empty():
			return {"id": submit, "reason": "the engine offers no card to choose, so submit what is held"}
		return {"id": str(ids[0]), "reason": "no card and no submit offered, so take the first"}
	if chosen >= cards.size():
		return {"id": submit if not submit.is_empty() else str(cards[0]), "reason": "every offered card is already chosen, so there is nothing left to toggle"}
	return {"id": cards[chosen], "reason": "choose card %d of the %d the engine asked for" % [chosen + 1, minimum]}

## A two-choice effect. The choices are opaque string ids, so the policy is the
## life totals: ahead means take the aggressive branch (the later choice in this
## family of cards), behind means take the defensive one.
func _option(ids: Array) -> Dictionary:
	var choices: Array[String] = []
	for candidate in ids:
		if str(candidate).begins_with("option:select:"):
			choices.append(str(candidate))
	if choices.is_empty():
		return {"id": str(ids[0]), "reason": "no selectable option matched, so take the first offered"}
	var totals: Dictionary = controller.own_life_points()
	var own := int(totals.get("player", 0))
	var rival := int(totals.get("rival", 0))
	# A burn effect's two branches are damage to the other seat and life for this
	# one. Healing while healthy is how a seat decks itself out, so the policy is
	# aggressive unless this seat is one hit from losing.
	# The rule, stated so a wrong call is visible: do not heal while ahead. A seat
	# that is at or above the other seat burns; it heals only when it is behind
	# and the heal actually changes the race. Finishing a seat that is one hit
	# from losing comes before both.
	if rival <= 800:
		return {"id": str(choices[choices.size() - 1]), "reason": "the other seat is at %d life, one hit from losing, so take the damage branch and finish it (own %d)" % [rival, own]}
	if own >= rival:
		return {"id": str(choices[choices.size() - 1]), "reason": "ahead on life (%d to %d), so burn rather than heal: healing while ahead only lengthens a game this seat is winning" % [own, rival]}
	return {"id": str(choices[0]), "reason": "behind on life (%d to %d), so heal: the heal is what changes the race" % [own, rival]}

## Where a played card goes. The first zone offered is the tidiest and is always
## legal, because the engine only offers zones that are free.
func _place(ids: Array) -> Dictionary:
	for candidate in ids:
		if str(candidate).begins_with("place:"):
			return {"id": str(candidate), "reason": "put the card in the first free zone the engine offers"}
	return {"id": str(ids[0]), "reason": "no placement matched, so take the first offered"}

## One line for the whole duel.
func summary() -> String:
	var parts: Array[String] = []
	for kind in _by_kind:
		parts.append("%s=%d" % [str(kind), int(_by_kind[kind])])
	var total := 0
	for kind in _by_kind:
		total += int(_by_kind[kind])
	var swing := 0.0
	if not _hits.is_empty():
		var sum := 0
		for hit in _hits:
			sum += hit
		swing = float(sum) / float(_hits.size())
	return "AI SUMMARY seat %d: decisions=%d (%s) passes=%d hits=%d average_hit=%.0f" % [
		_seat,
		total,
		", ".join(parts) if not parts.is_empty() else "none",
		_passes,
		_hits.size(),
		swing,
	]

func _note(view: Dictionary, chosen: String, reason: String) -> Dictionary:
	var kind := str(view.get("prompt_kind", "?"))
	_seat = int(view.get("seat", _seat))
	_by_kind[kind] = int(_by_kind.get(kind, 0)) + 1
	if chosen.begins_with("chain:pass") or chosen.begins_with("idle:to_end") or chosen.begins_with("battle:to_end"):
		_passes += 1
	_sample_life()
	var line := "AI seat %d saw %s [%s] and chose %s because %s" % [
		int(view.get("seat", -1)),
		str(view.get("prompt_kind", "?")),
		", ".join(controller.option_ids()),
		chosen if not chosen.is_empty() else "(nothing)",
		reason,
	]
	log_lines.append(line)
	print("DECISION " + line)
	return {"id": chosen, "reason": reason}

## A hit is a fall in either life total between two decisions. Only the size is
## kept: this is a shape measure, not a damage log.
func _sample_life() -> void:
	var totals: Dictionary = controller.own_life_points()
	var own := int(totals.get("player", 0))
	var rival := int(totals.get("rival", 0))
	if _last_lp.is_empty():
		_last_lp = {"player": own, "rival": rival}
		return
	var own_drop := int(_last_lp.get("player", own)) - own
	var rival_drop := int(_last_lp.get("rival", rival)) - rival
	if own_drop > 0:
		_hits.append(own_drop)
	if rival_drop > 0:
		_hits.append(rival_drop)
	_last_lp = {"player": own, "rival": rival}
