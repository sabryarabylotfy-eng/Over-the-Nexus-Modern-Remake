extends Node3D
## Procedural, original environmental dressing for the Crash Town greybox.
## All props are simple generated meshes; no external/copyrighted assets are used.

func _ready() -> void:
	_add_building_details()
	_add_street_furniture()
	_add_scattered_debris()
	_add_road_edges()

func _material(color: Color, roughness: float = 0.9, metallic: float = 0.0, emission: bool = false) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.albedo_color = color
	result.roughness = roughness
	result.metallic = metallic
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
	var concrete := Color(0.28, 0.34, 0.40)
	var trim := Color(0.10, 0.14, 0.20)
	var glass := Color(0.10, 0.34, 0.43)
	_box(building_a, "FrontAwning", Vector3(0, 1.45, 2.57), Vector3(5.35, 0.18, 0.42), trim)
	_box(building_a, "FrontSignBoard", Vector3(0, 1.92, 2.57), Vector3(2.5, 0.48, 0.12), Color(0.12, 0.18, 0.22))
	_box(building_a, "WindowLeft", Vector3(-1.45, 0.65, 2.56), Vector3(1.0, 1.15, 0.08), glass, 0.2)
	_box(building_a, "WindowRight", Vector3(1.45, 0.65, 2.56), Vector3(1.0, 1.15, 0.08), glass, 0.2)
	_box(building_a, "WindowDivider", Vector3(0, 0.65, 2.48), Vector3(0.12, 1.25, 0.12), concrete)
	_box(building_a, "RoofLip", Vector3(0, 2.08, 0), Vector3(5.35, 0.16, 5.35), trim)

	var building_b := Node3D.new()
	building_b.name = "Garage_Details"
	building_b.position = Vector3(9, 0, -10)
	add_child(building_b)
	_box(building_b, "RoofLip", Vector3(0, 2.08, 0), Vector3(5.35, 0.16, 5.35), trim)
	_box(building_b, "SideWindow", Vector3(-2.57, 0.95, -0.7), Vector3(0.08, 0.9, 1.5), glass, 0.2)
	_box(building_b, "SideWindowFrame", Vector3(-2.62, 0.95, -0.7), Vector3(0.10, 1.05, 1.65), trim)
	for i in range(5):
		_box(building_b, "GaragePanel_%d" % i, Vector3(-1.25 + i * 0.625, 0.95, 2.58), Vector3(0.035, 1.9, 0.035), Color(0.16, 0.22, 0.28), 0.25)
	_box(building_b, "GarageHeader", Vector3(0, 2.05, 2.6), Vector3(3.5, 0.18, 0.18), concrete)
	_box(building_b, "ServicePipe", Vector3(2.35, 0.9, 1.9), Vector3(0.12, 1.8, 0.12), Color(0.42, 0.46, 0.48), 0.45)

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
	# Dusk, so the lamps have a reason to be on: a real pool of light under the
	# head, not a glowing box that lights nothing.
	glow.light_energy = 6.0
	glow.omni_range = 7.5
	lamp.add_child(glow)
	# A second, wider and weaker light under the same head: the tight one gives
	# the pool an edge you can point at, this one gives it falloff, so the lamp
	# lights a stretch of street instead of a dot.
	var spill := OmniLight3D.new()
	spill.name = "WarmLampSpill"
	spill.position = Vector3(0.68, 3.4, 0)
	spill.light_color = Color(1.0, 0.7, 0.38)
	spill.light_energy = 1.1
	spill.omni_range = 16.0
	lamp.add_child(spill)

func _add_street_furniture() -> void:
	_add_lamp(self, Vector3(-0.6, 0, -12), "West")
	_add_lamp(self, Vector3(5.5, 0, -15), "East")
	_add_lamp(self, Vector3(13.0, 0, -1.0), "Crossroad")
	var props := Node3D.new()
	props.name = "StreetProps"
	add_child(props)
	_box(props, "ConcreteBarrier_A", Vector3(-1.9, 0.42, -18), Vector3(1.8, 0.84, 0.55), Color(0.40, 0.43, 0.44))
	_box(props, "ConcreteBarrier_B", Vector3(6.0, 0.42, -18), Vector3(1.8, 0.84, 0.55), Color(0.40, 0.43, 0.44))
	_box(props, "BarrierStripe_A", Vector3(-1.9, 0.48, -17.70), Vector3(0.34, 0.62, 0.035), Color(0.86, 0.48, 0.16))
	_box(props, "BarrierStripe_B", Vector3(6.0, 0.48, -17.70), Vector3(0.34, 0.62, 0.035), Color(0.86, 0.48, 0.16))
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
	var curb_color := Color(0.34, 0.37, 0.40)
	for z in range(-23, 15, 4):
		_box(curbs, "WestCurb_%d" % z, Vector3(-1.25, 0.10, float(z)), Vector3(0.22, 0.2, 3.8), curb_color)
		_box(curbs, "EastCurb_%d" % z, Vector3(5.25, 0.10, float(z)), Vector3(0.22, 0.2, 3.8), curb_color)
	for x in range(7, 20, 4):
		_box(curbs, "CrossCurb_%d" % x, Vector3(float(x), 0.10, -8.25), Vector3(3.8, 0.2, 0.22), curb_color)
