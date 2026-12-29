extends SceneTree
## Fails fast when the native extension cannot load.
##
## The suite used to discover a missing library fifteen minutes into a build, one
## library at a time: first libocgduel.so, then libocgbridge.so, then
## libocgcore.so. This runs in seconds, before anything else, and prints what is
## actually wrong so the next missing piece is named in the log rather than
## guessed from a Godot error that reads like the extension itself being absent.
##
##   godot --headless --path . --script res://tests/extension_load_probe.gd

func _initialize() -> void:
	if not ClassDB.class_exists("OCGDuel"):
		print("EXTENSION LOAD FAILED: the OCGDuel class is not registered.")
		print("Check that bin/ holds libocgduel.so, libocgbridge.so and libocgcore.so; Godot reports a missing shared object as 'Cannot open dynamic library'.")
		quit(1)
		return
	var duel: Variant = ClassDB.instantiate("OCGDuel")
	if duel == null:
		print("EXTENSION LOAD FAILED: OCGDuel is registered but could not be instantiated.")
		quit(1)
		return
	for required in ["seat_view", "seat_answer"]:
		if not duel.has_method(required):
			print("EXTENSION LOAD FAILED: OCGDuel is missing %s()." % required)
			quit(1)
			return
	print("EXTENSION LOAD PASSED: OCGDuel is registered and carries seat_view/seat_answer.")
	quit(0)
