extends SceneTree
var failed := false

func check(ok: bool, what: String) -> void:
	if not ok:
		failed = true
		push_error(what)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var demo: Control = load("res://scenes/duel/duel_fx_demo.tscn").instantiate()
	root.add_child(demo)
	await process_frame
	var fx: DuelFx = demo.fx
	fx.speed = 20.0
	var seen := [[], []]
	fx.lp_changed.connect(func(s: int, v: int) -> void: seen[s].append(v))
	var baseline := fx.get_child_count()
	check(not fx.play({"type": "nope"}), "unknown event accepted")
	check(not fx.play({"type": "attack", "from": Vector2.ZERO}), "incomplete event accepted")
	check(not fx.play({"type": "damage", "seat": 2, "amount": 1, "at": Vector2.ZERO}), "bad seat accepted")
	demo.run()
	check(fx.busy(), "nothing is playing")
	await fx.idle
	await process_frame
	check(fx.lp == [8500, 6200], "wrong LP: %s" % str(fx.lp))
	check(not seen[1].is_empty() and seen[1].back() == 6200, "LP signal missing")
	check(fx.get_child_count() == baseline, "effect nodes leaked")
	fx.play({"type": "damage", "seat": 0, "amount": 99999, "at": Vector2.ZERO})
	await fx.idle
	check(fx.lp[0] == 0, "LP went below zero")
	if not failed:
		print("DUEL FX TESTS PASSED")
	quit(1 if failed else 0)
