shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

// Exact palette: Deep Navy #071426, Cold Ocean #123B5A, Desaturated Cyan #4C9CB5, Shadows #030508
uniform vec4 deep_color : source_color = vec4(0.027, 0.078, 0.149, 0.94);     // #071426
uniform vec4 shallow_color : source_color = vec4(0.071, 0.231, 0.353, 0.86);  // #123B5A
uniform vec4 fresnel_color : source_color = vec4(0.298, 0.612, 0.710, 1.0);   // #4C9CB5
uniform vec4 danger_tint : source_color = vec4(0.784, 0.196, 0.196, 1.0);     // #C83232
uniform float danger_mix : hint_range(0.0, 1.0) = 0.0;
uniform float wave_strength : hint_range(0.0, 0.5) = 0.045;
uniform float wave_speed : hint_range(0.1, 3.0) = 0.92;
uniform float rain_intensity : hint_range(0.0, 2.5) = 1.45;
uniform float roughness_val : hint_range(0.01, 0.5) = 0.055;
uniform float metallic_val : hint_range(0.0, 1.0) = 0.32;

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
	float phase = fract(t * 0.95 + h * 7.13);
	float dist = length(f);
	float ring = sin((dist - phase * 0.45) * 40.0) * exp(-dist * 7.2) * (1.0 - phase);
	return ring * step(dist, 0.48) * step(0.14, h);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * wave_speed;
	float w1 = sin(world_pos.x * 0.34 + t * 1.45) * cos(world_pos.z * 0.28 + t * 1.15);
	float w2 = sin(world_pos.x * 0.72 - t * 1.85 + world_pos.z * 0.55) * 0.42;
	float outer = smoothstep(20.0, 50.0, length(world_pos.xz));
	float amp = wave_strength * (0.30 + outer * 2.5);
	VERTEX.y += (w1 + w2) * amp;
}

void fragment() {
	vec2 p = world_pos.xz * 0.44;
	float t = TIME * wave_speed;
	float n1 = noise(p * 1.6 + vec2(t * 0.32, t * 0.21));
	float n2 = noise(p * 3.2 - vec2(t * 0.26, -t * 0.38));
	float combined = n1 * 0.6 + n2 * 0.4;

	// Concentric raindrop impact rings across flooded streets & puddles
	float r1 = rain_ripples(world_pos.xz * 1.4, TIME * 1.28);
	float r2 = rain_ripples(world_pos.xz * 1.95 + vec2(3.7, 1.9), TIME * 1.52 + 0.42);
	float ripple = (r1 + r2) * 0.5 * rain_intensity;

	float eps = 0.08;
	float nx = noise((p + vec2(eps, 0.0)) * 2.8 + vec2(t * 0.3, t * 0.2)) - n2;
	float nz = noise((p + vec2(0.0, eps)) * 2.8 - vec2(t * 0.25, -t * 0.35)) - n2;
	vec3 n_perturb = normalize(vec3(nx * 0.52 + ripple * 0.36, nz * 0.52 - ripple * 0.36, 1.0));
	NORMAL_MAP = n_perturb * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 0.68;

	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.6);
	vec3 base_col = mix(deep_color.rgb * 0.72, shallow_color.rgb * 0.78, clamp(combined, 0.0, 1.0));
	vec3 refl_col = mix(fresnel_color.rgb * 0.76, danger_tint.rgb, danger_mix * 0.65);
	float foam = smoothstep(0.78, 0.94, combined + abs(ripple) * 0.34) * 0.14;
	ALBEDO = mix(base_col, refl_col, fresnel * 0.46) + refl_col * foam * 0.36;
	ROUGHNESS = clamp(roughness_val + 0.025 + abs(ripple) * 0.07, 0.055, 0.30);
	METALLIC = metallic_val * 0.85;
	SPECULAR = 0.72;
	ALPHA = clamp(mix(shallow_color.a, 0.97, fresnel), 0.82, 0.98);
}
