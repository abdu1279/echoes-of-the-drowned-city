shader_type sky;

// Stormy midnight coastal horror sky using exact palette (#030508, #071426, #0B1D33, #123B5A, #718692)
uniform vec3 zenith_color : source_color = vec3(0.012, 0.022, 0.040);     // #030508..#071426
uniform vec3 mid_color : source_color = vec3(0.038, 0.095, 0.168);        // #0B1D33
uniform vec3 horizon_color : source_color = vec3(0.075, 0.185, 0.275);    // #123B5A
uniform vec3 cloud_lit_color : source_color = vec3(0.24, 0.42, 0.54);     // Cold blue moonlight edge
uniform float lightning_glow : hint_range(0.0, 2.0) = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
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

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.52;
	for (int i = 0; i < 4; i++) {
		v += a * noise(p);
		p *= 2.07;
		a *= 0.48;
	}
	return v;
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float h = clamp(d.y, 0.0, 1.0);

	// Deep stormy horizon-to-zenith gradient
	vec3 col = mix(horizon_color, mid_color, smoothstep(0.0, 0.28, h));
	col = mix(col, zenith_color, smoothstep(0.22, 0.85, h));

	// Drifting heavy midnight storm clouds above the sea
	if (d.y > 0.01) {
		vec2 uv = d.xz / (d.y + 0.22) * 1.15;
		float c1 = fbm(uv + vec2(TIME * 0.018, -TIME * 0.012));
		float c2 = fbm(uv * 2.1 - vec2(TIME * 0.025, TIME * 0.008));
		float cloud_mask = smoothstep(0.36, 0.78, c1 * 0.68 + c2 * 0.32) * smoothstep(0.01, 0.16, h);

		// Subtle blue moonlight filtering through clouds from behind the lighthouse
		vec3 moon_dir = normalize(vec3(-0.32, 0.48, -0.82));
		float moon_halo = pow(max(dot(d, moon_dir), 0.0), 10.0) * 0.55 + pow(max(dot(d, moon_dir), 0.0), 72.0) * 0.9;

		vec3 cloud_col = mix(zenith_color * 0.85, cloud_lit_color, smoothstep(0.45, 0.85, c1) * (0.35 + moon_halo));
		col = mix(col, cloud_col, cloud_mask * 0.78);
		col += vec3(0.30, 0.52, 0.70) * moon_halo * (1.0 - cloud_mask * 0.55);

		// Distant storm lightning illuminating cloud tops
		col += vec3(0.45, 0.68, 0.88) * lightning_glow * (0.28 + cloud_mask * 0.72);
	} else {
		// Dark abyssal ocean reflection below horizon
		col = zenith_color * 0.85;
	}

	COLOR = col;
}
