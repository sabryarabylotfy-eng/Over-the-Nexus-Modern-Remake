extends Node3D
## Procedural, original environmental dressing for Crash Town.
##
## The street plan and the building masses live in
## scenes/world/crash_town_prototype.tscn, measured from the original game's own
## minimap (docs/crash_town_map.md). This script only dresses what is already
## there: it reads each building block's mass out of the scene and hangs the
## frontage the reference footage shows on it - wooden veranda decks with slat
## railings and square posts, dark unglazed doorways, tall narrow blue-glazed
## windows, parapet trim, awnings and boards - then adds the town's landmarks and
## the desert behind it.
##
## Everything here is generated geometry with flat, matte materials; no external
## or ripped assets are used. Colours follow the approved direction A palette
## (docs/art/CHARACTER_DIRECTION_A.md): denim #2C4A7C, cream #E8E3D3,
## red #C8452F, ink #1B1B1F, gold #F2C14E, in bright daylight.

const A_DENIM := Color(0.173, 0.290, 0.486)
const A_CREAM := Color(0.910, 0.890, 0.827)
const A_RED := Color(0.784, 0.271, 0.184)
const A_INK := Color(0.106, 0.106, 0.122)
const A_GOLD := Color(0.949, 0.757, 0.306)

## The street fronts, in world units, matching the scene's blocks.
const MAIN_STREET_FACE := 6.0
const APPROACH_FACE := 3.5
const CROSS_NORTH_FACE := -4.0
const CROSS_SOUTH_FACE := 8.0

## Warm, matte, unreflective wood and plaster tones read off R1 5:18 and 6:02.
const WOOD_DECK := Color(0.478, 0.361, 0.239)
const WOOD_POST := Color(0.404, 0.302, 0.196)
const WOOD_RAIL := Color(0.706, 0.667, 0.588)
const DOOR_DARK := Color(0.086, 0.075, 0.070)
const WINDOW_GLAZE := Color(0.361, 0.522, 0.639)
const AWNING_GREEN := Color(0.400, 0.478, 0.361)

func _ready() -> void:
	_dress_street_fronts()
	_add_landmarks()
	_add_street_props()
	_dress_hideout()
	_add_desert_terrain()

# ------------------------------------------------------------------ materials

func _material(color: Color, roughness: float = 0.95, metallic: float = 0.0, emission: bool = false) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.albedo_color = color
	result.roughness = roughness
	result.metallic = metallic
	result.metallic_specular = 0.15
	if emission:
		result.emission_enabled = true
		result.emission = color
	return result

func _box(parent: Node3D, node_name: String, position_3d: Vector3, size_3d: Vector3, color: Color, metallic: float = 0.0) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = size_3d
	item.mesh = mesh
	item.position = position_3d
	item.material_override = _material(color, 0.95, metallic)
	parent.add_child(item)
	return item

func _cylinder(parent: Node3D, node_name: String, position_3d: Vector3, radius: float, height: float, color: Color, top_radius: float = -1.0, segments: int = 10) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.name = node_name
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius if top_radius < 0.0 else top_radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = segments
	item.mesh = mesh
	item.position = position_3d
	item.material_override = _material(color, 0.92, 0.0)
	parent.add_child(item)
	return item

# ------------------------------------------------------------------- fronts

## One frontage: which way it faces, how wide it is, and where its face sits.
func _dress_street_fronts() -> void:
	var container := Node3D.new()
	container.name = "StreetFronts"
	add_child(container)
	var buildings := get_node_or_null("Buildings")
	if buildings == null:
		return
	var index := 0
	for child in buildings.get_children():
		if not (child is StaticBody3D):
			continue
		var mesh_instance := child.get_node_or_null("Mesh") as MeshInstance3D
		if mesh_instance == null or not (mesh_instance.mesh is BoxMesh):
			continue
		var size_3d: Vector3 = (mesh_instance.mesh as BoxMesh).size
		var centre: Vector3 = (child as Node3D).position
		var front := _front_of(centre, size_3d)
		if front.is_empty():
			continue
		_dress_front(container, front, index)
		index += 1

## Works out which street face a block fronts onto, if any.
func _front_of(centre: Vector3, size_3d: Vector3) -> Dictionary:
	var half_x := size_3d.x * 0.5
	var half_z := size_3d.z * 0.5
	var east := centre.x + half_x
	var west := centre.x - half_x
	var south := centre.z + half_z
	var north := centre.z - half_z
	# A block west of the main street has its street-facing edge on the east.
	if absf(east - (-MAIN_STREET_FACE)) < 0.01:
		return {"normal": Vector3(1, 0, 0), "width": size_3d.z, "face": Vector3(-MAIN_STREET_FACE, 0, centre.z), "main": true}
	if absf(west - MAIN_STREET_FACE) < 0.01:
		return {"normal": Vector3(-1, 0, 0), "width": size_3d.z, "face": Vector3(MAIN_STREET_FACE, 0, centre.z), "main": true}
	if absf(east - (-APPROACH_FACE)) < 0.01:
		return {"normal": Vector3(1, 0, 0), "width": size_3d.z, "face": Vector3(-APPROACH_FACE, 0, centre.z), "main": true}
	if absf(west - APPROACH_FACE) < 0.01:
		return {"normal": Vector3(-1, 0, 0), "width": size_3d.z, "face": Vector3(APPROACH_FACE, 0, centre.z), "main": true}
	if absf(south - CROSS_NORTH_FACE) < 0.01:
		return {"normal": Vector3(0, 0, 1), "width": size_3d.x, "face": Vector3(centre.x, 0, CROSS_NORTH_FACE), "main": false}
	if absf(north - CROSS_SOUTH_FACE) < 0.01:
		return {"normal": Vector3(0, 0, -1), "width": size_3d.x, "face": Vector3(centre.x, 0, CROSS_SOUTH_FACE), "main": false}
	return {}

func _dress_front(container: Node3D, front: Dictionary, index: int) -> void:
	# Every frontage is built in its own local frame: +X runs along the wall,
	# +Z points out into the street. The node is turned so that +Z is the
	# front's outward normal, which keeps one set of offsets correct for all
	# four street orientations.
	var normal: Vector3 = front["normal"]
	var width: float = front["width"]
	var face: Vector3 = front["face"]
	var front_node := Node3D.new()
	front_node.name = "Front_%02d" % index
	front_node.position = face
	front_node.rotation = Vector3(0, atan2(normal.x, normal.z), 0)
	container.add_child(front_node)

	# Doorway: a dark, unglazed opening in the plaster, always present.
	var door_width := minf(1.35, width * 0.42)
	_box(front_node, "Doorway", Vector3(0, 1.15, 0.06), Vector3(door_width, 2.3, 0.14), DOOR_DARK)
	_box(front_node, "DoorHead", Vector3(0, 2.36, 0.10), Vector3(door_width + 0.3, 0.16, 0.20), WOOD_POST)

	# Two tall narrow windows, glazed, set high on the wall.
	var window_offset := door_width * 0.5 + 0.75
	if width > 2.6:
		for side in [-1.0, 1.0]:
			var spot := Vector3(window_offset * side, 2.05, 0.07)
			_box(front_node, "Window", spot, Vector3(0.46, 1.45, 0.12), WINDOW_GLAZE, 0.15)
			_box(front_node, "WindowSill", spot + Vector3(0, -0.75, 0.02), Vector3(0.62, 0.10, 0.18), WOOD_POST)

	# A board over some fronts, so the row does not read as one repeating wall.
	if index % 3 == 0:
		var board_color := A_RED if index % 2 == 0 else A_DENIM
		_box(front_node, "SignBoard", Vector3(0, 2.85, 0.12), Vector3(minf(width * 0.7, 2.1), 0.42, 0.10), board_color)

	# An awning over a few, green-and-cream like R1 5:18.
	if index % 4 == 1:
		_box(front_node, "Awning", Vector3(0, 2.62, 0.55), Vector3(minf(width * 0.85, 2.8), 0.09, 1.05), AWNING_GREEN)
		_box(front_node, "AwningFascia", Vector3(0, 2.52, 1.05), Vector3(minf(width * 0.85, 2.8), 0.22, 0.07), A_CREAM)

	# The veranda: only on the main street and the approach, where R1 shows it.
	if not bool(front["main"]):
		return
	var deck_width := minf(width - 0.35, 3.1)
	_box(front_node, "VerandaDeck", Vector3(0, 0.36, 0.82), Vector3(deck_width, 0.22, 1.55), WOOD_DECK)
	_box(front_node, "VerandaFascia", Vector3(0, 0.28, 1.54), Vector3(deck_width, 0.28, 0.10), WOOD_POST)
	for i in range(3):
		var step_out := 0.72 + 0.26 * float(i + 1)
		var step_y := 0.30 - 0.11 * float(i)
		_box(front_node, "Step_%d" % i, Vector3(0, step_y, step_out), Vector3(1.25, 0.14, 0.30), WOOD_POST)
	# Square posts at the deck edge, with a low slat railing between them.
	var post_span := deck_width * 0.5 - 0.10
	for side in [-1.0, 1.0]:
		_box(front_node, "VerandaPost", Vector3(post_span * side, 1.55, 1.42), Vector3(0.16, 2.4, 0.16), WOOD_POST)
	_box(front_node, "VerandaBeam", Vector3(0, 2.62, 1.42), Vector3(deck_width, 0.16, 0.14), WOOD_POST)
	_box(front_node, "RailingTop", Vector3(0, 1.02, 1.40), Vector3(deck_width, 0.10, 0.09), WOOD_RAIL)
	_box(front_node, "RailingBase", Vector3(0, 0.52, 1.40), Vector3(deck_width, 0.07, 0.09), WOOD_RAIL)
	var slats := int(deck_width / 0.24)
	for i in range(slats):
		var offset := -deck_width * 0.5 + deck_width * (float(i) + 0.5) / float(slats)
		_box(front_node, "Slat_%d" % i, Vector3(offset, 0.77, 1.40), Vector3(0.055, 0.5, 0.055), WOOD_RAIL)

# ----------------------------------------------------------------- landmarks

func _add_landmarks() -> void:
	var landmarks := Node3D.new()
	landmarks.name = "Landmarks"
	add_child(landmarks)

	# The welcome sign at the south entrance, on the approach's west side.
	var sign := Node3D.new()
	sign.name = "WelcomeSign"
	sign.position = Vector3(-4.9, 0, 19.4)
	sign.rotation = Vector3(0, PI, 0)
	landmarks.add_child(sign)
	_box(sign, "PostWest", Vector3(-1.35, 1.05, 0), Vector3(0.14, 2.1, 0.14), WOOD_POST)
	_box(sign, "PostEast", Vector3(1.35, 1.05, 0), Vector3(0.14, 2.1, 0.14), WOOD_POST)
	_box(sign, "Board", Vector3(0, 1.55, 0), Vector3(3.0, 0.95, 0.10), Color(0.545, 0.435, 0.310))
	var sign_text := Label3D.new()
	sign_text.name = "SignText"
	sign_text.text = "WELCOME TO\nCRASH TOWN"
	sign_text.font_size = 72
	sign_text.pixel_size = 0.0042
	sign_text.outline_size = 12
	sign_text.modulate = Color(0.94, 0.88, 0.72)
	sign_text.outline_modulate = Color(0.10, 0.08, 0.06)
	sign_text.position = Vector3(0, 1.58, 0.07)
	sign.add_child(sign_text)

	# Saguaro beside the sign, the town's most recognisable silhouette.
	_add_saguaro(landmarks, Vector3(-7.2, 0, 20.6), 1.0)
	_add_saguaro(landmarks, Vector3(-6.1, 0, -19.2), 0.85)

	# The savepoint: a faceted crystal hovering clear of the ground, point to
	# point, with nothing under it. In the original it is a landmark the player
	# walks up to, not a shape resting on a base.
	var savepoint := Node3D.new()
	savepoint.name = "Savepoint"
	savepoint.position = Vector3(5.05, 0, 1.2)
	landmarks.add_child(savepoint)
	var crystal_glow := _material(Color(0.235, 0.545, 0.831), 0.40, 0.0, true)
	var lower := _cylinder(savepoint, "CrystalLower", Vector3(0, 1.05, 0), 0.0, 0.85, Color(0.235, 0.545, 0.831), 0.46, 6)
	lower.material_override = crystal_glow
	lower.rotation.y = 0.3
	var upper := _cylinder(savepoint, "CrystalUpper", Vector3(0, 1.90, 0), 0.46, 0.85, Color(0.318, 0.647, 0.902), 0.0, 6)
	upper.material_override = crystal_glow
	upper.rotation.y = 0.3

	# Distant blue-grey mountains closing the street's vanishing point.
	var ranges := Node3D.new()
	ranges.name = "DistantMountains"
	landmarks.add_child(ranges)
	var mountain := Color(0.478, 0.529, 0.596)
	var far_specs := [
		{"pos": Vector3(-46, 0, -190), "size": Vector3(150, 46, 40)},
		{"pos": Vector3(48, 0, -230), "size": Vector3(180, 58, 44)},
		{"pos": Vector3(-10, 0, -270), "size": Vector3(220, 40, 46)},
	]
	for i in range(far_specs.size()):
		var spec: Dictionary = far_specs[i]
		var pos: Vector3 = spec["pos"]
		var size_3d: Vector3 = spec["size"]
		_box(ranges, "Mountain_%d" % i, Vector3(pos.x, size_3d.y * 0.5 - 6.0, pos.z), size_3d, mountain)

func _add_saguaro(parent: Node3D, at: Vector3, scale_factor: float) -> void:
	var cactus := Node3D.new()
	cactus.name = "Saguaro"
	cactus.position = at
	cactus.scale = Vector3.ONE * scale_factor
	parent.add_child(cactus)
	var green := Color(0.376, 0.478, 0.322)
	_cylinder(cactus, "Trunk", Vector3(0, 1.65, 0), 0.28, 3.3, green)
	_cylinder(cactus, "TrunkCap", Vector3(0, 3.30, 0), 0.28, 0.30, green, 0.10)
	for side in [-1.0, 1.0]:
		var arm := _cylinder(cactus, "Arm", Vector3(0.52 * side, 1.85, 0), 0.17, 0.95, green)
		arm.rotation = Vector3(0, 0, PI * 0.5)
		_cylinder(cactus, "ArmUp", Vector3(0.95 * side, 2.30, 0), 0.17, 0.90, green)
		_cylinder(cactus, "ArmCap", Vector3(0.95 * side, 2.78, 0), 0.17, 0.16, green, 0.06)

# --------------------------------------------------------------- street props

func _add_street_props() -> void:
	var props := Node3D.new()
	props.name = "StreetProps"
	add_child(props)
	var crate := Color(0.365, 0.271, 0.173)
	var barrel := Color(0.412, 0.235, 0.129)
	var spots := [
		Vector3(-5.1, 0, -6.4), Vector3(5.2, 0, -11.2), Vector3(-5.0, 0, 13.0),
		Vector3(4.9, 0, 15.5), Vector3(-2.9, 0, -3.4), Vector3(8.4, 0, 4.2),
	]
	for i in range(spots.size()):
		var p: Vector3 = spots[i]
		if i % 2 == 0:
			_box(props, "Crate_%d" % i, p + Vector3(0, 0.42, 0), Vector3(0.85, 0.85, 0.85), crate)
			_box(props, "CrateBand_%d" % i, p + Vector3(0, 0.62, 0.44), Vector3(0.9, 0.10, 0.04), Color(0.545, 0.435, 0.286))
		else:
			_cylinder(props, "Barrel_%d" % i, p + Vector3(0, 0.52, 0), 0.40, 1.05, barrel)
			_cylinder(props, "BarrelRim_%d" % i, p + Vector3(0, 1.02, 0), 0.42, 0.08, Color(0.588, 0.412, 0.243))
	# A few loose stones and a water trough, so the dirt street is not bare.
	_box(props, "WaterTrough", Vector3(-5.0, 0.32, -13.6), Vector3(0.7, 0.64, 2.2), Color(0.451, 0.400, 0.325))
	_box(props, "TroughWater", Vector3(-5.0, 0.56, -13.6), Vector3(0.52, 0.10, 2.0), Color(0.318, 0.435, 0.478))

# ------------------------------------------------------------------- hideout

func _dress_hideout() -> void:
	var hideout := get_node_or_null("Hideout")
	if hideout == null:
		return
	var dressing := Node3D.new()
	dressing.name = "HideoutDressing"
	hideout.add_child(dressing)
	# Low deck in front of the cabin with three steps down to the yard.
	_box(dressing, "CabinDeck", Vector3(0, 0.30, -18.95), Vector3(5.4, 0.20, 1.5), WOOD_DECK)
	_box(dressing, "CabinDeckFascia", Vector3(0, 0.24, -18.22), Vector3(5.4, 0.26, 0.10), WOOD_POST)
	for i in range(3):
		_box(dressing, "CabinStep_%d" % i, Vector3(0, 0.24 - 0.09 * float(i), -18.05 + 0.30 * float(i)), Vector3(1.6, 0.12, 0.32), WOOD_POST)
	for side in [-1.0, 1.0]:
		_box(dressing, "CabinPost", Vector3(2.35 * side, 1.35, -18.30), Vector3(0.16, 2.1, 0.16), WOOD_POST)
	_box(dressing, "CabinDoorway", Vector3(0, 1.15, -19.55), Vector3(1.5, 2.3, 0.16), DOOR_DARK)
	_box(dressing, "CabinLintel", Vector3(0, 2.42, -19.50), Vector3(1.9, 0.20, 0.22), WOOD_POST)
	# Split-rail fence flanking the path in from the street.
	for side in [-1.0, 1.0]:
		for i in range(3):
			var z := -18.6 + 1.9 * float(i)
			_box(dressing, "RailPost", Vector3(3.6 * side, 0.55, z), Vector3(0.14, 1.1, 0.14), WOOD_POST)
			if i < 2:
				_box(dressing, "Rail", Vector3(3.6 * side, 0.85, z + 0.95), Vector3(0.10, 0.12, 1.9), WOOD_RAIL)
				_box(dressing, "RailLow", Vector3(3.6 * side, 0.45, z + 0.95), Vector3(0.10, 0.10, 1.9), WOOD_RAIL)
	# The gate in the yard fence: two posts and a crossbeam across the opening at
	# the street's north end, so the passage reads as a way through rather than a
	# dead end the player cannot get past.
	for side in [-1.0, 1.0]:
		_box(dressing, "GatePost", Vector3(3.05 * side, 1.30, -18.10), Vector3(0.24, 2.6, 0.24), WOOD_POST)
	_box(dressing, "GateBeam", Vector3(0, 2.55, -18.10), Vector3(6.5, 0.26, 0.28), WOOD_POST)
	_add_saguaro(dressing, Vector3(-6.4, 0, -20.4), 0.9)
	_cylinder(dressing, "Shrub", Vector3(1.9, 0.35, -18.6), 0.42, 0.7, Color(0.322, 0.400, 0.278))

# -------------------------------------------------------------------- desert

func _add_desert_terrain() -> void:
	# Barren country around the town: dunes near, ridges behind them, ranges
	# layered into the haze. All low-poly and static so the Compatibility
	# renderer still holds its frame rate on integrated graphics.
	var terrain := Node3D.new()
	terrain.name = "DesertTerrain"
	add_child(terrain)

	var sand := Color(0.545, 0.463, 0.349)
	var sand_light := Color(0.612, 0.525, 0.404)
	var rock := Color(0.451, 0.290, 0.208)
	var rock_dark := Color(0.361, 0.224, 0.161)
	var far_haze := Color(0.510, 0.478, 0.424)

	var dunes := [
		Vector3(-34, 0, -26), Vector3(-46, 0, -58), Vector3(-22, 0, -74),
		Vector3(24, 0, -62), Vector3(42, 0, -34), Vector3(58, 0, -70),
		Vector3(-58, 0, 18), Vector3(-40, 0, 52), Vector3(34, 0, 44),
		Vector3(52, 0, 12), Vector3(-70, 0, -14), Vector3(70, 0, -40),
	]
	for i in range(dunes.size()):
		var dune: Vector3 = dunes[i]
		var mesh := SphereMesh.new()
		mesh.radius = 1.0
		mesh.height = 2.0
		mesh.radial_segments = 12
		mesh.rings = 4
		var item := MeshInstance3D.new()
		item.name = "Dune_%d" % i
		item.mesh = mesh
		var scale_x := 16.0 + float(i % 4) * 5.0
		var scale_z := 11.0 + float(i % 3) * 6.0
		item.scale = Vector3(scale_x, 3.0 + float(i % 3) * 1.6, scale_z)
		item.position = Vector3(dune.x, -0.6, dune.z)
		item.material_override = _material(sand_light if i % 2 == 0 else sand, 1.0)
		terrain.add_child(item)

	var ridges := [
		{"pos": Vector3(-62, 0, -46), "size": Vector3(34, 5.0, 9.0), "yaw": 0.5},
		{"pos": Vector3(46, 0, -84), "size": Vector3(40, 6.0, 10.0), "yaw": -0.35},
		{"pos": Vector3(-30, 0, 74), "size": Vector3(30, 4.5, 8.0), "yaw": 0.2},
		{"pos": Vector3(66, 0, 40), "size": Vector3(26, 5.5, 9.0), "yaw": 0.9},
		{"pos": Vector3(-84, 0, 6), "size": Vector3(22, 4.0, 7.0), "yaw": -0.6},
	]
	for i in range(ridges.size()):
		var spec: Dictionary = ridges[i]
		var pos: Vector3 = spec["pos"]
		var size_3d: Vector3 = spec["size"]
		var ridge := MeshInstance3D.new()
		ridge.name = "Ridge_%d" % i
		var mesh := BoxMesh.new()
		mesh.size = size_3d
		ridge.mesh = mesh
		ridge.position = Vector3(pos.x, size_3d.y * 0.5 - 1.0, pos.z)
		ridge.rotation = Vector3(0, float(spec["yaw"]), 0)
		ridge.material_override = _material(rock, 1.0)
		terrain.add_child(ridge)

	var mesas := [
		{"pos": Vector3(-120, 0, -110), "radius": 26.0, "height": 13.0},
		{"pos": Vector3(96, 0, -150), "radius": 32.0, "height": 16.0},
		{"pos": Vector3(150, 0, 30), "radius": 24.0, "height": 11.0},
	]
	for i in range(mesas.size()):
		var spec: Dictionary = mesas[i]
		var pos: Vector3 = spec["pos"]
		var radius: float = spec["radius"]
		var height: float = spec["height"]
		var mesa := MeshInstance3D.new()
		mesa.name = "Mesa_%d" % i
		var mesh := CylinderMesh.new()
		mesh.top_radius = radius * 0.86
		mesh.bottom_radius = radius
		mesh.height = height
		mesh.radial_segments = 9
		mesa.mesh = mesh
		mesa.position = Vector3(pos.x, height * 0.5 - 1.5, pos.z)
		mesa.material_override = _material(rock_dark, 1.0)
		terrain.add_child(mesa)

	for i in range(14):
		var angle := TAU * float(i) / 14.0
		var radius := 320.0 + float(i % 3) * 50.0
		var range_box := MeshInstance3D.new()
		range_box.name = "Range_%d" % i
		var mesh := BoxMesh.new()
		mesh.size = Vector3(90.0, 9.0 + float(i % 4) * 4.0, 30.0)
		range_box.mesh = mesh
		range_box.position = Vector3(cos(angle) * radius, mesh.size.y * 0.5 - 3.0, sin(angle) * radius)
		range_box.rotation = Vector3(0, -angle, 0)
		range_box.material_override = _material(far_haze, 1.0)
		terrain.add_child(range_box)

	# Rocks and dry brush in the open ground outside the street fronts.
	var near := [
		Vector3(-17.5, 0, 12.0), Vector3(-19.0, 0, -6.0), Vector3(17.5, 0, 12.0),
		Vector3(19.0, 0, -12.0), Vector3(-17.0, 0, -20.0), Vector3(16.5, 0, 20.0),
		Vector3(-21.5, 0, 2.0), Vector3(21.0, 0, -18.0), Vector3(-8.0, 0, 24.0),
		Vector3(8.5, 0, 24.5), Vector3(-12.0, 0, -22.5), Vector3(12.5, 0, -22.0),
	]
	for i in range(near.size()):
		var p: Vector3 = near[i]
		var rock_mesh := SphereMesh.new()
		rock_mesh.radius = 1.0
		rock_mesh.height = 1.6
		rock_mesh.radial_segments = 7
		rock_mesh.rings = 3
		var stone := MeshInstance3D.new()
		stone.name = "FieldRock_%d" % i
		stone.mesh = rock_mesh
		stone.scale = Vector3(0.55 + float(i % 3) * 0.25, 0.35 + float(i % 2) * 0.2, 0.5 + float(i % 4) * 0.2)
		stone.position = Vector3(p.x, 0.12, p.z)
		stone.rotation = Vector3(0, float(i) * 0.7, 0)
		stone.material_override = _material(rock if i % 2 == 0 else rock_dark, 1.0)
		terrain.add_child(stone)

	for i in range(10):
		var brush := MeshInstance3D.new()
		brush.name = "DryBrush_%d" % i
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.02
		mesh.bottom_radius = 0.26
		mesh.height = 0.62
		mesh.radial_segments = 5
		brush.mesh = mesh
		brush.position = Vector3(-20.0 + float(i) * 4.4, 0.29, 18.0 - float(i % 3) * 9.0)
		brush.material_override = _material(Color(0.478, 0.435, 0.310), 1.0)
		terrain.add_child(brush)
