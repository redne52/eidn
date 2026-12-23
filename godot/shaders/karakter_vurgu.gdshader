// Edin — Karakter üst katmanı: vuruş parlaması, kenar ışığı ve ölümde küllere dönüşme.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;
uniform vec4 renk : source_color = vec4(1.0, 0.95, 0.85, 1.0);
uniform float guc = 0.0;
uniform float kenar = 0.0;
void fragment() {
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	ALBEDO = renk.rgb * (guc + kenar * f);
	ALPHA = clamp(guc + kenar * f, 0.0, 1.0);
}
