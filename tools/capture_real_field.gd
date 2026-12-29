extends SceneTree
## Throwaway capture: the duel field fed by a real engine through the seat API.
## Seat 0 is the human and polls first, so the batch is built for its seat. Seat 1
## is driven by the seat-aware controller with a first-option policy: a bounded
## test driver, not opponent AI.

const OUT := "/downloads/field-real/"
const Source = preload("res://scripts/duel_seat_source.gd")
const Controller = preload("res://scripts/duel_controller.gd")
const DECK := [
	26202165,26202165,26202165,26202165,26202165,
	26202165,26202165,26202165,26202165,26202165,
	54652250,54652250,54652250,54652250,54652250,
	54652250,54652250,54652250,54652250,54652250,
	83764718,83764718,83764718,83764718,83764718,
	83764718,83764718,83764718,83764718,83764718,
	55144522,55144522,55144522,55144522,55144522,
	55144522,55144522,55144522,55144522,55144522,
]

var shots := 0

func _initialize() -> void:
	call_deferred("_run")

func _settle(n: int = 8) -> void:
	for i in n:
		await process_frame

## The policy the extension smoke uses: take an offered action, and for a
## multi-card selection submit when the range is satisfied, otherwise pick an
## unselected candidate. Never a toggle that cannot complete.
func _pick(c: Variant, view: Dictionary, first_option: bool = false) -> String:
	var ids: Array = c.option_ids()
	if ids.is_empty():
		return ""
	if str(view.get("prompt_kind", "")) == "select_card" and bool(view.get("prompt", {}).get("multi", false)):
		if ids.has("select_card:submit"):
			return "select_card:submit"
		for candidate in view.get("options", []):
			if str(candidate.get("kind", "")) == "card" and not bool(candidate.get("selected", false)):
				return str(candidate.get("id", ""))
		return ""
	# Play the game rather than pass it: summon, activate, then set, and only
	# then end a phase. A policy that ends the turn first never puts a card on
	# the board, which is what made the first full-duel run look static.
	# Poison of the Old Man offers recovery first and damage second; the burn run
	# wants the damage choice so a life total actually falls.
	if first_option:
		# A passive driver: it declines every chain and ends every phase, so a run
		# can show seat 0 winning on damage instead of both sides trading burn.
		if OS.get_environment("RIVAL_PASSIVE") != "":
			for candidate in ids:
				if str(candidate).begins_with("chain:pass") or str(candidate).begins_with("idle:to_end") or str(candidate).begins_with("battle:to_end") or str(candidate).begins_with("idle:to_battle"):
					return str(candidate)
			return str(ids[ids.size() - 1])
		# The rival is a bounded test driver, not an opponent: it takes the first
		# choice its prompt offers. Seat 0 takes the damage branch, so a run can
		# end on damage rather than on both sides recovering.
		for candidate in ids:
			if str(candidate).begins_with("option:select:"):
				return str(candidate)
	for candidate in ids:
		if str(candidate) == "option:select:1":
			return str(candidate)
	for prefix in ["idle:summon:", "idle:activate:", "option:select:", "idle:set_monster:", "idle:set_spell_trap:", "chain:activate:", "battle:attack:", "idle:to_battle:"]:
		for candidate in ids:
			if str(candidate).begins_with(prefix):
				return str(candidate)
	for candidate in ids:
		if str(candidate).begins_with("chain:pass") or str(candidate).begins_with("idle:to_end") or str(candidate).begins_with("battle:to_end"):
			return str(candidate)
	return str(ids[0])

func _shot(name: String) -> void:
	await _settle(4)
	var img := root.get_texture().get_image()
	img.save_png(OUT + name + ".png")
	print("SHOT %s" % name)

func view_of(source) -> Dictionary:
	return {"prompt_kind": str(source.prompt.get("kind", "")), "prompt": source.prompt, "options": source.options}

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	root.size = Vector2i(1280, 720)
	await _settle(3)

	var source = Source.new()
	var deck: Array = DECK
	if OS.get_environment("DECK_REAL") != "":
		# Real effect cards, so the scripts are actually exercised: a flip effect
		# monster, a monster that gains a counter, a board wipe and a draw spell.
		deck = []
		for code in [26202165, 71413901, 53129443, 55144522]:
			for i in range(10):
				deck.append(code)
	if OS.get_environment("DECK_STORY") != "":
		# A real deck with a curve and a win condition, chosen so the scripts it
		# needs are the ones a repeated-card deck cannot exercise: search,
		# targeting, negation, a damage-step hand trap, and a special summon.
		deck = []
		var story := [
			{"code": 26202165, "count": 3},  # Sangan: searches on destruction
			{"code": 71413901, "count": 7},  # Breaker: targets, removes a counter
			{"code": 37742478, "count": 7},  # Honest: resolves in the damage step
			{"code": 2460565, "count": 7},   # Marauding Captain: special summons
			{"code": 89631139, "count": 2},  # Blue-Eyes: the curve's top
			{"code": 53129443, "count": 2},  # Dark Hole: board wipe
			{"code": 55144522, "count": 2},  # Pot of Greed: draw
			{"code": 32807846, "count": 3},  # Reinforcement of the Army: searches
			{"code": 83764718, "count": 2},  # Monster Reborn: targets a graveyard card
			{"code": 14087893, "count": 3},  # Book of Moon: targets, turns face down
			{"code": 41420027, "count": 2},  # Solemn Judgment: negation
		]
		for entry in story:
			for i in range(int(entry["count"])):
				deck.append(int(entry["code"]))
	if OS.get_environment("BURN") != "":
		deck = []
		for i in range(40):
			deck.append(8842266)
	var opened: bool = source.open(int(OS.get_environment("SEED")) if OS.get_environment("SEED") != "" else 11, deck, (OS.get_environment("SCRIPTS_DIR") if OS.get_environment("SCRIPTS_DIR") != "" else ProjectSettings.globalize_path("res://cardscripts")), ProjectSettings.globalize_path("res://cards.bin"), 0)
	print("OPEN=%s phase=%s message=%s" % [str(opened), source.phase, source.message])
	if not opened:
		quit(1)
		return

	var field: Node = load("res://scenes/duel/duel_field.tscn").instantiate()
	root.add_child(field)
	field.set_title("REAL DUEL  seed 11\nseat 0 is you")
	field.set_info("Five cards dealt by the engine through seat 0's own view.")
	await _settle(10)

	var rival = Controller.new()
	rival.attach(source._duel, 1)
	var answered_prompt := false
	var got_hand := false
	var got_option := false
	var got_chain := false
	var got_zone := false
	var rival_hand_cards: Array = []
	var got_damage := false
	var stale_polls := 0
	for step in range(2500):
		source.poll()                                  # seat 0 first: the batch is built for it
		var rview: Dictionary = rival.poll()
		if str(rview.get("state", "")) == Controller.STATE_AWAITING_CHOICE:
			var rpick: String = _pick(rival, rview, true)
			if not rpick.is_empty():
				rival.choose(rpick, int(rview.get("prompt_id", 0)))
			else:
				print("RIVAL STUCK kind=%s ids=%s state=%s msg=%s" % [str(rview.get("prompt_kind", "")), str(rival.option_ids()), str(rview.get("state", "")), str(rview.get("message", ""))])
		for code in rival.own_draw_codes():
			rival_hand_cards.append(int(code))
		for placement in rival.own_placements():
			var at := rival_hand_cards.find(int(placement.get("code", 0)))
			if at != -1:
				rival_hand_cards.remove_at(at)
		source.rival_hand = rival_hand_cards.size()
		for event in source.controller._events:
			if int(event.get("type", -1)) == 70:
				var body_value: Variant = event.get("body", PackedByteArray())
				if typeof(body_value) == TYPE_PACKED_BYTE_ARRAY and (body_value as PackedByteArray).size() >= 4:
					print("ACTIVATED %d" % (body_value as PackedByteArray).decode_u32(0))
		field.set_state(source.field_state())
		field.set_status(source.message, "alert" if source.phase == "unsupported" else ("ok" if source.phase == "ready" else "info"))
		print("STEP %d phase=%s hand=%d kind=%s id=%d options=%d" % [step, source.phase, source.hand.size(), str(source.prompt.get("kind", "")), source.prompt_id, source.options.size()])

		if not got_damage and (source.life_points != 8000 or source.rival_life_points != 8000):
			got_damage = true
			field.set_status("Life points moved: you %d, rival %d." % [source.life_points, source.rival_life_points], "ok")
			await _shot("real_damage")
		if not source.zones.is_empty() and not got_zone:
			got_zone = true
			var first_zone: String = str(source.zones.keys()[0])
			field.set_status("Placed from the player's own choice: %s now holds card %d." % [first_zone, int(source.zones[first_zone].get("id", 0))], "ok")
			await _shot("real_zone_placed")
		if source.hand.size() > 0 and not got_hand:
			got_hand = true
			await _shot("real_hand")
		if source.phase == "awaiting_choice":
			var pick: String = _pick(source.controller, view_of(source))
			if not pick.is_empty():
				var kind_before := str(source.prompt.get("kind", ""))
				var answer: Dictionary = source.answer(pick)
				print("ANSWER %s ok=%s err=%s" % [pick, str(answer.get("ok")), str(answer.get("error", ""))])
				if bool(answer.get("ok", false)) and kind_before == "chain" and not got_chain:
					got_chain = true
					field.set_status("Answered a real chain prompt (%d) with %s." % [int(answer.get("prompt_id", 0)), pick], "ok")
					await _shot("real_chain_answered")
				if bool(answer.get("ok", false)):
					if kind_before == "option" or pick.begins_with("option:"):
						got_option = true
						field.set_status("Answered a real SELECT_OPTION prompt (%d) with %s." % [int(answer.get("prompt_id", 0)), pick], "ok")
						await _shot("real_option_answered")
					elif not answered_prompt:
						answered_prompt = true
						field.set_status("Answered prompt %d through the seat API: %s." % [int(answer.get("prompt_id", 0)), pick], "ok")
						await _shot("real_prompt_answered")
		if source.phase == "error" and str(source.message).contains("code 3"):
			# The host built this batch for the other seat, so this seat's view is
			# stale until that seat answers. Drive it and poll this seat again
			# instead of treating a normal ordering turn as a fatal refusal.
			stale_polls += 1
			if stale_polls <= 2:
				print("STALE step=%d msg=%s" % [step, str(source.message)])
			continue
		if source.phase == "unsupported":
			await _shot("real_unsupported")
			break
		if source.phase == "ended":
			field.set_status(source.message, "ok")
			await _shot("real_ended")
			break
	await _shot("real_field_final")
	print("SCRIPT MISSES %d %s" % [int(source._duel.script_misses()), str(source._duel.script_miss_names())])
	print("FINAL phase=%s hand=%s zones=%d lp=%d/%d rival_hand=%d message=%s" % [source.phase, str(source.hand), source.zones.size(), source.life_points, source.rival_life_points, source.rival_hand, source.message])
	print("CAPTURE DONE")
	quit(0)
