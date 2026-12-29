extends SceneTree
## Throwaway capture: the opponent AI playing through the real seat surface.
## Seat 1 is DuelOpponent. Seat 0 is either passive (it declines and ends every
## phase) or the same opponent, chosen with MODE. Every decision is printed.

const OUT := "/downloads/field-ai/"
const Source = preload("res://scripts/duel_seat_source.gd")
const Controller = preload("res://scripts/duel_controller.gd")
const Opponent = preload("res://scripts/duel_opponent.gd")
const MIXED := [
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

func _shot(name: String) -> void:
	await _settle(4)
	var img := root.get_texture().get_image()
	img.save_png(OUT + name + ".png")
	print("SHOT %s" % name)

## Seat 0's own driver for this capture: passive, or the same opponent.
func _passive(view: Dictionary, controller) -> String:
	var ids: Array = controller.option_ids()
	for prefix in ["chain:pass", "idle:to_end", "battle:to_end", "idle:to_battle"]:
		for candidate in ids:
			if str(candidate).begins_with(prefix):
				return str(candidate)
	if ids.is_empty():
		return ""
	return str(ids[ids.size() - 1])

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	root.size = Vector2i(1280, 720)
	await _settle(3)

	var mode := OS.get_environment("MODE")
	if mode == "":
		mode = "ai_vs_passive"
	var burn := OS.get_environment("BURN") != ""
	var deck: Array = MIXED.duplicate()
	if burn:
		deck = []
		for i in range(40):
			deck.append(8842266)
	if OS.get_environment("BEATER") != "":
		# A deck whose damage can outrun a heal: level 4, 2000 ATK, no effect.
		deck = []
		for i in range(40):
			deck.append(69247929)
	var seed_value := int(OS.get_environment("SEED")) if OS.get_environment("SEED") != "" else 11

	var source = Source.new()
	var opened: bool = source.open(seed_value, deck, ProjectSettings.globalize_path("res://cardscripts"), ProjectSettings.globalize_path("res://cards.bin"), 0)
	var deck_label := "beater" if OS.get_environment("BEATER") != "" else ("burn" if burn else "mixed")
	print("OPEN=%s phase=%s mode=%s deck=%s" % [str(opened), source.phase, mode, deck_label])
	if not opened:
		quit(1)
		return

	var field: Node = load("res://scenes/duel/duel_field.tscn").instantiate()
	root.add_child(field)
	field.set_title("REAL DUEL  seed %d\nseat 1 is the AI" % seed_value)
	field.set_info("The AI plays seat 1 through the same seat surface a person uses.")
	await _settle(8)

	var rival = Controller.new()
	rival.attach(source._duel, 1)
	var ai = Opponent.new(rival)
	var seat0_ai = Opponent.new(source.controller) if mode == "ai_vs_ai" else null
	var got_ai_shot := false

	for step in range(2500):
		source.poll()                                  # seat 0 first: the batch is built for it
		var rview: Dictionary = rival.poll()
		if str(rview.get("state", "")) == Controller.STATE_AWAITING_CHOICE:
			var decision: Dictionary = ai.decide(rview)
			if not str(decision.get("id", "")).is_empty():
				rival.choose(str(decision["id"]), int(rview.get("prompt_id", 0)))
		field.set_state(source.field_state())
		field.set_status(source.message, "alert" if source.phase == "unsupported" else ("ok" if source.phase == "ready" else "info"))

		if not got_ai_shot and not ai.log_lines.is_empty():
			got_ai_shot = true
			field.set_status(ai.log_lines[ai.log_lines.size() - 1], "ok")
			await _shot("ai_decision")

		if source.phase == "awaiting_choice":
			var pick := ""
			if seat0_ai != null:
				var view := {"prompt_kind": str(source.prompt.get("kind", "")), "prompt": source.prompt, "options": source.options, "seat": 0}
				pick = str(seat0_ai.decide(view).get("id", ""))
			else:
				pick = _passive({"prompt_kind": str(source.prompt.get("kind", ""))}, source.controller)
			if not pick.is_empty():
				var answer: Dictionary = source.answer(pick)
				print("SEAT0 ANSWER %s ok=%s" % [pick, str(answer.get("ok"))])
		if source.phase == "error" and str(source.message).contains("code 3"):
			continue
		if source.phase == "unsupported":
			break
		if source.phase == "ended":
			field.set_status(source.message, "ok")
			await _shot("ai_ended")
			break
	await _shot("ai_field_final")
	print("RESULT mode=%s lp=%d/%d winner=%s message=%s" % [mode, source.life_points, source.rival_life_points, str(source.winner), source.message])
	print("AI DECISIONS %d" % ai.log_lines.size())
	print(ai.summary())
	print("CAPTURE DONE")
	quit(0)
