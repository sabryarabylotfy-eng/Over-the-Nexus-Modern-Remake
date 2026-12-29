extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _shot(tag: String, width: int) -> void:
	for i in 12:
		await process_frame
	var image := root.get_texture().get_image()
	image.resize(width, width * 9 / 16, Image.INTERPOLATE_LANCZOS)
	print("SHOT %s %s" % [tag, Marshalls.raw_to_base64(image.save_jpg_to_buffer(0.85))])

func _run() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("9fb6d4")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.8, 0.82, 0.9)
	env.environment.ambient_light_energy = 0.45
	stage.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.7, PI - 0.6, 0)
	stage.add_child(sun)
	var camera := Camera3D.new()
	camera.fov = 30
	stage.add_child(camera)
	var views := [0.0, -0.75, -PI / 2, PI]
	var models: Array = []
	for i in 4:
		var model: Node3D = load("res://scripts/anime_character.gd").new()
		model.position.x = 1.35 - i * 0.9
		model.rotation.y = views[i]
		stage.add_child(model)
		models.append(model)
	camera.look_at_from_position(Vector3(0, 1.15, -4.4), Vector3(0, 0.93, 0))
	camera.current = true
	await _shot("turnaround", 1280)
	models[1].position.x = 0.0
	for i in [0, 2, 3]:
		models[i].visible = false
	camera.look_at_from_position(Vector3(0, 1.68, -1.45), Vector3(0, 1.58, 0))
	await _shot("face", 800)
	stage.free()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 40:
		await physics_frame
	await _shot("ingame", 1100)
	quit(0)
