extends SceneTree
## Captures review screenshots of the running game for visual checks.
## Run: xvfb-run -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 \
##        --resolution 1280x720 --script res://tools/capture_scene_shot.gd
## Writes PNGs under user:// and prints their absolute paths.

const SHOTS := [
	{"name": "street", "position": Vector3(2.0, 2.6, 16.0), "look_at": Vector3(3.0, 1.6, -14.0)},
	{"name": "garage", "position": Vector3(-1.5, 2.4, -1.0), "look_at": Vector3(9.0, 1.9, -8.0)},
	{"name": "overview", "position": Vector3(-14.0, 11.0, 12.0), "look_at": Vector3(4.0, 0.0, -12.0)},
	# Wide: low and far back, aimed slightly up, so the desert silhouette
	# (dunes, mesas, far ranges) reads against the sky.
	{"name": "wide", "position": Vector3(7.0, 4.5, 36.0), "look_at": Vector3(-4.0, 13.0, -70.0)},
]

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(scene)
	var camera := Camera3D.new()
	camera.name = "ReviewCamera"
	get_root().add_child(camera)
	camera.current = true
	for shot in SHOTS:
		camera.position = shot["position"]
		camera.look_at(shot["look_at"], Vector3.UP)
		for i in range(10):
			await process_frame
		await RenderingServer.frame_post_draw
		var image := get_root().get_texture().get_image()
		var path := "user://shot_%s.png" % str(shot["name"])
		image.save_png(path)
		print("saved ", ProjectSettings.globalize_path(path))
	quit(0)
