shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled;

uniform sampler2D sign_tex : source_color;
uniform vec4 glow_tint : source_color = vec4(0.212, 0.843, 0.831, 1.0); // #36D7D4
uniform float glow_strength : hint_range(0.0, 6.0) = 2.4;
uniform float flicker_amount : hint_range(0.0, 1.0) = 0.35;
uniform float flicker_seed : hint_range(0.0, 20.0) = 1.0;

void fragment() {
	vec4 tex = texture(sign_tex, UV);
	float f = sin(TIME * 11.5 + flicker_seed) * sin(TIME * 27.3 + flicker_seed * 2.1);
	float blink = 1.0 - step(0.80, f) * flicker_amount;
	ALBEDO = tex.rgb * 0.35;
	EMISSION = tex.rgb * glow_tint.rgb * glow_strength * blink;
	ROUGHNESS = 0.25;
	ALPHA = tex.a;
}
