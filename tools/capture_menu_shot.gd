extends SceneTree
## Loads the main menu scene, exercises selection, and saves viewport shots.

func _initialize() -> void:
	var scene: PackedScene = load("res://scenes/menu/main_menu.tscn")
	var menu = scene.instantiate()
	root.add_child(menu)
	# Hide the exploration HUD autoload hints that are not part of the menu.
	for child in root.get_children():
		if child != menu and child is CanvasItem:
			child.visible = false
	menu.menu_action.connect(func(id): print("MENU_ACTION ", id))
	await process_frame
	await process_frame
	await process_frame
	_hide_hud(root)
	await process_frame
	await _shoot("menu_shot_01.png")
	menu.select(1)
	await create_timer(0.5).timeout
	await _shoot("menu_shot_02_continue.png")
	menu.select(4)
	await create_timer(0.5).timeout
	await _shoot("menu_shot_03_about.png")
	menu.select(0)
	await create_timer(0.5).timeout
	menu.next_tagline()
	await create_timer(0.5).timeout
	await _shoot("menu_shot_04_tagline.png")
	# keyboard navigation smoke: down twice then accept
	var ev := InputEventAction.new()
	ev.action = "ui_down"
	ev.pressed = true
	Input.parse_input_event(ev)
	await process_frame
	var ev2 := InputEventAction.new()
	ev2.action = "ui_accept"
	ev2.pressed = true
	Input.parse_input_event(ev2)
	await process_frame
	await process_frame
	print("MENU_CAPTURE_DONE")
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
