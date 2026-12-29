shader_type spatial;
render_mode unshaded, cull_front;
// Inverted hull: the same mesh pushed outwards, only its back faces drawn.

uniform vec4 ink : source_color = vec4(0.07, 0.06, 0.10, 1.0);
uniform float width = 0.012;

void vertex() {
	vec3 scale = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	VERTEX += NORMAL * width / max(scale, vec3(0.001));
}

void fragment() {
	ALBEDO = ink.rgb;
}
