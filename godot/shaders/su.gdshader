// Edin — Fırat ve kanallar: akış, kıyı köpüğü, derinlik rengi. Derinlik dokusu okumaz (telefon dostu): derinlik pişirilmiş haritadan.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, specular_schlick_ggx, shadows_disabled;
uniform sampler2D arazi_n : filter_linear, repeat_disable;
uniform sampler2D su : filter_linear_mipmap, repeat_enable;
uniform float alan = 360.0;
uniform float bas = -180.0;
uniform vec3 sig : source_color = vec3(0.30, 0.56, 0.52);
uniform vec3 derin : source_color = vec3(0.02, 0.17, 0.27);
uniform vec3 gok : source_color = vec3(0.98, 0.72, 0.50);
uniform float alcak = 0.0;     // eksi: yükselen su (tufan), 0..1 = 0..3 m
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float d = texture(arazi_n, (wp.xz - bas) / alan).b - alcak;    // 0..1 = 0..3 m
	if (d <= 0.0) discard;
	vec2 a = wp.xz * 0.055 + vec2(0.004, 0.035) * TIME;
	vec2 b = wp.xz * 0.12 + vec2(-0.012, 0.05) * TIME;
	vec3 t1 = texture(su, a).rgb; vec3 t2 = texture(su, b + (t1.rg - 0.5) * 0.12).rgb;
	vec2 nn = (t1.rg + t2.rg - 1.0) * mix(0.35, 0.8, clamp(d * 2.5, 0.0, 1.0));
	vec3 n = normalize(vec3(nn.x, 1.0, -nn.y));
	vec3 v = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float fr = pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 4.0);
	float dd = clamp(d * 1.7, 0.0, 1.0);
	vec3 c = mix(sig, derin, sqrt(dd));
	float kop = smoothstep(0.075, 0.0, d + (t2.b - 0.4) * 0.05 + sin(TIME * 0.9 + wp.x * 0.35 + wp.z * 0.5) * 0.012);
	float cizgi = smoothstep(0.62, 0.95, t2.b * t1.b * 1.6) * 0.10 * dd;
	c = mix(c, vec3(0.95, 0.93, 0.84), clamp(kop * 0.6 + cizgi, 0.0, 1.0));
	ALBEDO = c;
	EMISSION = gok * fr * 0.30 + c * 0.10;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ROUGHNESS = 0.14; SPECULAR = 0.55; METALLIC = 0.0;
	ALPHA = clamp(mix(0.42, 0.93, smoothstep(0.02, 0.45, d)) + kop * 0.4, 0.0, 1.0) * smoothstep(0.0, 0.008, d);
}
