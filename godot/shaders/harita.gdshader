// Edin — Mini harita: daire kırpma ve kenar yumuşatma.
shader_type canvas_item;
uniform vec2 merkez = vec2(0.5);
uniform float genis = 0.3;
uniform bool daire = true;
uniform bool kuru = false;   // Kuraklık Çağı: nehir yatağı
void fragment() {
	vec2 p = UV - 0.5; vec2 u = merkez + p * genis;
	vec4 c = texture(TEXTURE, u);
	if (kuru) c.rgb = mix(c.rgb, vec3(0.44, 0.34, 0.24) * (0.8 + c.g * 0.5), smoothstep(0.0, 0.08, c.b - c.r));
	if (u.x < 0.0 || u.y < 0.0 || u.x > 1.0 || u.y > 1.0) c = vec4(0.42, 0.33, 0.22, 1.0);
	float a = daire ? smoothstep(0.5, 0.485, length(p)) : 1.0;
	COLOR = vec4(c.rgb * (daire ? 1.0 - 0.35 * smoothstep(0.3, 0.5, length(p)) : 1.0), a);
}
