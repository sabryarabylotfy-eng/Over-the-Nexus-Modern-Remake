extends Node
## The board on screen shows no identity the seat may not know, and the check can
## go red.
##
## It reads the rendered tree against the state that produced it: a card node is
## tagged with the code it is showing, the opponent's rows are tagged with which
## entries were face down, and a face where a back belongs is a violation. The
## second half proves the check works by writing a rival's code into a face-down
## slot and drawing it anyway.

var failures := 0

func _ready() -> void:
	await _run()
	get_tree().quit(0 if failures == 0 else 1)

func _expect(condition: bool, what: String) -> void:
	if condition:
		print("PASS: " + what)
	else:
		failures += 1
		push_error("FAIL: " + what)

func _run() -> void:
	OS.set_environment("OTN_AUTOPLAY", "ai")
	await get_tree().process_frame
	var scene: Node = load("res://scenes/duel/duel_engine.tscn").instantiate()
	get_tree().root.add_child(scene)
	var waited := 0
	while int(scene.get("_answered")) < 60 and waited < 900:
		await get_tree().process_frame
		waited += 1
	await get_tree().process_frame
	var view = scene.get("_board_view")
	var board = scene.get("_board")
	_expect(view != null and board != null, "the board view and its state are on screen")

	var clean: Array = view.audit_hidden_cards()
	print("DETECTOR clean violations=", clean.size(), " faces=", view.face_codes_on_screen().size())
	_expect(clean.is_empty(), "a real duel leaves no hidden identity on the rendered board")

	# The red proof: a rival's code written into a face-down slot, drawn as a face.
	OS.set_environment("OTN_BOARD_SHOW_HIDDEN", "1")
	board.szones[1][0] = {"code": 89631139, "up": false}
	var state: Dictionary = scene._board_state()
	view.refresh(state)
	await get_tree().process_frame
	var dirty: Array = view.audit_hidden_cards()
	print("DETECTOR dirty violations=", dirty.size(), " ", str(dirty))
	_expect(not dirty.is_empty(), "the detector catches a rival card drawn as a face")
	OS.set_environment("OTN_BOARD_SHOW_HIDDEN", "0")

	if failures == 0:
		print("BOARD IDENTITY TESTS PASSED")
	else:
		push_error("BOARD IDENTITY TESTS FAILED: %d" % failures)
