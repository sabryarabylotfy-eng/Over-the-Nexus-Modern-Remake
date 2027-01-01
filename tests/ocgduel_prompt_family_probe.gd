extends SceneTree
## One real duel per prompt family, with a deck built to reach that family.
##
## The opponent-duel test proves the engine reaches a result without a refusal.
## It cannot prove which prompt families the engine ever asked for, because its
## deck only reaches the families that deck happens to reach. This probe plays a
## real duel with a deck chosen to force one family, and reports the message
## types the seat actually received.
##
## The type histogram is counted at read time in DuelController, not derived from
## the prompt kind, because 18 (SELECT_PLACE) and 24 (SELECT_DISFIELD) share one
## reader: a kind histogram cannot tell them apart.
##
## Run: godot --headless --path . --script res://tests/ocgduel_prompt_family_probe.gd -- --deck=counter --seed=11

const Controller = preload("res://scripts/duel_controller.gd")
const Opponent = preload("res://scripts/duel_opponent.gd")

const MAX_CYCLES := 20000
const STALL_LIMIT := 400

## Fillers are the cards the opponent-duel test already uses: they reach no
## prompt family of their own, so a family that appears here came from the
## targeted cards.
const FILL := [46986414, 55144522, 26202165, 54652250, 89631139, 83764718]

## Each deck is the targeted cards plus fillers up to 40. The target message type
## is named so the report says whether the family was reached, not merely
## whether the duel finished.
const DECKS := {
	"base": {
		"target": 0,
		"cards": [46986414,46986414,46986414,46986414,46986414, 55144522,55144522,55144522, 83764718,83764718, 26202165,26202165,26202165, 54652250,54652250, 89631139,89631139,89631139,89631139,89631139, 46986414,46986414,46986414,46986414,46986414, 55144522,55144522, 26202165,26202165,26202165, 54652250,54652250,54652250, 89631139,89631139,89631139, 46986414,46986414,46986414, 55144522,55144522,55144522],
	},
	# 22 SELECT_COUNTER is only asked when the removal can pick between more
	# than one card: playerop.cpp:738 answers a single candidate without a prompt
	# (returns.set(count) and no message). Breaker puts a Spell Counter on itself
	# and Disenchanter removes one from anywhere on the field, so two Breakers
	# plus a Disenchanter is the shape that asks the question.
	"counter": {"target": 22, "cards": [71413901,71413901,71413901,76137614,76137614,76137614]},
	# 143 ANNOUNCE_NUMBER: Card Trooper announces 1-3, Sixth Sense announces 1-6.
	"announce_number": {"target": 143, "cards": [85087012,85087012,85087012,3280747,3280747,3280747]},
	# 140 ANNOUNCE_RACE: DNA Surgery and The Hunter with 7 Weapons both declare a Type.
	"announce_race": {"target": 140, "cards": [74701381,74701381,74701381,1525329,1525329,1525329]},
	# 141 ANNOUNCE_ATTRIB: DNA Transplant declares an Attribute.
	"announce_attrib": {"target": 141, "cards": [56769674,56769674,56769674]},
	# 21 SORT_CHAIN: two Sangan on the field both trigger when Dark Hole or
	# Torrential Tribute destroys them in the same window, so the turn player
	# must order their own simultaneous triggers.
	"sort_chain": {"target": 21, "cards": [26202165,26202165,26202165,53129443,53129443,53582587,53582587]},
}

func _initialize() -> void:
	call_deferred("_run")

func _arg(name: String, fallback: String) -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--" + name + "="):
			return arg.substr(name.length() + 3)
	return fallback

func _deck_for(name: String) -> Array:
	var entry: Dictionary = DECKS.get(name, {})
	var cards: Array = []
	for code in entry.get("cards", []):
		cards.append(int(code))
	var index := 0
	while cards.size() < 40:
		cards.append(int(FILL[index % FILL.size()]))
		index += 1
	return cards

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
	var best_id := ""
	for option in options:
		var candidate_id := str(option.get("id", ""))
		if candidate_id > best_id:
			best_id = candidate_id
	if best_id.is_empty():
		return {"ok": false, "reason": "the prompt offered nothing"}
	return controller.choose(best_id, prompt_id)

func _run() -> void:
	var deck_name := _arg("deck", "base")
	if not DECKS.has(deck_name):
		print("PROBE FAILED: unknown deck %s" % deck_name)
		quit(1)
		return
	var seed_value := int(_arg("seed", "11"))
	if not ClassDB.class_exists("OCGDuel"):
		print("PROBE SKIPPED: the OCGDuel extension class is not registered")
		quit(0)
		return
	var scripts_path := ProjectSettings.globalize_path("res://ocg/scripts")
	var cards_path := ProjectSettings.globalize_path("res://ocg/cards.bin")
	if not DirAccess.dir_exists_absolute(scripts_path) or not FileAccess.file_exists(cards_path):
		print("PROBE SKIPPED: the pinned OCG data is not staged under res://ocg/")
		quit(0)
		return

	var duel: Object = ClassDB.instantiate("OCGDuel")
	if duel == null or not bool(duel.call("open", seed_value, scripts_path, cards_path)):
		print("PROBE FAILED: the native duel failed to open")
		quit(1)
		return
	var deck := PackedInt32Array(_deck_for(deck_name))
	if not bool(duel.call("add_deck", 0, deck)) or not bool(duel.call("add_deck", 1, deck)):
		print("PROBE FAILED: the native core rejected the deck for %s" % deck_name)
		quit(1)
		return
	duel.call("start")
	if not bool(duel.call("seat_open", seed_value)):
		print("PROBE FAILED: the native seat host failed to open")
		quit(1)
		return

	var controllers: Array = [Controller.new(), Controller.new()]
	var status = load("res://scripts/ocg_duel_status.gd").new()
	for seat in range(2):
		if not bool(controllers[seat].attach(duel, seat, status)):
			print("PROBE FAILED: seat %d could not attach: %s" % [seat, controllers[seat].message])
			quit(1)
			return
	var opponent = Opponent.new()

	var kinds: Dictionary = {}
	var types: Dictionary = {}
	var answered: Array[int] = [0, 0]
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
			if state_name == Controller.STATE_ENDED:
				ended = true
				break
			if state_name == Controller.STATE_UNSUPPORTED:
				stop_reason = "seat %d met an unsupported prompt: %s" % [seat, str(view.get("message", ""))]
				break
			if state_name == Controller.STATE_ERROR or state_name == Controller.STATE_UNAVAILABLE:
				stop_reason = "seat %d stopped: %s" % [seat, str(view.get("message", ""))]
				break
			if state_name != Controller.STATE_AWAITING_CHOICE:
				continue
			progressed = true
			var kind := str(view.get("prompt_kind", ""))
			kinds[kind] = int(kinds.get(kind, 0)) + 1
			var choice: Dictionary
			if seat == 1:
				var turn: Dictionary = opponent.take_turn(controller)
				if not bool(turn.get("ok", false)):
					stop_reason = "the opponent refused a %s prompt: %s" % [kind, str(turn.get("reason", ""))]
					break
				choice = {"ok": true}
			else:
				choice = _human_side_choice(controller)
			answered[seat] += 1
			if not bool(choice.get("ok", false)):
				stop_reason = "seat %d could not answer a %s prompt: %s" % [seat, kind, str(choice.get("error", choice.get("reason", "")))]
				break
		# Types are counted per read in the controller, so they are gathered from
		# both seats after every cycle rather than from a prompt-kind table here.
		for seat in range(2):
			var counts: Dictionary = controllers[seat].message_type_counts
			for key in counts.keys():
				types[key] = int(types.get(key, 0)) + int(counts[key])
			controllers[seat].message_type_counts.clear()
		if not stop_reason.is_empty() or ended:
			break
		if progressed:
			stall = 0
		else:
			stall += 1
			if stall >= STALL_LIMIT:
				stop_reason = "the engine stopped asking either seat for %d cycles" % STALL_LIMIT
				break

	var target := int(DECKS[deck_name].get("target", 0))
	var status_view: Dictionary = status.to_ui()
	print("PROBE deck=%s seed=%d ended=%s winner=%d cycles=%d answered=%s" % [
		deck_name, seed_value, str(ended), int(status_view.get("winner", -1)), cycles, str(answered)])
	print("PROBE types=%s" % str(types))
	print("PROBE kinds=%s" % str(kinds))
	if target > 0:
		print("PROBE target=%d seen=%d reached=%s" % [target, int(types.get(target, 0)), str(int(types.get(target, 0)) > 0)])
	if not stop_reason.is_empty():
		print("PROBE stop=%s" % stop_reason)
		quit(2)
		return
	quit(0)
