extends SceneTree
## Frame-time cost of the anti-aliasing settings, on the same scene and camera.
##
## Run it on the hardware the question is about. A CI runner has no GPU, so its
## numbers are a relative comparison of the settings and not a frame rate anyone
## will see: read the ratio between the rows, not the milliseconds.
##
##   godot --path . --script res://tools/bench_msaa.gd
## prints one BENCH line per setting and a RATIO line at the end.

const WARMUP_FRAMES := 30
const MEASURED_FRAMES := 180

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(scene)
	var camera := Camera3D.new()
	get_root().add_child(camera)
	camera.current = true
	camera.position = Vector3(2.0, 2.6, 16.0)
	camera.look_at(Vector3(3.0, 1.6, -14.0), Vector3.UP)
	for i in range(10):
		await process_frame

	var results := {}
	for setting in [0, 1, 2]:
		get_root().msaa_3d = setting
		for i in range(WARMUP_FRAMES):
			await process_frame
		var times: Array[float] = []
		var previous := Time.get_ticks_usec()
		for i in range(MEASURED_FRAMES):
			await process_frame
			var now := Time.get_ticks_usec()
			times.append(float(now - previous) / 1000.0)
			previous = now
		times.sort()
		var total := 0.0
		for value in times:
			total += value
		var average := total / float(times.size())
		var p95 := times[int(float(times.size()) * 0.95)]
		results[setting] = average
		print("BENCH msaa=%s avg=%.2fms p95=%.2fms frames=%d" % [
			_msaa_name(setting), average, p95, times.size()])

	var base: float = results[0]
	print("RATIO 2x=%.2fx 4x=%.2fx of off" % [results[1] / base, results[2] / base])
	quit(0)

func _msaa_name(setting: int) -> String:
	match setting:
		0: return "off"
		1: return "2x"
		2: return "4x"
	return "unknown"
