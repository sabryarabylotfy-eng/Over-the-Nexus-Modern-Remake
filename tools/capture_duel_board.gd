extends SceneTree
## Frames of the duel board, for review.
## Run: xvfb-run -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 \
##        --resolution 1280x720 --script res://tools/capture_duel_board.gd

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	OS.set_environment("OTN_AUTOPLAY", "ai")
	var scene: Node = load("res://scenes/duel/duel_engine.tscn").instantiate()
	get_root().add_child(scene)
	for step in range(1, 5):
		for i in range(step):
			await process_frame
		var board_state = scene.get("_board")
		if board_state != null:
			print("STATE ", step, " MZ0 ", (board_state.mzones[0] as Array), " SZ0 ", (board_state.szones[0] as Array))
		await RenderingServer.frame_post_draw
		var image := get_root().get_texture().get_image()
		var path := "user://board_%d.png" % step
		image.save_png(path)
		print("saved ", step, " answered=", int(scene.get("_answered")), " ", ProjectSettings.globalize_path(path))
		var board = scene.get("_board")
		if board != null:
			print("HAND ", (board.hand[0] as Array), " OPP ", (board.hand[1] as Array).size())
			print("MZ0 ", (board.mzones[0] as Array))
			print("SZ0 ", (board.szones[0] as Array))
			print("MZ1 ", (board.mzones[1] as Array))
			print("SZ1 ", (board.szones[1] as Array))
	quit(0)
