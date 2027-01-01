// Crash Town's dust: the motes in the air and the low haze over the ground.
//
// One quad per mote, billboarded in the vertex stage, drawn additively so a mote
// between the camera and the low sun adds light instead of painting a grey dot.
// That is what "dust where the light catches it" means here: the boost uniform
// raises every mote as the camera turns toward the sun, so the haze thickens in
// the sunset direction instead of being uniform.
//
// Two things it deliberately does not use. It does not use the particle colour:
// CPUParticles3D's per-particle colour arrives as black under the Compatibility
// renderer, which turns a soft dust billboard into a dark disc. It does not use
// a lifetime ramp either, for the same reason. Instead a mote fades in and out
// over the emission volume's own boundary, so a recycled mote is at zero alpha
// where it appears and where it disappears and can never pop.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 dust_color : source_color = vec4(1.0, 0.735, 0.475, 1.0);
uniform float alpha_scale : hint_range(0.0, 2.0) = 0.30;
// The emission volume, in world space, so the boundary fade matches it.
uniform vec3 box_center = vec3(0.0, 3.4, 0.0);
uniform vec3 box_extents = vec3(30.0, 3.6, 30.0);
// World-space direction the sunlight travels in, read off the scene's sun.
uniform vec3 sun_travel_dir = vec3(0.91, -0.33, 0.24);
uniform float sun_boost : hint_range(0.0, 2.0) = 0.55;
uniform float edge_softness : hint_range(0.2, 1.0) = 0.80;
// A mote closer than this to the lens is a smear, not dust.
uniform float near_fade : hint_range(0.0, 8.0) = 3.5;
// Dust thins out above this height. Without it, motes against a dark sky read
// as stars, which is the one thing air dust must never look like.
uniform float top_fade_start = 1.8;
uniform float top_fade_end = 3.6;

void vertex() {
	mat4 billboard = mat4(
		vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
		vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
		vec4(0.0, 0.0, 0.0, 1.0)
	);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]) * billboard;
}

void fragment() {
	float r = length(UV - vec2(0.5)) * 2.0;
	float shape = 1.0 - smoothstep(edge_softness, 1.0, r);

	vec3 world_pos = MODEL_MATRIX[3].xyz;
	vec3 rel = abs(world_pos - box_center) / max(box_extents, vec3(0.001));
	float boundary = 1.0 - smoothstep(0.70, 1.0, max(max(rel.x, rel.y), rel.z));
	float dist = length(world_pos - CAMERA_POSITION_WORLD);
	float near = smoothstep(0.0, near_fade, dist);
	// A mote that covers a big part of the frame reads as a smudge on the lens,
	// not as dust, whatever its distance: fade on how large it lands on screen
	// rather than on metres alone.
	float mote_size = length(MODEL_MATRIX[0].xyz);
	float apparent = mote_size / max(dist, 0.001);
	float size_fade = 1.0 - smoothstep(0.09, 0.20, apparent);
	float top = 1.0 - smoothstep(top_fade_start, top_fade_end, world_pos.y);

	vec3 world_view = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float toward_sun = clamp(dot(world_view, normalize(sun_travel_dir)), 0.0, 1.0);
	float boost = 1.0 + sun_boost * toward_sun * toward_sun;

	ALBEDO = dust_color.rgb * boost;
	ALPHA = shape * shape * dust_color.a * alpha_scale * boundary * near * size_fade * top;
}
