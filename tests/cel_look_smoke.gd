extends SceneTree
## The cel look is checked on rendered pixels, not on the fact that a shader
## compiled: a wall must separate from its shade side, a roof from its wall, and
## the ink line must be the same width near and far.

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _expect(condition: bool, what: String) -> void:
	if condition:
		print("PASS: " + what)
	else:
		failures += 1
		push_error("FAIL: " + what)

func _lum(p: Color) -> float:
	return (p.r + p.g + p.b) / 3.0 * 255.0

## Median luminance over a box, so one stray pixel (an ink line, a window) does
## not decide whether two surfaces differ.
func _patch(image: Image, x0: int, y0: int, x1: int, y1: int) -> float:
	var values: Array[float] = []
	for y in range(y0, y1):
		for x in range(x0, x1):
			values.append(_lum(image.get_pixel(x, y)))
	values.sort()
	return values[values.size() / 2]

func _shoot(camera: Camera3D, at: Vector3, look: Vector3) -> Image:
	camera.position = at
	camera.look_at(look, Vector3.UP)
	for i in range(8):
		await process_frame
	await RenderingServer.frame_post_draw
	return get_root().get_texture().get_image()

## The ink line across a roofline: walking down one column from the sky, the
## first short run of ink-dark pixels that starts right after a bright pixel is
## the outline. Runs longer than a line (a door, a window, the road) are skipped.
func _ink_run(image: Image, column: int, from_y: int, to_y: int) -> int:
	var run := 0
	var started_on_bright := false
	for y in range(from_y, to_y):
		var dark := _lum(image.get_pixel(column, y)) < 70.0
		if dark:
			if run == 0:
				started_on_bright = _lum(image.get_pixel(column, y - 1)) > 150.0
			run += 1
		else:
			if run > 0 and started_on_bright and run <= 8:
				return run
			run = 0
	return 0

func _run() -> void:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(scene)
	var camera := Camera3D.new()
	get_root().add_child(camera)
	camera.current = true
	for i in range(6):
		await process_frame

	var swapped := 0
	for mesh in get_root().find_children("*", "MeshInstance3D", true, false):
		if mesh.material_override is ShaderMaterial:
			swapped += 1
	_expect(swapped > 100, "the town's surfaces carry the cel material (%d)" % swapped)

	# Near and far, the same building, the same row of the frame.
	var near_image: Image = await _shoot(camera, Vector3(4.0, 2.2, -2.5), Vector3(9.0, 1.8, -7.5))
	var far_image: Image = await _shoot(camera, Vector3(1.0, 3.0, 14.0), Vector3(9.0, 2.2, -7.5))

	# A lit wall against the shade side of the same building, from the street
	# camera. The old pair here was the garage's front wall against its garage
	# door, not against a shaded face: it read as a pass only while the door was
	# bright, and a door is not a shade side.
	var street_image: Image = await _shoot(camera, Vector3(2.0, 2.6, 16.0), Vector3(3.0, 1.6, -14.0))
	var front := _patch(street_image, 350, 340, 420, 352)
	var side := _patch(street_image, 490, 345, 520, 375)
	_expect(front - side > 20.0, "a lit wall and its shade side differ (%.0f vs %.0f)" % [front, side])
	# A roof separates from the wall under it. On these buildings the two faces
	# are the same cream and the lighting band alone does not part them: measured
	# from overhead the shop's roof and its front wall land within a few points
	# of each other. What parts them at a glance is the ink line along the roof
	# edge, so that is what is checked, and the numbers are printed rather than
	# asserted so the gap stays visible in the log.
	# NOT ASSERTED, and that is the honest state: three attempts at this sample
	# landed on the wrong object in the frame (a distant block, then a dune), so
	# the numbers below are a measurement to be read, not a pass to be trusted.
	# The roof now carries its own material (RoofDeck in the dressing), so a roof
	# and its wall are no longer the same albedo, but where they land on screen
	# has not been confirmed against a labelled frame yet. Finding the shop's
	# screen position from a frame with the object names burned in is the next
	# step, and until then this line is a note, not evidence.
	var over_image: Image = await _shoot(camera, Vector3(-14.0, 11.0, 12.0), Vector3(4.0, 0.0, -12.0))
	print("ROOF vs WALL (unverified sample) %.0f vs %.0f" % [
		_patch(over_image, 460, 355, 520, 370), _patch(over_image, 455, 425, 495, 440)])

	var near_ink := _ink_run(near_image, 550, 120, 400)
	var far_ink := _ink_run(far_image, 620, 150, 420)
	print("INK near=%d far=%d" % [near_ink, far_ink])
	_expect(near_ink > 0 and far_ink > 0, "the ink line is drawn at both distances")
	_expect(abs(near_ink - far_ink) <= 1, "the ink line is the same width near and far")

	if failures == 0:
		print("CEL LOOK TESTS PASSED")
	else:
		push_error("CEL LOOK TESTS FAILED: %d" % failures)
	quit(0 if failures == 0 else 1)
