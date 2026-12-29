extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	for spec in [["field", "res://scenes/duel/duel_field.tscn"], ["editor", "res://scenes/deck/deck_editor.tscn"]]:
		var node: Control = load(spec[1]).instantiate()
		root.add_child(node)
		for i in 5:
			await process_frame
		if spec[0] == "field":
			var s: Dictionary = node.get("state").duplicate(true)
			var h: Array = s["player"]["hand"]
			s["player"]["zones"] = {"monster1": {"id": h[0]}, "monster3": {"id": h[1], "defense": true}, "spell2": {"face_down": true}}
			s["rival"]["zones"] = {"monster2": {"id": h[2]}, "spell1": {"face_down": true}}
			node.call("set_state", s)
			node.call("_inspect", node.get("library").get_card(int(h[0])))
		else:
			node.call("_on_template", 1)
			node.call("inspect", node.get("results")[3])
		for i in 20:
			await process_frame
		var image := root.get_texture().get_image()
		image.resize(1100, 619, Image.INTERPOLATE_LANCZOS)
		print("SHOT %s %s" % [spec[0], Marshalls.raw_to_base64(image.save_jpg_to_buffer(0.8))])
		node.free()
	quit(0)
