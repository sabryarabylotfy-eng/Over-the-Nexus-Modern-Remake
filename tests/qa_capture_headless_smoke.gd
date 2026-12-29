extends Node
## A screenshot helper must never be able to park a headless run.
##
## Under `--headless` there is no renderer, so `RenderingServer.frame_post_draw`
## never fires and an unguarded await in `QaCapture.shot()` waits until the job's
## timeout kills it. That is how two exported runs died: the duel reached its end
## and the log went silent instead of saying so. This check pins the guard. It
## awaits the shot, bounds the wait with its own timer, and fails if the shot did
## not come back.

const QaCapture = preload("res://scripts/qa_capture.gd")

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
	print("DISPLAY ", DisplayServer.get_name())
	_expect(DisplayServer.get_name() == "headless", "this check runs with no renderer")
	_expect(QaCapture.can_capture() == false, "a headless build says it cannot capture")
	_expect(QaCapture.skip_reason() == "skipped: headless", "the skip names its reason")
	var returned := [false]
	var result := [""]
	_shot(returned, result)
	# The bound. With the guard removed, shot() waits for a frame that never
	# comes, and this timer is the only thing that can end the check. The failure
	# is then a FAIL line, not a hung job that reports nothing.
	await get_tree().create_timer(3.0).timeout
	_expect(returned[0], "the shot came back instead of waiting for a frame that never comes")
	_expect(result[0] == "skipped: headless", "the shot reports that nothing was captured")
	if failures == 0:
		print("QA CAPTURE TESTS PASSED")
	else:
		push_error("QA CAPTURE TESTS FAILED: %d" % failures)

func _shot(returned: Array, result: Array) -> void:
	result[0] = await QaCapture.shot(self, "qa_capture_headless")
	returned[0] = true
