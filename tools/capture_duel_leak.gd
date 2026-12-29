extends SceneTree
## The red frame: a rival card drawn as a face, and the detector saying so.
## Run: xvfb-run -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 \
##        --resolution 1280x720 --script res://tools/capture_duel_leak.gd

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	OS.set_environment("OTN_AUTOPLAY", "ai")
	var scene: Node = load("res://scenes/duel/duel_engine.tscn").instantiate()
	get_root().add_child(scene)
	var waited := 0
	while int(scene.get("_answered")) < 60 and waited < 900:
		await process_frame
		waited += 1
	await process_frame
	var view = scene.get("_board_view")
	var board = scene.get("_board")
	# Stop the duel first: the engine redraws every frame, and a live duel will
	# overwrite the injected slot before the frame is taken.
	OS.set_environment("OTN_AUTOPLAY", "0")
	scene.set("_autoplay", false)
	scene.set("_autoplay_ai", false)
	OS.set_environment("OTN_BOARD_SHOW_HIDDEN", "1")
	board.szones[1][0] = {"code": 89631139, "up": false}
	view.refresh(scene._board_state())
	for i in range(3):
		await process_frame
	print("AUDIT ", str(view.audit_hidden_cards()))
	await RenderingServer.frame_post_draw
	var image := get_root().get_texture().get_image()
	image.save_png("user://board_leak.png")
	print("saved ", ProjectSettings.globalize_path("user://board_leak.png"))
	quit(0)
