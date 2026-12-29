extends SceneTree
## Renders a frame with every mesh's name drawn at its own screen position.
##
## This exists because a pixel coordinate someone guessed has twice been pointed
## at as evidence for a surface it was not: a "roof" that was a distant block,
## then a dune. A claim like "this wall reads 215" should name the object it
## means, so the label is drawn where the object actually lands.
##
## Usage:
##   godot --path . --script res://tools/capture_labelled_shot.gd -- street
## The camera names are the ones in tools/capture_scene_shot.gd. Writes
## user://labelled_<camera>.png and prints its absolute path, plus a JSON sidecar
## with name -> screen position for anything that needs the numbers.

const SHOTS := [
	{"name": "street", "position": Vector3(2.0, 2.6, 16.0), "look_at": Vector3(3.0, 1.6, -14.0)},
	{"name": "garage", "position": Vector3(-1.5, 2.4, -1.0), "look_at": Vector3(9.0, 1.9, -8.0)},
	{"name": "overview", "position": Vector3(-14.0, 11.0, 12.0), "look_at": Vector3(4.0, 0.0, -12.0)},
]

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var wanted := "street"
	var only := ""
	for argument in OS.get_cmdline_user_args():
		var text := str(argument)
		if text.begins_with("only="):
			only = text.substr(5)
		else:
			wanted = text
	var shot: Dictionary = SHOTS[0]
	for candidate in SHOTS:
		if str(candidate["name"]) == wanted:
			shot = candidate

	var scene: Node = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(scene)
	var camera := Camera3D.new()
	get_root().add_child(camera)
	camera.current = true
	camera.position = shot["position"]
	camera.look_at(shot["look_at"], Vector3.UP)
	for i in range(10):
		await process_frame

	var layer := CanvasLayer.new()
	get_root().add_child(layer)
	var sidecar := {}
	var placed := 0
	for mesh in get_root().find_children("*", "MeshInstance3D", true, false):
		var node := mesh as MeshInstance3D
		var world: Vector3 = node.global_position
		if camera.is_position_behind(world):
			continue
		var screen: Vector2 = camera.unproject_position(world)
		if screen.x < 0.0 or screen.y < 0.0 or screen.x > 1280.0 or screen.y > 720.0:
			continue
		# Only the near half of the town: a frame with every name on it is noise.
		if camera.global_position.distance_to(world) > 40.0:
			continue
		if not only.is_empty() and not String(node.name).contains(only):
			continue
		var label := Label.new()
		label.text = String(node.name)
		label.position = screen + Vector2(3, -7)
		label.add_theme_font_size_override("font_size", 11)
		label.add_theme_color_override("font_color", Color(1.0, 0.95, 0.35))
		label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0))
		label.add_theme_constant_override("outline_size", 3)
		layer.add_child(label)
		sidecar[String(node.name)] = [int(screen.x), int(screen.y)]
		placed += 1

	for i in range(3):
		await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = get_root().get_texture().get_image()
	var suffix := wanted if only.is_empty() else "%s_%s" % [wanted, only]
	var path := "user://labelled_%s.png" % suffix
	image.save_png(path)
	var json_path := "user://labelled_%s.json" % suffix
	var file := FileAccess.open(json_path, FileAccess.WRITE)
	file.store_string(JSON.stringify(sidecar, "  "))
	file.close()
	print("LABELLED %s labels=%d" % [ProjectSettings.globalize_path(path), placed])
	print("SIDECAR %s" % ProjectSettings.globalize_path(json_path))
	quit(0)
