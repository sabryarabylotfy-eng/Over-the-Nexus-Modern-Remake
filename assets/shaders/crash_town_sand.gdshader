// Crash Town's ground: desert sand that reads as ground rather than as a tiled
// texture on a plane.
//
// Three problems it solves, in the owner's order:
//   1. No tile repeat. There is no texture and no UV anywhere in this shader:
//      every value is evaluated in world space from a simplex field, so there
//      is nothing to repeat. Four scales are mixed (about 90 m patches, 12 m
//      patches, 1 m grain, centimetre grain) and the colour scales are
//      domain-warped, so no lattice shows as a grid at any distance.
//   2. Relief. The plane is subdivided and displaced by the same height
//      function the shading reads, so the desert has real undulation and a
//      silhouette at grazing angles. The street itself is graded nearly flat,
//      the way a town grades its road, which also keeps the player's feet on
//      the ground the collision box describes. The fine relief is a shading
//      normal taken from a height gradient, and that is what makes a low sun
//      throw the surface into readable grain instead of flat paint.
//   3. A response to the light that changes with the sun's angle. The normal
//      handed to the engine is the real perturbed normal, so the sand is lit by
//      the actual directional light: a lower sun lengthens the shading across
//      every ripple, and moving the sun's azimuth moves it. Nothing here is an
//      unshaded constant colour.
//
// The far colour exists so the near plane's edge cannot be seen against the
// distant ground plane, which uses the same shader: past far_fade_end both are
// exactly color_far.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 color_pale : source_color = vec3(0.800, 0.667, 0.478);
uniform vec3 color_mid : source_color = vec3(0.694, 0.561, 0.384);
uniform vec3 color_dark : source_color = vec3(0.569, 0.451, 0.302);
uniform vec3 color_gravel : source_color = vec3(0.435, 0.365, 0.278);
uniform vec3 color_far : source_color = vec3(0.616, 0.494, 0.349);

// Metres of real displacement at the broad scale.
uniform float relief_height : hint_range(0.0, 0.8) = 0.19;
// 1 / metres. 0.038 puts the broad dunes about 26 m apart.
uniform float relief_scale : hint_range(0.005, 0.3) = 0.038;
// How strongly the fine grain tilts the shading normal.
uniform float bump_strength : hint_range(0.0, 8.0) = 0.95;
// Troughs are darker than crests; this is the relief's contact shading.
uniform float relief_shade : hint_range(0.0, 0.5) = 0.07;
uniform float roughness_base : hint_range(0.4, 1.0) = 0.97;
uniform float max_slope : hint_range(0.02, 0.8) = 0.26;
uniform float far_fade_start = 46.0;
uniform float far_fade_end = 84.0;

const vec2 WIND_DIR = vec2(0.80, 0.60);
const vec2 WIND_PERP = vec2(-0.60, 0.80);

vec3 permute(vec3 x) {
	return mod(((x * 34.0) + 1.0) * x, 289.0);
}

// 2D simplex noise, after Ashima Arts. Chosen over value noise because value
// noise's axis-aligned lattice is exactly the "tiled" read this pass exists to
// remove: at a metre scale it shows as square patches under a low sun.
float snoise(vec2 v) {
	const vec4 C = vec4(0.211324865405187, 0.366025403784439, -0.577350269189626, 0.024390243902439);
	vec2 i = floor(v + dot(v, C.yy));
	vec2 x0 = v - i + dot(i, C.xx);
	vec2 i1 = (x0.x > x0.y) ? vec2(1.0, 0.0) : vec2(0.0, 1.0);
	vec4 x12 = x0.xyxy + C.xxzz;
	x12.xy -= i1;
	i = mod(i, 289.0);
	vec3 p = permute(permute(i.y + vec3(0.0, i1.y, 1.0)) + i.x + vec3(0.0, i1.x, 1.0));
	vec3 m = max(0.5 - vec3(dot(x0, x0), dot(x12.xy, x12.xy), dot(x12.zw, x12.zw)), 0.0);
	m = m * m;
	m = m * m;
	vec3 x = 2.0 * fract(p * C.www) - 1.0;
	vec3 h = abs(x) - 0.5;
	vec3 ox = floor(x + 0.5);
	vec3 a0 = x - ox;
	m *= 1.79284291400159 - 0.85373472095314 * (a0 * a0 + h * h);
	vec3 g;
	g.x = a0.x * x0.x + h.x * x0.y;
	g.yz = a0.yz * x12.xz + h.yz * x12.yw;
	return 130.0 * dot(m, g);
}

float fbm2(vec2 p) {
	return 0.65 * snoise(p) + 0.35 * snoise(p * 2.03 + vec2(7.3, 11.1));
}

float fbm3(vec2 p) {
	return 0.57 * snoise(p) + 0.29 * snoise(p * 2.07 + vec2(7.3, 11.1)) + 0.14 * snoise(p * 4.11 + vec2(3.1, 19.7));
}

// Broad surface: dunes and the wind's long ridges. Used for displacement.
float broad_height(vec2 p) {
	float h = fbm3(p * relief_scale);
	float dune = fbm2(p * relief_scale * 2.9 + vec2(41.0, 17.0));
	float ripple = sin(dot(p, WIND_DIR) * 1.15 + fbm2(p * 0.062) * 6.2831853);
	return (h * 0.85 + dune * 0.35 + ripple * 0.16) * relief_height;
}

// Fine surface: the grain the shading normal comes from. It is a height field in
// metres, so its gradient is a real slope and a low sun shades it.
float grain_height(vec2 p) {
	return snoise(p * 1.35) * 0.024 + snoise(p * 6.10) * 0.005 + snoise(p * 0.42) * 0.034;
}

// How flat the town's own ground is graded. 1 = street, 0 = open desert.
float street_grade(vec2 p) {
	float main_street = (1.0 - smoothstep(5.0, 9.0, abs(p.x))) * (1.0 - smoothstep(11.0, 24.0, abs(p.y)));
	float cross_street = (1.0 - smoothstep(4.0, 8.0, abs(p.y - 2.0))) * (1.0 - smoothstep(18.0, 27.0, abs(p.x)));
	return clamp(max(main_street, cross_street), 0.0, 1.0);
}

void vertex() {
	vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// The street is graded flat; the desert around it is not.
	float grade = street_grade(world_pos.xz);
	// Displacement fades out before the plane's edge so the seam against the
	// distant ground plane stays at a constant height.
	float edge = smoothstep(far_fade_end, far_fade_start, length(world_pos.xz));
	VERTEX.y += broad_height(world_pos.xz) * mix(0.16, 1.0, 1.0 - grade) * edge;
}

void fragment() {
	vec3 world_pos = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 p = world_pos.xz;
	float dist = length(world_pos.xz - CAMERA_POSITION_WORLD.xz);
	// Detail smaller than a pixel is dropped rather than left to shimmer.
	float detail = 1.0 - smoothstep(7.0, 26.0, dist);

	// Domain warp: shifts the colour scales off the noise lattice.
	vec2 warp = vec2(snoise(p * 0.11), snoise(p * 0.11 + vec2(31.7, 12.3))) * 3.6;

	float macro = fbm2(p * 0.011 + warp * 0.4);
	float mid = fbm2(p * 0.085 + warp);
	// Long wind streaks: the sand is combed along the wind, not blotchy.
	float streak = snoise(vec2(dot(p, WIND_DIR) * 0.35, dot(p, WIND_PERP) * 2.6));

	float field = clamp(0.42 + mid * 0.46 + macro * 0.20, 0.0, 1.0);
	vec3 albedo = mix(color_mid, color_pale, field);
	albedo = mix(albedo, color_dark, smoothstep(0.35, -0.6, streak) * 0.06);
	// Gravel: the darker coarse grains that collect in the sand's hollows.
	albedo = mix(albedo, color_gravel, smoothstep(0.55, 0.95, snoise(p * 7.0)) * 0.11 * detail);

	// Relief shading: crests catch the sun, troughs sit in their own shadow.
	float crest = clamp(broad_height(p) / max(relief_height, 0.001) * 0.6 + snoise(p * 1.35) * 0.4, -1.0, 1.0);
	albedo *= clamp(1.0 - relief_shade * (0.5 - crest * 0.5), 0.90, 1.0);

	// Shading normal from the grain field's gradient, in world space, then into
	// view space where the engine's lighting expects it.
	float eps = 0.04;
	float g0 = grain_height(p);
	float gx = grain_height(p + vec2(eps, 0.0));
	float gz = grain_height(p + vec2(0.0, eps));
	// The slope is clamped, not just scaled: at a grazing view the same relief
	// that reads as grain under a high sun turns into dark smears, and a clamp
	// bounds how far a trough can tilt away from the sun.
	// A grazing view sees many grains at once, so the relief reads flatter there
	// than it does looking down. Without this the same normal that makes grain
	// under a normal view smears into dark streaks at a rake.
	vec3 view_world = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float facing = clamp(-view_world.y, 0.0, 1.0);
	float relief_gain = mix(0.40, 1.0, smoothstep(0.0, 0.32, facing));
	vec2 slope = vec2(gx - g0, gz - g0) / eps * bump_strength * relief_gain;
	float slope_len = length(slope);
	if (slope_len > max_slope) {
		slope *= max_slope / slope_len;
	}
	vec3 normal_world = normalize(vec3(-slope.x, 1.0, -slope.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(normal_world, 0.0)).xyz);

	// The near plane and the distant plane meet invisibly: past far_fade_end
	// both are exactly color_far.
	float fade = smoothstep(far_fade_start, far_fade_end, dist);
	ALBEDO = mix(albedo, color_far, fade);
	ROUGHNESS = roughness_base;
	SPECULAR = 0.16;
}
