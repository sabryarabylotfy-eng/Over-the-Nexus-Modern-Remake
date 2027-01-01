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

## The main street's fronts, read off the Spriters "Backgrounds" sheet (street
## tile) and the walk-in frames R1 1:24-1:33: pale cream plaster, a green-painted
## front, red-brown fronts, and yellow-cream fronts under maroon awnings.
const PLASTER_CREAM := Color(0.902, 0.878, 0.808)
const PLASTER_GREEN := Color(0.286, 0.365, 0.290)
const PLASTER_REDBROWN := Color(0.588, 0.310, 0.239)
const PLASTER_YELLOW := Color(0.867, 0.800, 0.596)
const PARAPET_DARK := Color(0.161, 0.145, 0.129)
const MAROON_AWNING := Color(0.376, 0.161, 0.153)

func _ready() -> void:
	_dress_street_fronts()
	_add_landmarks()
	_add_street_level_dressing()
	_add_street_props()
	_add_reference_props()
	_dress_hideout()
	_add_mine_backdrop()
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

	# Three fronts in the entrance half carry what the reference walks past
	# (R1 1:26-1:32): an arcade on a plinth, a red brick front, and a shop.
	# They are built instead of the standard frontage, not on top of it.
	if _entrance_front(front_node, front):
		return
	# The main street north of the crossroads carries one front per block, side
	# by side, as the sheet and the walk-in frames show them.
	if _main_street_front(front_node, front):
		return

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

# ------------------------------------------------ the main street's fronts

## Which main-street block this is, counting north from the crossroads, and
## whether the reference gives it a front of its own. The order along the walk is
## the sheet's street tile and R1 1:24-1:33: on the west side the cream veranda
## box first, then the green front, then red-brown fronts; the east side is a run
## of yellow-cream fronts under maroon awnings with crates against the wall.
func _main_street_front(front_node: Node3D, front: Dictionary) -> bool:
	var face: Vector3 = front["face"]
	var width: float = front["width"]
	if absf(absf(face.x) - MAIN_STREET_FACE) > 0.01:
		return false
	if face.z > -4.5 or face.z < -18.5:
		return false
	var north_rank := int(round((-face.z - 5.75) / 3.5))
	if face.x < 0.0:
		if north_rank <= 0:
			_build_cream_veranda_front(front_node, width)
		elif north_rank == 1:
			_build_green_front(front_node, width)
		else:
			_build_red_brown_front(front_node, width)
		return true
	_build_yellow_front(front_node, width, north_rank <= 1)
	return true

## A raised wooden veranda standing proud of the wall on the dirt: deck, fascia,
## three steps down to the street, square posts and a slat railing between them.
func _add_raised_veranda(front_node: Node3D, width: float) -> void:
	var deck_width := minf(width - 0.35, 3.4)
	_box(front_node, "VerandaDeck", Vector3(0, 0.36, 0.82), Vector3(deck_width, 0.22, 1.55), WOOD_DECK)
	_box(front_node, "VerandaFascia", Vector3(0, 0.28, 1.54), Vector3(deck_width, 0.28, 0.10), WOOD_POST)
	for i in range(3):
		var step_out := 0.72 + 0.26 * float(i + 1)
		var step_y := 0.30 - 0.11 * float(i)
		_box(front_node, "Step_%d" % i, Vector3(0, step_y, step_out), Vector3(1.25, 0.14, 0.30), WOOD_POST)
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

## A corrugated sheet awning on square posts: the green one over the cream box,
## its ribs running out from the wall.
func _add_corrugated_awning(front_node: Node3D, width: float, color: Color) -> void:
	var span := minf(width - 0.2, 3.4)
	_box(front_node, "AwningSheet", Vector3(0, 2.78, 0.70), Vector3(span, 0.08, 1.30), color)
	var ribs := int(span / 0.30)
	for i in range(ribs):
		var offset := -span * 0.5 + span * (float(i) + 0.5) / float(ribs)
		_box(front_node, "AwningRib_%d" % i, Vector3(offset, 2.84, 0.70), Vector3(0.07, 0.08, 1.30), color.darkened(0.22))

## An awning that belongs to its wall: a plate on the plaster, a sheet tipping
## down towards the street, a deep fascia at its outer edge and brackets under
## it. The sheet's maroon awnings sit like this over the yellow-cream fronts.
func _add_sloped_awning(front_node: Node3D, width: float, color: Color, fascia: Color) -> void:
	var span := minf(width - 0.25, 2.9)
	_box(front_node, "AwningPlate", Vector3(0, 3.00, 0.10), Vector3(span, 0.14, 0.18), fascia)
	var sheet := _box(front_node, "AwningSheet", Vector3(0, 2.86, 0.62), Vector3(span, 0.16, 1.30), color)
	sheet.rotation = Vector3(0.16, 0, 0)
	_box(front_node, "AwningFascia", Vector3(0, 2.72, 1.24), Vector3(span, 0.30, 0.10), fascia)
	for side in [-1.0, 1.0]:
		var bracket := _box(front_node, "AwningBracket", Vector3(span * 0.42 * side, 2.58, 0.60),
			Vector3(0.10, 0.10, 1.10), WOOD_POST)
		bracket.rotation = Vector3(-0.28, 0, 0)

## The cream plaster box: flat roof under a thin dark parapet, one tall dark
## unglazed window, the green corrugated awning over the raised veranda.
func _build_cream_veranda_front(front_node: Node3D, width: float) -> void:
	_box(front_node, "PlasterFace", Vector3(0, 1.85, 0.04), Vector3(width - 0.12, 3.70, 0.08), PLASTER_CREAM)
	_box(front_node, "ParapetTrim", Vector3(0, 3.74, 0.10), Vector3(width - 0.06, 0.14, 0.18), PARAPET_DARK)
	_box(front_node, "TallWindow", Vector3(0, 2.00, 0.09), Vector3(0.60, 1.55, 0.10), DOOR_DARK)
	_box(front_node, "WindowSill", Vector3(0, 1.16, 0.12), Vector3(0.84, 0.12, 0.22), WOOD_POST)
	_add_raised_veranda(front_node, width)
	_add_corrugated_awning(front_node, width, AWNING_GREEN)

## The green-painted front with its awning.
func _build_green_front(front_node: Node3D, width: float) -> void:
	_box(front_node, "PlasterFace", Vector3(0, 1.85, 0.04), Vector3(width - 0.12, 3.70, 0.08), PLASTER_GREEN)
	_box(front_node, "ParapetTrim", Vector3(0, 3.74, 0.10), Vector3(width - 0.06, 0.14, 0.18), PARAPET_DARK)
	_box(front_node, "Doorway", Vector3(0, 1.15, 0.08), Vector3(1.25, 2.30, 0.12), DOOR_DARK)
	_add_sloped_awning(front_node, width, AWNING_GREEN, A_CREAM)

## The red-brown fronts with dark awnings.
func _build_red_brown_front(front_node: Node3D, width: float) -> void:
	_box(front_node, "PlasterFace", Vector3(0, 1.85, 0.04), Vector3(width - 0.12, 3.70, 0.08), PLASTER_REDBROWN)
	_box(front_node, "ParapetTrim", Vector3(0, 3.74, 0.10), Vector3(width - 0.06, 0.14, 0.18), PARAPET_DARK)
	_box(front_node, "Doorway", Vector3(0, 1.15, 0.08), Vector3(1.25, 2.30, 0.12), DOOR_DARK)
	_box(front_node, "Window", Vector3(1.20, 2.05, 0.09), Vector3(0.46, 1.30, 0.10), DOOR_DARK)
	_add_sloped_awning(front_node, width, Color(0.208, 0.184, 0.165), Color(0.302, 0.267, 0.227))

## The yellow-cream fronts under a maroon awning, with crates stacked against
## the wall on the nearest two.
func _build_yellow_front(front_node: Node3D, width: float, with_crates: bool) -> void:
	_box(front_node, "PlasterFace", Vector3(0, 1.85, 0.04), Vector3(width - 0.12, 3.70, 0.08), PLASTER_YELLOW)
	_box(front_node, "ParapetTrim", Vector3(0, 3.74, 0.10), Vector3(width - 0.06, 0.14, 0.18), PARAPET_DARK)
	_box(front_node, "Doorway", Vector3(0, 1.15, 0.08), Vector3(1.25, 2.30, 0.12), DOOR_DARK)
	for side in [-1.0, 1.0]:
		_box(front_node, "Window", Vector3(1.25 * side, 2.10, 0.09), Vector3(0.44, 1.20, 0.10), WINDOW_GLAZE, 0.15)
	_add_sloped_awning(front_node, width, MAROON_AWNING, A_CREAM)
	if with_crates:
		var crate := Color(0.365, 0.271, 0.173)
		_box(front_node, "WallCrateA", Vector3(1.05, 0.34, 0.78), Vector3(0.66, 0.68, 0.62), crate)
		_box(front_node, "WallCrateB", Vector3(1.10, 0.94, 0.78), Vector3(0.54, 0.54, 0.52), crate)

# ----------------------------------------------------------------- landmarks

func _add_landmarks() -> void:
	var landmarks := Node3D.new()
	landmarks.name = "Landmarks"
	add_child(landmarks)

	# Saguaro beside the sign, the town's most recognisable silhouette.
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
	# Vertical plank cladding on the three faces the street sees, so the hideout
	# reads as the plank cabin the sheet's cabin tile shows rather than a box.
	# The doorway stays open, and the planks run down to the dirt.
	var plank := Color(0.443, 0.400, 0.341)
	var plank_dark := Color(0.376, 0.337, 0.286)
	var plank_width := 0.26
	var front_planks := int(8.0 / plank_width)
	for i in range(front_planks):
		var x := -4.0 + plank_width * (float(i) + 0.5)
		if absf(x) < 0.85:
			continue
		_box(dressing, "FrontPlank_%d" % i, Vector3(x, 1.70, -19.57),
			Vector3(plank_width - 0.02, 3.36, 0.07), plank if i % 2 == 0 else plank_dark)
	for side in [-1.0, 1.0]:
		var side_planks := int(3.6 / plank_width)
		for i in range(side_planks):
			var z := -23.2 + plank_width * (float(i) + 0.5)
			_box(dressing, "SidePlank_%d_%d" % [int(side), i], Vector3(3.98 * side, 1.70, z),
				Vector3(0.07, 3.36, plank_width - 0.02), plank if i % 2 == 0 else plank_dark)
	# The red-brown dirt outcrop the cabin is dug into, rising behind it.
	var earth := Color(0.451, 0.290, 0.208)
	var earth_dark := Color(0.361, 0.224, 0.161)
	var outcrop := [
		{"pos": Vector3(-5.4, 1.5, -25.2), "size": Vector3(5.2, 3.0, 3.4)},
		{"pos": Vector3(0.4, 2.1, -25.8), "size": Vector3(6.0, 4.2, 3.6)},
		{"pos": Vector3(3.4, 1.7, -25.0), "size": Vector3(4.2, 3.4, 3.2)},
		{"pos": Vector3(-2.2, 2.9, -26.6), "size": Vector3(4.4, 2.6, 2.6)},
		{"pos": Vector3(3.2, 3.1, -26.8), "size": Vector3(4.0, 2.4, 2.4)},
	]
	for i in range(outcrop.size()):
		var spec: Dictionary = outcrop[i]
		_box(dressing, "Outcrop_%d" % i, spec["pos"], spec["size"], earth if i % 2 == 0 else earth_dark)
	_add_saguaro(dressing, Vector3(-6.4, 0, -20.4), 0.9)
	_cylinder(dressing, "Shrub", Vector3(1.9, 0.35, -18.6), 0.42, 0.7, Color(0.322, 0.400, 0.278))

# --------------------------------------------------------------- the mine

## The mine the town works, closing the north end behind the hideout: a red-brown
## eroded rock wall, a dark round tunnel mouth at its foot, the dirt path to it
## and the rock ledges flanking it. Sheet "Backgrounds" canyon tile. It sits
## beyond the north boundary, so it is backdrop only and blocks nothing.
func _add_mine_backdrop() -> void:
	var mine := Node3D.new()
	mine.name = "MineBackdrop"
	add_child(mine)
	var rock := Color(0.478, 0.302, 0.216)
	var rock_dark := Color(0.376, 0.235, 0.169)
	var rock_light := Color(0.545, 0.361, 0.259)
	# The mass is wider at the base than at the top and set back, so the town
	# sits against a bank rather than in front of a wall.
	var mass := [
		{"pos": Vector3(0.0, 2.0, -31.5), "size": Vector3(58.0, 4.0, 8.0)},
		{"pos": Vector3(-6.0, 5.2, -32.0), "size": Vector3(40.0, 3.0, 6.4)},
		{"pos": Vector3(7.0, 7.6, -32.4), "size": Vector3(26.0, 2.4, 5.0)},
	]
	for i in range(mass.size()):
		var spec: Dictionary = mass[i]
		_box(mine, "MineMass_%d" % i, spec["pos"], spec["size"], rock if i % 2 == 0 else rock_dark)
	# The ridge: columns of different heights and depths along the run, so the
	# top edge breaks instead of running straight across the sky.
	var ridge := [9.5, 12.5, 10.0, 13.5, 9.0, 11.5, 14.0, 10.5, 12.0, 8.5, 11.0, 13.0, 9.5, 12.5, 10.0, 11.5, 8.0]
	for i in range(ridge.size()):
		var x := -25.6 + 3.2 * float(i)
		var h := float(ridge[i])
		var depth := 4.4 + 0.6 * float(i % 3)
		_box(mine, "MineRidge_%d" % i, Vector3(x, h * 0.5, -31.0 - 0.4 * float(i % 4)),
			Vector3(3.4, h, depth), rock_dark if i % 2 == 0 else rock)
	# A wider, lower row behind the ridge, so the sky between the peaks reads as
	# rock behind them rather than as gaps.
	var back := [7.0, 8.5, 6.5, 9.0, 7.5, 8.0, 9.5, 7.0, 8.5, 6.5, 8.0, 9.0, 7.5, 8.5, 7.0]
	for i in range(back.size()):
		var x := -24.0 + 3.6 * float(i)
		var h := float(back[i])
		_box(mine, "MineBack_%d" % i, Vector3(x, h * 0.5, -34.6), Vector3(4.2, h, 4.0),
			rock if i % 2 == 0 else rock_dark)
	# Ledges stepping down in front of the ridge, each a different width and
	# height, so the face is broken ground rather than a plane.
	var ledges := [
		{"pos": Vector3(-17.0, 1.0, -27.6), "size": Vector3(7.0, 2.0, 3.2)},
		{"pos": Vector3(-9.5, 1.5, -28.2), "size": Vector3(5.0, 3.0, 3.0)},
		{"pos": Vector3(-2.0, 0.9, -27.2), "size": Vector3(6.0, 1.8, 2.8)},
		{"pos": Vector3(2.6, 1.4, -28.0), "size": Vector3(4.0, 2.8, 2.6)},
		{"pos": Vector3(11.5, 1.1, -27.4), "size": Vector3(6.5, 2.2, 3.0)},
		{"pos": Vector3(18.0, 1.6, -28.4), "size": Vector3(5.0, 3.2, 3.0)},
	]
	for i in range(ledges.size()):
		var spec: Dictionary = ledges[i]
		var ledge := _box(mine, "MineLedge_%d" % i, spec["pos"], spec["size"], rock_light if i % 2 == 0 else rock)
		ledge.rotation = Vector3(0, 0.10 * float(i % 3 - 1), 0.06 * float(i % 2))
	# The tunnel mouth: a dark round opening at the foot of the bank, with a ring
	# of paler rock around it, east of the cabin and clear of the outcrop.
	var mouth := _cylinder(mine, "MineMouth", Vector3(7.6, 1.55, -27.3), 1.55, 0.6, DOOR_DARK, -1.0, 16)
	mouth.rotation = Vector3(PI * 0.5, 0, 0)
	var ring := _cylinder(mine, "MineMouthRing", Vector3(7.6, 1.55, -27.5), 1.85, 0.5, rock_light, -1.0, 16)
	ring.rotation = Vector3(PI * 0.5, 0, 0)
	# The dirt path from the yard's north gate up to the mouth.
	_box(mine, "MinePath", Vector3(7.6, 0.03, -25.2), Vector3(2.8, 0.06, 5.4), Color(0.545, 0.463, 0.349))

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

# --------------------------------------------------- the entrance half (R1)

## Which street face, if any, is one of the three fronts the reference shows in
## the entrance half of the main street. Order along the walk is from R1
## 1:28-1:32; the side each sits on is the reading that fits those frames.
func _entrance_front(front_node: Node3D, front: Dictionary) -> bool:
	var face: Vector3 = front["face"]
	var width: float = front["width"]
	if absf(absf(face.x) - APPROACH_FACE) > 0.01:
		return false
	if face.z > 13.8 and face.z < 16.2 and face.x > 0.0:
		_build_brick_front(front_node, width)
		return true
	if face.z > 9.0 and face.z < 11.8:
		if face.x > 0.0:
			_build_arcade_front(front_node, width)
		else:
			_build_shop_front(front_node, width)
		return true
	return false

## The arcade: a raised plinth with steps up to it, two arched openings filled
## with blue diamond-pane glazing, columns between them, and a beam across the
## top. R1 1:28-1:29.
func _build_arcade_front(front_node: Node3D, width: float) -> void:
	var stone := Color(0.878, 0.855, 0.800)
	var plinth_width := width - 0.30
	_box(front_node, "ArcadePlinth", Vector3(0, 0.28, 0.85), Vector3(plinth_width, 0.56, 1.70), stone)
	for i in range(3):
		_box(front_node, "ArcadeStep_%d" % i, Vector3(0, 0.20 - 0.12 * float(i), 1.78 + 0.30 * float(i)),
			Vector3(1.9, 0.14, 0.32), stone)
	for side in [-1.0, 1.0]:
		_build_arcade_bay(front_node, 0.95 * float(side))
		_cylinder(front_node, "ArcadeColumn", Vector3(1.72 * float(side), 1.62, 0.62), 0.15, 2.55, stone)
		_cylinder(front_node, "ArcadeCapital", Vector3(1.72 * float(side), 2.92, 0.62), 0.22, 0.20, stone)
	_box(front_node, "ArcadeBeam", Vector3(0, 3.10, 0.20), Vector3(width - 0.15, 0.26, 0.34), A_CREAM)

## One arched opening: blue glazing filling the whole arch, a stone ring around
## it, and diamond panes across the glass. The arch head is built from thin
## courses whose width follows a semicircle, so the silhouette is a real arch
## rather than a stepped block.
func _build_arcade_bay(front_node: Node3D, bay_x: float) -> void:
	var glaze := Color(0.204, 0.400, 0.612)
	var stone := Color(0.878, 0.855, 0.800)
	var muntin := Color(0.118, 0.176, 0.259)
	var sill_y := 0.84
	var spring_y := 2.16
	var radius := 0.50
	var outer := 0.64
	# Glass below the springline, inside its stone jambs.
	var body_height := spring_y - sill_y
	_box(front_node, "GlazeBody", Vector3(bay_x, (sill_y + spring_y) * 0.5, 0.03), Vector3(radius * 2.0, body_height, 0.06), glaze, 0.15)
	for side in [-1.0, 1.0]:
		_box(front_node, "ArchJamb", Vector3(bay_x + (radius + 0.07) * side, (sill_y + spring_y) * 0.5, 0.06),
			Vector3(0.15, body_height, 0.10), stone)
	# The arch head: courses following the semicircle, with the stone ring beside
	# each course.
	var courses := 10
	for i in range(courses):
		var y0 := spring_y + radius * float(i) / float(courses)
		var y1 := spring_y + radius * float(i + 1) / float(courses)
		var mid_y := (y0 + y1) * 0.5
		var dy := mid_y - spring_y
		var half := sqrt(maxf(0.0, radius * radius - dy * dy))
		var course_h := (y1 - y0) + 0.004
		if half > 0.02:
			_box(front_node, "ArchGlass_%d" % i, Vector3(bay_x, mid_y, 0.03), Vector3(half * 2.0, course_h, 0.06), glaze, 0.15)
		for side in [-1.0, 1.0]:
			var ring := outer - half
			if ring > 0.02:
				_box(front_node, "ArchRing_%d_%d" % [i, int(side)], Vector3(bay_x + (half + ring * 0.5) * side, mid_y, 0.06),
					Vector3(ring, course_h, 0.10), stone)
	_box(front_node, "ArchSill", Vector3(bay_x, sill_y - 0.08, 0.09), Vector3(radius * 2.0 + 0.34, 0.16, 0.22), stone)
	# Diamond panes across the glass.
	for i in range(3):
		var offset := -0.30 + 0.30 * float(i)
		_box(front_node, "MuntinA_%d" % i, Vector3(bay_x + offset, 1.50, 0.055), Vector3(0.045, 0.90, 0.03), muntin).rotation = Vector3(0, 0, 0.785)
		_box(front_node, "MuntinB_%d" % i, Vector3(bay_x + offset, 1.50, 0.055), Vector3(0.045, 0.90, 0.03), muntin).rotation = Vector3(0, 0, -0.785)
	_box(front_node, "MuntinVert", Vector3(bay_x, 1.50, 0.055), Vector3(0.05, 1.20, 0.03), muntin)
	_box(front_node, "MuntinHorz", Vector3(bay_x, 1.50, 0.055), Vector3(0.96, 0.05, 0.03), muntin)

## The red brick front: two rows of small dark windows, a door, brick colour
## over the plaster. R1 1:28-1:29.
func _build_brick_front(front_node: Node3D, width: float) -> void:
	var brick := Color(0.549, 0.278, 0.216)
	_box(front_node, "BrickFace", Vector3(0, 1.95, 0.04), Vector3(width - 0.12, 3.60, 0.08), brick)
	_box(front_node, "BrickDoor", Vector3(0, 1.05, 0.10), Vector3(1.05, 2.10, 0.10), DOOR_DARK)
	for row in range(2):
		var window_y := 2.30 + 0.85 * float(row)
		for i in range(4):
			var offset := -1.35 + 0.90 * float(i)
			_box(front_node, "BrickWindow", Vector3(offset, window_y, 0.10), Vector3(0.34, 0.46, 0.10), DOOR_DARK)
	_box(front_node, "BrickCourse", Vector3(0, 3.86, 0.10), Vector3(width - 0.12, 0.14, 0.14), Color(0.420, 0.205, 0.165))

## The shop front: a board over the door and its goods outside. The board keeps
## the name the reference frame shows. R1 1:31-1:32.
func _build_shop_front(front_node: Node3D, width: float) -> void:
	var door_width := minf(1.35, width * 0.42)
	_box(front_node, "Doorway", Vector3(0, 1.15, 0.06), Vector3(door_width, 2.3, 0.14), DOOR_DARK)
	_box(front_node, "DoorHead", Vector3(0, 2.36, 0.10), Vector3(door_width + 0.3, 0.16, 0.20), WOOD_POST)
	for side in [-1.0, 1.0]:
		_box(front_node, "Window", Vector3(1.35 * side, 2.05, 0.07), Vector3(0.46, 1.45, 0.12), WINDOW_GLAZE, 0.15)
	# The board itself: sized and placed now, so only its text changes later.
	_box(front_node, "ShopBoard", Vector3(0, 2.92, 0.14), Vector3(1.85, 0.48, 0.10), Color(0.878, 0.855, 0.800))
	var shop_text := Label3D.new()
	shop_text.name = "ShopBoardText"
	shop_text.text = "Red Sand"
	shop_text.font_size = 64
	shop_text.pixel_size = 0.0048
	shop_text.outline_size = 10
	shop_text.modulate = Color(0.35, 0.13, 0.10)
	shop_text.position = Vector3(0, 2.92, 0.21)
	front_node.add_child(shop_text)
	var crate := Color(0.365, 0.271, 0.173)
	_box(front_node, "ShopCrateA", Vector3(1.05, 0.32, 1.05), Vector3(0.62, 0.62, 0.62), crate)
	_box(front_node, "ShopCrateB", Vector3(1.45, 0.86, 1.05), Vector3(0.52, 0.52, 0.52), crate)
	_box(front_node, "ShopCrateC", Vector3(0.62, 0.30, 1.30), Vector3(0.56, 0.56, 0.56), crate)
	for i in range(2):
		var sack := MeshInstance3D.new()
		sack.name = "ShopSack_%d" % i
		var mesh := SphereMesh.new()
		mesh.radius = 0.30
		mesh.height = 0.52
		mesh.radial_segments = 8
		mesh.rings = 4
		sack.mesh = mesh
		sack.position = Vector3(-1.05 - 0.62 * float(i), 0.26, 1.15)
		sack.scale = Vector3(1.0, 0.9, 1.15)
		sack.material_override = _material(Color(0.361, 0.435, 0.361), 1.0)
		front_node.add_child(sack)

# ------------------------------------------------ street-level dressing (R1)

## Cacti, crates, sacks, a chain fence and the corrugated awning stand in the
## street itself in the reference, not beside it. R1 1:17-1:36.
func _add_street_level_dressing() -> void:
	var street := Node3D.new()
	street.name = "StreetLevelDressing"
	add_child(street)

	# The banner across the street at the entrance. R1 1:20-1:23.
	for side in [-1.0, 1.0]:
		_box(street, "BannerPost", Vector3(3.35 * side, 1.85, 19.40), Vector3(0.18, 3.7, 0.18), WOOD_POST)
	var banner := _box(street, "Banner", Vector3(0, 3.05, 19.40), Vector3(6.9, 0.95, 0.06), Color(0.925, 0.910, 0.855))
	var banner_text := Label3D.new()
	banner_text.name = "BannerText"
	banner_text.text = "WELCOME TO\nCRASH TOWN"
	banner_text.font_size = 56
	banner_text.pixel_size = 0.0060
	banner_text.outline_size = 8
	banner_text.modulate = Color(0.20, 0.17, 0.15)
	banner_text.position = Vector3(0, 0, 0.06)
	banner.add_child(banner_text)
	# The same words on the other face, so the banner reads from inside the town
	# as well as from the road in.
	var banner_back := Label3D.new()
	banner_back.name = "BannerTextBack"
	banner_back.text = "WELCOME TO\nCRASH TOWN"
	banner_back.font_size = 56
	banner_back.pixel_size = 0.0060
	banner_back.outline_size = 8
	banner_back.modulate = Color(0.20, 0.17, 0.15)
	banner_back.position = Vector3(0, 0, -0.06)
	banner_back.rotation = Vector3(0, PI, 0)
	banner.add_child(banner_back)

	# Cacti planted along the fronts.
	_add_saguaro(street, Vector3(3.05, 0, 13.2), 0.95)
	_add_saguaro(street, Vector3(-3.05, 0, 18.2), 0.85)
	_add_saguaro(street, Vector3(5.55, 0, -3.4), 0.9)
	_add_saguaro(street, Vector3(-5.55, 0, -11.2), 1.0)
	_add_saguaro(street, Vector3(8.20, 0, 4.6), 0.8)

	# Stacked crates at a corner, and the green sacks beside them. R1 1:26.
	var crates := Node3D.new()
	crates.name = "CornerCrates"
	crates.position = Vector3(5.30, 0, 6.60)
	street.add_child(crates)
	var crate := Color(0.365, 0.271, 0.173)
	_box(crates, "CrateA", Vector3(0, 0.34, 0), Vector3(0.68, 0.68, 0.68), crate)
	_box(crates, "CrateB", Vector3(0, 0.94, 0.06), Vector3(0.56, 0.56, 0.56), crate)
	_box(crates, "CrateC", Vector3(0.72, 0.30, 0.10), Vector3(0.60, 0.60, 0.60), crate)
	_box(crates, "CrateD", Vector3(0.74, 0.86, 0.10), Vector3(0.48, 0.48, 0.48), crate)

	# A chain fence on wooden posts along one stretch of the main street.
	var fence := Node3D.new()
	fence.name = "ChainFence"
	street.add_child(fence)
	for i in range(4):
		var z := -8.0 - 2.1 * float(i)
		_box(fence, "Post_%d" % i, Vector3(-5.55, 0.52, z), Vector3(0.14, 1.05, 0.14), WOOD_POST)
		if i < 3:
			_box(fence, "ChainHi_%d" % i, Vector3(-5.55, 0.88, z - 1.05), Vector3(0.05, 0.05, 2.1), Color(0.30, 0.30, 0.32))
			_box(fence, "ChainLo_%d" % i, Vector3(-5.55, 0.52, z - 1.05), Vector3(0.05, 0.05, 2.1), Color(0.30, 0.30, 0.32))

	# The green corrugated awning is built with the cream front it belongs to,
	# over that front's veranda, rather than standing loose in the street.

# ------------------------------------------- the props the original town has

## Three props the original town has that this one did not. They are built with
## Sculta 0.6.0 as low-poly flat-shaded meshes, committed in
## assets/models/crash_town_props/ beside the .sculta source that made them, and
## placed here. Each is traced to a frame in docs/crash_town_placement.md and
## argued in docs/crash_town_props.md; nothing here comes from a general idea of
## what a desert town holds.
const PROP_SIGNBOARD := "res://assets/models/crash_town_props/crash_town_signboard.glb"
const PROP_STONE_BLOCK := "res://assets/models/crash_town_props/crash_town_stone_block.glb"
const PROP_RAIL := "res://assets/models/crash_town_props/crash_town_rail.glb"

## Places one imported prop. The meshes are modelled in metres with their origin
## on the ground and their front on +Z, so a prop needs only a place, a turn and
## a scale. A missing mesh is reported and leaves an empty node behind rather
## than being skipped silently, so the prop test fails on it.
func _prop(parent: Node3D, node_name: String, mesh_path: String, at: Vector3, turn: float = 0.0, scale_factor: float = 1.0) -> Node3D:
	var item := Node3D.new()
	item.name = node_name
	item.position = at
	item.rotation = Vector3(0, turn, 0)
	item.scale = Vector3.ONE * scale_factor
	parent.add_child(item)
	var packed := load(mesh_path) as PackedScene
	if packed == null:
		push_error("Crash Town prop mesh is missing: " + mesh_path)
		return item
	item.add_child(packed.instantiate())
	return item

func _add_reference_props() -> void:
	var props := Node3D.new()
	props.name = "ReferenceProps"
	add_child(props)
	_add_entrance_board(props)
	_add_street_edge_blocks(props)
	_add_corner_rail(props)

## The roadside "CRASH TOWN" board on two posts, at the south entrance.
##
## R1 1:20-1:23 records it beside the WELCOME TO CRASH TOWN banner as a separate
## object - a wooden board on two posts at the roadside, seen from behind first
## and then from the front - so the walk in meets the back of it and the words
## face north into the street. This is a restoration: the board stood here as a
## primitive "WelcomeSign" at (-4.9, 0, 19.4) and was deleted in c83b69b when the
## banner went in, which left the reference's pair as one object. It comes back
## as its own node, not folded into the banner, so the two stay separable.
func _add_entrance_board(parent: Node3D) -> void:
	var board := _prop(parent, "EntranceBoard", PROP_SIGNBOARD, Vector3(-2.05, 0.0, 22.65), PI)
	# The words go on the board's north face, the one the street sees. The board
	# is 2.64 m wide and 0.86 m tall, so 64 pt at this pixel size fills it.
	var words := Label3D.new()
	words.name = "BoardText"
	words.text = "CRASH TOWN"
	words.font_size = 64
	words.pixel_size = 0.0060
	words.outline_size = 10
	words.modulate = Color(0.20, 0.17, 0.15)
	words.position = Vector3(0, 1.55, 0.19)
	board.add_child(words)

## The low stone blocks at the street edge. R1 1:21 records them at the street
## edge near the camera; they flank the entrance where the fronts end and the
## street opens out, turned to lie along the edge, with small differences in
## scale and angle so they do not read as one repeated object.
func _add_street_edge_blocks(parent: Node3D) -> void:
	var blocks := Node3D.new()
	blocks.name = "StreetEdgeBlocks"
	parent.add_child(blocks)
	var spots := [
		{"at": Vector3(-3.20, 0.0, 23.40), "turn": PI * 0.5 + 0.05, "scale": 1.00},
		{"at": Vector3(-4.95, 0.0, 22.35), "turn": PI * 0.5 - 0.04, "scale": 0.94},
		{"at": Vector3(3.15, 0.0, 22.15), "turn": PI * 0.5 + 0.03, "scale": 0.97},
		{"at": Vector3(3.18, 0.0, 23.30), "turn": PI * 0.5 - 0.06, "scale": 1.00},
	]
	for i in range(spots.size()):
		var spec: Dictionary = spots[i]
		_prop(blocks, "StoneBlock_%d" % i, PROP_STONE_BLOCK, spec["at"], spec["turn"], spec["scale"])

## The wooden rail at the corner crate stack. R1 1:26 records "a corner with
## stacked wooden crates and a wooden rail": the crates are the CornerCrates
## stack in _add_street_level_dressing, and this is the rail beside them. The
## frame records the rail without describing its form, so a plain two-post rail
## is the reading rather than a measured shape.
func _add_corner_rail(parent: Node3D) -> void:
	_prop(parent, "CornerRail", PROP_RAIL, Vector3(5.55, 0.0, 5.05), PI * 0.5)
