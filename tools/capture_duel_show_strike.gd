extends SceneTree
## Throwaway: the demo's strike on the slab, to show where it lands.

const OUT := "/downloads/duel-effects/"
const BLUE_EYES := 89631139

func _initialize() -> void:
	call_deferred("_run")

func _settle(n: int = 6) -> void:
	for i in n:
		await process_frame

func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout

func _shot(name: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png(OUT + name + ".png")
	print("SHOT %s %dx%d" % [name, img.get_width(), img.get_height()])

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	root.size = Vector2i(1280, 720)
	await _settle(3)

	var show = load("res://scenes/duel/duel_show.tscn").instantiate()
	root.add_child(show)
	await _settle(8)
	show.set_state({"player": {"lp": 4000, "hand": [BLUE_EYES, 26202165]}, "rival": {"lp": 4000, "hand_count": 3}})
	await _settle(6)

	var hand: Array = show._cards_layer.get_children().filter(func(c): return c is CardFace and c.position.y >= show.BOTTOM_Y)
	print("HAND %d" % hand.size())
	if hand.is_empty():
		quit(1)
		return
	await show.summon(hand[0])
	await _settle(4)
	var cells: Dictionary = show.zone_cells()
	var quad: PackedVector2Array = show.zone_quad(cells["rival/monster2"])
	print("RIVAL_ROW_QUAD %s" % str(quad))

	# The strike is a coroutine: start it, then catch it in the air.
	show.strike(hand[0])
	await _wait(0.20)
	await _shot("04_strike_a")
	await _wait(0.12)
	await _shot("04_strike_b")
	await _wait(0.12)
	await _shot("04_strike_c")
	await _wait(0.30)
	await _shot("04_strike_d")
	quit(0)
