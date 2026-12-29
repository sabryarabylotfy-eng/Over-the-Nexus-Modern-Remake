extends SceneTree
## The AI's card-selection branch: choose cards until the engine's minimum is met,
## then submit. The stall this replaces was a toggle loop - the same card id
## answered for ever while the prompt stayed open - so what is checked is that the
## prompt moves, not that one id looks reasonable.

const Opponent = preload("res://scripts/duel_opponent.gd")

class StubController:
	extends RefCounted
	var ids: Array = []
	var chosen := 0
	func option_ids() -> Array:
		return ids
	func selection_size() -> int:
		return chosen
	func own_life_points() -> Dictionary:
		return {"player": 8000, "rival": 8000}

var failures := 0

func _check(name: String, ok: bool, detail: String) -> void:
	print("%s %s: %s" % ["PASS" if ok else "FAIL", name, detail])
	if not ok:
		failures += 1

func _initialize() -> void:
	var stub := StubController.new()
	stub.ids = ["select_card:0", "select_card:1", "select_card:2", "select_card:submit"]
	var ai = Opponent.new(stub)
	var view := {"prompt_kind": "select_card", "prompt": {"min": 2, "max": 3}, "options": [], "seat": 0, "prompt_id": 7}

	var first := str(ai.decide(view).get("id", ""))
	_check("nothing chosen yet, so take a card", first == "select_card:0", first)
	stub.chosen = 1
	var second := str(ai.decide(view).get("id", ""))
	_check("one chosen, so take the next card", second == "select_card:1", second)
	stub.chosen = 2
	var third := str(ai.decide(view).get("id", ""))
	_check("the minimum is met, so submit", third == "select_card:submit", third)

	# An optional selection (min 0) submits at once instead of toggling for ever.
	stub.chosen = 0
	var optional := {"prompt_kind": "select_card", "prompt": {"min": 0, "max": 2}, "options": [], "seat": 0, "prompt_id": 8}
	var declined := str(ai.decide(optional).get("id", ""))
	_check("an optional selection submits at once", declined == "select_card:submit", declined)

	# A prompt that offers nothing but the submit still submits.
	stub.ids = ["select_card:submit"]
	var fixed := str(ai.decide(view).get("id", ""))
	_check("a selection with no cards left submits", fixed == "select_card:submit", fixed)

	# Every card already chosen: submit rather than toggle one back off.
	stub.ids = ["select_card:0", "select_card:submit"]
	stub.chosen = 1
	var full := str(ai.decide(view).get("id", ""))
	_check("every offered card is chosen, so submit", full == "select_card:submit", full)

	print("OPPONENT SELECT SUMMARY failures=%d" % failures)
	quit(0 if failures == 0 else 1)
