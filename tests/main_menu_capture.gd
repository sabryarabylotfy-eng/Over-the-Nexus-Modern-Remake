extends SceneTree
## Visual QA capture. The image is emitted as a CI artifact and is never committed.

func _initialize() -> void:
	call_deferred("_capture")

func _capture() -> void:
	var packed := load("res://scenes/main_menu.tscn") as PackedScene
	if packed == null:
		push_error("Main menu scene could not be loaded for visual capture.")
		quit(1)
		return
	var menu := packed.instantiate()
	root.add_child(menu)
	await process_frame
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image == null or image.is_empty():
		push_error("Main menu viewport produced an empty capture.")
		quit(1)
		return
	var output_dir := ProjectSettings.globalize_path("res://artifacts")
	DirAccess.make_dir_recursive_absolute(output_dir)
	var output_path := output_dir.path_join("main-menu-preview.png")
	var error := image.save_png(output_path)
	if error != OK:
		push_error("Could not save main menu capture: " + str(error))
		quit(1)
		return
	print("MAIN MENU CAPTURE SAVED: " + output_path)
	quit(0)
