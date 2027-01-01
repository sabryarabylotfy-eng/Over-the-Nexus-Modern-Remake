extends SceneTree
## Captures the actual shared DialogueManager UI in the project's Godot runtime.
var failures := 0

func _initialize() -> void:
	call_deferred("_capture")

func _capture() -> void:
	root.size = Vector2i(1280, 720)
	await process_frame
	DialogueManager.show_dialogue("Yusei Fudo", [
		"We need to find the people behind these attacks.",
		"Stay alert. Something feels wrong about this town."
	])
	await process_frame
	await process_frame
	var image := root.get_texture().get_image()
	if image.is_empty():
		push_error("Dialogue preview capture returned an empty image.")
		quit(1)
		return
	var directory := "res://artifacts"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory))
	var output_path := "res://artifacts/dialogue-box-preview.png"
	var error := image.save_png(ProjectSettings.globalize_path(output_path))
	if error != OK:
		push_error("Could not save dialogue preview: %s" % error)
		quit(1)
		return
	print("DIALOGUE PREVIEW CAPTURED: " + output_path)
	quit(0)
