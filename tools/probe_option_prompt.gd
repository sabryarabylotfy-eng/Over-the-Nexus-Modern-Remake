extends SceneTree
## Scratch probe: can a real duel ask MSG_SELECT_OPTION, and does the patched
## controller's one-byte answer get accepted by the host?

const Controller = preload("res://scripts/duel_controller.gd")
const POISON := 8842266

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var deck := PackedInt32Array()
	for i in 40:
		deck.append(POISON)
	var duel: Object = ClassDB.instantiate("OCGDuel")
	if not bool(duel.call("open", 11, "/tmp/testscripts", "/tmp/fullcards.bin")):
		print("OPEN FAILED: ", duel.call("last_error"))
		quit(1)
		return
	if not bool(duel.call("add_deck", 0, deck)) or not bool(duel.call("add_deck", 1, deck)):
		print("DECK REFUSED: ", duel.call("last_error"))
		quit(1)
		return
	duel.call("start")
	duel.call("seat_open", 11)
	var controllers: Array = [Controller.new(), Controller.new()]
	for seat in range(2):
		controllers[seat].attach(duel, seat)
	# First look: what does the engine say at all?
	var probe = controllers[0]._session.poll_seat(duel, 0)
	var types := []
	for e in probe.get("events", []):
		types.append("%s:%s" % [str(e.get("kind", "")), str(e.get("type", ""))])
	print("FIRST VIEW ok=%s events=%s" % [str(probe.get("ok")), str(types)])
	controllers[0].reset()
	var idle_steps := 0
	var kinds := {}
	var option_answers := 0
	var option_refusals := 0
	for step in range(400):
		var progressed := false
		for seat in range(2):
			var c = controllers[seat]
			if c.state == Controller.STATE_UNSUPPORTED or c.state == Controller.STATE_ENDED:
				continue
			if c.state == Controller.STATE_ERROR:
				print("SEAT %d ERROR: %s" % [seat, c.message])
				continue
			var view: Dictionary = c.poll()
			if str(view.get("state", "")) != Controller.STATE_AWAITING_CHOICE:
				continue
			var kind := str(view.get("prompt_kind", ""))
			kinds[kind] = int(kinds.get(kind, 0)) + 1
			var ids: Array = c.option_ids()
			if kinds[kind] <= 4:
				print("PROMPT seat %d kind=%s ids=%s" % [seat, kind, str(ids)])
			var pick := ""
			for candidate in ids:
				if str(candidate).begins_with("idle:activate:"):
					pick = str(candidate)
					break
			if pick.is_empty():
				for candidate in ids:
					if str(candidate).begins_with("idle:to_end") or str(candidate).begins_with("battle:to_end"):
						pick = str(candidate)
						break
			if pick.is_empty() and not ids.is_empty():
				pick = str(ids[0])
			if pick.is_empty():
				continue
			var choice: Dictionary = c.choose(pick, int(view.get("prompt_id", 0)))
			if not bool(choice.get("ok", false)):
				if kind == "option":
					option_refusals += 1
					print("OPTION REFUSED seat %d: dict=%s state=%s msg=%s" % [seat, str(choice), c.state, c.message])
				else:
					print("REFUSED seat %d kind=%s: %s" % [seat, kind, str(choice.get("error", ""))])
				continue
			progressed = true
			if kind == "option":
				option_answers += 1
				print("OPTION ANSWERED seat %d prompt_id=%d option=%s" % [seat, int(view.get("prompt_id", 0)), pick])
		if not progressed:
			idle_steps += 1
			if idle_steps >= 12:
				break
		else:
			idle_steps = 0
	print("KINDS=%s option_answers=%d option_refusals=%d" % [str(kinds), option_answers, option_refusals])
	print("PROBE DONE")
	quit(0)
