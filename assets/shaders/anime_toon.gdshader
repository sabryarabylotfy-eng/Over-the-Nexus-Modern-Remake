shader_type spatial;
// Two-band cel shading with a soft rim. Works in the Compatibility renderer.

uniform vec4 base_color : source_color = vec4(1.0);
uniform float shadow_strength : hint_range(0.0, 1.0) = 0.62;
uniform float glow : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	ALBEDO = base_color.rgb;
	EMISSION = base_color.rgb * glow;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float lit = smoothstep(-0.02, 0.04, dot(NORMAL, LIGHT)) * step(0.5, ATTENUATION);
	float rim = step(0.72, 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0)) * lit * 0.25;
	DIFFUSE_LIGHT += (mix(shadow_strength, 1.0, lit) + rim) * LIGHT_COLOR / PI;
}
