class_name AnimeCharacter
extends Node3D
## Original anime-style JRPG duelist built from code. Faces -Z, feet at y = 0,
## about 1.8 m tall. No external models or textures.

const TOON := preload("res://assets/shaders/anime_toon.gdshader")
const OUTLINE := preload("res://assets/shaders/anime_outline.gdshader")

@export var jacket_color := Color("2c4a7c")
@export var trim_color := Color("e8e3d3")
@export var accent_color := Color("c8452f")
@export var pants_color := Color("262a3d")
@export var skin_color := Color("f6cfae")
@export var hair_color := Color("1f3a4d")
@export var streak_color := Color("f2c14e")
@export var eye_color := Color("2fb8c9")

var head: Node3D
var left_arm: Node3D
var right_arm: Node3D
var left_leg: Node3D
var right_leg: Node3D
var _torso: Node3D
var _scarf: Node3D
var _time := 0.0
var _stride := 0.0
var _materials: Dictionary = {}
var _outline: ShaderMaterial

func _ready() -> void:
	_outline = ShaderMaterial.new()
	_outline.shader = OUTLINE
	_build_body()
	_build_head()

func _process(delta: float) -> void:
	var body := get_parent() as CharacterBody3D
	var speed := 0.0
	if body != null:
		speed = Vector2(body.velocity.x, body.velocity.z).length()
	animate(delta, speed)

## Idle breathing, blending into a walk or run by ground speed.
func animate(delta: float, speed: float) -> void:
	_time += delta
	var moving := clampf(speed / 5.0, 0.0, 1.0)
	_stride += delta * speed * 2.2
	var swing := sin(_stride) * 0.75 * moving
	var breath := sin(_time * 2.1)
	left_leg.rotation.x = swing
	right_leg.rotation.x = -swing
	left_arm.rotation.x = -swing * 0.8
	right_arm.rotation.x = swing * 0.8
	left_arm.rotation.z = -0.13 - breath * 0.012
	right_arm.rotation.z = 0.13 + breath * 0.012
	_torso.position.y = breath * 0.006 + absf(cos(_stride)) * 0.04 * moving
	head.rotation.z = sin(_time * 0.9) * 0.02 * (1.0 - moving)
	_scarf.rotation.x = 0.12 + moving * 0.9 + sin(_time * 5.0) * 0.05

func _material(color: Color, glow: float, outlined: bool) -> ShaderMaterial:
	var key := "%s/%s/%s" % [color.to_html(), glow, outlined]
	if not _materials.has(key):
		var material := ShaderMaterial.new()
		material.shader = TOON
		material.set_shader_parameter("base_color", color)
		material.set_shader_parameter("glow", glow)
		if outlined:
			material.next_pass = _outline
		_materials[key] = material
	return _materials[key]

func _joint(parent: Node3D, joint_name: String, at: Vector3) -> Node3D:
	var joint := Node3D.new()
	joint.name = joint_name
	joint.position = at
	parent.add_child(joint)
	return joint

func _part(parent: Node3D, mesh: Mesh, at: Vector3, color: Color, scale_by := Vector3.ONE,
		turn := Vector3.ZERO, outlined := true, glow := 0.0) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	part.scale = scale_by
	part.rotation = turn
	part.material_override = _material(color, glow, outlined)
	parent.add_child(part)
	return part

func _ball(radius := 1.0) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 24
	mesh.rings = 12
	return mesh

## A tapered tube. A zero top radius gives a spike, few sides give a panel.
func _tube(top: float, bottom: float, height: float, sides := 16) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = sides
	mesh.rings = 1
	return mesh

func _box(width: float, height: float, depth: float) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(width, height, depth)
	return mesh

func _build_body() -> void:
	_torso = _joint(self, "Torso", Vector3.ZERO)
	var flat := Vector3(1, 1, 0.68)
	_part(_torso, _tube(0.15, 0.17, 0.14), Vector3(0, 0.91, 0), pants_color, flat)
	_part(_torso, _tube(0.175, 0.165, 0.06), Vector3(0, 0.99, 0), accent_color, flat)
	_part(_torso, _box(0.07, 0.055, 0.03), Vector3(0, 0.99, -0.125), streak_color)
	_part(_torso, _tube(0.215, 0.14, 0.42), Vector3(0, 1.22, 0), jacket_color, flat)
	_part(_torso, _ball(), Vector3(0, 1.42, 0), jacket_color, Vector3(0.22, 0.075, 0.145))
	# Shirt, zip line and lapels.
	_part(_torso, _box(0.07, 0.36, 0.02), Vector3(0, 1.23, -0.125), trim_color, Vector3.ONE, Vector3(-0.12, 0, 0))
	for side in [-1.0, 1.0]:
		_part(_torso, _box(0.035, 0.27, 0.025), Vector3(side * 0.07, 1.31, -0.137), accent_color, Vector3.ONE, Vector3(-0.12, 0, -side * 0.28))
		# High collar points.
		_part(_torso, _tube(0.0, 0.065, 0.17, 4), Vector3(side * 0.095, 1.50, -0.035), trim_color, Vector3(1, 1, 0.45), Vector3(-0.15, 0, -side * 0.6))
		# Split coat tails.
		_part(_torso, _tube(0.07, 0.11, 0.40, 4), Vector3(side * 0.12, 0.79, 0.085), jacket_color, Vector3(1, 1, 0.3), Vector3(-0.16, side * 0.25, side * 0.16))
		_part(_torso, _box(0.13, 0.03, 0.035), Vector3(side * 0.153, 0.60, 0.118), accent_color, Vector3.ONE, Vector3(-0.16, side * 0.25, side * 0.16))
	# Diamond emblem on the back, matching the card back.
	_part(_torso, _box(0.115, 0.115, 0.015), Vector3(0, 1.26, 0.133), streak_color, Vector3.ONE, Vector3(0.12, 0, PI / 4))
	_part(_torso, _box(0.06, 0.06, 0.015), Vector3(0, 1.26, 0.143), jacket_color, Vector3.ONE, Vector3(0.12, 0, PI / 4), false)
	_part(_torso, _tube(0.052, 0.058, 0.12), Vector3(0, 1.49, 0), skin_color)
	_part(_torso, _tube(0.09, 0.105, 0.07), Vector3(0, 1.455, 0), accent_color, Vector3(1, 1, 0.85))
	_scarf = _joint(_torso, "Scarf", Vector3(0.05, 1.45, 0.11))
	_part(_scarf, _tube(0.045, 0.085, 0.42, 4), Vector3(0.03, -0.21, 0.02), accent_color, Vector3(1, 1, 0.22), Vector3(0, 0, 0.18))

	left_arm = _build_arm(-1.0)
	right_arm = _build_arm(1.0)
	left_leg = _build_leg(-1.0)
	right_leg = _build_leg(1.0)

func _build_arm(side: float) -> Node3D:
	var arm := _joint(_torso, "LeftArm" if side < 0 else "RightArm", Vector3(side * 0.25, 1.39, 0))
	_part(arm, _ball(0.082), Vector3.ZERO, jacket_color)
	_part(arm, _tube(0.068, 0.055, 0.30), Vector3(0, -0.15, 0), jacket_color)
	_part(arm, _tube(0.07, 0.07, 0.045), Vector3(0, -0.29, 0), trim_color)
	_part(arm, _tube(0.046, 0.036, 0.24), Vector3(0, -0.42, 0), skin_color)
	_part(arm, _tube(0.05, 0.043, 0.09), Vector3(0, -0.53, 0), pants_color)
	_part(arm, _ball(), Vector3(0, -0.61, 0), skin_color, Vector3(0.042, 0.058, 0.036))
	if side < 0:
		# Wrist deck board with a lit edge and a card stack.
		_part(arm, _box(0.045, 0.27, 0.13), Vector3(-0.072, -0.44, 0), trim_color, Vector3.ONE, Vector3(0, 0, -0.04))
		_part(arm, _box(0.012, 0.25, 0.022), Vector3(-0.099, -0.44, -0.04), eye_color, Vector3.ONE, Vector3.ZERO, false, 0.8)
		_part(arm, _box(0.03, 0.09, 0.07), Vector3(-0.102, -0.38, 0.02), accent_color)
	return arm

func _build_leg(side: float) -> Node3D:
	var leg := _joint(self, "LeftLeg" if side < 0 else "RightLeg", Vector3(side * 0.095, 0.90, 0))
	_part(leg, _tube(0.088, 0.062, 0.43), Vector3(0, -0.21, 0), pants_color)
	_part(leg, _tube(0.062, 0.075, 0.30), Vector3(0, -0.55, 0), pants_color)
	_part(leg, _box(0.035, 0.11, 0.09), Vector3(side * 0.075, -0.24, 0), jacket_color)
	_part(leg, _tube(0.098, 0.078, 0.18), Vector3(0, -0.74, 0), trim_color)
	_part(leg, _tube(0.101, 0.101, 0.035), Vector3(0, -0.65, 0), accent_color)
	_part(leg, _ball(), Vector3(0, -0.842, -0.045), trim_color, Vector3(0.085, 0.062, 0.145))
	_part(leg, _box(0.15, 0.03, 0.25), Vector3(0, -0.885, -0.045), pants_color)
	return leg

func _build_head() -> void:
	head = _joint(_torso, "Head", Vector3(0, 1.66, 0))
	_part(head, _ball(), Vector3(0, 0.012, 0), skin_color, Vector3(0.152, 0.158, 0.145))
	# Narrow anime chin.
	_part(head, _tube(0.135, 0.028, 0.11), Vector3(0, -0.085, -0.008), skin_color, Vector3(1, 1, 0.9), Vector3.ZERO, false)
	for side in [-1.0, 1.0]:
		var x: float = side * 0.063
		_part(head, _ball(), Vector3(x, -0.012, -0.136), Color.WHITE, Vector3(0.034, 0.038, 0.012), Vector3(0, -side * 0.36, 0), false, 0.35)
		_part(head, _ball(), Vector3(x - side * 0.004, -0.017, -0.147), eye_color, Vector3(0.022, 0.032, 0.008), Vector3(0, -side * 0.36, 0), false, 0.3)
		_part(head, _ball(), Vector3(x - side * 0.005, -0.019, -0.154), Color("101522"), Vector3(0.010, 0.019, 0.004), Vector3(0, -side * 0.36, 0), false)
		_part(head, _ball(), Vector3(x + 0.008, -0.002, -0.158), Color.WHITE, Vector3(0.007, 0.008, 0.003), Vector3.ZERO, false, 1.0)
		# Upper lash and brow.
		_part(head, _box(0.074, 0.012, 0.012), Vector3(x, 0.029, -0.146), Color("101522"), Vector3.ONE, Vector3(0, -side * 0.36, side * 0.1), false)
		_part(head, _box(0.066, 0.010, 0.012), Vector3(x, 0.062, -0.142), hair_color, Vector3.ONE, Vector3(0, -side * 0.36, side * 0.2), false)
		_part(head, _ball(), Vector3(side * 0.152, -0.015, 0.008), skin_color, Vector3(0.022, 0.038, 0.026))
	_part(head, _tube(0.0, 0.012, 0.03, 4), Vector3(0, -0.047, -0.146), skin_color.darkened(0.08), Vector3.ONE, Vector3(-1.3, 0, 0), false)
	_part(head, _box(0.036, 0.007, 0.008), Vector3(0, -0.087, -0.128), Color("8a3b36"), Vector3.ONE, Vector3.ZERO, false)
	_build_hair()

func _build_hair() -> void:
	_part(head, _ball(), Vector3(0, 0.055, 0.028), hair_color, Vector3(0.175, 0.148, 0.168))
	# Each spike: root position, direction, length, thickness, colour.
	var spikes := [
		[Vector3(-0.09, 0.115, -0.11), Vector3(-0.45, -0.72, -0.45), 0.13, 0.045, hair_color],
		[Vector3(-0.035, 0.135, -0.13), Vector3(-0.2, -0.75, -0.42), 0.14, 0.046, hair_color],
		[Vector3(0.03, 0.14, -0.13), Vector3(0.28, -0.74, -0.42), 0.16, 0.048, streak_color],
		[Vector3(0.09, 0.115, -0.11), Vector3(0.5, -0.7, -0.4), 0.13, 0.045, hair_color],
		[Vector3(-0.14, 0.04, -0.055), Vector3(-0.22, -0.95, -0.12), 0.21, 0.042, hair_color],
		[Vector3(0.14, 0.04, -0.055), Vector3(0.22, -0.95, -0.12), 0.21, 0.042, hair_color],
		[Vector3(-0.07, 0.17, 0.0), Vector3(-0.55, 0.72, -0.1), 0.19, 0.07, hair_color],
		[Vector3(0.04, 0.185, -0.02), Vector3(0.2, 0.85, -0.42), 0.20, 0.07, streak_color],
		[Vector3(0.11, 0.14, 0.04), Vector3(0.82, 0.45, 0.2), 0.18, 0.065, hair_color],
		[Vector3(-0.13, 0.1, 0.07), Vector3(-0.85, 0.2, 0.42), 0.19, 0.065, hair_color],
		[Vector3(0.0, 0.16, 0.11), Vector3(0.05, 0.55, 0.82), 0.22, 0.075, hair_color],
		[Vector3(-0.08, 0.04, 0.15), Vector3(-0.35, -0.35, 0.85), 0.19, 0.065, hair_color],
		[Vector3(0.09, 0.05, 0.15), Vector3(0.42, -0.25, 0.85), 0.19, 0.065, hair_color],
		[Vector3(0.0, -0.035, 0.13), Vector3(0.0, -0.8, 0.55), 0.17, 0.07, hair_color],
	]
	for spike in spikes:
		var direction: Vector3 = spike[1].normalized()
		var part := _part(head, _tube(0.0, spike[3], spike[2], 8), spike[0] + direction * spike[2] * 0.5, spike[4])
		part.quaternion = Quaternion(Vector3.UP, direction)
