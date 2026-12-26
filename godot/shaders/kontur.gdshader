// Edin — Yaratık konturu: gövdenin ters yüzü ekranda sabit kalınlıkta genişletilir. Siluet kumda da gecede de zeminden ayrılır.
shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, fog_disabled;
uniform vec4 renk : source_color = vec4(0.05, 0.03, 0.02, 1.0);
uniform float kalin = 0.0017;    // ekran yüksekliğine oranla
void vertex() {
	vec4 c = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec2 n = (PROJECTION_MATRIX * vec4(normalize(MODELVIEW_NORMAL_MATRIX * NORMAL), 0.0)).xy;
	float l = length(n);
	float w = kalin * 2.0 * min(c.w, 26.0);          // uzakta incelir, küçük siluet boğulmaz
	if (l > 0.0001) c.xy += n / l * w * vec2(VIEWPORT_SIZE.y / VIEWPORT_SIZE.x, 1.0);
	POSITION = c;
}
void fragment() { ALBEDO = renk.rgb; }
