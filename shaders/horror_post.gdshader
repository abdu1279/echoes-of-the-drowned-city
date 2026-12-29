shader_type canvas_item;

// Exact palette: Shadows #030508, Deep Navy #071426, Emergency Red #C83232, Creature Eye #D91F3D
uniform float vignette_strength : hint_range(0.0, 1.5) = 0.56;
uniform float danger_intensity : hint_range(0.0, 1.0) = 0.0;
uniform float damage_flash : hint_range(0.0, 1.0) = 0.0;
uniform float hiding_mask : hint_range(0.0, 1.0) = 0.0;
uniform float chase_motion : hint_range(0.0, 1.0) = 0.0;
uniform float brightness_offset : hint_range(-0.25, 0.30) = 0.0;
uniform float blackout_amount : hint_range(0.0, 1.0) = 0.0;
uniform float grain_strength : hint_range(0.0, 0.12) = 0.022;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

void fragment() {
	vec2 uv = UV;
	vec2 centered = uv - vec2(0.5);
	float dist = length(centered * vec2(1.16, 1.0));

	// Cold midnight shadow vignette (#030508)
	float vig = smoothstep(0.30, 0.88, dist) * vignette_strength;

	// Dynamic chase adrenaline pulse + speed streaks on screen edges
	float beat = 0.52 + 0.48 * sin(TIME * (6.2 + danger_intensity * 7.5));
	float angle = atan(centered.y, centered.x);
	float streak = pow(abs(sin(angle * 18.0 + TIME * 6.0)), 4.0) * smoothstep(0.36, 0.78, dist) * chase_motion * 0.28;
	float danger_edge = smoothstep(0.26, 0.84, dist) * danger_intensity * beat * 0.72 + streak;
	float dmg_edge = smoothstep(0.14, 0.74, dist) * damage_flash * 0.94;

	float g = (hash(uv * 520.0 + fract(TIME * 17.3)) - 0.5) * grain_strength;

	vec3 col = vec3(0.012, 0.020, 0.032); // #030508
	float alpha = clamp(vig + abs(g), 0.0, 0.86);

	// Blend Emergency Red (#C83232) & Creature Crimson (#D91F3D)
	float red_mix = clamp(danger_edge + dmg_edge, 0.0, 0.92);
	col = mix(col, vec3(0.784, 0.196, 0.196), clamp(red_mix * 1.25, 0.0, 1.0));
	alpha = clamp(max(alpha, red_mix), 0.0, 0.94);

	// Subtle brightness adjustment (screen brightness setting!)
	if (brightness_offset > 0.005) {
		col = mix(col, vec3(0.85, 0.93, 0.98), clamp(brightness_offset * 0.45, 0.0, 0.22));
		alpha = max(0.0, alpha - brightness_offset * 0.55);
	} else if (brightness_offset < -0.005) {
		alpha = clamp(alpha + abs(brightness_offset) * 0.85, 0.0, 0.92);
	}

	// Hiding peep-view frame (damaged ambulance / storage room / tunnel peek slit)
	if (hiding_mask > 0.01) {
		float top_bottom = step(0.29, abs(uv.y - 0.5));
		float side_frame = step(0.37, abs(uv.x - 0.5));
		float slats = smoothstep(0.45, 0.55, abs(sin((uv.y - 0.5) * 42.0))) * step(0.14, abs(uv.y - 0.5));
		float mask = clamp(max(max(top_bottom * 0.96, side_frame * 0.95), slats * 0.82), 0.0, 0.97);
		col = mix(col, vec3(0.012, 0.020, 0.032), mask * hiding_mask);
		alpha = max(alpha, mask * hiding_mask);
	}

	// Generator puzzle wrong-switch electrical blackout
	if (blackout_amount > 0.01) {
		col = mix(col, vec3(0.01, 0.015, 0.025), blackout_amount);
		alpha = max(alpha, blackout_amount * 0.96);
	}

	COLOR = vec4(col, alpha);
}
