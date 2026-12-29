shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

// Mobile-safe volumetric-looking blue fog / mist billboard cloud (#718692 / #123B5A)
uniform vec4 fog_color : source_color = vec4(0.443, 0.525, 0.573, 0.18); // #718692
uniform float drift_speed : hint_range(0.0, 2.0) = 0.25;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void vertex() {
	// Camera-facing Y-cylindrical billboard for low-cost volumetric mist
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		vec4(normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz)), 0.0),
		vec4(0.0, 1.0, 0.0, 0.0),
		vec4(normalize(vec3(INV_VIEW_MATRIX[2].x, 0.0, INV_VIEW_MATRIX[2].z)), 0.0),
		MODEL_MATRIX[3]
	);
}

void fragment() {
	vec2 c = UV - vec2(0.5);
	float radial = smoothstep(0.50, 0.06, length(c));
	float n = noise(UV * 3.4 + vec2(TIME * drift_speed, -TIME * drift_speed * 0.4));
	float n2 = noise(UV * 6.5 - vec2(TIME * drift_speed * 0.6, TIME * 0.15));
	float cloud = smoothstep(0.25, 0.85, n * 0.65 + n2 * 0.35);
	ALBEDO = fog_color.rgb;
	ALPHA = clamp(radial * cloud * fog_color.a, 0.0, 0.42);
}
