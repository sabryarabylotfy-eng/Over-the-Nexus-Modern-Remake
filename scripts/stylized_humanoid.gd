extends Node3D
## Original low-poly humanoid placeholder assembled from primitive meshes.
## Palette is configurable per character; no external assets are required.

@export var clothing_color: Color = Color(0.16, 0.28, 0.42)
@export var pants_color: Color = Color(0.12, 0.15, 0.20)
@export var skin_color: Color = Color(0.78, 0.60, 0.46)
@export var hair_color: Color = Color(0.12, 0.10, 0.09)
@export var accent_color: Color = Color(0.78, 0.48, 0.18)

func _ready() -> void:
	_build_character()

func _mat(color: Color, roughness: float = 0.88) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	return material

func _capsule(part_name: String, radius: float, height: float, position_3d: Vector3, color: Color, rotation_3d: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = part_name
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	part.mesh = mesh
	part.position = position_3d
	part.rotation = rotation_3d
	part.material_override = _mat(color)
	add_child(part)
	return part

func _sphere(part_name: String, radius: float, position_3d: Vector3, color: Color) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = part_name
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	part.mesh = mesh
	part.position = position_3d
	part.material_override = _mat(color)
	add_child(part)
	return part

func _box(part_name: String, size_3d: Vector3, position_3d: Vector3, color: Color) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = part_name
	var mesh := BoxMesh.new()
	mesh.size = size_3d
	part.mesh = mesh
	part.position = position_3d
	part.material_override = _mat(color)
	add_child(part)
	return part

func _build_character() -> void:
	_capsule("JacketTorso", 0.29, 0.94, Vector3(0, 1.02, 0), clothing_color)
	_capsule("LeftArm", 0.105, 0.76, Vector3(-0.38, 1.04, 0), clothing_color, Vector3(0, 0, -0.16))
	_capsule("RightArm", 0.105, 0.76, Vector3(0.38, 1.04, 0), clothing_color, Vector3(0, 0, 0.16))
	_capsule("LeftLeg", 0.13, 0.78, Vector3(-0.16, 0.43, 0), pants_color)
	_capsule("RightLeg", 0.13, 0.78, Vector3(0.16, 0.43, 0), pants_color)
	_sphere("Head", 0.235, Vector3(0, 1.72, 0), skin_color)
	_sphere("Hair", 0.24, Vector3(0, 1.83, 0.035), hair_color)
	_box("HairFront", Vector3(0.34, 0.10, 0.12), Vector3(0, 1.82, -0.19), hair_color)
	_box("JacketTrim", Vector3(0.075, 0.72, 0.035), Vector3(0, 1.02, -0.292), accent_color)
	_box("LeftBoot", Vector3(0.25, 0.15, 0.38), Vector3(-0.16, 0.075, -0.055), Color(0.075, 0.065, 0.06))
	_box("RightBoot", Vector3(0.25, 0.15, 0.38), Vector3(0.16, 0.075, -0.055), Color(0.075, 0.065, 0.06))
	_sphere("LeftEye", 0.025, Vector3(-0.085, 1.74, -0.215), Color(0.035, 0.03, 0.025))
	_sphere("RightEye", 0.025, Vector3(0.085, 1.74, -0.215), Color(0.035, 0.03, 0.025))
