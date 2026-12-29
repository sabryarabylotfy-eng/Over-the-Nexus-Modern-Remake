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
	for i in 40:
		await process_frame
	var img := root.get_texture().get_image()
	img.save_png(OUT + "town_now.png")
	print("SHOT town_now %dx%d" % [img.get_width(), img.get_height()])
	quit(0)
