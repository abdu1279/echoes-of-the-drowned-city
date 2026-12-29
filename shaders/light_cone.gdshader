shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform vec4 beam_color : source_color = vec4(1.0, 0.88, 0.68, 0.24);
uniform float edge_power : hint_range(0.5, 6.0) = 2.4;
uniform float length_fade : hint_range(0.2, 4.0) = 1.6;
uniform float pulse_speed : hint_range(0.0, 6.0) = 0.6;
uniform float pulse_amount : hint_range(0.0, 0.4) = 0.06;

void fragment() {
	float fresnel = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), edge_power);
	float axial = pow(clamp(1.0 - UV.y, 0.0, 1.0), length_fade) * smoothstep(0.0, 0.12, UV.y);
	float pulse = 1.0 + sin(TIME * pulse_speed) * pulse_amount;
	float alpha = beam_color.a * fresnel * axial * pulse;
	ALBEDO = beam_color.rgb;
	ALPHA = clamp(alpha, 0.0, 0.55);
}
