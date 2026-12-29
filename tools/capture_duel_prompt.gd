extends SceneTree
## One frame of a real human prompt on the board, for review.
## Run: xvfb-run -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 \
##        --resolution 1280x720 --script res://tools/capture_duel_prompt.gd

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	OS.set_environment("OTN_AUTOPLAY", "0")
	var scene: Node = load("res://scenes/duel/duel_engine.tscn").instantiate()
	get_root().add_child(scene)
	var waited := 0
	while waited < 600:
		await process_frame
		waited += 1
		if bool(scene.get("_waiting_for_human")):
			break
	for i in range(12):
		await process_frame
	var options: Array = scene.get("_current_options")
	print("prompt options=", options.size())
	for option in options:
		print("  option id=", str(option.get("id", "")), " kind=", str(option.get("kind", "")), " entry=", str(option.get("entry", {})))
	await RenderingServer.frame_post_draw
	var image := get_root().get_texture().get_image()
	image.save_png("user://board_prompt.png")
	print("saved ", ProjectSettings.globalize_path("user://board_prompt.png"))
	quit(0)
