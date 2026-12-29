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
	for step in range(max_steps):
		steps = step
		# The extension finishes work on a frame boundary, so a long run has to
		# give the engine one now and then or both seats end up idle.
		if yield_every > 0 and step % yield_every == yield_every - 1 and tree is SceneTree:
			await tree.process_frame
		source.poll()
		var rival_view: Dictionary = rival.poll()
		if str(rival_view.get("state", "")) == Controller.STATE_AWAITING_CHOICE:
			var decision: Dictionary = opponent.decide(rival_view)
			if not str(decision.get("id", "")).is_empty():
				rival.choose(str(decision["id"]), int(rival_view.get("prompt_id", 0)))
		if source.phase == "awaiting_choice":
			var ids: Array = source.controller.option_ids()
			var pick := ""
			if use_player_ai:
				pick = str(player_ai.decide({"prompt_kind": str(source.prompt.get("kind", "")), "prompt": source.prompt, "options": source.options, "seat": 0}).get("id", ""))
			else:
				pick = _player_pick(ids, str(source.prompt.get("kind", "")), source.options, source.prompt)
			if not pick.is_empty():
				source.answer(pick)
		if source.phase == "error" and str(source.message).contains("code 3"):
			continue
		if source.phase == "ended" or source.phase == "unsupported":
			break
	ended = source.phase == "ended"
	winner = int(source.winner)
	player_lp = int(source.life_points)
	rival_lp = int(source.rival_life_points)
	return {
		"ended": ended,
		"winner": winner,
		"player_lp": player_lp,
		"rival_lp": rival_lp,
		"steps": steps,
		"message": str(source.message),
		"script_misses": int(source._duel.script_misses()) if source._duel != null else -1,
	}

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
