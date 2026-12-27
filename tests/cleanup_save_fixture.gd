extends SceneTree
## Removes only the disposable default-save fixture used by CI.

func _initialize() -> void:
	var save_path := ProjectSettings.globalize_path("user://saves/main.cfg")
	if FileAccess.file_exists(save_path):
		var remove_error := DirAccess.remove_absolute(save_path)
		if remove_error != OK:
			push_error("Could not remove isolated default save fixture: %s" % error_string(remove_error))
			quit(1)
			return
	if FileAccess.file_exists(save_path):
		push_error("Isolated default save fixture still exists after cleanup.")
		quit(1)
		return
	print("SAVE FIXTURE CLEANUP PASSED")
	quit(0)
