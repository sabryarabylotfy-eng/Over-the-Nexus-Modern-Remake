extends SceneTree
## Where CardFace looks for a card's picture, and in what order.
##
## The defect this guards: the old lookup was res://assets/local_legacy/cards/ only,
## which exists in the editor but not in a build the player was handed, so every
## card drew as a coloured chip with an empty art window. The art is Konami's and
## is never shipped, so a build has to find it in a folder the player filled:
## user://cardart/ first, then cardart/ beside the executable, then res://.
##
## The middle case is the one that matters in an export: OS.get_executable_path()
## is the packaged binary there, which is why this test writes beside the running
## binary rather than only into user://.

const CARD_ID := 89631139

var _failed := false
var _made: Array[String] = []

func _initialize() -> void:
	call_deferred("_run")

func _fail(reason: String) -> void:
	_failed = true
	_cleanup()
	push_error("CARD ART LOOKUP FAILED: " + reason)
	print("RESULT: card art lookup failed - " + reason)
	quit(1)

func _cleanup() -> void:
	for path in _made:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)

func _write_image(path: String) -> bool:
	var dir := path.get_base_dir()
	if not DirAccess.dir_exists_absolute(dir):
		DirAccess.make_dir_recursive_absolute(dir)
	var image := Image.create(8, 8, false, Image.FORMAT_RGB8)
	image.fill(Color(0.2, 0.4, 0.8))
	var err := image.save_jpg(path)
	if err != OK:
		return false
	_made.append(path)
	return true

func _run() -> void:
	var CardFaceScript := load("res://scripts/card_face.gd")
	var user_path := "user://cardart/%d.jpg" % CARD_ID
	var beside_path := OS.get_executable_path().get_base_dir().path_join("cardart").path_join("%d.jpg" % CARD_ID)

	# Nothing anywhere: no picture, and the card falls back to its drawn face.
	_cleanup()
	if String(CardFaceScript.art_path(CARD_ID)) != "":
		_fail("art_path found a picture for %d when none was written" % CARD_ID)
		return
	print("PASS: with no art on disk, art_path returns empty")

	# Beside the executable - the export case.
	if not _write_image(beside_path):
		_fail("could not write a test image beside the executable at %s" % beside_path)
		return
	if String(CardFaceScript.art_path(CARD_ID)) != beside_path:
		_fail("art_path did not find the picture beside the executable (got '%s')" % String(CardFaceScript.art_path(CARD_ID)))
		return
	print("PASS: art_path finds a picture beside the executable")

	# user:// wins over the folder beside the executable.
	if not _write_image(user_path):
		_fail("could not write a test image into user://cardart/")
		return
	if String(CardFaceScript.art_path(CARD_ID)) != user_path:
		_fail("user://cardart/ did not win over the folder beside the executable (got '%s')" % String(CardFaceScript.art_path(CARD_ID)))
		return
	print("PASS: user://cardart/ is looked at before the folder beside the executable")

	# And the texture really loads from that path: the point of the lookup is a
	# picture on the card, not a string.
	var texture = CardFaceScript._texture(CARD_ID)
	if texture == null:
		_fail("the picture found at %s did not load as a texture" % user_path)
		return
	print("PASS: the picture at the found path loads as a texture (%dx%d)" % [texture.get_width(), texture.get_height()])

	_cleanup()
	print("CARD ART LOOKUP TESTS PASSED: a build finds card art in user://cardart/ or beside the executable, the nearer folder wins, and the picture loads.")
	quit(0)
