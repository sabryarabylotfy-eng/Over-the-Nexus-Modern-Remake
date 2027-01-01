extends SceneTree
## Captures the actual shared DialogueManager UI in the project's Godot runtime.

func _initialize() -> void:
	call_deferred("_capture")

func _capture() -> void:
	await process_frame
	var dialogue_manager: Node = root.get_node_or_null("DialogueManager")
	if dialogue_manager == null:
		push_error("DialogueManager autoload is missing from the running project.")
		quit(1)
		return

	root.size = Vector2i(1280, 720)
	# A typed array: show_dialogue takes Array[String], and an untyped literal
	# reaching it through call() fails the engine's array type check.
	var preview_lines: Array[String] = [
		"We need to find the people behind these attacks.",
		"Stay alert. Something feels wrong about this town."
	]
	dialogue_manager.call("show_dialogue", "Yusei Fudo", preview_lines)
	await process_frame
	await process_frame

	var viewport_image := root.get_viewport().get_texture().get_image()
	if viewport_image.is_empty():
		push_error("Dialogue preview capture returned an empty image.")
		quit(1)
		return

	var output_path := "res://artifacts/dialogue-box-preview.png"
	var absolute_path := ProjectSettings.globalize_path(output_path)
	DirAccess.make_dir_recursive_absolute(absolute_path.get_base_dir())
	var error := viewport_image.save_png(absolute_path)
	if error != OK:
		push_error("Could not save dialogue preview: %s" % error)
		quit(1)
		return

	print("DIALOGUE PREVIEW CAPTURED: " + output_path)
	quit(0)
