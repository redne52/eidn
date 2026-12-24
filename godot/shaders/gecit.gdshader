// Edin — Ruh Kapısı'nın yüzeyi: dönen lacivert-turkuaz ruh ışığı.
shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;
uniform sampler2D gurultu : filter_linear_mipmap, repeat_enable;
uniform vec3 renk : source_color = vec3(0.10, 0.52, 0.95);
void fragment() {
	vec2 p = (UV - vec2(0.5, 0.42)) * vec2(1.0, 1.55); float r = length(p); float a = atan(p.y, p.x);
	float s = texture(gurultu, vec2(a * 0.159 + r * 0.9 - TIME * 0.05, r * 0.9 - TIME * 0.11)).r;
	float s2 = texture(gurultu, vec2(a * 0.318 - r * 0.6 + TIME * 0.04, r * 1.7 - TIME * 0.2)).g;
	float g = pow(s * s2 * 2.4, 2.0);
	vec3 c = renk * (0.16 + g * 1.7) + vec3(0.5, 0.9, 1.0) * pow(max(0.0, 1.0 - r * 1.7), 3.0) * 0.7 + vec3(1.0, 0.8, 0.4) * pow(g, 3.0) * 0.25;
	ALBEDO = c * 1.15; ALPHA = clamp(0.86 + g * 0.2, 0.0, 1.0);
}
