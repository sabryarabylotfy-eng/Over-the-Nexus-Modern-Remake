extends SceneTree
## A real duel between two different decks, played to a result.
##
## Seat 0 plays the player's deck and seat 1 plays the original game's deck for
## the challenger, which is shorter than the player's 40-card minimum and is dealt
## as it is. The test proves the seats really are dealt different lists - not that
## two lists were passed to add_deck, but that each seat's own hand comes from its
## own deck and that the two hands cannot both have come from one list - and then
## plays the duel out with both seats acting through the game's own controllers.
##
## Needs the built extension and the ignored res://ocg/ data staged, like
## tests/ocgduel_opponent_duel_in_project.gd.
##
## Run: godot --headless --path . --script res://tests/crash_town_duel_pair_real.gd -- --seed=11

const Controller = preload("res://scripts/duel_controller.gd")
const Opponent = preload("res://scripts/duel_opponent.gd")
const FieldProjection = preload("res://scripts/ocg_field_projection.gd")
const DuelStatus = preload("res://scripts/ocg_duel_status.gd")

const DUEL_ID := "duel.crash_town_challenger"
const MAX_CYCLES := 20000
const STALL_LIMIT := 400

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _fail(reason: String) -> void:
	push_error("DUEL PAIR TEST FAILED: " + reason)
	print("RESULT: duel pair failed - " + reason)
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

func _counts(cards: Array) -> Dictionary:
	var counts: Dictionary = {}
	for card_id in cards:
		counts[int(card_id)] = int(counts.get(int(card_id), 0)) + 1
	return counts

## True when every card in `hand` appears in `deck` at least as often.
func _from_deck(hand: Array, deck: Array) -> bool:
	var available := _counts(deck)
	for card_id in hand:
		var id := int(card_id)
		if int(available.get(id, 0)) <= 0:
			return false
		available[id] = int(available[id]) - 1
	return true

## Seat 0's policy: the last offered option, deliberately the opposite end of the
## opponent's rules so a defect in one cannot hide behind the other.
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

	var registry: Node = root.get_node_or_null("ContentRegistry")
	var library := LegacyDeckLibrary.new()
	if registry == null or not library.load_from_files():
		_fail("the content registry or the legacy card data is unavailable")
		return
	var duel_record: Dictionary = registry.call("get_duel", DUEL_ID)
	if duel_record.is_empty():
		_fail("the challenger's duel record is missing")
		return
	# The player's deck file is not part of a headless run, so the resolution falls
	# back to a legacy deck that meets the player's rules, exactly as the field
	# does on a machine with no saved deck.
	var pair := DuelDecks.pair_for(duel_record, library)
	if not bool(pair.get("ok", false)):
		_fail("the pair did not resolve: " + String(pair.get("error", "")))
		return
	var player_cards: Array = pair.get("player", [])
	var opponent_cards: Array = pair.get("opponent", [])
	print("DECKS: player=%d opponent=%d opponent_deck=%s rules=%s player_source=%s" % [
		player_cards.size(), opponent_cards.size(), String(pair.get("opponent_deck", "")),
		String(pair.get("rules", "")), String(pair.get("player_source", "")),
	])
	_expect(_counts(player_cards) != _counts(opponent_cards), "the two seats are given different decks")
	# Why the checks below cannot pass by chance: a hand is five cards, and the two
	# decks share at most four of them, so a five-card hand drawn from one deck
	# must contain a card the other deck does not have. If both seats were handed
	# the same array, the seat that should have had the other deck would fail its
	# subset check on every run, not occasionally.
	var shared := 0
	var player_counts := _counts(player_cards)
	var opponent_counts := _counts(opponent_cards)
	for card_id in player_counts:
		shared += mini(int(player_counts[card_id]), int(opponent_counts.get(card_id, 0)))
	print("OVERLAP: the two decks share %d card(s); the player has %d the opponent does not, the opponent has %d the player does not" % [
		shared, player_cards.size() - shared, opponent_cards.size() - shared,
	])
	_expect(shared < 5, "the two decks share fewer than five cards, so a five-card hand from one cannot pass as a hand from the other")
	_expect(opponent_cards.size() < DeckModel.MAIN_MINIMUM or int(pair.get("opponent_main_size", 0)) < DeckModel.MAIN_MINIMUM, "the opponent's deck is under the player's 40-card minimum")

	var duel: Object = ClassDB.instantiate("OCGDuel")
	if duel == null or not bool(duel.call("open", seed_value, scripts_path, cards_path)):
		_fail("the native duel failed to open")
		return
	if not bool(duel.call("add_deck", 0, PackedInt32Array(player_cards))):
		_fail("the native core rejected the player's deck: " + str(duel.call("last_error")))
		return
	if not bool(duel.call("add_deck", 1, PackedInt32Array(opponent_cards))):
		_fail("the native core rejected the opponent's deck: " + str(duel.call("last_error")))
		return
	duel.call("start")
	if not bool(duel.call("seat_open", seed_value)):
		_fail("the native seat host failed to open")
		return

	var shared_status = DuelStatus.new()
	var controllers: Array = [Controller.new(), Controller.new()]
	for seat in range(2):
		if not bool(controllers[seat].attach(duel, seat, shared_status)):
			_fail("seat %d controller could not attach: %s" % [seat, controllers[seat].message])
			return
	var opponent = Opponent.new()
	var projection = FieldProjection.new()

	var answered: Array[int] = [0, 0]
	var stall := 0
	var cycles := 0
	var ended := false
	var stop_reason := ""
	var hands_checked := false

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
				break
			if state_name == Controller.STATE_UNSUPPORTED:
				stop_reason = "seat %d met an unsupported prompt family: %s" % [seat, str(view.get("message", ""))]
				break
			if state_name != Controller.STATE_AWAITING_CHOICE:
				continue
			progressed = true
			var choice: Dictionary
			if seat == 1:
				var turn: Dictionary = opponent.take_turn(controller)
				if not bool(turn.get("ok", false)):
					stop_reason = "the opponent refused a %s prompt: %s" % [str(view.get("prompt_kind", "")), str(turn.get("reason", ""))]
					break
				choice = {"ok": true}
				answered[1] += int(turn.get("actions", 0))
			else:
				choice = _human_side_choice(controller)
				answered[0] += 1
			if not bool(choice.get("ok", false)):
				stop_reason = "seat %d could not answer a %s prompt: %s" % [seat, str(view.get("prompt_kind", "")), str(choice.get("error", choice.get("reason", "")))]
				break
		if not stop_reason.is_empty():
			break
		if ended:
			break
		# Once the opening draws are in, each seat's own view is read and checked
		# against the deck that seat was given. This is the check the earlier tests
		# could not make: with one deck on both seats, every hand belongs to it.
		if not hands_checked and cycles >= 2:
			hands_checked = true
			var seat0: Dictionary = projection.snapshot(duel, 0)
			var seat1: Dictionary = projection.snapshot(duel, 1)
			if bool(seat0.get("ok", false)) and bool(seat1.get("ok", false)):
				var hand0: Array = seat0.get("state", {}).get("player", {}).get("hand", [])
				var hand1: Array = seat1.get("state", {}).get("player", {}).get("hand", [])
				var own0: Array = []
				for code in hand0:
					if int(code) != 0:
						own0.append(int(code))
				var own1: Array = []
				for code in hand1:
					if int(code) != 0:
						own1.append(int(code))
				print("HANDS: seat0=%s seat1=%s" % [str(own0), str(own1)])
				_expect(not own0.is_empty() and not own1.is_empty(), "both seats could see their own opening hand (%d and %d cards)" % [own0.size(), own1.size()])
				_expect(_from_deck(own0, player_cards), "seat 0's hand comes from the player's deck")
				_expect(_from_deck(own1, opponent_cards), "seat 1's hand comes from the opponent's deck")
				var distinguishing := 0
				for code in own1:
					if not _counts(player_cards).has(int(code)):
						distinguishing += 1
				for code in own0:
					if not _counts(opponent_cards).has(int(code)):
						distinguishing += 1
				_expect(distinguishing > 0, "the two opening hands cannot have come from one deck (%d cards appear in only one)" % distinguishing)
			else:
				_expect(false, "both seats' projections could be read")
		if progressed:
			stall = 0
		else:
			stall += 1
			if stall >= STALL_LIMIT:
				stop_reason = "the engine stopped asking either seat for %d cycles" % STALL_LIMIT
				break

	var status: Dictionary = shared_status.to_ui()
	print("STATUS: turn=%d phase=%s lp=%s winner=%d ended=%s" % [
		int(status.get("turn", 0)), str(status.get("phase", "")), str(status.get("lp", [])),
		int(status.get("winner", -1)), str(bool(status.get("ended", false))),
	])
	print("PLAY: cycles=%d answered_seat0=%d answered_seat1=%d" % [cycles, answered[0], answered[1]])

	if not stop_reason.is_empty():
		_fail(stop_reason)
		return
	_expect(hands_checked, "the opening hands were read before the duel ended")
	_expect(ended, "the duel reached a terminal engine state with two different decks")
	_expect(answered[0] > 0 and answered[1] > 0, "both seats answered prompts (%d and %d)" % [answered[0], answered[1]])
	if failures > 0:
		_fail("%d check(s) failed" % failures)
		return
	print("DUEL PAIR TESTS PASSED: the player and the challenger were dealt different decks, each seat's own hand came from the deck that seat was given, and the duel played to a result with both seats acting.")
	quit(0)
