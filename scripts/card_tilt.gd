class_name CardTilt
extends RefCounted
## Lays a card flat on a perspective zone by moving its drawn vertices.

const CODE := "shader_type canvas_item;
uniform vec2 size; uniform vec2 tl; uniform vec2 tr; uniform vec2 br; uniform vec2 bl;
uniform float amount = 1.0;
void vertex() {
	vec2 uv = VERTEX / size;
	VERTEX = mix(VERTEX, mix(mix(tl, tr, uv.x), mix(bl, br, uv.x), uv.y), amount);
}"
static var _shader: Shader

static func _on(q: PackedVector2Array, u: float, v: float) -> Vector2:
	return q[0].lerp(q[1], u).lerp(q[3].lerp(q[2], u), v)

## Call after the face has its final position, pivot and rotation.
static func apply(face: Control, quad: PackedVector2Array, defense: bool = false, amount: float = 1.0) -> ShaderMaterial:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = CODE
	var width := quad[0].distance_to(quad[1]) * 0.5 + quad[3].distance_to(quad[2]) * 0.5
	var height := quad[3].y - quad[0].y
	# Defense keeps the same card size as attack, only turned on its side.
	var across := face.size.y if defense else face.size.x
	var along := face.size.x if defense else face.size.y
	var fill := clampf(across / width, 0.3, 0.96)
	var down := clampf(along / height, 0.3, 0.96) if height > 0.0 else 0.8
	var l := 0.5 - fill / 2.0
	var t := 0.5 - down / 2.0
	var corners: Array[Vector2] = [_on(quad, l, t), _on(quad, 1.0 - l, t), _on(quad, 1.0 - l, 1.0 - t), _on(quad, l, 1.0 - t)]
	if defense: # the card's top edge faces right
		corners = [corners[1], corners[2], corners[3], corners[0]]
	var inverse := face.get_transform().affine_inverse()
	var mat := ShaderMaterial.new()
	mat.shader = _shader
	mat.set_shader_parameter("size", face.size)
	var names := ["tl", "tr", "br", "bl"]
	for i in 4:
		mat.set_shader_parameter(names[i], inverse * corners[i])
	mat.set_shader_parameter("amount", amount)
	face.material = mat
	return mat
