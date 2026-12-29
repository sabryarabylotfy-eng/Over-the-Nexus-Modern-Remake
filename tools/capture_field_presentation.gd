extends SceneTree
## Throwaway capture: the duel field's presentation only. No engine, no duel
## logic. A dealt hand and a played board, rendered at the two sizes the owner
## reads them at.

const OUT := "/downloads/field-presentation/"
const HAND := [26202165, 54652250, 83764718, 55144522, 26202165]

func _initialize() -> void:
	call_deferred("_run")

func _settle(n: int = 8) -> void:
	for i in n:
		await process_frame

func _shot(name: String, at: Vector2i) -> void:
	await _settle(4)
	var img := root.get_texture().get_image()
	# The project stretches with canvas_items, so a 640x360 window shows the same
	# 1280x720 canvas scaled down. Scaling the captured frame is what that window
	# displays, and it keeps the small size honest rather than a second layout.
	if at != Vector2i(img.get_width(), img.get_height()):
		img.resize(at.x, at.y, Image.INTERPOLATE_LANCZOS)
	img.save_png(OUT + name + ".png")
	print("SHOT %s %dx%d" % [name, img.get_width(), img.get_height()])

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	root.size = Vector2i(1280, 720)
	await _settle(3)

	var field: Node = load("res://scenes/duel/duel_field.tscn").instantiate()
	root.add_child(field)
	field.set_title("FIELD PRESENTATION\ncards face the camera")
	field.set_info("A dealt hand and a played board.")
	field.set_status("Cards stand square to the camera. The board stays tilted.", "ok")
	await _settle(8)

	field.set_state({
		"player": {
			"lp": 6200,
			"hand": HAND.duplicate(),
			"zones": {
				"monster0": {"id": 26202165, "face_down": false, "defense": false},
				"monster3": {"id": 54652250, "face_down": false, "defense": true},
				"spell0": {"id": 83764718, "face_down": true, "defense": false},
				"spell1": {"id": 55144522, "face_down": true, "defense": false},
			},
			"deck": 30, "extra": 15,
		},
		"rival": {
			"lp": 7400,
			"hand_count": 5,
			"zones": {
				"monster0": {"id": 54652250, "face_down": false, "defense": false},
				"monster1": {"id": 26202165, "face_down": false, "defense": false},
				"spell0": {"id": 83764718, "face_down": true, "defense": false},
			},
			"deck": 28, "extra": 15,
		},
	})
	await _settle(10)

	await _shot("field_1280x720", Vector2i(1280, 720))
	await _shot("field_640x360", Vector2i(640, 360))
	print("CAPTURE DONE")
	quit(0)
