shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform vec4 deep_color : source_color = vec4(0.032, 0.082, 0.115, 0.92);
uniform vec4 shallow_color : source_color = vec4(0.068, 0.165, 0.215, 0.85);
uniform vec4 fresnel_color : source_color = vec4(0.24, 0.46, 0.58, 1.0);
uniform float wave_strength : hint_range(0.0, 0.5) = 0.045;
uniform float wave_speed : hint_range(0.1, 3.0) = 0.85;
uniform float rain_intensity : hint_range(0.0, 2.0) = 1.25;
uniform float roughness_val : hint_range(0.01, 0.5) = 0.06;
uniform float metallic_val : hint_range(0.0, 1.0) = 0.28;
uniform float uv_scale : hint_range(1.0, 80.0) = 22.0;

varying vec3 world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i + vec2(0.0, 0.0)), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

float rain_ripples(vec2 uv, float t) {
	vec2 cell = floor(uv);
	vec2 f = fract(uv) - 0.5;
	float h = hash21(cell);
	float phase = fract(t * 0.9 + h * 7.13);
	float dist = length(f);
	float ring = sin((dist - phase * 0.45) * 38.0) * exp(-dist * 7.0) * (1.0 - phase);
	return ring * step(dist, 0.48) * step(0.15, h);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * wave_speed;
	float w1 = sin(world_pos.x * 0.35 + t * 1.4) * cos(world_pos.z * 0.28 + t * 1.1);
	float w2 = sin(world_pos.x * 0.72 - t * 1.9 + world_pos.z * 0.55) * 0.4;
	// Calm ripples inside city, larger swells out in open harbor
	float outer = smoothstep(22.0, 48.0, length(world_pos.xz));
	float amp = wave_strength * (0.35 + outer * 2.4);
	VERTEX.y += (w1 + w2) * amp;
}

void fragment() {
	vec2 p = world_pos.xz * 0.42;
	float t = TIME * wave_speed;
	float n1 = noise(p * 1.6 + vec2(t * 0.32, t * 0.21));
	float n2 = noise(p * 3.1 - vec2(t * 0.26, -t * 0.38));
	float n3 = noise(p * 6.0 + vec2(-t * 0.45, t * 0.19));
	float combined = n1 * 0.5 + n2 * 0.35 + n3 * 0.15;

	// Animated concentric raindrop ripples across the flooded water surface
	float r1 = rain_ripples(world_pos.xz * 1.35, TIME * 1.25);
	float r2 = rain_ripples(world_pos.xz * 1.85 + vec2(3.7, 1.9), TIME * 1.45 + 0.4);
	float ripple = (r1 + r2) * 0.5 * rain_intensity;

	// Perturb normal for crisp dark reflections of street lamps & flashlight
	float eps = 0.08;
	float nx = noise((p + vec2(eps, 0.0)) * 2.6 + vec2(t * 0.3, t * 0.2)) - n2;
	float nz = noise((p + vec2(0.0, eps)) * 2.6 - vec2(t * 0.25, -t * 0.35)) - n2;
	vec3 n_perturb = normalize(vec3(nx * 0.65 + ripple * 0.35, 1.0, nz * 0.65 - ripple * 0.35));
	NORMAL_MAP = n_perturb * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 0.72;

	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.6);
	vec3 base_col = mix(deep_color.rgb, shallow_color.rgb, clamp(combined, 0.0, 1.0));
	// Subtle foam glints on ripples & crests
	float foam = smoothstep(0.76, 0.92, combined + abs(ripple) * 0.35) * 0.18;
	ALBEDO = mix(base_col, fresnel_color.rgb, fresnel * 0.62) + vec3(foam * 0.55, foam * 0.7, foam * 0.75);
	ROUGHNESS = clamp(roughness_val + abs(ripple) * 0.09, 0.04, 0.35);
	METALLIC = metallic_val;
	SPECULAR = 0.82;
	ALPHA = clamp(mix(shallow_color.a, 0.97, fresnel), 0.78, 0.98);
}
