extends SceneTree
## Captures matched before/after review shots of Crash Town.
##
## Every shot except the last one is the real in-game chase camera: the player
## node is moved to a fixed spot and left to stand, and the frame is read off the
## root viewport, so the shot is what the player actually sees from there. The
## last shot is a free camera used only to check the layout against the map.
##
## Run:
##   xvfb-run -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 \
##     --resolution 1280x720 --script res://tools/capture_town_shots.gd

const CHASE_SHOTS := [
	{"name": "01_entrance", "player": Vector3(0, 0.15, 14), "yaw": 0.0},
	{"name": "02_crossroads", "player": Vector3(0, 0.15, 4), "yaw": 0.0},
	{"name": "03_street_north", "player": Vector3(0, 0.15, -8), "yaw": 0.0},
	{"name": "04_cross_west", "player": Vector3(0, 0.15, 4), "yaw": 1.5708},
	{"name": "05_hideout", "player": Vector3(0, 0.15, -18), "yaw": 0.0},
	{"name": "07_arcade", "player": Vector3(0, 0.15, 10.3), "yaw": -1.5708},
	{"name": "08_look_back", "player": Vector3(0, 0.15, 15.0), "yaw": 3.1416},
	{"name": "09_entrance_out", "player": Vector3(0, 0.15, 20.6), "yaw": 3.1416},
]

const FREE_SHOTS := [
	{"name": "06_plan_check", "position": Vector3(26, 24, 26), "look_at": Vector3(0, 0, -4)},
	{"name": "10_board_back", "position": Vector3(1.5, 2.4, 24.0), "look_at": Vector3(-3.3, 1.5, 22.7)},
	{"name": "11_crate_corner", "position": Vector3(1.2, 1.9, 2.6), "look_at": Vector3(5.3, 0.6, 6.2)},
	{"name": "12_street_edge", "position": Vector3(0, 2.6, 23.9), "look_at": Vector3(0, 0.3, 21.0)},
]

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	for shot in CHASE_SHOTS:
		var scene: Node = load("res://scenes/main.tscn").instantiate()
		get_root().add_child(scene)
		var player: Node3D = scene.get_node_or_null("Player")
		if player != null:
			player.global_position = shot["player"]
			player.rotation.y = float(shot["yaw"])
		for i in range(14):
			await process_frame
		await RenderingServer.frame_post_draw
		_save(str(shot["name"]))
		scene.queue_free()
		await process_frame

	var scene: Node = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(scene)
	var camera := Camera3D.new()
	camera.name = "ReviewCamera"
	get_root().add_child(camera)
	camera.current = true
	for shot in FREE_SHOTS:
		camera.global_position = shot["position"]
		camera.look_at(shot["look_at"], Vector3.UP)
		for i in range(10):
			await process_frame
		await RenderingServer.frame_post_draw
		_save(str(shot["name"]))
	quit(0)

func _save(shot_name: String) -> void:
	var image := get_root().get_texture().get_image()
	var path := "user://shot_%s.png" % shot_name
	var err := image.save_png(path)
	if err != OK:
		print("FAILED ", shot_name, " err ", err)
		return
	print("saved ", ProjectSettings.globalize_path(path))
