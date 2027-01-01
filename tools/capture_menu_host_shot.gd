extends SceneTree
## Loads the entry screen (title_screen.tscn) and saves shots of the host:
## the menu as the game opens it with no save (Continue disabled), and an open
## placeholder panel. Output goes to MENU_SHOT_DIR when set, else user://.

func _initialize() -> void:
	var scene: PackedScene = load("res://scenes/menu/title_screen.tscn")
	var screen = scene.instantiate()
	root.add_child(screen)
	for child in root.get_children():
		if child != screen and child is CanvasItem:
			child.visible = false
	await process_frame
	await process_frame
	await process_frame
	_hide_hud(root)
	await process_frame
	await _shoot("host_01_no_save.png")
	screen.call("_on_menu_action", "duel_log")
	await process_frame
	await process_frame
	await _shoot("host_02_panel.png")
	screen.call("_on_menu_action", "about")
	await process_frame
	await process_frame
	await _shoot("host_03_about.png")
	print("HOST_CAPTURE_DONE")
	quit(0)


func _shoot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var dir := OS.get_environment("MENU_SHOT_DIR")
	var path := (dir.path_join(name) if not dir.is_empty() else "user://" + name)
	img.save_png(path)
	print("SHOT ", path)


func _hide_hud(node: Node) -> void:
	for c in node.get_children():
		if c is Label and String(c.text).begins_with("WASD"):
			c.visible = false
		_hide_hud(c)
