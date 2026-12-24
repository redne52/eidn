// Edin — Yerdeki uyarı alanı: kenar çizgisi, dolan kısım ve akan çizgiler. sekil: 0 çizgi, 1 koni, 2 daire, 3 halka.
shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;
uniform float dolum = 0.0;
uniform vec2 boyut = vec2(2.2, 4.5);   // m; yuvarlaklarda çap
uniform int sekil = 0;
uniform float aci = 1.2;               // koni: yarım açı (radyan)
uniform float ic = 0.0;                // halka: iç yarıçap / dış yarıçap
uniform vec3 renk : source_color = vec3(1.0, 0.16, 0.05);
void fragment() {
	float e; float yol; float serit;       // kenara uzaklık (m), dolum ekseni 0..1, akan desen
	if (sekil == 0) {
		vec2 m = min(UV, 1.0 - UV) * boyut; e = min(m.x, m.y); yol = UV.y; serit = (UV.y * boyut.y + abs(UV.x - 0.5) * boyut.x * 0.8) * 1.1;
	} else {
		vec2 p = (UV - 0.5) * 2.0; float r = length(p); float R = boyut.x * 0.5; e = (1.0 - r) * R; yol = r; serit = r * R * 1.1;
		if (sekil == 1) { float a = abs(atan(p.x, p.y)); e = min(e, sin(clamp(aci - a, -1.5, 1.5)) * r * R); }
		else if (sekil == 3) { e = min(e, (r - ic) * R); yol = (r - ic) / max(0.01, 1.0 - ic); }
		if (e < 0.0) discard;
	}
	float kenar = smoothstep(0.10, 0.03, e) + smoothstep(0.55, 0.0, e) * 0.35;
	float dolu = step(yol, dolum); float on = smoothstep(0.07, 0.0, abs(yol - dolum)) * step(0.01, dolum);
	float ok = smoothstep(0.35, 0.5, fract(serit - TIME * 2.0)) * 0.16;
	ALBEDO = mix(renk, vec3(1.0, 0.75, 0.3), on);
	ALPHA = clamp(kenar * 0.85 + dolu * 0.36 + 0.12 + ok + on, 0.0, 0.95);
}
