extends Node3D
## Direction A stand-in character: "Denim Duelist".
##
## Approved art direction (owner, 2026-12-28): saturated colour, clean shapes,
## hard ink outlines, three to four flat colours per character, bright daylight.
## See docs/art/CHARACTER_DIRECTION_A.md.
##
## These are styled stand-ins, not final character art. They hold the
## silhouette, the palette and the outline treatment so the world and the
## people read as one project while real models are still ahead.
##
## Outline: an inverted hull - a slightly scaled copy of each part, drawn with
## front faces culled and unshaded ink. It works in the Compatibility renderer,
## where screen-space outline passes are not available.

const PALETTE_DENIM := Color(0.173, 0.290, 0.486)   # #2C4A7C
const PALETTE_CREAM := Color(0.820, 0.800, 0.740)   # #E8E3D3 at the lit-band ceiling
const PALETTE_RED := Color(0.784, 0.271, 0.184)     # #C8452F
const PALETTE_INK := Color(0.106, 0.106, 0.122)     # #1B1B1F
const PALETTE_GOLD := Color(0.949, 0.757, 0.306)    # #F2C14E

@export var clothing_color: Color = PALETTE_DENIM
@export var pants_color: Color = PALETTE_INK
@export var skin_color: Color = Color(0.914, 0.745, 0.627)
@export var hair_color: Color = PALETTE_INK
@export var accent_color: Color = PALETTE_RED
@export var trim_color: Color = PALETTE_CREAM
@export var outline_width: float = 0.055

func _ready() -> void:
	_build_character()
	_build_contact_shadow()

## A soft patch of dark under his feet. The sun's own shadow is there, but on
## dark asphalt it is too weak to plant him, and a character with nothing under
## him reads as pasted onto the road. This is a real, unshaded patch of shade,
## not a replacement for the cast shadow.
func _build_contact_shadow() -> void:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0, 0, 0, 0.55))
	gradient.set_color(1, Color(0, 0, 0, 0.0))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(0.5, 0.0)
	texture.width = 128
	texture.height = 128
	var material := StandardMaterial3D.new()
	material.albedo_texture = texture
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var quad := QuadMesh.new()
	quad.size = Vector2(1.25, 1.55)
	var patch := MeshInstance3D.new()
	patch.name = "ContactShadow"
	patch.mesh = quad
	patch.material_override = material
	patch.rotation = Vector3(-PI / 2.0, 0, 0)
	patch.position = Vector3(0, 0.02, 0)
	patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(patch)

## The lit-band ceiling from the town palette: above 0.85 the cel band clips and
## the face reads as paper instead of as a lit surface.
const LIT_ALBEDO_CEILING := 0.85

func _flat(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(
		minf(color.r, LIT_ALBEDO_CEILING),
		minf(color.g, LIT_ALBEDO_CEILING),
		minf(color.b, LIT_ALBEDO_CEILING))
	material.roughness = 1.0
	material.metallic = 0.0
	material.metallic_specular = 0.0
	return material

const INK := preload("res://shaders/ink_outline.gdshader")

## The ink line is drawn in screen space at a fixed pixel width, so it does not
## thicken as he walks towards the camera or vanish when he is across the street.
func _outline_material() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = INK
	material.set_shader_parameter("ink", PALETTE_INK)
	material.set_shader_parameter("width_px", 1.8)
	material.set_shader_parameter("screen_size", Vector2(
		float(ProjectSettings.get_setting("display/window/size/viewport_width", 1280)),
		float(ProjectSettings.get_setting("display/window/size/viewport_height", 720))))
	return material

func _part(node_name: String, mesh: Mesh, position_3d: Vector3, color: Color,
		rotation_3d: Vector3 = Vector3.ZERO, scale_3d: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = node_name
	part.mesh = mesh
	part.position = position_3d
	part.rotation = rotation_3d
	part.scale = scale_3d
	part.material_override = _flat(color)
	add_child(part)

	# Inverted hull: same mesh, pushed out along its normals by scaling, drawn
	# with front faces culled so only the silhouette rim remains.
	var hull := MeshInstance3D.new()
	hull.name = node_name + "Outline"
	hull.mesh = mesh
	hull.position = position_3d
	hull.rotation = rotation_3d
	# Barely grown on purpose: the line's width comes from the screen-space
	# offset in the shader, not from inflating the mesh. Inflating it too adds a
	# world-space band that thickens as he walks towards the camera.
	var grow := 1.0
	hull.scale = Vector3(scale_3d.x * grow, scale_3d.y * grow, scale_3d.z * grow)
	hull.material_override = _outline_material()
	hull.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(hull)
	return part

func _capsule_mesh(radius: float, height: float) -> CapsuleMesh:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh.radial_segments = 16
	mesh.rings = 6
	return mesh

func _sphere_mesh(radius: float) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 20
	mesh.rings = 10
	return mesh

func _box_mesh(size_3d: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size_3d
	return mesh

func _build_character() -> void:
	# Legs first, then torso, then head: draw order reads as a silhouette.
	_part("LeftLeg", _capsule_mesh(0.125, 0.76), Vector3(-0.155, 0.42, 0), pants_color)
	_part("RightLeg", _capsule_mesh(0.125, 0.76), Vector3(0.155, 0.42, 0), pants_color)
	_part("LeftBoot", _box_mesh(Vector3(0.24, 0.14, 0.36)), Vector3(-0.155, 0.07, -0.05), PALETTE_INK)
	_part("RightBoot", _box_mesh(Vector3(0.24, 0.14, 0.36)), Vector3(0.155, 0.07, -0.05), PALETTE_INK)

	# Jacket body, with a cream shirt panel and a red collar - direction A's
	# three flat colours plus ink for the outline.
	_part("JacketTorso", _capsule_mesh(0.285, 0.92), Vector3(0, 1.01, 0), clothing_color)
	_part("ShirtPanel", _box_mesh(Vector3(0.20, 0.52, 0.06)), Vector3(0, 1.10, -0.255), trim_color)
	_part("CollarLeft", _box_mesh(Vector3(0.13, 0.16, 0.10)), Vector3(-0.14, 1.40, -0.20), accent_color, Vector3(0, 0, 0.35))
	_part("CollarRight", _box_mesh(Vector3(0.13, 0.16, 0.10)), Vector3(0.14, 1.40, -0.20), accent_color, Vector3(0, 0, -0.35))
	_part("BeltLine", _box_mesh(Vector3(0.44, 0.06, 0.30)), Vector3(0, 0.72, 0), PALETTE_INK)

	_part("LeftArm", _capsule_mesh(0.10, 0.74), Vector3(-0.37, 1.03, 0), clothing_color, Vector3(0, 0, -0.14))
	_part("RightArm", _capsule_mesh(0.10, 0.74), Vector3(0.37, 1.03, 0), clothing_color, Vector3(0, 0, 0.14))
	_part("LeftHand", _sphere_mesh(0.075), Vector3(-0.42, 0.66, 0), skin_color)
	_part("RightHand", _sphere_mesh(0.075), Vector3(0.42, 0.66, 0), skin_color)

	_part("Neck", _capsule_mesh(0.07, 0.12), Vector3(0, 1.53, 0), skin_color)
	_part("Head", _sphere_mesh(0.225), Vector3(0, 1.70, 0), skin_color)
	# Hair: a swept cap with a front fringe, ink.
	_part("Hair", _sphere_mesh(0.235), Vector3(0, 1.76, 0.02), hair_color, Vector3.ZERO, Vector3(1.0, 0.85, 1.0))
	# The cap is squashed and sits high, which left the back of the head bare
	# skin between the hair and the collar - it read as a white patch on the
	# player's back. This fills the occiput without reaching the face.
	_part("HairBack", _sphere_mesh(0.215), Vector3(0, 1.66, 0.04), hair_color, Vector3.ZERO, Vector3(1.1, 1.0, 1.0))
	_part("HairFringe", _box_mesh(Vector3(0.36, 0.11, 0.13)), Vector3(0, 1.79, -0.19), hair_color, Vector3(0.12, 0, 0))
	_part("HairSpike", _box_mesh(Vector3(0.10, 0.16, 0.10)), Vector3(0.12, 1.88, 0.02), hair_color, Vector3(0, 0, -0.35))

	_part("LeftEye", _sphere_mesh(0.026), Vector3(-0.078, 1.72, -0.203), PALETTE_INK)
	_part("RightEye", _sphere_mesh(0.026), Vector3(0.078, 1.72, -0.203), PALETTE_INK)
	# Gold zip pull: the one warm accent on the costume.
	_part("ZipPull", _box_mesh(Vector3(0.035, 0.12, 0.035)), Vector3(0, 1.24, -0.30), PALETTE_GOLD)
