shader_type spatial;
render_mode unshaded, cull_front, depth_draw_opaque;

// The ink line. The hull is pushed out along its own normal in *screen* space,
// by a fixed number of pixels, so the line is the same width whether the thing
// is two metres from the camera or forty. Inflating geometry in world space
// instead makes a near object's outline thick and a far one's invisible, which
// reads as a bug rather than as a style.

uniform vec4 ink : source_color = vec4(0.055, 0.055, 0.070, 1.0);
uniform float width_px = 1.8;
uniform vec2 screen_size = vec2(1280.0, 720.0);

void vertex() {
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 nudged = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX + NORMAL * 0.01, 1.0);
	vec2 ndc = nudged.xy / nudged.w - clip.xy / clip.w;
	if (length(ndc) > 0.00001) {
		vec2 dir = normalize(ndc);
		vec2 per_pixel = 2.0 / screen_size;
		clip.xy += dir * per_pixel * width_px * clip.w;
	}
	POSITION = clip;
}

void fragment() {
	ALBEDO = ink.rgb;
}
