extends SceneTree
## Captures the Crash Town environment pass: sand, dust, sun, sunset, lighting.
##
## Every shot is either the real in-game chase camera (the player is moved to a
## fixed spot and left to stand, and the frame is read off the root viewport) or
## a free camera stated in metres. The camera positions for the entrance, the
## north street and the wide view are the same ones tools/capture_town_shots.gd
## uses, so a run of this script before the pass and a run after it are directly
## comparable, frame for frame.
##
## Two shots exist only to answer a question the owner asked:
##   env_04_sunset_sun  the crossroads looking west into the low sun, so the sun
##                      itself and the shadows it throws are in the frame.
##   env_07_entrance_south  the entrance looking south, out of the town: the same
##                      camera as tools/capture_town_shots.gd's 08_look_back.
##   env_05_entrance_high_sun  the entrance view again with the sun raised to 55
##                      degrees. Same camera, same scene, only the sun moved: if
##                      the ground's shading does not change between this and
##                      env_01_entrance, the ground is not responding to light.
##
## Run:
##   xvfb-run -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 \
##     --resolution 1280x720 --script res://tools/capture_environment_shots.gd
##
## Output goes to the project's user:// directory; each saved path is printed.

const CHASE_SHOTS := [
	{"name": "env_01_entrance", "player": Vector3(0, 0.15, 14), "yaw": 0.0},
	{"name": "env_02_street_north", "player": Vector3(0, 0.15, -8), "yaw": 0.0},
	{"name": "env_04_sunset_sun", "player": Vector3(0, 0.15, 4), "yaw": 1.5708},
	{"name": "env_07_entrance_south", "player": Vector3(0, 0.15, 15), "yaw": 3.1416},
]

const FREE_SHOTS := [
	{"name": "env_03_wide", "position": Vector3(26, 24, 26), "look_at": Vector3(0, 0, -4)},
	{"name": "env_06_ground_grazing", "position": Vector3(0.0, 0.55, 9.5), "look_at": Vector3(0.0, 0.06, 4.0)},
]

## The entrance camera again, with the sun raised to this elevation in degrees.
const HIGH_SUN_ELEVATION := 55.0
const HIGH_SUN_SHOT := "env_05_entrance_high_sun"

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
	scene.queue_free()
	await process_frame

	# The same entrance camera as env_01, with only the sun's elevation changed.
	var high_scene: Node = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(high_scene)
	var high_player: Node3D = high_scene.get_node_or_null("Player")
	if high_player != null:
		high_player.global_position = Vector3(0, 0.15, 14)
		high_player.rotation.y = 0.0
	var sun := _find_light(high_scene)
	if sun != null:
		sun.rotation = Vector3(deg_to_rad(-HIGH_SUN_ELEVATION), sun.rotation.y, 0.0)
		print("high sun on ", sun.name, ": elevation ", HIGH_SUN_ELEVATION, " deg, rotation ", sun.rotation)
	else:
		print("FAILED: no sun light found for the high-sun shot")
	for i in range(14):
		await process_frame
	await RenderingServer.frame_post_draw
	_save(HIGH_SUN_SHOT)
	quit(0)

## The scene's sun, not the shadowless sky fill that also happens to be a
## DirectionalLight3D: the sun is the node the scene names for it.
func _find_light(node: Node) -> DirectionalLight3D:
	if node is DirectionalLight3D and String(node.name) == "DirectionalLight3D":
		return node as DirectionalLight3D
	for child in node.get_children():
		var found := _find_light(child)
		if found != null:
			return found
	return null

func _save(shot_name: String) -> void:
	var image := get_root().get_texture().get_image()
	var path := "user://shot_%s.png" % shot_name
	var err := image.save_png(path)
	if err != OK:
		print("FAILED ", shot_name, " err ", err)
		return
	print("saved ", ProjectSettings.globalize_path(path))
