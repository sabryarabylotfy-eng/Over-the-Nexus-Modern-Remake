extends SceneTree
## Captures the entry screen, the settings panel, the dialogue box and the pause
## panel in every shipped language, at 1280x720 and 1920x1080, from the real
## Godot runtime. A viewport capture needs a display, so run it under xvfb:
##
##     xvfb-run -a godot --path . --script res://tools/capture_language_shots.gd
##
## Output goes to LANG_SHOT_DIR when set, else user://language-shots.

const TITLE_SCENE := "res://scenes/menu/title_screen.tscn"
const PAUSE_SCRIPT := "res://scripts/pause_menu.gd"
const TOWN_SCENE := "res://scenes/main.tscn"

const SIZES := [Vector2i(1280, 720), Vector2i(1920, 1080)]
const SPEAKER_KEY := "npc.crash_town_resident.name"
const LINE_KEYS := [
	"dialogue.crash_town_resident.greeting",
	"dialogue.crash_town_resident.garage_hint",
]

var _settings: Node
var _output_dir := "user://language-shots"

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	_settings = root.get_node_or_null("Settings")
	if _settings == null:
		push_error("Settings autoload is missing from the running project.")
		quit(1)
		return
	# Never read or write the player's own setting from a capture run.
	_settings.set("config_path_override", "user://language-shots/settings.cfg")
	var directory := OS.get_environment("LANG_SHOT_DIR")
	if not directory.is_empty():
		_output_dir = directory
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_output_dir))

	for code in ["en", "ar"]:
		_settings.call("set_language", code)
		for size in SIZES:
			root.size = size
			await _capture_title(code, size)
			await _capture_settings(code, size)
			await _capture_dialogue(code, size)
		root.size = SIZES[0]
		await _capture_town(code)
		await _capture_pause(code)
	print("LANGUAGE CAPTURE DONE")
	quit(0)


func _capture_title(code: String, size: Vector2i) -> void:
	var screen: Control = load(TITLE_SCENE).instantiate()
	root.add_child(screen)
	current_scene = screen
	await _settle()
	_set_hud_visible(false)
	_hide_prompt()
	await _shoot("%s_title_%dx%d.png" % [code, size.x, size.y])
	await _close(screen)


func _capture_settings(code: String, size: Vector2i) -> void:
	var screen: Control = load(TITLE_SCENE).instantiate()
	root.add_child(screen)
	current_scene = screen
	await _settle()
	_set_hud_visible(false)
	_hide_prompt()
	screen.call("_on_menu_action", "settings")
	await _settle()
	await _shoot("%s_settings_%dx%d.png" % [code, size.x, size.y])
	await _close(screen)


func _capture_dialogue(code: String, size: Vector2i) -> void:
	var manager: Node = root.get_node_or_null("DialogueManager")
	if manager == null:
		push_error("DialogueManager autoload is missing from the running project.")
		return
	var lines: Array[String] = []
	for key in LINE_KEYS:
		lines.append(_text(key))
	_hide_prompt()
	manager.call("show_dialogue", _text(SPEAKER_KEY), lines)
	await _settle()
	# A finished reveal shows the whole line and the advance triangle.
	var box: Node = manager.get("_dialogue_box")
	if box != null and box.has_method("complete_reveal"):
		box.call("complete_reveal")
	await _settle()
	await _shoot("%s_dialogue_%dx%d.png" % [code, size.x, size.y])
	manager.call("close_dialogue")
	_set_hud_visible(true)
	await _settle()


## The town with the interaction prompt and a name tag showing: the HUD, the
## prompt and the world labels all take the default theme font, so this is the
## shot that proves the Arabic glyphs are there without a per-label override.
func _capture_town(code: String) -> void:
	var town: Node = load(TOWN_SCENE).instantiate()
	root.add_child(town)
	current_scene = town
	await _settle()
	var manager: Node = root.get_node_or_null("DialogueManager")
	if manager != null:
		manager.call("set_prompt", true)
	for node in town.find_children("*", "Label3D", true, false):
		var tag := node as Label3D
		if tag != null:
			tag.visible = true
	await _settle()
	await _shoot("%s_town_1280x720.png" % code)
	# The prompt belongs to the DialogueManager autoload, not to the town scene,
	# so freeing the town would leave it on screen for every later capture.
	if manager != null:
		manager.call("set_prompt", false)
	await _close(town)


func _capture_pause(code: String) -> void:
	var town: Node = load(TOWN_SCENE).instantiate()
	root.add_child(town)
	current_scene = town
	await _settle()
	_hide_prompt()
	var pause: Node = load(PAUSE_SCRIPT).new()
	town.add_child(pause)
	await _settle()
	var overlay: CanvasItem = pause.get_node_or_null("PauseOverlay")
	if overlay != null:
		overlay.visible = true
	await _settle()
	await _shoot("%s_pause_1280x720.png" % code)
	await _close(town)


## The exploration HUD hint belongs to the town, not to the menu or the dialogue
## box, so it is hidden while those are captured and shown again for the pause
## panel, where it is part of the screen.
func _hide_prompt() -> void:
	var manager: Node = root.get_node_or_null("DialogueManager")
	if manager != null:
		manager.call("set_prompt", false)


func _set_hud_visible(is_visible: bool) -> void:
	var hint := root.find_child("ControlsHint", true, false)
	if hint is CanvasItem:
		(hint as CanvasItem).visible = is_visible


func _text(key: String) -> String:
	var registry: Node = root.get_node_or_null("ContentRegistry")
	return String(registry.call("get_localized_text", key)) if registry != null else ""


func _settle() -> void:
	# The menu fades its tagline in and tweens the selection, so a frame or two
	# would catch it mid-animation.
	for _i in 12:
		await process_frame
	await create_timer(0.35).timeout
	await RenderingServer.frame_post_draw


func _shoot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image.is_empty():
		push_error("Viewport capture returned an empty image: " + name)
		return
	var path := _output_dir.path_join(name)
	image.save_png(path)
	print("SHOT ", path)


func _close(node: Node) -> void:
	if node != null and is_instance_valid(node):
		node.queue_free()
		current_scene = null
	await process_frame
	await process_frame
