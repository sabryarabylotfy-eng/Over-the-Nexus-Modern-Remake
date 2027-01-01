extends RefCounted
class_name DuelOpponent
## Seat 1's decision layer.
##
## One rule, and a person can check it: it plays the first legal action in a
## fixed preference order, developing the board before it attacks, and it only
## ever names an option id the seat's own prompt offered. It never encodes a
## response itself, never answers a prompt it was not handed, and never submits
## through anything except the host-issued prompt id the controller holds.
##
## Every choice is a pure function of the prompt the controller exposes, so the
## same prompt always produces the same action. No randomness, no clock, no
## hidden state between prompts: a replay of the same duel makes the same moves.
##
## Prompt families it declines instead of guessing:
##   - a card-name announcement (ANNOUNCE_CARD), which needs the core's own card
##     database to answer and is refused by the controller before it gets here,
##   - a prompt kind this class has no rule for,
##   - a prompt whose min/max cannot be satisfied by the cards it offered.
## Declining returns ok=false with a reason the field turns into a clean stop.

## Preference order per prompt kind. Board development first, then attacking,
## then advancing the phase. Anything not listed is a fallback to the first
## offered option of the kind.
const IDLE_PREFERENCE := ["summon", "special_summon", "set_monster", "set_spell_trap", "activate", "reposition", "to_battle", "to_end", "shuffle"]
const BATTLE_PREFERENCE := ["attack", "to_main2", "to_end", "activate"]
const PLACE_PREFERENCE := ["mzone", "szone"]
const POSITION_PREFERENCE := ["faceup_attack", "faceup_defense", "facedown_defense", "facedown_attack"]

## A single decision for the prompt the controller is showing.
## Returns {"ok": true, "option_id": <id offered by this view>, "reason": <one line>}
## or {"ok": false, "reason": <why it will not guess>}.
func decide(view: Dictionary) -> Dictionary:
	if str(view.get("state", "")) != "awaiting_choice":
		return _refuse("No prompt is awaiting a choice.")
	if str(view.get("prompt_kind", "")) == "announce_card":
		# Checked before the empty-option guard so the reason names the family
		# instead of reporting a prompt with nothing in it.
		return _refuse("The engine asks for a card name; this opponent has no card database to answer it with.")
	var options: Array = []
	for option in view.get("options", []):
		if option is Dictionary and not str(option.get("id", "")).is_empty():
			options.append(option)
	if options.is_empty():
		return _refuse("The %s prompt offered no legal option." % (str(view.get("prompt_kind", "")) if not str(view.get("prompt_kind", "")).is_empty() else "unknown"))
	if int(view.get("prompt_id", 0)) <= 0:
		return _refuse("The prompt has no host prompt id.")

	var kind := str(view.get("prompt_kind", ""))
	var decision := {}
	match kind:
		"idle":
			decision = _preferred(options, IDLE_PREFERENCE)
		"battle":
			decision = _preferred(options, BATTLE_PREFERENCE)
		"chain":
			decision = _chain(options, view)
		"effectyn", "yesno":
			decision = _decline_optional(options)
		"option":
			decision = _first_of_kind(options, "select")
		"select_card":
			decision = _select_cards(options, view)
		"select_tribute":
			decision = _select_tribute(options, view)
		"select_unselect":
			decision = _select_unselect(options)
		"place":
			decision = _preferred(options, PLACE_PREFERENCE)
		"position":
			decision = _preferred(options, POSITION_PREFERENCE)
		"sort":
			decision = _sort(options)
		"select_counter":
			decision = _select_counter(options, view)
		"select_sum":
			decision = _select_sum(options, view)
		"announce_race", "announce_attrib":
			decision = _announce(options)
		"announce_number":
			decision = _first_of_kind(options, "number")
		"rps":
			decision = _first_of_kind(options, "hand")
		_:
			return _refuse("No opponent policy for the %s prompt family." % ("unknown" if kind.is_empty() else kind))
	if not bool(decision.get("ok", false)):
		return decision
	# The one guard that matters: a chosen id must be in this prompt's own list.
	var chosen := str(decision.get("option_id", ""))
	for option in options:
		if str(option.get("id", "")) == chosen:
			return decision
	return _refuse("The chosen action %s is not an option this prompt offered." % chosen)

## Applies one decision at a time until the controller's prompt is answered.
## The controller is the only thing that talks to the engine, so this function
## cannot submit anything the engine did not offer.
func take_turn(controller: Object, max_steps: int = 16) -> Dictionary:
	if controller == null or not controller.has_method("ui_state") or not controller.has_method("choose"):
		return {"ok": false, "actions": 0, "submitted": false, "reason": "The opponent needs a controller with ui_state() and choose()."}
	var actions := 0
	for step in range(max_steps):
		var view: Dictionary = controller.call("ui_state")
		if str(view.get("state", "")) != "awaiting_choice":
			return {"ok": true, "actions": actions, "submitted": false, "reason": ""}
		var decision := decide(view)
		if not bool(decision.get("ok", false)):
			return {"ok": false, "actions": actions, "submitted": false, "reason": str(decision.get("reason", "the opponent declined the prompt"))}
		var option_id := str(decision.get("option_id", ""))
		var result: Dictionary = controller.call("choose", option_id, int(view.get("prompt_id", 0)))
		if not bool(result.get("ok", false)):
			return {"ok": false, "actions": actions, "submitted": false, "reason": "The controller refused %s: %s" % [option_id, str(result.get("error", ""))]}
		actions += 1
		if not bool(result.get("toggled", false)):
			return {"ok": true, "actions": actions, "submitted": true, "reason": str(decision.get("reason", ""))}
	return {"ok": true, "actions": actions, "submitted": false, "reason": "The step budget ended before the prompt was answered."}

## The preference order, as one readable line, for reports and the field's log.
static func policy_sentence() -> String:
	return "The opponent takes the first legal action in this order: normal summon, special summon, set a monster, set a spell or trap, activate an effect, then battle, then end the phase; in battle it attacks with the first legal attacker; it declines optional effects and passes on a chain unless the chain is forced; it keeps the engine's own order on a sort, fills counters lowest card first, picks the lowest codes that satisfy a card sum, declares the lowest offered race, attribute or number, and plays rock first."

# ---------------------------------------------------------------- prompt rules

func _preferred(options: Array, preference: Array) -> Dictionary:
	for kind in preference:
		for option in options:
			if str(option.get("kind", "")) == kind:
				return {"ok": true, "option_id": str(option["id"]), "reason": "Takes the %s action." % str(kind).replace("_", " ")}
	return {"ok": false, "reason": "None of the preferred actions (%s) is offered." % ", ".join(preference)}

func _first_of_kind(options: Array, kind: String) -> Dictionary:
	for option in options:
		if str(option.get("kind", "")) == kind:
			return {"ok": true, "option_id": str(option["id"]), "reason": "Takes the first %s action." % kind}
	return {"ok": false, "reason": "The prompt offers no %s action." % kind}

func _chain(options: Array, view: Dictionary) -> Dictionary:
	var flags: Dictionary = view.get("flags", {})
	var forced := bool(flags.get("forced", false))
	if not forced:
		for option in options:
			if str(option.get("kind", "")) == "pass":
				return {"ok": true, "option_id": str(option["id"]), "reason": "Passes on the chain."}
	# A forced chain must be answered with one of its own links.
	for option in options:
		if str(option.get("kind", "")) == "activate":
			return {"ok": true, "option_id": str(option["id"]), "reason": "Answers the forced chain with its first link."}
	return {"ok": false, "reason": "The chain prompt offered no link it may answer."}

func _decline_optional(options: Array) -> Dictionary:
	for option in options:
		if str(option.get("kind", "")) == "no":
			return {"ok": true, "option_id": str(option["id"]), "reason": "Declines the optional effect."}
	return {"ok": false, "reason": "The effect prompt offered no way to decline."}

## Card selections. The prompt's own display order is deliberately randomized,
## so the choice is made on the card code instead: the lowest codes go first.
## That keeps the action reproducible without depending on a shuffled list.
func _select_cards(options: Array, view: Dictionary) -> Dictionary:
	var flags: Dictionary = view.get("flags", {})
	var minimum := int(flags.get("min", 1))
	var maximum := int(flags.get("max", 1))
	var selection: Array = view.get("selection", [])
	var submit := ""
	var cancel := ""
	var candidates: Array = []
	for option in options:
		var kind := str(option.get("kind", ""))
		if kind == "submit":
			submit = str(option["id"])
		elif kind == "cancel":
			cancel = str(option["id"])
		elif kind == "card":
			candidates.append(option)
	if selection.size() >= minimum and not submit.is_empty():
		return {"ok": true, "option_id": submit, "reason": "Submits %d selected card(s)." % selection.size()}
	if selection.size() >= maximum and not submit.is_empty():
		return {"ok": true, "option_id": submit, "reason": "Submits the maximum %d card(s)." % maximum}
	var next := _lowest_unselected(candidates, selection)
	if next.is_empty():
		if not cancel.is_empty():
			return {"ok": true, "option_id": cancel, "reason": "Cancels: the prompt offered fewer cards than it asked for."}
		return {"ok": false, "reason": "The prompt asked for %d card(s) but offered no further card to select." % minimum}
	return {"ok": true, "option_id": str(next["id"]), "reason": "Selects the lowest unselected card."}

## Tribute selection: min is the total release value the summon needs, so the
## highest release values go first, then the lowest codes.
func _select_tribute(options: Array, view: Dictionary) -> Dictionary:
	var flags: Dictionary = view.get("flags", {})
	var needed := int(flags.get("min", 1))
	var maximum := int(flags.get("max", 1))
	var selection: Array = view.get("selection", [])
	var submit := ""
	var cancel := ""
	var candidates: Array = []
	for option in options:
		var kind := str(option.get("kind", ""))
		if kind == "submit":
			submit = str(option["id"])
		elif kind == "cancel":
			cancel = str(option["id"])
		elif kind == "card":
			candidates.append(option)
	var released := 0
	for option in candidates:
		if selection.has(int(option.get("index", -1))):
			released += _release_of(option)
	if released >= needed and not submit.is_empty():
		return {"ok": true, "option_id": submit, "reason": "Submits tributes worth %d of the %d needed." % [released, needed]}
	if selection.size() >= maximum and not submit.is_empty():
		return {"ok": true, "option_id": submit, "reason": "Submits the maximum %d tribute(s)." % maximum}
	var next := _best_unselected_tribute(candidates, selection)
	if next.is_empty():
		if not cancel.is_empty():
			return {"ok": true, "option_id": cancel, "reason": "Cancels: no further tribute was offered."}
		return {"ok": false, "reason": "The summon needs %d release value but offered nothing further to tribute." % needed}
	return {"ok": true, "option_id": str(next["id"]), "reason": "Tributes the highest release value first."}

## A refinement of an existing selection: the answer names one card, either one
## to add or one to drop. It adds the lowest code it is offered, then drops the
## lowest code it is offered to remove, then finishes, then cancels - the prompt
## asks for a change, so a change comes before accepting the current state.
func _select_unselect(options: Array) -> Dictionary:
	var add := _lowest_of_kind(options, "card")
	if not add.is_empty():
		return {"ok": true, "option_id": str(add["id"]), "reason": "Adds the lowest card the engine offers."}
	var drop := _lowest_of_kind(options, "unselect")
	if not drop.is_empty():
		return {"ok": true, "option_id": str(drop["id"]), "reason": "Drops the lowest card the engine offers to remove."}
	for option in options:
		if str(option.get("kind", "")) == "finish":
			return {"ok": true, "option_id": str(option["id"]), "reason": "Finishes the selection the engine already accepts."}
	for option in options:
		if str(option.get("kind", "")) == "cancel":
			return {"ok": true, "option_id": str(option["id"]), "reason": "Cancels the refinement."}
	return {"ok": false, "reason": "The refinement offered no card to add, none to drop, no finish and no cancel."}

# ---------------------------------------------------------------- helpers

## A sort asks for an order and always accepts "keep the engine's order"
## (playerop.cpp:876), so the opponent never reorders anything: it submits an
## order it built, or keeps the one it was handed.
func _sort(options: Array) -> Dictionary:
	for option in options:
		if str(option.get("kind", "")) == "submit":
			return {"ok": true, "option_id": str(option["id"]), "reason": "Submits the order it built."}
	for option in options:
		if str(option.get("kind", "")) == "keep":
			return {"ok": true, "option_id": str(option["id"]), "reason": "Keeps the engine's own order."}
	return {"ok": false, "reason": "The sort prompt offered neither a finished order nor a keep option."}

## Counters have to sum to the requested count, so the opponent fills the
## lowest-indexed card with room until the total is met.
func _select_counter(options: Array, view: Dictionary) -> Dictionary:
	var flags: Dictionary = view.get("flags", {})
	var needed := int(flags.get("count", 0))
	var placed := int(flags.get("placed", 0))
	if placed >= needed:
		for option in options:
			if str(option.get("kind", "")) == "submit":
				return {"ok": true, "option_id": str(option["id"]), "reason": "Submits %d of the %d counters." % [placed, needed]}
	var best := _lowest_index_of_kind(options, "add")
	if best.is_empty():
		return {"ok": false, "reason": "The counter prompt offered no card with room for another counter."}
	return {"ok": true, "option_id": str(best["id"]), "reason": "Places a counter on the lowest-indexed card with room."}

## A card sum is only accepted when the engine's own equation holds, and the
## controller offers a submit exactly when it does, so the opponent adds the
## lowest-code unselected card until that submit appears.
func _select_sum(options: Array, view: Dictionary) -> Dictionary:
	for option in options:
		if str(option.get("kind", "")) == "submit":
			return {"ok": true, "option_id": str(option["id"]), "reason": "Submits a set the engine's sum rule accepts."}
	var candidates: Array = []
	for option in options:
		if str(option.get("kind", "")) == "card":
			candidates.append(option)
	var next := _lowest_unselected(candidates, view.get("selection", []))
	if next.is_empty():
		return {"ok": false, "reason": "No card the engine offered can still be added to this sum."}
	return {"ok": true, "option_id": str(next["id"]), "reason": "Adds the lowest-code unselected card to the sum."}

## A race or attribute declaration submits once the requested count is chosen,
## and otherwise takes the lowest offered bit.
func _announce(options: Array) -> Dictionary:
	for option in options:
		if str(option.get("kind", "")) == "submit":
			return {"ok": true, "option_id": str(option["id"]), "reason": "Submits the declared value."}
	var best := {}
	for option in options:
		var kind := str(option.get("kind", ""))
		if kind != "race" and kind != "attrib":
			continue
		if best.is_empty() or int(option.get("index", 0)) < int(best.get("index", 0)):
			best = option
	if best.is_empty():
		return {"ok": false, "reason": "The announcement prompt offered no value."}
	return {"ok": true, "option_id": str(best["id"]), "reason": "Declares the lowest offered value."}

func _lowest_index_of_kind(options: Array, kind_name: String) -> Dictionary:
	var best := {}
	for option in options:
		if str(option.get("kind", "")) != kind_name:
			continue
		if best.is_empty() or int(option.get("index", 0)) < int(best.get("index", 0)):
			best = option
	return best

func _lowest_of_kind(options: Array, kind_name: String) -> Dictionary:
	var best := {}
	for option in options:
		if str(option.get("kind", "")) != kind_name:
			continue
		if best.is_empty() or _code_of(option) < _code_of(best):
			best = option
	return best

func _lowest_unselected(candidates: Array, selection: Array) -> Dictionary:
	var best := {}
	for option in candidates:
		if selection.has(int(option.get("index", -1))):
			continue
		if best.is_empty() or _code_of(option) < _code_of(best):
			best = option
	return best

func _best_unselected_tribute(candidates: Array, selection: Array) -> Dictionary:
	var best := {}
	for option in candidates:
		if selection.has(int(option.get("index", -1))):
			continue
		if best.is_empty():
			best = option
			continue
		var release := _release_of(option)
		var best_release := _release_of(best)
		if release > best_release or (release == best_release and _code_of(option) < _code_of(best)):
			best = option
	return best

func _code_of(option: Dictionary) -> int:
	var entry: Dictionary = option.get("entry", {})
	return int(entry.get("code", 0))

func _release_of(option: Dictionary) -> int:
	var entry: Dictionary = option.get("entry", {})
	return int(entry.get("release", 0))

func _refuse(reason: String) -> Dictionary:
	return {"ok": false, "reason": reason}
