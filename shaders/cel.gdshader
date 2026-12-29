shader_type spatial;
render_mode cull_back, specular_disabled, diffuse_lambert;

// Two-band cel shading: a lit band and a shade band, with a hard edge between
// them, no smooth falloff. The shade band keeps a cool tint so an unlit face
// still reads as the same material in shadow rather than as black.

uniform vec4 albedo : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float terminator : hint_range(-1.0, 1.0) = 0.15;
uniform float high_band : hint_range(0.0, 1.0) = 0.68;
uniform float high_gain : hint_range(1.0, 1.6) = 1.12;
uniform vec4 shade_tint : source_color = vec4(0.55, 0.62, 0.80, 1.0);
uniform float shade_strength : hint_range(0.0, 1.0) = 0.62;
// Trims the sun's own contribution. Neutral at 1.0: what was blowing the cream
// walls to white was the sky ambient, not the sun, and that is fixed on the
// environment instead. Kept as the lever for a frame that reads hot.
uniform float sun_gain : hint_range(0.0, 1.5) = 1.0;

void fragment() {
	ALBEDO = albedo.rgb;
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
	SPECULAR = 0.0;
}

void light() {
	float ndl = dot(normalize(NORMAL), normalize(LIGHT));
	float lit = step(terminator, ndl);
	vec3 shaded = LIGHT_COLOR.rgb * shade_tint.rgb * shade_strength;
	vec3 band = mix(shaded, LIGHT_COLOR.rgb, lit);
	// A roof and a front wall can both be lit; the third band keeps them from
	// landing on exactly the same value.
	band *= mix(1.0, high_gain, step(high_band, ndl)) * sun_gain;
	DIFFUSE_LIGHT += band * ATTENUATION / PI;
}
