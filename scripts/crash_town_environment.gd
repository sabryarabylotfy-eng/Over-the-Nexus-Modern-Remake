extends Node3D
## Crash Town's atmosphere: the ground's sand material and the dust in the air.
##
## The lighting, sky and sun live in scenes/world/crash_town_prototype.tscn as
## scene data, because a designer should be able to see them without running the
## scene. This script owns the two things that are not scene data: the sand
## shader, which is evaluated in world space so it cannot tile, and the dust,
## which is two cheap CPU particle systems.
##
## Why CPUParticles3D and not GPUParticles3D: this project renders with the
## Compatibility renderer (project.godot), where GPU particles are not a safe
## assumption. At 580 particles the CPU cost is a few hundred microseconds of a
## frame, and both systems are one draw call each.
##
## Nothing here changes a building, the entrance board, the cabin or the canyon:
## this pass dresses the ground under them and the air in front of them.

const SAND_SHADER := preload("res://assets/shaders/crash_town_sand.gdshader")
const DUST_SHADER := preload("res://assets/shaders/crash_town_dust.gdshader")

## The wind the sand's ripples and the dust both drift with, in world metres per
## second. The sand shader uses the same direction for its ripple crests.
const WIND := Vector3(0.32, -0.03, 0.22)

## Motes in the air: small, additive, brighter when the camera faces the sun.
const AIR_DUST_AMOUNT := 560
const AIR_DUST_EXTENTS := Vector3(30.0, 1.7, 30.0)
const AIR_DUST_HEIGHT := 2.1

## The low haze that drifts over the ground and gives the street depth.
const GROUND_DUST_AMOUNT := 160
const GROUND_DUST_EXTENTS := Vector3(26.0, 0.35, 26.0)
const GROUND_DUST_HEIGHT := 0.45

func _ready() -> void:
	_apply_sand()
	_add_air_dust()
	_add_ground_dust()

# ----------------------------------------------------------------------- sand

func _apply_sand() -> void:
	var ground := get_parent().get_node_or_null("Ground/Mesh") as MeshInstance3D
	if ground != null:
		var sand := ShaderMaterial.new()
		sand.shader = SAND_SHADER
		ground.material_override = sand
	# The far plane shares the material so the near plane's edge cannot be seen
	# against it: past the shader's far_fade_end both are exactly color_far.
	var distant := get_parent().get_node_or_null("DistantGround") as MeshInstance3D
	if distant != null:
		var far_sand := ShaderMaterial.new()
		far_sand.shader = SAND_SHADER
		distant.material_override = far_sand

# ----------------------------------------------------------------------- dust

func _add_air_dust() -> void:
	var dust := CPUParticles3D.new()
	dust.name = "AirDust"
	dust.amount = AIR_DUST_AMOUNT
	dust.lifetime = 11.0
	dust.preprocess = 8.0
	dust.randomness = 0.75
	dust.local_coords = false
	dust.position = Vector3(0.0, AIR_DUST_HEIGHT, 0.0)
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = AIR_DUST_EXTENTS
	dust.direction = Vector3(0.9, 0.08, 0.6)
	dust.spread = 180.0
	dust.initial_velocity_min = 0.10
	dust.initial_velocity_max = 0.42
	dust.gravity = WIND
	dust.damping_min = 0.02
	dust.damping_max = 0.08
	dust.angle_min = 0.0
	dust.angle_max = 360.0
	dust.scale_amount_min = 0.030
	dust.scale_amount_max = 0.105
	dust.mesh = _mote_quad()
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dust.material_override = _dust_material(
		Color(1.0, 0.735, 0.475, 1.0), 0.30, AIR_DUST_HEIGHT, AIR_DUST_EXTENTS, 0.55)
	add_child(dust)

func _add_ground_dust() -> void:
	var haze := CPUParticles3D.new()
	haze.name = "GroundDust"
	haze.amount = GROUND_DUST_AMOUNT
	haze.lifetime = 15.0
	haze.preprocess = 9.0
	haze.randomness = 0.7
	haze.local_coords = false
	haze.position = Vector3(0.0, GROUND_DUST_HEIGHT, 0.0)
	haze.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	haze.emission_box_extents = GROUND_DUST_EXTENTS
	haze.direction = Vector3(0.9, 0.02, 0.6)
	haze.spread = 25.0
	haze.initial_velocity_min = 0.06
	haze.initial_velocity_max = 0.30
	haze.gravity = WIND * 0.6
	haze.angle_min = 0.0
	haze.angle_max = 360.0
	haze.scale_amount_min = 0.45
	haze.scale_amount_max = 1.10
	haze.mesh = _mote_quad()
	haze.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	haze.material_override = _dust_material(
		Color(0.92, 0.76, 0.58, 1.0), 0.085, GROUND_DUST_HEIGHT, GROUND_DUST_EXTENTS, 0.25, 5.0)
	add_child(haze)

## One metre quad; each particle's own scale is what sizes it.
func _mote_quad() -> QuadMesh:
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	return quad

## The one material both dust layers use. The emission volume is passed in so the
## shader can fade a mote out before it is recycled at the boundary.
func _dust_material(color: Color, alpha_scale: float, height: float, extents: Vector3, sun_boost: float, near_fade: float = 2.2) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = DUST_SHADER
	material.set_shader_parameter("dust_color", color)
	material.set_shader_parameter("alpha_scale", alpha_scale)
	material.set_shader_parameter("box_center", Vector3(0.0, height, 0.0))
	material.set_shader_parameter("box_extents", extents)
	material.set_shader_parameter("sun_travel_dir", _sun_travel_direction())
	material.set_shader_parameter("sun_boost", sun_boost)
	material.set_shader_parameter("near_fade", near_fade)
	return material

## The direction the sunlight travels, read off the scene's own sun so the dust
## glow follows the light instead of a second hard-coded angle.
func _sun_travel_direction() -> Vector3:
	var sun := get_parent().get_node_or_null("DirectionalLight3D") as DirectionalLight3D
	if sun == null:
		return Vector3(0.0, -0.33, 0.0)
	return (-sun.global_transform.basis.z).normalized()
