extends SceneTree
## Creates deliberately invalid bytes in the isolated CI default-save slot.

func _initialize() -> void:
	var directory := ProjectSettings.globalize_path(SaveManager.SAVE_DIRECTORY)
	var make_error := DirAccess.make_dir_recursive_absolute(directory)
	if make_error != OK:
		push_error("Could not create corrupt-save fixture directory: %s" % error_string(make_error))
		quit(1)
		return

	var expected := PackedByteArray([0x00, 0xFF, 0x43, 0x4F, 0x52, 0x52, 0x55, 0x50, 0x54])
	var save_path := ProjectSettings.globalize_path("%s/%s.cfg" % [SaveManager.SAVE_DIRECTORY, SaveManager.DEFAULT_SLOT])
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if file == null:
		push_error("Could not create corrupt-save fixture: %s" % error_string(FileAccess.get_open_error()))
		quit(1)
		return
	file.store_buffer(expected)
	file.flush()
	file.close()

	var actual := FileAccess.get_file_as_bytes(save_path)
	if actual != expected:
		push_error("Corrupt-save fixture bytes did not round-trip unchanged.")
		quit(1)
		return
	print("CORRUPT SAVE FIXTURE CREATED: bytes=%d" % actual.size())
	quit(0)
