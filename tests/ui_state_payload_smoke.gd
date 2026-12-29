extends Node
## The extension smoke compared two absences and called it a check. This proves
## the predicate that now guards it: a view must carry a non-empty prompt and a
## non-empty flags dictionary before anything is asserted about them.

const Controller = preload("res://scripts/duel_controller.gd")
const CardDataScript = preload("res://scripts/card_data.gd")
const DECK := [46986414, 46986414, 46986414, 46986414, 46986414, 55144522, 55144522, 55144522,
	83764718, 83764718, 26202165, 26202165, 26202165, 54652250, 54652250,
	89631139, 89631139, 89631139, 89631139, 89631139, 46986414, 46986414, 46986414, 46986414, 46986414,
	55144522, 55144522, 26202165, 26202165, 26202165, 54652250, 54652250, 54652250,
	89631139, 89631139, 89631139, 46986414, 46986414, 46986414, 55144522, 55144522, 55144522]

var failures := 0

func _ready() -> void:
	await _main()

func _pass(message: String) -> void:
	print("PASS: ", message)

func _fail(message: String) -> void:
	failures += 1
	print("FAIL: ", message)

## The predicate the extension smoke now uses.
func payload_present(view: Dictionary, key: String) -> bool:
	if not view.has(key):
		return false
	var value: Variant = view.get(key, null)
	return typeof(value) == TYPE_DICTIONARY and not (value as Dictionary).is_empty()

func _main() -> void:
	var data: Dictionary = CardDataScript.resolve()
	if not bool(data.get("ok", false)):
		_fail("no card data: " + str(data.get("error", "")))
		_finish()
		return
	if not ClassDB.class_exists("OCGDuel"):
		_fail("the extension is not loaded")
		_finish()
		return
	var duel: Object = ClassDB.instantiate("OCGDuel")
	if not duel.open(11, String(data["scripts_dir"]), String(data["cards_bin"])):
		_fail("the core refused the duel: " + str(duel.last_error()))
		_finish()
		return
	var deck := PackedInt32Array(DECK)
	duel.add_deck(0, deck)
	duel.add_deck(1, deck)
	duel.start()
	duel.seat_open(11)
	var controller = Controller.new()
	if not controller.attach(duel, 11):
		_fail("the controller refused the duel: " + str(controller.message))
		_finish()
		return
	var view := {}
	for i in range(40):
		controller.poll()
		view = controller.ui_state(0)
		if str(view.get("state", "")) == Controller.STATE_AWAITING_CHOICE:
			break
	if str(view.get("state", "")) != Controller.STATE_AWAITING_CHOICE:
		_fail("no prompt arrived to test with")
		_finish()
		return

	if payload_present(view, "prompt"):
		_pass("a real prompt view carries a non-empty prompt payload")
	else:
		_fail("a real prompt view has no usable prompt payload")
	if payload_present(view, "flags"):
		_pass("a real prompt view carries non-empty flags")
	else:
		_fail("a real prompt view has no usable flags")

	# The proof: delete the payload the way the audit did, and the guard must go red.
	var stripped: Dictionary = view.duplicate(true)
	stripped.erase("prompt")
	if payload_present(stripped, "prompt"):
		_fail("the guard passes with the prompt key deleted, so it is not a guard")
	else:
		_pass("the guard goes red when the prompt key is deleted")
	var stripped_flags: Dictionary = view.duplicate(true)
	stripped_flags.erase("flags")
	if payload_present(stripped_flags, "flags"):
		_fail("the guard passes with the flags key deleted, so it is not a guard")
	else:
		_pass("the guard goes red when the flags key is deleted")
	var emptied: Dictionary = view.duplicate(true)
	emptied["prompt"] = {}
	if payload_present(emptied, "prompt"):
		_fail("the guard passes with an empty prompt payload")
	else:
		_pass("the guard goes red when the prompt payload is empty")
	_finish()

func _finish() -> void:
	print("UI STATE PAYLOAD TESTS %s: %d" % ["PASSED" if failures == 0 else "FAILED", failures])
	get_tree().quit(0 if failures == 0 else 1)
