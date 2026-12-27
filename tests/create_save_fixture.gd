extends SceneTree
## Creates a valid sentinel default save for the isolated functional-test run.

func _initialize() -> void:
	var directory := ProjectSettings.globalize_path("user://saves")
	var make_error := DirAccess.make_dir_recursive_absolute(directory)
	if make_error != OK:
		push_error("Could not create isolated save fixture directory: %s" % error_string(make_error))
		quit(1)
		return

	var config := ConfigFile.new()
	config.set_value("meta", "schema_version", 1)
	config.set_value("meta", "saved_at_unix", 123456789)
	config.set_value("progress", "completed_quest_ids", ["fixture_keep_me"])
	var save_path := ProjectSettings.globalize_path("user://saves/main.cfg")
	var save_error := config.save(save_path)
	if save_error != OK:
		push_error("Could not create isolated default save fixture: %s" % error_string(save_error))
		quit(1)
		return

	var bytes := FileAccess.get_file_as_bytes(save_path)
	print("SAVE FIXTURE CREATED: sha256=%s bytes=%d" % [bytes.sha256_text(), bytes.size()])
	quit(0)
