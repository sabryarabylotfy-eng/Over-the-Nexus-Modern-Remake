extends SceneTree
var failed := false
func check(ok: bool, what: String) -> void:
	if not ok:
		failed = true
		push_error(what)
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var show: Control = load("res://scenes/duel/duel_show.tscn").instantiate()
	root.add_child(show)
	await process_frame
	show.fx.speed = 30.0
	# Marshmallon, Dandylion, Mystical Space Typhoon
	show.set_state({"player": {"lp": 4000, "hand": [31305911, 15341821, 5318639]}, "rival": {"lp": 4000}})
	# The hand sits below the board's own bottom edge. Asked of the field, never
	# written down here: a filter copied from another field is how this matched
	# nothing at all and failed quietly.
	var hand: Array = show._cards_layer.get_children().filter(func(c): return c is CardFace and c.position.y >= show.BOTTOM_Y)
	check(hand.size() == 3, "expected the three test cards")
	check(not await show.summon(hand[2]), "a spell was summoned as a monster")
	check(not await show.strike(hand[0]), "struck with a card still in hand")
	check(await show.summon(hand[0]), "summon failed")
	check(hand[0].position.y < show.BOTTOM_Y, "card did not reach the field")
	check(not await show.summon(hand[0]), "same card summoned twice")
	check(await show.strike(hand[0]), "strike failed")
	check(show.fx.lp[1] < 4000, "no damage")
	check(show.scale == Vector2.ONE and not show.acting, "camera or lock not restored")
	show.deal_preview()
	check(show._mine.is_empty() and show.fx.lp == [4000, 4000], "new hand did not reset")
	if not failed:
		print("DUEL SHOW TESTS PASSED")
	quit(1 if failed else 0)
