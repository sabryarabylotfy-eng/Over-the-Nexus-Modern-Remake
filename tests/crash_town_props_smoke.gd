extends SceneTree
## The props the original town has that this one did not.
##
## Three props were added from the reference (docs/crash_town_props.md): the
## roadside "CRASH TOWN" board at the entrance, the low stone blocks at the
## street edge, and the wooden rail at the corner crate stack. This test fails if
## any of them stops being in the town, stops being the committed Sculta mesh, or
## is moved off the place the reference puts it.
##
## It is a structural test on the built scene, not a render: it loads the real
## main scene, lets the dressing run, and reads what ended up in the tree. A prop
## that is dropped from scripts/crash_town_dressing.gd, or whose .glb stops
## importing, fails here rather than being noticed months later in a screenshot.

const PROPS_ROOT := "CrashTownPrototype/ReferenceProps"
const CRATES_PATH := "CrashTownPrototype/StreetLevelDressing/CornerCrates"
const PROP_DIR := "res://assets/models/crash_town_props/"
const SIGNBOARD := PROP_DIR + "crash_town_signboard.glb"
const STONE_BLOCK := PROP_DIR + "crash_town_stone_block.glb"
const RAIL := PROP_DIR + "crash_town_rail.glb"
## The crate the previous pass built was 96 triangles; these stay in that range.
const MIN_BOARD_TRIS := 60
const MIN_BLOCK_TRIS := 12
const MIN_RAIL_TRIS := 36
const MIN_BLOCKS := 4

var _failed := false

func _initialize() -> void:
	call_deferred("_run")

func _fail(reason: String) -> void:
	_failed = true
	push_error("CRASH TOWN PROPS TEST FAILED: " + reason)
	print("RESULT: crash town props failed - " + reason)
	quit(1)

func _run() -> void:
	_run_self_checks()
	if _failed:
		return

	for path in [SIGNBOARD, STONE_BLOCK, RAIL]:
		if not ResourceLoader.exists(path):
			_fail("the committed prop mesh is not in the repo: " + path)
			return

	var packed: PackedScene = load("res://scenes/main.tscn")
	if packed == null:
		_fail("the main scene could not be loaded")
		return
	var town: Node = packed.instantiate()
	root.add_child(town)
	current_scene = town
	await process_frame

	for failure in _prop_failures(town):
		_fail(failure)
		return

	var props: Node = town.get_node(PROPS_ROOT)
	var board: Node3D = props.get_node("EntranceBoard") as Node3D
	var blocks: Node = props.get_node("StreetEdgeBlocks")
	var rail: Node3D = props.get_node("CornerRail") as Node3D

	print("PASS: the entrance board is %d triangles of the committed Sculta mesh, reading \"CRASH TOWN\" on its north face at the south entrance (%.2f, %.2f)"
		% [_mesh_triangles(board), board.global_position.x, board.global_position.z])
	print("PASS: %d low stone blocks of %d triangles stand at the street edge of the entrance"
		% [blocks.get_child_count(), _mesh_triangles(blocks.get_child(0))])
	print("PASS: the wooden rail is %d triangles and stands beside the corner crate stack"
		% _mesh_triangles(rail))
	print("CRASH TOWN PROPS TESTS PASSED: the entrance board, the street-edge blocks and the corner rail are all in the town, each is the Sculta mesh the repo commits, and each is where the reference puts it.")
	quit(0)

## Everything wrong with the three props in this town. Empty means they are all
## present, meshed and placed. Isolated so a stripped tree can be fed to it.
func _prop_failures(town: Node) -> Array[String]:
	var failures: Array[String] = []
	if town == null:
		failures.append("the town did not load")
		return failures
	var props := town.get_node_or_null(PROPS_ROOT)
	if props == null:
		failures.append("the town has no ReferenceProps node, so none of the three props are in it")
		return failures

	# 1. The roadside CRASH TOWN board on two posts, at the south entrance,
	# facing north into the street so the walk in meets its back. R1 1:20-1:23.
	var board := props.get_node_or_null("EntranceBoard") as Node3D
	if board == null:
		failures.append("the entrance CRASH TOWN board is gone")
	else:
		var board_tris := _mesh_triangles(board)
		if board_tris <= 0:
			failures.append("the entrance board has no mesh, so its .glb did not import")
		elif board_tris < MIN_BOARD_TRIS:
			failures.append("the entrance board is only %d triangles, so it is not the board mesh" % board_tris)
		if not _uses_mesh(board, SIGNBOARD):
			failures.append("the entrance board is not drawn with the committed Sculta signboard mesh")
		var words := board.get_node_or_null("BoardText") as Label3D
		if words == null:
			failures.append("the entrance board carries no words")
		elif words.text != "CRASH TOWN":
			failures.append("the entrance board reads '%s', not CRASH TOWN" % words.text)
		if absf(fposmod(board.global_rotation.y, TAU) - PI) > 0.02:
			failures.append("the entrance board does not face north into the street")
		if board.global_position.z < 20.0 or absf(board.global_position.x) > 5.0:
			failures.append("the entrance board is not at the south entrance")

	# 2. The low stone blocks at the street edge of the entrance. R1 1:21.
	var blocks := props.get_node_or_null("StreetEdgeBlocks")
	if blocks == null:
		failures.append("the street-edge stone blocks are gone")
	else:
		if blocks.get_child_count() < MIN_BLOCKS:
			failures.append("only %d street-edge blocks are left, not the %d the dressing places"
				% [blocks.get_child_count(), MIN_BLOCKS])
		for child in blocks.get_children():
			var block := child as Node3D
			if block == null:
				continue
			var block_tris := _mesh_triangles(block)
			if block_tris < MIN_BLOCK_TRIS:
				failures.append("%s has no stone block mesh" % block.name)
				break
			if not _uses_mesh(block, STONE_BLOCK):
				failures.append("%s is not drawn with the committed Sculta stone block mesh" % block.name)
				break
			if block.global_position.z < 20.0:
				failures.append("%s is not at the entrance street edge" % block.name)
				break

	# 3. The wooden rail at the corner crate stack. R1 1:26.
	var rail := props.get_node_or_null("CornerRail") as Node3D
	if rail == null:
		failures.append("the corner wooden rail is gone")
	else:
		var rail_tris := _mesh_triangles(rail)
		if rail_tris < MIN_RAIL_TRIS:
			failures.append("the corner rail is only %d triangles, so it is not the rail mesh" % rail_tris)
		if not _uses_mesh(rail, RAIL):
			failures.append("the corner rail is not drawn with the committed Sculta rail mesh")
		var crates := town.get_node_or_null(CRATES_PATH) as Node3D
		if crates == null:
			failures.append("the corner crate stack the rail belongs to is gone")
		elif rail.global_position.distance_to(crates.global_position) > 3.0:
			failures.append("the corner rail no longer stands beside the corner crate stack")
	return failures

## Triangles across every surface of every mesh under a node. An imported .glb
## arrives as surfaces with an index array; a primitive would too, so this only
## says how much geometry is there, not which shape it is.
func _mesh_triangles(node: Node) -> int:
	var total := 0
	for child in node.find_children("*", "MeshInstance3D", true, false):
		var instance := child as MeshInstance3D
		if instance == null or instance.mesh == null:
			continue
		var mesh: Mesh = instance.mesh
		for surface in range(mesh.get_surface_count()):
			var arrays := mesh.surface_get_arrays(surface)
			var indices: Variant = arrays[Mesh.ARRAY_INDEX]
			if indices != null and (indices as PackedInt32Array).size() > 0:
				total += (indices as PackedInt32Array).size() / 3
			else:
				var vertices: Variant = arrays[Mesh.ARRAY_VERTEX]
				if vertices != null:
					total += (vertices as PackedVector3Array).size() / 3
	return total

## Whether every mesh under a node came from this committed file, which is what
## tells a Sculta prop from a primitive box that happens to be the right size.
func _uses_mesh(node: Node, expected_path: String) -> bool:
	var found := false
	for child in node.find_children("*", "MeshInstance3D", true, false):
		var instance := child as MeshInstance3D
		if instance == null or instance.mesh == null:
			continue
		# An imported .glb arrives as a sub-resource of the file, so the path
		# carries a "::ArrayMesh_..." suffix after the committed path.
		if not String(instance.mesh.resource_path).begins_with(expected_path):
			return false
		found = true
	return found

## Proof that the checks above discriminate: a town with no props, and a town
## with the props node but nothing in it, must each be reported as broken.
func _run_self_checks() -> void:
	# The fixtures go into the tree before they are queried. A detached node
	# answers global_transform with an engine error, and the workflow step greps
	# this log for ERROR/WARNING, so a detached fixture fails the suite even when
	# every assertion in it passes.
	var no_props := Node3D.new()
	root.add_child(no_props)
	if _prop_failures(no_props).size() != 1:
		_fail("the prop check did not report a town with no props exactly once")
		return
	var fake_town := Node3D.new()
	root.add_child(fake_town)
	var empty_root := Node3D.new()
	empty_root.name = "CrashTownPrototype"
	var empty_props := Node3D.new()
	empty_props.name = "ReferenceProps"
	empty_root.add_child(empty_props)
	fake_town.add_child(empty_root)
	if _prop_failures(fake_town).size() != 3:
		_fail("the prop check did not report all three missing props")
		return
	# A board with the right name but no mesh under it must not pass: it is
	# reported as meshless and as carrying no words, and the other two props are
	# still reported missing.
	var bare_board := Node3D.new()
	bare_board.name = "EntranceBoard"
	empty_props.add_child(bare_board)
	var with_bare := _prop_failures(fake_town)
	var mesh_complaint := false
	for failure in with_bare:
		if failure.find("no mesh") >= 0:
			mesh_complaint = true
	if with_bare.size() <= 3 or not mesh_complaint:
		_fail("a board with no mesh was accepted as the entrance board")
		return
	no_props.free()
	fake_town.free()
	print("SELF-CHECK: the prop check rejects a town with no props, a props node with nothing in it, and a named board with no mesh")
