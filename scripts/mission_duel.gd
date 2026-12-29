extends RefCounted
class_name MissionDuel
## The duel a mission runs: the real engine, the real script set, the same seat
## path a person uses. Nothing here decides a winner by itself - the result is
## whatever the engine reports.

const Source = preload("res://scripts/duel_seat_source.gd")
const Controller = preload("res://scripts/duel_controller.gd")
const Opponent = preload("res://scripts/duel_opponent.gd")

var source = null
var rival = null
var opponent = null
## The player's seat is driven by the same policy as the opponent: it stands in
## for a person at the keyboard, and a weaker stand-in only measures the stand-in.
var player_ai = null
## How often the run yields a frame to the engine. Zero means never.
var yield_every := 25
## When true the player's seat is driven by the full opponent policy.
var use_player_ai := false
var quest_id := ""
var winner := -1
var player_lp := 0
var rival_lp := 0
var steps := 0
var ended := false
## Why a run stopped without an ending, or "" when the engine ended it.
var stall := ""
## How many consecutive refused views the loop retries before it stops and says
## so. A refusal is retried because the seat keeps the prompt it was given and the
## next poll re-delivers it; a refusal that repeats is a batch the duel cannot
## hand over, which is a bug report, not a spin.
const REFUSAL_LIMIT := 8
## How many answers one prompt may take before the loop calls it a policy loop.
## A prompt moves when it is answered; forty answers that leave it open mean the
## policy is toggling, and no number of steps will end that duel.
const ANSWER_LIMIT := 40

func open(seed_value: int, deck: Array, scripts_dir: String, cards_path: String, seat: int = 0) -> bool:
	source = Source.new()
	if not source.open(seed_value, deck, scripts_dir, cards_path, seat):
		return false
	rival = Controller.new()
	rival.attach(source._duel, 1)
	opponent = Opponent.new(rival)
	player_ai = Opponent.new(source.controller)
	return true

## Drive the duel to its end. Seat 0 is the player's seat and polls first, so the
## batch is built for it; seat 1 is the opponent.
func run_to_end(max_steps: int = 2500) -> Dictionary:
	if source == null:
		return {"ended": false, "error": "no duel open"}
	var tree := Engine.get_main_loop()
	var refusal_streak := 0
	var answers_for_prompt := 0
	var last_answered := -1
	for step in range(max_steps):
		steps = step
		# The extension finishes work on a frame boundary, so a long run has to
		# give the engine one now and then or both seats end up idle.
		if yield_every > 0 and step % yield_every == yield_every - 1 and tree is SceneTree:
			await tree.process_frame
		source.poll()
		if source.phase == "error":
			# A refused view is retried: the seat keeps the prompt it was given, so the
			# next poll can deliver it with its real id. A refusal that repeats is a
			# batch this duel cannot hand over, and spinning on it loses a night.
			refusal_streak += 1
			if refusal_streak >= REFUSAL_LIMIT:
				stall = "STALLED: seat 0 refused %d views in a row at step %d (%s)" % [refusal_streak, step, str(source.message)]
				break
		else:
			refusal_streak = 0
		var rival_view: Dictionary = rival.poll()
		if str(rival_view.get("state", "")) == Controller.STATE_AWAITING_CHOICE:
			var rival_prompt := int(rival_view.get("prompt_id", 0))
			answers_for_prompt = answers_for_prompt + 1 if rival_prompt == last_answered else 1
			last_answered = rival_prompt
			if answers_for_prompt > ANSWER_LIMIT:
				stall = "STALLED: seat 1 answered prompt %d %d times without the prompt moving at step %d" % [rival_prompt, answers_for_prompt, step]
				break
			var decision: Dictionary = opponent.decide(rival_view)
			if not str(decision.get("id", "")).is_empty():
				rival.choose(str(decision["id"]), rival_prompt)
		if source.phase == "awaiting_choice":
			var ids: Array = source.controller.option_ids()
			var pick := ""
			if use_player_ai:
				pick = str(player_ai.decide({"prompt_kind": str(source.prompt.get("kind", "")), "prompt": source.prompt, "options": source.options, "seat": 0, "prompt_id": int(source.prompt_id)}).get("id", ""))
			else:
				pick = _player_pick(ids, str(source.prompt.get("kind", "")), source.options, source.prompt)
			if not pick.is_empty():
				var player_prompt := int(source.prompt_id)
				answers_for_prompt = answers_for_prompt + 1 if player_prompt == last_answered else 1
				last_answered = player_prompt
				if answers_for_prompt > ANSWER_LIMIT:
					stall = "STALLED: seat 0 answered prompt %d %d times without the prompt moving at step %d" % [player_prompt, answers_for_prompt, step]
					break
				source.answer(pick)
		if source.phase == "ended" or source.phase == "unsupported":
			break
	ended = source.phase == "ended"
	winner = int(source.winner)
	player_lp = int(source.life_points)
	rival_lp = int(source.rival_life_points)
	return {
		"ended": ended,
		"stall": stall,
		"seat_refusals": _seat_refusals(),
		"unbound_prompt": _unbound_prompt(),
		"winner": winner,
		"player_lp": player_lp,
		"rival_lp": rival_lp,
		"steps": steps,
		"message": str(source.message),
		"script_misses": int(source._duel.script_misses()) if source._duel != null else -1,
	}

## The seat host's own refusal counts, so a run can say what it swallowed instead
## of looking clean because nothing printed.
func _seat_refusals() -> Dictionary:
	var out: Dictionary = {}
	if source == null or source._duel == null or not source._duel.has_method("seat_refusals"):
		return out
	for code in [1, 2, 3, 4, 5, 6]:
		var count := int(source._duel.call("seat_refusals", code))
		if count > 0:
			out[str(code)] = count
	return out

## Views refused because they carried a prompt with no prompt id. A normal duel
## refuses none, so a test can assert zero, and a non-zero count names its cause.
func _unbound_prompt() -> int:
	if source == null or source._duel == null or not source._duel.has_method("seat_unbound"):
		return -1
	return int((source._duel.call("seat_unbound") as Dictionary).get("count", -1))

## The player's own policy for this slice: play the card, attack, end the phase.
## It is a driver, not the game's AI - the player's seat is where a person would
## be, so nothing here may read the opponent's view.
func _player_pick(ids: Array, kind: String, options: Array = [], prompt: Dictionary = {}) -> String:
	if ids.is_empty():
		return ""
	# A multi-card selection needs the submit, not another toggle: answering with
	# a card id when the prompt wants a finished selection is how a duel stalls.
	if kind == "select_card" and bool(prompt.get("multi", false)):
		if ids.has("select_card:submit"):
			return "select_card:submit"
		for candidate in options:
			if str(candidate.get("kind", "")) == "card" and not bool(candidate.get("selected", false)):
				return str(candidate.get("id", ""))
		return ""
	for prefix in ["option:select:1", "idle:summon:", "idle:activate:", "idle:set_spell_trap:", "idle:set_monster:", "place:", "chain:activate:", "battle:attack:", "idle:to_battle:"]:
		for candidate in ids:
			if str(candidate).begins_with(prefix):
				return str(candidate)
	for candidate in ids:
		if str(candidate).begins_with("chain:pass") or str(candidate).begins_with("idle:to_end") or str(candidate).begins_with("battle:to_end"):
			return str(candidate)
	return str(ids[0])
