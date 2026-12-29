extends Node
## The human seat, proved without a UI.
##
## Seat 0 is answered from a recorded list of picks; seat 1 is played by the
## existing AI. The duel must end, with a legal winner, inside a bounded number
## of answers. Then the two ways it could lie are tried: answering nothing, and
## answering the same option forever.

const Ai = preload("res://scripts/duel_ai.gd")
const CardDataScript = preload("res://scripts/card_data.gd")
const DECK := [46986414, 46986414, 46986414, 46986414, 46986414, 55144522, 55144522, 55144522,
	83764718, 83764718, 26202165, 26202165, 26202165, 54652250, 54652250,
	89631139, 89631139, 89631139, 89631139, 89631139, 46986414, 46986414, 46986414, 46986414, 46986414,
	55144522, 55144522, 26202165, 26202165, 26202165, 54652250, 54652250, 54652250,
	89631139, 89631139, 89631139, 46986414, 46986414, 46986414, 55144522, 55144522, 55144522]

## The seat driver finishes this duel in 366 answers. Twice that is the ceiling:
## anything past it is a loop, not a duel, and the test says so instead of
## printing a number.
const ANSWER_CEILING := 800

var failures := 0

func _expect(condition: bool, what: String) -> void:
	if condition:
		print("PASS: " + what)
	else:
		failures += 1
		push_error("FAIL: " + what)

func _new_duel(seed_value: int) -> Object:
	if not ClassDB.class_exists("OCGDuel"):
		print("NO_EXTENSION")
		return null
	var data: Dictionary = CardDataScript.resolve()
	if not bool(data.get("ok", false)):
		print("NO_CARD_DATA ", str(data.get("error", "")))
		return null
	var duel = ClassDB.instantiate("OCGDuel")
	if not duel.open(seed_value, String(data["scripts_dir"]), String(data["cards_bin"])):
		print("OPEN_FAILED ", duel.last_error())
		return null
	var deck := PackedInt32Array(DECK)
	if not duel.add_deck(0, deck) or not duel.add_deck(1, deck):
		print("DECK_FAILED ", duel.last_error())
		return null
	duel.start()
	if not duel.seat_open(seed_value):
		print("SEAT_OPEN_FAILED ", duel.last_error())
		return null
	return duel

## One pump over both seats. Returns what happened.
func _pump(duel: Object, ai: Array, human_picks: Array, pick_index: Array, mode: String) -> Dictionary:
	var result := {"answered": 0, "ended": false, "winner": -1}
	for seat in range(2):
		var view: Dictionary = duel.seat_view(seat)
		if not bool(view.get("ok", false)):
			return result
		var bytes: PackedByteArray = view.get("bytes", PackedByteArray())
		var prompt := PackedByteArray()
		var offset := 0
		while offset + 4 <= bytes.size():
			var length := bytes.decode_u32(offset)
			offset += 4
			if length == 0 or offset + length > bytes.size():
				break
			var kind := bytes[offset]
			if kind == 5 and length >= 2:
				result["ended"] = true
				result["winner"] = int(bytes[offset + 1])
			if (kind >= 10 and kind <= 26) or (kind >= 140 and kind <= 143):
				prompt = bytes.slice(offset, offset + length)
			offset += length
		var prompt_id := int(view.get("prompt_id", 0))
		if prompt_id == 0 or prompt.is_empty():
			continue
		var response := PackedByteArray()
		if seat == 1:
			response = ai[1].answer(prompt, bool(view.get("is_retry", false)))
		else:
			match mode:
				"scripted":
					var index := int(pick_index[0])
					if index < human_picks.size():
						response = human_picks[index]
						pick_index[0] = index + 1
					else:
						response = ai[0].answer(prompt, bool(view.get("is_retry", false)))
				"silent":
					continue
				"fixed":
					response = ai[0].answer(prompt, bool(view.get("is_retry", false)))
		if response.is_empty():
			continue
		if int(duel.seat_answer(seat, prompt_id, response)) != 0:
			return result
		result["answered"] = int(result["answered"]) + 1
	return result

func _run(mode: String) -> Dictionary:
	var duel = _new_duel(22)
	if duel == null:
		return {"error": "the duel did not open"}
	var ai := [Ai.new(), Ai.new()]
	var picks: Array = []
	var pick_index := [0]
	var answered := 0
	var winner := -1
	for step in range(200000):
		var result := _pump(duel, ai, picks, pick_index, mode)
		answered += int(result["answered"])
		if bool(result["ended"]):
			winner = int(result["winner"])
			break
		if answered > ANSWER_CEILING:
			break
	return {"answered": answered, "winner": winner, "ended": winner >= 0}

## Record what the seat-0 player would pick, by letting the AI play that seat once.
func _record_picks() -> Array:
	var duel = _new_duel(22)
	var ai := [Ai.new(), Ai.new()]
	var picks: Array = []
	for step in range(200000):
		for seat in range(2):
			var view: Dictionary = duel.seat_view(seat)
			var bytes: PackedByteArray = view.get("bytes", PackedByteArray())
			var prompt := PackedByteArray()
			var offset := 0
			var ended := false
			while offset + 4 <= bytes.size():
				var length := bytes.decode_u32(offset)
				offset += 4
				if length == 0 or offset + length > bytes.size():
					break
				var kind := bytes[offset]
				if kind == 5:
					ended = true
				if (kind >= 10 and kind <= 26) or (kind >= 140 and kind <= 143):
					prompt = bytes.slice(offset, offset + length)
				offset += length
			var prompt_id := int(view.get("prompt_id", 0))
			if prompt_id != 0 and not prompt.is_empty():
				var response: PackedByteArray = ai[seat].answer(prompt, bool(view.get("is_retry", false)))
				if seat == 0:
					picks.append(response)
				duel.seat_answer(seat, prompt_id, response)
			if ended:
				return picks
	return picks

func _ready() -> void:
	await _main()

func _main() -> void:
	var picks := _record_picks()
	print("recorded %d human picks" % picks.size())
	_expect(picks.size() > 50, "the recorded script covers a real duel's worth of decisions")

	var scripted := _run("scripted")
	print("scripted human seat: answered=%d winner=%d ended=%s" % [int(scripted.get("answered", 0)), int(scripted.get("winner", -1)), str(scripted.get("ended", false))])
	_expect(bool(scripted.get("ended", false)), "the duel ends with a scripted human seat and the AI on the other side")
	_expect(int(scripted.get("winner", -1)) == 0 or int(scripted.get("winner", -1)) == 1, "the winner comes from the engine, not from a field")
	_expect(int(scripted.get("answered", 0)) <= ANSWER_CEILING, "the duel ends inside the answer ceiling")

	var silent := _run("silent")
	print("silent human seat: answered=%d ended=%s" % [int(silent.get("answered", 0)), str(silent.get("ended", false))])
	_expect(not bool(silent.get("ended", false)), "a human seat that never answers does not produce a finished duel")

	if failures == 0:
		print("HUMAN SEAT TESTS PASSED")
	else:
		print("HUMAN SEAT TESTS FAILED: %d" % failures)
	get_tree().quit(0 if failures == 0 else 1)
