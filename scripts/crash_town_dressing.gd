extends Node3D
## Procedural, original environmental dressing for the Crash Town greybox.
## All props are simple generated meshes; no external/copyrighted assets are used.

func _ready() -> void:
	_add_terrain_ring()
	_add_building_details()
	_add_street_furniture()
	_add_street_props()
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

## The ground is 400 metres of flat plane, so on its own it meets the sky in a
## straight line and the town reads as a model on a table. Two rings of mesas fix
## the horizon and a scatter of boulders fills the empty middle distance: a near
## ring in the ground's own colour, a far ring paler and warmer because that is
## what air does to distance at dusk, and one landmark tall enough to be the thing
## the eye lands on. Heights and widths vary by more than a factor of two across
## each ring, or the skyline reads as one shape repeated. No fog, so colour does
## the distance alone. Everything sits inside the plane's 200-metre half-width, or
## it would float over the sky, and it is deterministic from one seed so two
## frames can be compared.
func _add_terrain_ring() -> void:
	var ring := Node3D.new()
	ring.name = "TerrainRing"
	add_child(ring)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20110101
	var near_material := _material(Color(0.26, 0.21, 0.18), 1.0, 0.0)
	var far_material := _material(Color(0.41, 0.31, 0.26), 1.0, 0.0)
	for band in [
		{"name": "Near", "radius": 138.0, "count": 9, "height": Vector2(4.0, 26.0), "width": Vector2(13.0, 30.0), "material": near_material},
		{"name": "Far", "radius": 180.0, "count": 16, "height": Vector2(9.0, 36.0), "width": Vector2(20.0, 48.0), "material": far_material},
	]:
		for i in range(int(band["count"])):
			# Uneven spacing as well as uneven size: even spacing is half of what
			# makes a ring of hills read as a repeated shape.
			var angle := TAU * float(i) / float(band["count"]) + rng.randf_range(-0.20, 0.20)
			var distance: float = float(band["radius"]) + rng.randf_range(-28.0, 28.0)
			var height: float = rng.randf_range(band["height"].x, band["height"].y)
			var width: float = rng.randf_range(band["width"].x, band["width"].y)
			_add_mesa(ring, "%sMesa_%d" % [str(band["name"]), i], angle, distance, width, height, band["material"], rng)

	# One landmark, noticeably taller than the ring: a horizon needs a single thing
	# for the eye to land on, or every crest has the same weight and none of them
	# reads as far away.
	_add_mesa(ring, "LandmarkMesa", -1.15, 158.0, 34.0, 44.0, near_material, rng)
	# Two step mesas at intermediate distances, so the far ring shows between the
	# near ones instead of behind a single even row.
	_add_mesa(ring, "StepMesa_A", -1.02, 168.0, 26.0, 22.0, far_material, rng)
	_add_mesa(ring, "StepMesa_B", -2.35, 152.0, 24.0, 17.0, near_material, rng)

	# Boulders across the empty middle distance. A frustum reads as a tent and a
	# plain ellipsoid reads as a lens, so each one is a coarse sphere with a
	# different scale on every axis and a rotation on all three, and they come in
	# clusters of two or three so no single outline has to carry the read alone.
	var rock_material := _material(Color(0.30, 0.26, 0.22), 1.0, 0.0)
	for cluster in range(11):
		var angle := rng.randf_range(0.0, TAU)
		# Close enough to read: at 60 metres a two-metre rock is a speck, and a
		# rock nobody can see is wasted geometry pretending to be dressing.
		var distance := rng.randf_range(20.0, 58.0)
		var centre := Vector3(cos(angle) * distance, 0.0, sin(angle) * distance)
		if abs(centre.x) < 10.0 and centre.z > -25.0 and centre.z < 17.0:
			continue
		for stone in range(rng.randi_range(2, 3)):
			var spot := centre + Vector3(rng.randf_range(-2.2, 2.2), 0.0, rng.randf_range(-2.2, 2.2))
			if abs(spot.x) < 9.0 and spot.z > -24.0 and spot.z < 16.0:
				continue
			var height := rng.randf_range(0.7, 2.4)
			var rock := MeshInstance3D.new()
			rock.name = "Boulder_%d_%d" % [cluster, stone]
			var mesh := SphereMesh.new()
			mesh.radius = 1.0
			mesh.height = 2.0
			# Coarse on purpose: a smooth sphere reads as a lens, a faceted one
			# reads as stone.
			mesh.radial_segments = 5
			mesh.rings = 3
			rock.mesh = mesh
			rock.scale = Vector3(height * rng.randf_range(0.9, 1.7), height, height * rng.randf_range(0.7, 1.5))
			rock.rotation = Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(0.0, TAU), rng.randf_range(-0.5, 0.5))
			# Sunk so it reads as half-buried rather than dropped on the ground.
			rock.position = spot + Vector3(0, height * 0.35, 0)
			rock.material_override = rock_material
			ring.add_child(rock)

func _add_mesa(parent: Node3D, node_name: String, angle: float, distance: float,
		width: float, height: float, material: Material, rng: RandomNumberGenerator) -> MeshInstance3D:
	var mesa := MeshInstance3D.new()
	mesa.name = node_name
	# A frustum with few sides: an angular mesa, not a smooth hill. Some keep
	# their top nearly full width so the skyline is not a row of cones.
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = width
	mesh.top_radius = width * rng.randf_range(0.30, 0.85)
	mesh.height = height
	mesh.radial_segments = 7
	mesh.rings = 1
	mesa.mesh = mesh
	# Sunk so the base never floats: the ring is seen from below its rim.
	mesa.position = Vector3(cos(angle) * distance, height * 0.5 - 2.5, sin(angle) * distance)
	mesa.rotation.y = rng.randf_range(0.0, TAU)
	mesa.material_override = material
	parent.add_child(mesa)
	return mesa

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
	_cylinder(props, "OilDrum", Vector3(12.8, 0.58, -8.2), 0.42, 1.16, Color(0.23, 0.19, 0.15))
	_cylinder(props, "OilDrumRim", Vector3(12.8, 1.12, -8.2), 0.44, 0.08, Color(0.30, 0.29, 0.27))
	_box(props, "SupplyCrate", Vector3(-11.1, 0.55, -3.0), Vector3(1.0, 1.1, 1.0), Color(0.25, 0.19, 0.13))
	_box(props, "CrateBand", Vector3(-11.1, 0.55, -2.47), Vector3(1.04, 0.12, 0.06), Color(0.34, 0.28, 0.18), 0.0)

## The things a place like this leaves outside: junk by the roadside that a
## person walks past, at the height a person sees them. Dressing only - no
## collision, like the barriers and debris that were already here - so none of it
## can trap the player on the road.
func _add_street_props() -> void:
	var props := Node3D.new()
	props.name = "StreetJunk"
	add_child(props)
	var steel := Color(0.22, 0.24, 0.26)
	var rust := Color(0.24, 0.17, 0.12)
	var wood := Color(0.26, 0.19, 0.12)

	# A dumpster against the garage wall, with a lid that sits proud of the body.
	_box(props, "DumpsterBody", Vector3(6.6, 0.55, -12.4), Vector3(1.9, 1.1, 1.15), Color(0.13, 0.18, 0.16), 0.1)
	_box(props, "DumpsterLid", Vector3(6.6, 1.14, -12.4), Vector3(2.0, 0.10, 1.25), Color(0.16, 0.21, 0.19), 0.1)
	_box(props, "DumpsterSkid_A", Vector3(5.85, 0.08, -12.4), Vector3(0.18, 0.16, 1.15), steel, 0.5)
	_box(props, "DumpsterSkid_B", Vector3(7.35, 0.08, -12.4), Vector3(0.18, 0.16, 1.15), steel, 0.5)

	# Two oil drums and a third on its side: one standing reads as a prop, three
	# read as a place where work happens.
	_cylinder(props, "OilDrum_B", Vector3(6.1, 0.58, -9.6), 0.40, 1.16, Color(0.19, 0.21, 0.23))
	_cylinder(props, "OilDrumRim_B", Vector3(6.1, 1.12, -9.6), 0.42, 0.07, Color(0.30, 0.30, 0.30))
	_cylinder(props, "OilDrum_C", Vector3(6.85, 0.58, -10.1), 0.40, 1.16, Color(0.26, 0.27, 0.24))
	_cylinder(props, "OilDrumRim_C", Vector3(6.85, 1.12, -10.1), 0.42, 0.07, Color(0.28, 0.28, 0.28))
	var tipped := _cylinder(props, "OilDrum_Tipped", Vector3(5.75, 0.40, -13.7), 0.40, 1.16, rust)
	tipped.rotation.z = PI * 0.5

	# A crate stack by the shop, offset so it is not a cube on a cube.
	_box(props, "CrateStack_Low", Vector3(-2.75, 0.42, -13.4), Vector3(0.9, 0.84, 0.9), wood, 0.0)
	_box(props, "CrateStack_High", Vector3(-2.62, 1.10, -13.52), Vector3(0.7, 0.52, 0.7), Color(0.32, 0.23, 0.14))
	_box(props, "CrateStack_Band", Vector3(-2.75, 0.62, -12.94), Vector3(0.94, 0.10, 0.05), Color(0.34, 0.28, 0.18), 0.0)

	# Tyres, stacked flat: the cheapest thing in the world to model and the thing
	# a garage yard actually has.
	for i in range(3):
		var tyre := _cylinder(props, "Tyre_%d" % i, Vector3(-2.95, 0.12 + i * 0.24, -10.2), 0.44, 0.22, Color(0.12, 0.12, 0.13))
		tyre.rotation.y = float(i) * 0.7

	# A bench facing the road, and a pallet leaning on the shop wall.
	_box(props, "BenchSeat", Vector3(-3.3, 0.45, -15.6), Vector3(1.7, 0.12, 0.42), wood)
	_box(props, "BenchBack", Vector3(-3.3, 0.78, -15.82), Vector3(1.7, 0.42, 0.10), wood)
	_box(props, "BenchLeg_A", Vector3(-3.95, 0.22, -15.6), Vector3(0.12, 0.44, 0.40), steel, 0.4)
	_box(props, "BenchLeg_B", Vector3(-2.65, 0.22, -15.6), Vector3(0.12, 0.44, 0.40), steel, 0.4)
	var pallet := _box(props, "Pallet", Vector3(-2.55, 0.55, -17.2), Vector3(1.2, 0.12, 0.9), Color(0.30, 0.22, 0.14))
	pallet.rotation.x = -0.28

	# A pole with a crossarm. Vertical, thin, and dark, which is what gives a
	# street silhouette something to break against at dusk.
	_cylinder(props, "UtilityPole", Vector3(7.4, 3.0, -17.0), 0.14, 6.0, Color(0.20, 0.16, 0.12))
	_box(props, "UtilityCrossarm", Vector3(7.4, 5.6, -17.0), Vector3(1.8, 0.10, 0.10), Color(0.20, 0.16, 0.12))
	_box(props, "UtilityCrossarm_B", Vector3(7.4, 5.2, -17.0), Vector3(1.2, 0.08, 0.08), Color(0.20, 0.16, 0.12))

	# Bollards at the corner where the cross street meets the main road.
	for i in range(3):
		_cylinder(props, "Bollard_%d" % i, Vector3(8.6 + i * 1.5, 0.42, -8.6), 0.11, 0.84, Color(0.44, 0.46, 0.47))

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
