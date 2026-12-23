// Edin — Bitki: rüzgârda salınır, oyuncunun çevresinde yana yatar, ışığı arkadan geçirir.
shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
uniform sampler2D doku : source_color, filter_linear_mipmap;
uniform float salinim = 0.12;
uniform float boy = 1.0;           // salınımın tam olduğu yükseklik
uniform vec3 ton : source_color = vec3(1.0);
uniform float gri = 0.0;             // doku yeşili griye çekilir, renk tondan gelir
uniform vec3 isik = vec3(0.0);       // ışıyan yapraklar (Derin Edin)
uniform float dik_normal = 1.0;     // 1: normal yukarı (çimen), 0: modelin kendi normali
global uniform vec3 oyuncu_poz;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 o = MODEL_MATRIX[3].xyz;
	float k = clamp(VERTEX.y / boy, 0.0, 1.5); k *= k;
	float f = sin(TIME * 1.7 + o.x * 0.35 + o.z * 0.22) + 0.5 * sin(TIME * 3.9 + o.x * 1.3 + w.z * 0.8);
	vec3 ek = vec3(f, 0.0, f * 0.55) * salinim * k;
	vec2 fark = w.xz - oyuncu_poz.xz; float u = length(fark);
	ek.xz += fark / max(u, 0.05) * smoothstep(1.5, 0.3, u) * 0.5 * k * dik_normal;
	VERTEX += (inverse(MODEL_MATRIX) * vec4(ek, 0.0)).xyz;
	if (dik_normal > 0.5) NORMAL = normalize((inverse(MODEL_MATRIX) * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}
void fragment() {
	vec4 t = texture(doku, UV); t.rgb = mix(t.rgb, vec3(max(t.g, t.r) * 0.9), gri);
	ALBEDO = t.rgb * ton * COLOR.rgb * mix(1.0, mix(0.78, 1.12, 1.0 - UV.y), dik_normal);
	// kameraya çok yakın yapraklar noktalı saydamlaşır (görüşü kapatmaz)
	float yakin = smoothstep(2.0, 5.0, -VERTEX.z); vec2 px = FRAGCOORD.xy;
	if (yakin < fract(52.9829189 * fract(dot(px, vec2(0.06711056, 0.00583715)))) + 0.001) discard;
	ALPHA = t.a; ALPHA_SCISSOR_THRESHOLD = 0.42;
	if (dik_normal > 0.5) NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	EMISSION = isik * t.rgb * (1.2 - UV.y * dik_normal);
	BACKLIGHT = vec3(0.32, 0.30, 0.10);
	ROUGHNESS = 1.0;
}
