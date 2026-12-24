// Edin — Yerdeki uyarı alanı: kenar çizgisi, dolan kısım ve akan çizgiler.
shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;
uniform float dolum = 0.0;
uniform vec2 boyut = vec2(2.2, 4.5);
uniform vec3 renk : source_color = vec3(1.0, 0.16, 0.05);
void fragment() {
	vec2 m = min(UV, 1.0 - UV) * boyut; float e = min(m.x, m.y);
	float kenar = smoothstep(0.10, 0.03, e) + smoothstep(0.55, 0.0, e) * 0.35;
	float ic = step(UV.y, dolum); float on = smoothstep(0.07, 0.0, abs(UV.y - dolum)) * step(0.01, dolum);
	float ok = smoothstep(0.35, 0.5, fract((UV.y * boyut.y + abs(UV.x - 0.5) * boyut.x * 0.8) * 1.1 - TIME * 2.0)) * 0.16;
	ALBEDO = mix(renk, vec3(1.0, 0.75, 0.3), on);
	ALPHA = clamp(kenar * 0.85 + ic * 0.36 + 0.12 + ok + on, 0.0, 0.95);
}
