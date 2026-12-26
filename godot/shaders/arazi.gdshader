// Edin — Arazi: kum, patika, çimen ve kaya dokularını pişirilmiş karışım haritasına göre harmanlar.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D karisim : filter_linear_mipmap, repeat_disable;   // R patika, G bitki, B kaya, A çevresel gölge
uniform sampler2D arazi_n : filter_linear_mipmap, repeat_disable;   // RG eğim, B su derinliği
uniform sampler2D kum : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D patika : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cimen : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D kaya : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D kum_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D patika_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D kaya_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D gurultu : filter_linear_mipmap, repeat_enable;
uniform sampler2D su : filter_linear_mipmap, repeat_enable;
uniform float alan = 360.0;       // haritanın kapladığı kenar (m)
uniform float bas = -180.0;       // sol üst köşe (dünya)
uniform float su_y = -0.42;
uniform bool ayrinti = true;      // düşük kalitede kapalı: normal haritaları okunmaz
uniform vec3 ton_kum = vec3(1.0);
uniform vec3 ton_cimen = vec3(1.0);
uniform vec3 ton_patika = vec3(1.0);
uniform vec3 ton_kaya = vec3(1.0);
uniform float gri = 0.0;
uniform vec3 isilti = vec3(0.0);     // Derin Edin: yosun damarlarının ışığı
uniform float kuru = 0.0;            // Kuraklık Çağı: nehir yatağında çatlak çamur
varying vec3 wp;
float catlak(vec2 p) {                // hücre sınırına uzaklık (ucuz Voronoi)
	vec2 g = floor(p); vec2 f = fract(p); float a = 8.0; float b = 8.0;
	for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) { vec2 o = vec2(float(i), float(j)); vec2 h = fract(sin(vec2(dot(g + o, vec2(127.1, 311.7)), dot(g + o, vec2(269.5, 183.3)))) * 43758.5); float d = length(o + h - f); if (d < a) { b = a; a = d; } else if (d < b) b = d; }
	return b - a;
}
void vertex() { wp = VERTEX; }
void fragment() {
	vec2 uv = (wp.xz - bas) / alan;
	vec4 k = texture(karisim, uv);
	vec3 an = texture(arazi_n, uv).rgb;
	vec3 n = normalize(vec3(an.r * 2.0 - 1.0, 0.0, an.g * 2.0 - 1.0) + vec3(0.0, sqrt(max(0.02, 1.0 - dot(an.rg * 2.0 - 1.0, an.rg * 2.0 - 1.0))), 0.0));
	vec3 g = texture(gurultu, wp.xz * 0.011).rgb;
	vec3 g2 = texture(gurultu, wp.xz * 0.07).rgb;
	vec2 u1 = wp.xz * 0.21;
	vec3 ck = mix(texture(kum, u1).rgb, texture(kum, vec2(-u1.y, u1.x) * 0.37).rgb, 0.45);
	vec3 cp = texture(patika, wp.xz * 0.36).rgb;
	vec3 cc = texture(cimen, wp.xz * 0.3).rgb; cc = mix(cc, vec3(max(cc.r, cc.g) * 0.9), gri);
	vec2 ux = abs(n.x) > abs(n.z) ? wp.zy : wp.xy;
	float dik = smoothstep(0.45, 0.8, 1.0 - n.y + 0.25 * k.b);
	vec2 ud = ux * vec2(0.075, 0.045);
	vec3 cr = mix(texture(kaya, wp.xz * 0.09).rgb, texture(kaya, ud).rgb, dik) * mix(0.72, 1.3, texture(gurultu, ux * vec2(0.02, 0.11)).g);
	// yükseklik duyarlı geçişler: dokunun parlaklığı kenarı belirler
	float mp = smoothstep(0.25, 0.75, k.r + (cp.g - 0.45) * 0.55);
	float mc = smoothstep(0.3, 0.7, k.g + (g2.g - 0.5) * 0.7 + (cc.g - 0.4) * 0.5);
	float mr = smoothstep(0.3, 0.7, k.b + (cr.g - 0.4) * 0.5);
	cp *= ton_patika; cc *= ton_cimen; cr *= ton_kaya; ck *= ton_kum;
	vec3 c = ck * mix(vec3(0.93, 0.90, 0.86), vec3(1.05, 1.0, 0.93), g.r);
	c = mix(c, c * vec3(0.80, 0.74, 0.70), smoothstep(0.52, 0.72, g.b * 0.5 + g2.r * 0.5) * 0.55);
	c = mix(c, cc * mix(vec3(0.88, 0.94, 0.80), vec3(1.25, 1.10, 0.82), g.g), mc);
	c = mix(c, cp, mp);
	c = mix(c, cr * mix(vec3(0.9), vec3(1.08, 1.0, 0.94), g.b), mr);
	if (kuru > 0.5 && wp.y < -0.5) { float y = smoothstep(-0.5, -1.1, wp.y); float q = smoothstep(0.02, 0.13, catlak(wp.xz * 0.62 + g2.rg * 0.35)); c = mix(c, vec3(0.50, 0.39, 0.28) * mix(0.8, 1.15, g.r) * mix(0.42, 1.0, q), y); }
	float islak = smoothstep(su_y + 0.42, su_y + 0.05, wp.y);
	c *= mix(1.0, 0.52, islak);
	float dip = clamp((su_y - wp.y) * 1.2, 0.0, 1.0);
	float kos = texture(su, wp.xz * 0.16 + TIME * 0.02).b * texture(su, wp.zx * 0.13 - TIME * 0.017).b;
	EMISSION = vec3(0.35, 0.6, 0.5) * kos * dip * (1.0 - dip * 0.8) * 0.9;
	if (isilti.g > 0.0) { float dm = 1.0 - smoothstep(0.0, 0.055, abs(g2.r - 0.5)); EMISSION += isilti * dm * mc * (1.0 - mp) * smoothstep(0.42, 0.62, g.b) * (0.55 + 0.45 * sin(TIME * 0.9 + g.r * 30.0)); }
	vec3 nn = n;
	if (ayrinti) {
		vec2 d = (texture(kum_n, u1).xy - 0.5) * (1.0 - mc * 0.6) * 0.9;
		d = mix(d, (texture(patika_n, wp.xz * 0.36).xy - 0.5) * 1.3, mp);
		vec2 dr = texture(kaya_n, dik > 0.5 ? ud : wp.xz * 0.09).xy - 0.5;
		vec3 er = dik > 0.5 ? (abs(n.x) > abs(n.z) ? vec3(0.0, dr.y, dr.x) : vec3(dr.x, dr.y, 0.0)) : vec3(dr.x, 0.0, -dr.y);
		nn = normalize(n + mix(vec3(d.x, 0.0, -d.y), er * 1.8, mr) * 1.3);
	}
	ALBEDO = c * mix(0.45, 1.0, k.a);
	AO = k.a; AO_LIGHT_AFFECT = 0.25;
	NORMAL = normalize((VIEW_MATRIX * vec4(nn, 0.0)).xyz);
	ROUGHNESS = mix(0.95, 0.35, islak);
	SPECULAR = mix(0.15, 0.5, islak);
}
