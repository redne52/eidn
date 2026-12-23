// Edin — Gün batımı göğü: sıcak ufuk, lacivert tepe, güneş ve akan bulutlar.
shader_type sky;
uniform sampler2D gurultu : filter_linear_mipmap, repeat_enable;
uniform vec3 tepe : source_color = vec3(0.13, 0.26, 0.50);
uniform vec3 orta : source_color = vec3(0.50, 0.58, 0.66);
uniform vec3 ufuk : source_color = vec3(0.98, 0.72, 0.46);
uniform vec3 yer : source_color = vec3(0.55, 0.42, 0.30);
void sky() {
	float y = EYEDIR.y;
	vec3 c = mix(ufuk, orta, smoothstep(0.0, 0.22, y)); c = mix(c, tepe, smoothstep(0.15, 0.75, y));
	float s = max(0.0, dot(EYEDIR, LIGHT0_DIRECTION));
	c += vec3(1.0, 0.55, 0.22) * pow(s, 6.0) * 0.38 + vec3(1.0, 0.8, 0.5) * pow(s, 64.0) * 0.5;
	if (y > 0.01) {
		vec2 p = EYEDIR.xz / (y + 0.12);
		float b = texture(gurultu, p * 0.10 + TIME * 0.0012).r * 0.6 + texture(gurultu, p * 0.27 - TIME * 0.0018).g * 0.4;
		float m = smoothstep(0.50, 0.72, b) * smoothstep(0.01, 0.16, y);
		c = mix(c, mix(vec3(0.80, 0.52, 0.42), vec3(1.0, 0.86, 0.68), smoothstep(0.52, 0.8, b) + pow(s, 3.0) * 0.5), m * 0.72);
	}
	if (!AT_CUBEMAP_PASS) c += vec3(1.0, 0.86, 0.6) * smoothstep(0.9988, 0.9994, s) * 5.0;
	c = mix(c, yer, smoothstep(0.0, -0.18, y));
	COLOR = c;
}
