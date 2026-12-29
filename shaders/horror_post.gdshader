shader_type canvas_item;

uniform float vignette_strength : hint_range(0.0, 1.5) = 0.58;
uniform float danger_intensity : hint_range(0.0, 1.0) = 0.0;
uniform float damage_flash : hint_range(0.0, 1.0) = 0.0;
uniform float hiding_slats : hint_range(0.0, 1.0) = 0.0;
uniform float grain_strength : hint_range(0.0, 0.12) = 0.025;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

void fragment() {
	vec2 uv = UV;
	vec2 centered = uv - vec2(0.5);
	float dist = length(centered * vec2(1.15, 1.0));

	// Moody cinematic dark vignette
	float vig = smoothstep(0.32, 0.88, dist) * vignette_strength;

	// Heartbeat crimson pulse when Stalker is near or chasing
	float beat = 0.55 + 0.45 * sin(TIME * (6.0 + danger_intensity * 7.0));
	float danger_edge = smoothstep(0.28, 0.84, dist) * danger_intensity * beat * 0.72;
	float dmg_edge = smoothstep(0.15, 0.75, dist) * damage_flash * 0.92;

	// Subtle film grain
	float g = (hash(uv * 500.0 + fract(TIME * 17.3)) - 0.5) * grain_strength;

	vec3 col = vec3(0.01, 0.02, 0.03);
	float alpha = clamp(vig + abs(g), 0.0, 0.85);

	// Blend crimson fear & wound overlay
	float red_mix = clamp(danger_edge + dmg_edge, 0.0, 0.9);
	col = mix(col, vec3(0.55, 0.03, 0.04), clamp(red_mix * 1.4, 0.0, 1.0));
	alpha = clamp(max(alpha, red_mix), 0.0, 0.92);

	// Hiding locker slatted peep-view bars (smooth fade when inside locker)
	if (hiding_slats > 0.01) {
		// Horizontal slatted vents across top/bottom with central vision slit & vertical frame bars
		float top_bottom = step(0.30, abs(uv.y - 0.5));
		float side_frame = step(0.36, abs(uv.x - 0.5));
		float slats = smoothstep(0.45, 0.55, abs(sin((uv.y - 0.5) * 44.0))) * step(0.13, abs(uv.y - 0.5));
		float mask = clamp(max(max(top_bottom * 0.96, side_frame * 0.95), slats * 0.85), 0.0, 0.97);
		col = mix(col, vec3(0.015, 0.018, 0.022), mask * hiding_slats);
		alpha = max(alpha, mask * hiding_slats);
	}

	COLOR = vec4(col, alpha);
}
