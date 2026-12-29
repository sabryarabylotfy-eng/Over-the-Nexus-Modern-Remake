extends SceneTree
## Throwaway capture: the town exactly as it stands, before any dressing work.

const OUT := "/downloads/town/"

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	root.size = Vector2i(1280, 720)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	# An optional vantage: stand the player under a street lamp, so the lamp's
	# light can be checked rather than assumed.
	var spot := OS.get_environment("PLAYER_AT")
	if spot != "":
		var parts := spot.split(",")
		var player := scene.get_node_or_null("Player")
		if player != null and parts.size() == 3:
			player.position = Vector3(float(parts[0]), float(parts[1]), float(parts[2]))
	for i in 40:
		await process_frame
	var img := root.get_texture().get_image()
	var name := OS.get_environment("SHOT_NAME")
	if name == "":
		name = "town_now"
	img.save_png(OUT + name + ".png")
	print("SHOT %s %dx%d" % [name, img.get_width(), img.get_height()])
	quit(0)
