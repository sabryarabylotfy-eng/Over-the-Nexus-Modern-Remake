extends Node
## A town load must not leave orphaned nodes behind.
##
## The dressing builds its props in code. One of them used to be built and then
## skipped with `continue`, which left a MeshInstance3D and its mesh in memory on
## every town load, never in the tree and never freed. The exit-time leak report
## caught it, and the exported build crashed on the way out with the orphan
## still alive. This pins it from inside: load the town, count the orphans.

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
	await get_tree().process_frame
	var before := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var town: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(town)
	await get_tree().process_frame
	await get_tree().process_frame
	var after := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	print("ORPHAN_NODES before=%d after=%d" % [before, after])
	_expect(after <= before, "loading the town left no orphaned nodes behind")
	town.queue_free()
	await get_tree().process_frame
	if failures == 0:
		print("TOWN LEAK TESTS PASSED")
	else:
		push_error("TOWN LEAK TESTS FAILED: %d" % failures)
