extends Node3D
## Procedural, original environmental dressing for the Crash Town greybox.
## All props are simple generated meshes; no external/copyrighted assets are used.
##
## Colours follow the approved direction A palette (docs/art/CHARACTER_DIRECTION_A.md):
## denim #2C4A7C, cream #E8E3D3, red #C8452F, ink #1B1B1F, gold #F2C14E, in
## bright daylight, so the town and the characters read as one project.

## Nothing in the lit band carries an albedo above this. The cel shader's lit
## band takes a 0.91 cream to 255, and a surface that clips has no shade side to
## speak of, so the ceiling is enforced where every material is made rather than
## trusted to each colour constant. tests/palette_ceiling_smoke.gd proves no
## material escapes it.
const LIT_ALBEDO_CEILING := 0.85

const A_DENIM := Color(0.173, 0.290, 0.486)
# Cream sits at 0.82, not 0.91. At 0.91 the lit band on a cream face landed on
# 255, so the door frame and the wall round it read as white paper and there was
# nowhere for the high band to go. Same fix as the glass: give the band room.
const A_CREAM := Color(0.820, 0.800, 0.740)
const A_RED := Color(0.784, 0.271, 0.184)
const A_INK := Color(0.106, 0.106, 0.122)
const A_GOLD := Color(0.949, 0.757, 0.306)

func _ready() -> void:
	_add_building_details()
	_add_street_furniture()
	_add_scattered_debris()
	_add_road_edges()
	_add_landmarks()
	_add_desert_terrain()
	_add_road_continuation()
	_add_window_light()
	_add_road_markings()
	# Ink around the two buildings the player walks between.
	_ink_hull(self, "BuildingA_Ink", Vector3(-8, 2, -7), Vector3(5, 4, 5))
	_ink_hull(self, "BuildingB_Ink", Vector3(9, 2, -10), Vector3(5, 4, 5))

func _clamped(color: Color) -> Color:
	return Color(
		minf(color.r, LIT_ALBEDO_CEILING),
		minf(color.g, LIT_ALBEDO_CEILING),
		minf(color.b, LIT_ALBEDO_CEILING))

func _material(color: Color, roughness: float = 0.9, metallic: float = 0.0, emission: bool = false) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.albedo_color = _clamped(color)
	result.roughness = roughness
	result.metallic = metallic
	if emission:
		result.emission_enabled = true
		result.emission = color
	return result

## A slightly larger copy of a box, drawn with front faces culled, so only its
## rim shows: the ink line around a building. The width is set in screen pixels
## by the shader, not by how much the copy is grown.
func _ink_hull(parent: Node3D, node_name: String, position_3d: Vector3, size_3d: Vector3) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = size_3d
	item.mesh = mesh
	item.position = position_3d
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/ink_outline.gdshader")
	material.set_shader_parameter("width_px", 1.8)
	material.set_shader_parameter("screen_size", Vector2(
		float(ProjectSettings.get_setting("display/window/size/viewport_width", 1280)),
		float(ProjectSettings.get_setting("display/window/size/viewport_height", 720))))
	item.material_override = material
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(item)
	return item

func _box(parent: Node3D, node_name: String, position_3d: Vector3, size_3d: Vector3, color: Color, metallic: float = 0.0) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = size_3d
	item.mesh = mesh
	item.position = position_3d
	item.material_override = _material(color, 0.88, metallic)
	parent.add_child(item)
	return item

func _cylinder(parent: Node3D, node_name: String, position_3d: Vector3, radius: float, height: float, color: Color) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.name = node_name
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	item.mesh = mesh
	item.position = position_3d
	item.material_override = _material(color, 0.82, 0.15)
	parent.add_child(item)
	return item

func _add_building_details() -> void:
	var building_a := Node3D.new()
	building_a.name = "BuildingA_Details"
	building_a.position = Vector3(-8, 0, -7)
	add_child(building_a)
	var concrete := A_CREAM
	var trim := A_DENIM
	var roof_deck := Color(0.300, 0.255, 0.215)
	# Dark enough to read as glass. At 0.62-0.86 the cel lit band took it to
	# white paper, and a window that is the brightest thing on the wall pulls
	# the eye off the sign.
	var glass := Color(0.30, 0.43, 0.51)
	_box(building_a, "FrontAwning", Vector3(0, 1.45, 2.57), Vector3(5.35, 0.18, 0.42), trim)
	_box(building_a, "FrontSignBoard", Vector3(0, 1.92, 2.57), Vector3(2.5, 0.48, 0.12), A_RED)
	_box(building_a, "WindowLeft", Vector3(-1.45, 0.65, 2.56), Vector3(1.0, 1.15, 0.08), glass, 0.2)
	_box(building_a, "WindowRight", Vector3(1.45, 0.65, 2.56), Vector3(1.0, 1.15, 0.08), glass, 0.2)
	# A window mullion, in the same denim as the awning and in front of the glass.
	# In cream it read as a stray white sliver between the panes.
	_box(building_a, "WindowDivider", Vector3(0, 0.65, 2.60), Vector3(0.10, 1.25, 0.08), trim)
	# Frames and sills: the glass was a bare rectangle with nothing holding it.
	for side in [-1.45, 1.45]:
		_box(building_a, "WindowFrame_%s" % str(side), Vector3(side, 0.65, 2.52), Vector3(1.20, 1.35, 0.07), trim)
		_box(building_a, "WindowSill_%s" % str(side), Vector3(side, 0.04, 2.62), Vector3(1.30, 0.10, 0.24), concrete)
	# The awning was a blue band with a red stripe hovering over the windows. It
	# now slopes away from the wall and is carried by two brackets.
	var awning := _box(building_a, "FrontAwning", Vector3(0, 1.45, 2.72), Vector3(5.35, 0.16, 0.62), trim)
	awning.rotation = Vector3(-0.14, 0, 0)
	for side in [-2.45, 2.45]:
		_box(building_a, "AwningBracket_%s" % str(side), Vector3(side, 1.34, 2.62), Vector3(0.10, 0.30, 0.52), trim)
	_box(building_a, "RoofLip", Vector3(0, 2.08, 0), Vector3(5.35, 0.16, 5.35), trim)
	# A roof deck in its own colour. With the roof and the wall both cream they
	# measured 210 and 209 from overhead: the band cannot part two faces of the
	# same albedo, so the roof stops being the same material as the wall.
	_box(building_a, "RoofDeck", Vector3(0, 2.17, 0), Vector3(5.2, 0.06, 5.2), roof_deck)
	# The red board carried no name at all, so the shop was the unlabelled
	# building. "SUPPLY" is a placeholder name: change it if the town's content
	# gives this shop a real one.
	var shop_name := Label3D.new()
	shop_name.name = "ShopSign"
	shop_name.text = "SUPPLY"
	shop_name.font_size = 64
	shop_name.pixel_size = 0.005
	shop_name.outline_size = 12
	shop_name.modulate = A_CREAM
	shop_name.outline_modulate = A_INK
	shop_name.position = Vector3(0, 1.92, 2.66)
	building_a.add_child(shop_name)

	var building_b := Node3D.new()
	building_b.name = "Garage_Details"
	building_b.position = Vector3(9, 0, -10)
	add_child(building_b)
	_box(building_b, "RoofLip", Vector3(0, 2.08, 0), Vector3(5.35, 0.16, 5.35), trim)
	_box(building_b, "RoofDeck", Vector3(0, 2.17, 0), Vector3(5.2, 0.06, 5.2), roof_deck)
	_box(building_b, "SideWindow", Vector3(-2.57, 0.95, -0.7), Vector3(0.08, 0.9, 1.5), glass, 0.2)
	_box(building_b, "SideWindowFrame", Vector3(-2.62, 0.95, -0.7), Vector3(0.10, 1.05, 1.65), trim)
	# The panel lines were sunk inside the door slab, so the door read as a flat
	# blue rectangle. They now stand proud of it, and the door gets jambs, a
	# threshold and a handle.
	for i in range(5):
		_box(building_b, "GaragePanel_%d" % i, Vector3(-1.25 + i * 0.625, 0.95, 2.70), Vector3(0.05, 1.9, 0.04), Color(0.12, 0.17, 0.24), 0.25)
	for row in range(3):
		_box(building_b, "GarageRail_%d" % row, Vector3(0, 0.35 + row * 0.62, 2.70), Vector3(2.5, 0.05, 0.04), Color(0.12, 0.17, 0.24), 0.25)
	for side in [-1.66, 1.66]:
		_box(building_b, "DoorJamb_%s" % str(side), Vector3(side, 1.12, 2.64), Vector3(0.16, 2.3, 0.20), concrete)
	_box(building_b, "DoorThreshold", Vector3(0, 0.05, 2.70), Vector3(3.5, 0.10, 0.44), Color(0.30, 0.29, 0.27))
	_box(building_b, "DoorHandle", Vector3(1.28, 1.05, 2.74), Vector3(0.10, 0.26, 0.10), A_GOLD, 0.4)
	_box(building_b, "GarageHeader", Vector3(0, 2.05, 2.6), Vector3(3.5, 0.18, 0.18), concrete)
	_box(building_b, "ServicePipe", Vector3(2.35, 0.9, 1.9), Vector3(0.12, 1.8, 0.12), Color(0.42, 0.46, 0.48), 0.45)
	# The garage name hung on the bare wall with nothing behind it, so from the
	# street it read as pale letters at the roof edge. It gets a board, in denim
	# with a gold edge, mounted flat on the wall above the door.
	_box(building_b, "SignBoard", Vector3(0, 3.15, 2.56), Vector3(4.0, 0.98, 0.14), trim)
	_box(building_b, "SignEdge", Vector3(0, 2.63, 2.58), Vector3(4.0, 0.06, 0.10), A_GOLD)

func _add_lamp(parent: Node3D, lamp_position: Vector3, suffix: String) -> void:
	var lamp := Node3D.new()
	lamp.name = "StreetLamp_" + suffix
	lamp.position = lamp_position
	parent.add_child(lamp)
	_cylinder(lamp, "Pole", Vector3(0, 2.0, 0), 0.09, 4.0, Color(0.12, 0.16, 0.20))
	_box(lamp, "Arm", Vector3(0.32, 3.85, 0), Vector3(0.8, 0.09, 0.09), Color(0.12, 0.16, 0.20))
	_box(lamp, "LampHousing", Vector3(0.68, 3.72, 0), Vector3(0.42, 0.16, 0.32), Color(0.88, 0.62, 0.25), 0.15)
	var glow := OmniLight3D.new()
	glow.name = "WarmLampGlow"
	glow.position = Vector3(0.68, 3.55, 0)
	glow.light_color = Color(1.0, 0.68, 0.34)
	glow.light_energy = 0.65
	glow.omni_range = 7.0
	lamp.add_child(glow)

func _add_street_furniture() -> void:
	_add_lamp(self, Vector3(-2.2, 0, -12), "West")
	_add_lamp(self, Vector3(5.5, 0, -15), "East")
	_add_lamp(self, Vector3(13.0, 0, -1.0), "Crossroad")
	var props := Node3D.new()
	props.name = "StreetProps"
	add_child(props)
	_box(props, "ConcreteBarrier_A", Vector3(-1.9, 0.42, -18), Vector3(1.8, 0.84, 0.55), Color(0.40, 0.43, 0.44))
	_box(props, "ConcreteBarrier_B", Vector3(6.0, 0.42, -18), Vector3(1.8, 0.84, 0.55), Color(0.40, 0.43, 0.44))
	_box(props, "BarrierStripe_A", Vector3(-1.9, 0.48, -17.70), Vector3(0.34, 0.62, 0.035), A_RED)
	_box(props, "BarrierStripe_B", Vector3(6.0, 0.48, -17.70), Vector3(0.34, 0.62, 0.035), A_RED)
	_cylinder(props, "OilDrum", Vector3(12.8, 0.58, -8.2), 0.42, 1.16, Color(0.43, 0.24, 0.12))
	_cylinder(props, "OilDrumRim", Vector3(12.8, 1.12, -8.2), 0.44, 0.08, Color(0.62, 0.43, 0.22))
	_box(props, "SupplyCrate", Vector3(-11.1, 0.55, -3.0), Vector3(1.0, 1.1, 1.0), Color(0.34, 0.25, 0.15))
	_box(props, "CrateBand", Vector3(-11.1, 0.55, -2.47), Vector3(1.04, 0.12, 0.06), Color(0.56, 0.43, 0.24), 0.1)

func _add_scattered_debris() -> void:
	var debris := Node3D.new()
	debris.name = "RoadsideDebris"
	add_child(debris)
	_box(debris, "BrokenConcrete_01", Vector3(-13.0, 0.16, -13.5), Vector3(1.2, 0.32, 0.7), Color(0.35, 0.37, 0.39))
	_box(debris, "BrokenConcrete_02", Vector3(-12.2, 0.12, -14.0), Vector3(0.65, 0.24, 0.5), Color(0.43, 0.42, 0.39))
	_box(debris, "ScrapMetal", Vector3(13.1, 0.12, -13.8), Vector3(1.3, 0.16, 0.42), Color(0.18, 0.25, 0.28), 0.55)
	_box(debris, "Timber", Vector3(-13.2, 0.12, -1.4), Vector3(1.4, 0.18, 0.24), Color(0.30, 0.20, 0.12))

func _add_road_edges() -> void:
	var curbs := Node3D.new()
	curbs.name = "RoadCurbs"
	add_child(curbs)
	var curb_color := Color(0.55, 0.52, 0.45)
	for z in range(-23, 15, 4):
		_box(curbs, "WestCurb_%d" % z, Vector3(-1.25, 0.10, float(z)), Vector3(0.22, 0.2, 3.8), curb_color)
		_box(curbs, "EastCurb_%d" % z, Vector3(5.25, 0.10, float(z)), Vector3(0.22, 0.2, 3.8), curb_color)
	for x in range(7, 20, 4):
		_box(curbs, "CrossCurb_%d" % x, Vector3(float(x), 0.10, -8.25), Vector3(3.8, 0.2, 0.22), curb_color)

func _add_landmarks() -> void:
	var landmarks := Node3D.new()
	landmarks.name = "Landmarks"
	add_child(landmarks)

	# Water tower: the tallest silhouette on the west side, readable from the road.
	var tower := Node3D.new()
	tower.name = "WaterTower"
	# Kept clear of Building A: standing directly behind it hid the legs and left
	# the tank looking like it floated above the roof.
	tower.position = Vector3(-19.5, 0, -13.5)
	landmarks.add_child(tower)
	var steel := Color(0.26, 0.29, 0.32)
	for i in range(4):
		var offset := Vector3(-1.1 if i < 2 else 1.1, 0, -1.1 if i % 2 == 0 else 1.1)
		_box(tower, "Leg_%d" % i, offset + Vector3(0, 3.1, 0), Vector3(0.16, 6.2, 0.16), steel, 0.35)
	_box(tower, "BraceLow", Vector3(0, 2.0, 0), Vector3(2.5, 0.12, 0.12), steel, 0.35)
	_box(tower, "BraceHigh", Vector3(0, 4.6, 0), Vector3(2.5, 0.12, 0.12), steel, 0.35)
	_box(tower, "BraceCrossX", Vector3(0, 3.3, 0), Vector3(2.6, 0.1, 0.1), steel, 0.35)
	_box(tower, "BraceCrossZ", Vector3(0, 3.3, 0), Vector3(0.1, 0.1, 2.6), steel, 0.35)
	# A base pad so the legs meet the ground instead of ending in the sand.
	_box(tower, "Pad", Vector3(0, 0.06, 0), Vector3(3.4, 0.12, 3.4), Color(0.42, 0.40, 0.36))
	# Tank skirt: the collar where the tank meets the legs.
	_cylinder(tower, "Skirt", Vector3(0, 5.95, 0), 2.12, 0.35, Color(0.28, 0.27, 0.25))
	_cylinder(tower, "Tank", Vector3(0, 7.1, 0), 2.05, 2.6, Color(0.33, 0.30, 0.27))
	_cylinder(tower, "TankCap", Vector3(0, 8.55, 0), 1.05, 0.5, Color(0.22, 0.24, 0.26))

	# Town gate: a readable landmark at the north end of the road.
	var gate := Node3D.new()
	gate.name = "TownGate"
	gate.position = Vector3(2, 0, -21.5)
	landmarks.add_child(gate)
	var rust := Color(0.32, 0.20, 0.14)
	_box(gate, "PostWest", Vector3(-3.1, 2.6, 0), Vector3(0.24, 5.2, 0.24), rust, 0.3)
	_box(gate, "PostEast", Vector3(3.1, 2.6, 0), Vector3(0.24, 5.2, 0.24), rust, 0.3)
	_box(gate, "Beam", Vector3(0, 5.1, 0), Vector3(6.6, 0.34, 0.3), rust, 0.3)
	var sign_text := Label3D.new()
	sign_text.name = "GateSign"
	sign_text.text = "CRASH TOWN"
	sign_text.font_size = 96
	sign_text.pixel_size = 0.0055
	sign_text.outline_size = 18
	sign_text.modulate = Color(0.95, 0.78, 0.42)
	sign_text.outline_modulate = Color(0.06, 0.05, 0.05)
	sign_text.pixel_size = 0.008
	sign_text.position = Vector3(0, 4.35, 0.22)
	gate.add_child(sign_text)
	# A dark board behind the letters. Against pale sky and pale sand the gold
	# text had nothing to sit on and only read from underneath the arch.
	_box(gate, "SignBoard", Vector3(0, 4.35, 0.08), Vector3(5.6, 1.15, 0.10), Color(0.14, 0.12, 0.11))
	_box(gate, "SignFrameTop", Vector3(0, 4.97, 0.06), Vector3(5.8, 0.10, 0.14), rust, 0.3)
	_box(gate, "SignFrameBottom", Vector3(0, 3.73, 0.06), Vector3(5.8, 0.10, 0.14), rust, 0.3)

	# Distant silhouettes: depth behind the fog without inventing walkable space.
	var skyline := Node3D.new()
	skyline.name = "DistantSkyline"
	landmarks.add_child(skyline)
	# Three silhouette tones, cycled: two blocks side by side used to be the same
	# flat grey, and with hard cel bands that reads as one building duplicated
	# rather than as a town. They stay close in value so the skyline still sits
	# behind the street, but no two neighbours land on the same number.
	var silhouette := Color(0.30, 0.31, 0.35)
	var silhouette_tones := [
		silhouette,
		A_DENIM.lerp(silhouette, 0.55),
		Color(0.37, 0.32, 0.27),
	]
	var blocks := [
		Vector3(-26, 5.5, -34), Vector3(-17, 8.0, -38), Vector3(-6, 6.5, -35),
		Vector3(6, 9.0, -39), Vector3(17, 6.0, -34), Vector3(27, 7.5, -37),
		Vector3(-31, 6.0, -18), Vector3(31, 6.5, -20),
	]
	for i in range(blocks.size()):
		var block: Vector3 = blocks[i]
		# Sink each block well below the ground plane. A base sitting exactly at
		# y = 0, with no contact shadow at that distance, reads as floating.
		_box(skyline, "Block_%d" % i, Vector3(block.x, block.y * 0.5 - 4.0, block.z),
			Vector3(6.5, block.y + 8.0, 6.5), silhouette_tones[i % silhouette_tones.size()])
		_box(skyline, "BlockBase_%d" % i, Vector3(block.x, 0.06, block.z),
			Vector3(7.4, 0.12, 7.4), Color(0.26, 0.24, 0.21))

func _add_window_light() -> void:
	var lights := Node3D.new()
	lights.name = "WindowLights"
	add_child(lights)
	var warm := Color(1.0, 0.76, 0.44)
	var windows := [
		Vector3(-8.0 + 1.45, 1.35, -7.0 + 2.45),
		Vector3(-8.0 - 1.45, 1.35, -7.0 + 2.45),
		# Outside the garage's side window, not on its front wall. This one used
		# to sit five centimetres inside the front wall carrying the side
		# window's light, and an omni light without shadows shines through the
		# wall, so it put a white core on the front elevation instead of a pool
		# round the window it belongs to.
		Vector3(9.0 - 2.62, 2.95, -10.0 - 0.7),
	]
	for i in range(windows.size()):
		var glow := OmniLight3D.new()
		glow.name = "WindowGlow_%d" % i
		glow.position = windows[i]
		glow.light_color = warm
		# A pool on the frame, not a blob on the wall. It was 0.9 energy at 5.5 m
		# range sitting a hand's width inside the glass, which lit the reveal and
		# the sill to white.
		glow.light_energy = 0.35
		glow.omni_range = 2.6
		glow.omni_attenuation = 1.8
		lights.add_child(glow)

func _add_road_continuation() -> void:
	# The road used to stop at the world boundary, so the street ended in
	# nothing. Continue it well past the bounds and let the haze close it.
	var road := Node3D.new()
	road.name = "RoadContinuation"
	add_child(road)
	var asphalt := Color(0.153, 0.161, 0.196)
	_box(road, "NorthStretch", Vector3(2, 0.025, -58.0), Vector3(6, 0.05, 72), asphalt)
	_box(road, "SouthStretch", Vector3(2, 0.025, 44.0), Vector3(6, 0.05, 56), asphalt)
	_box(road, "NorthCenterLine", Vector3(2, 0.056, -58.0), Vector3(0.12, 0.012, 72), A_GOLD)
	_box(road, "SouthCenterLine", Vector3(2, 0.056, 44.0), Vector3(0.12, 0.012, 56), A_GOLD)

func _add_road_markings() -> void:
	var markings := Node3D.new()
	markings.name = "RoadMarkings"
	add_child(markings)
	var paint := Color(0.88, 0.80, 0.52)
	# Dashed edge line guiding the eye from the town gate toward the garage turn.
	# Nothing is painted inside the crossing: the road is 6 m wide in x and the
	# cross street 6 m deep in z, so the box z in [-8, -2] is the junction.
	for i in range(7):
		var dash_z := -19.0 + i * 3.4
		if dash_z > -9.0 and dash_z < -1.0:
			continue
		_box(markings, "EdgeDash_%d" % i, Vector3(-0.75, 0.058, dash_z), Vector3(0.14, 0.014, 1.7), paint)
	# Stop bars across each approach. Without them the gap in the centre line
	# reads as a line that ran out rather than as a junction.
	var stop := Color(0.90, 0.90, 0.86)
	_box(markings, "StopBarSouth", Vector3(0.5, 0.058, -1.5), Vector3(3.0, 0.014, 0.42), stop)
	_box(markings, "StopBarNorth", Vector3(3.5, 0.058, -8.5), Vector3(3.0, 0.014, 0.42), stop)
	_box(markings, "StopBarEast", Vector3(5.6, 0.058, -6.5), Vector3(0.42, 0.014, 3.0), stop)
	# A painted turn arrow on the cross street, pointing east at the garage door.
	# It used to sit in the junction rotated -0.72 rad, which aimed it at a wall.
	var arrow := Node3D.new()
	arrow.name = "TurnArrow"
	arrow.position = Vector3(7.4, 0.058, -3.5)
	arrow.rotation = Vector3(0, PI / 2.0, 0)
	markings.add_child(arrow)
	_box(arrow, "Shaft", Vector3(0, 0, 0), Vector3(0.32, 0.014, 3.4), paint)
	_box(arrow, "HeadLeft", Vector3(-0.42, 0, 1.86), Vector3(0.3, 0.014, 0.95), paint).rotation = Vector3(0, 0.6, 0)
	_box(arrow, "HeadRight", Vector3(0.42, 0, 1.86), Vector3(0.3, 0.014, 0.95), paint).rotation = Vector3(0, -0.6, 0)

func _add_desert_terrain() -> void:
	# Crash Town is a western mining town in barren country. A single flat
	# plane to the horizon made it read as dropped into a void, so the ground
	# gets a silhouette: dunes near, ridges and mesas behind them, ranges
	# layered into the haze. Everything here is low-poly and static - a few
	# dozen meshes with low segment counts - so the Compatibility renderer
	# still holds its frame rate on integrated graphics.
	var terrain := Node3D.new()
	terrain.name = "DesertTerrain"
	add_child(terrain)

	var sand := Color(0.478, 0.435, 0.361)
	var sand_light := Color(0.545, 0.494, 0.404)
	var rock := Color(0.361, 0.318, 0.278)
	var rock_dark := Color(0.290, 0.251, 0.216)
	var far_haze := Color(0.478, 0.447, 0.396)

	# Dunes: flattened spheres. The road corridor stays clear.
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

	# Rock ridges: long, low, rotated boxes that break the horizon line.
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

	# Mesas: flat-topped, wide, and far enough back to sit in the haze.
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

	# Far ranges: a broken ring of wide, low boxes layered into the fog.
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

	# Near field: rocks, dry brush and a wreck, so the ground the player walks
	# on is not empty.
	var near := [
		Vector3(-9.5, 0, 2.0), Vector3(-13.0, 0, -6.0), Vector3(11.5, 0, 3.0),
		Vector3(14.0, 0, -12.0), Vector3(-6.0, 0, 9.0), Vector3(8.5, 0, 10.0),
		Vector3(-16.5, 0, -16.0), Vector3(16.5, 0, -18.0), Vector3(-3.5, 0, -14.0),
		Vector3(6.5, 0, -20.0), Vector3(-18.0, 0, 6.0), Vector3(18.5, 0, 14.0),
	]
	for i in range(near.size()):
		var p: Vector3 = near[i]
		var rock_mesh := SphereMesh.new()
		rock_mesh.radius = 1.0
		rock_mesh.height = 1.6
		rock_mesh.radial_segments = 14
		rock_mesh.rings = 8
		var stone := MeshInstance3D.new()
		stone.name = "FieldRock_%d" % i
		stone.mesh = rock_mesh
		stone.scale = Vector3(0.55 + float(i % 3) * 0.25, 0.45 + float(i % 2) * 0.15, 0.5 + float(i % 4) * 0.2)
		stone.position = Vector3(p.x, 0.12, p.z)
		stone.rotation = Vector3(0, float(i) * 0.7, 0)
		stone.material_override = _material(rock if i % 2 == 0 else rock_dark, 1.0)
		terrain.add_child(stone)

	# Dry brush: a couple of thin cones, cheap and readable at a distance.
	for i in range(8):
		var brush_position := Vector3(-20.0 + float(i) * 5.6, 0.17, 6.0 - float(i % 3) * 5.0)
		# Never on the asphalt: a lone cone on the road reads as a traffic cone.
		# The skip comes before the node is built: building it first and then
		# skipping left an orphan MeshInstance3D and its mesh behind on every town
		# load, which is what the exit-time leak report was pointing at.
		if (brush_position.x > -2.2 and brush_position.x < 6.2) or (brush_position.z > -9.4 and brush_position.z < -7.2):
			continue
		var brush := MeshInstance3D.new()
		brush.name = "DryBrush_%d" % i
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.14
		mesh.bottom_radius = 0.34
		mesh.height = 0.34
		mesh.radial_segments = 7
		brush.mesh = mesh
		brush.position = brush_position
		brush.material_override = _material(Color(0.371, 0.353, 0.235), 1.0)
		terrain.add_child(brush)

	# A wrecked car body: the one man-made silhouette in the near field.
	var wreck := Node3D.new()
	wreck.name = "WreckedCar"
	wreck.position = Vector3(-11.5, 0, 8.5)
	wreck.rotation = Vector3(0, 0.5, 0)
	terrain.add_child(wreck)
	_box(wreck, "Body", Vector3(0, 0.55, 0), Vector3(3.6, 0.7, 1.7), Color(0.325, 0.290, 0.255), 0.3)
	_box(wreck, "Cabin", Vector3(-0.2, 1.05, 0), Vector3(1.7, 0.6, 1.5), Color(0.290, 0.259, 0.231), 0.3)
	_box(wreck, "WheelFront", Vector3(1.15, 0.28, 0.85), Vector3(0.6, 0.55, 0.2), Color(0.157, 0.149, 0.141))
	_box(wreck, "WheelRear", Vector3(-1.15, 0.28, 0.85), Vector3(0.6, 0.55, 0.2), Color(0.157, 0.149, 0.141))
