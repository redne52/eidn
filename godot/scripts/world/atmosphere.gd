# Edin — Işık ve görüntü: gün batımı göğü, güneş, dolgu ışığı, sis, parlama, renk. Kalite kademesi (düşük/orta/yüksek)
# ayarlardan gelir; "oto" cihazın kare hızını izleyip çözünürlük ve kaliteyi kendisi ayarlar (hedef: telefonda 30+ FPS).
class_name EdinAtmosphere
extends Node

signal quality_changed(q: int)
var env: Environment
var sun: DirectionalLight3D
var fill: DirectionalLight3D
var V := {}
var flash := 0.0                  # uzak şimşek
var _next_flash := 6.0
var sky_mat: ShaderMaterial
signal thunder
var level := -1
var auto := true
var _acc := 0.0
var _frames := 0
var _good := 0
var scale3d := 1.0

func setup(we: WorldEnvironment, s: DirectionalLight3D, v: Dictionary) -> void:
	V = v; sun = s
	fill = DirectionalLight3D.new(); fill.rotation_degrees = Vector3(-32, 140, 0); fill.light_specular = 0.6; fill.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY; add_child(fill)
	env = Environment.new(); we.environment = env; sky_mat = EdinMaterials.shader_mat("gok", {"gurultu": EdinMaterials.tex("gurultu")})
	apply_view(v)
	apply_setting()

## Bölgenin (ya da iniş katının) ışığı, göğü ve sisi; sahne açıkken de değiştirilebilir
func apply_view(v: Dictionary) -> void:
	V = v; var c := func(a) -> Color: return Color(a[0], a[1], a[2])
	sun.rotation_degrees = Vector3(v["gunes"][0], v["gunes"][1], 0); sun.light_color = c.call(v["gunes"][2]); sun.light_energy = v["gunes"][3]; sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 48.0; sun.shadow_bias = 0.05; sun.shadow_normal_bias = 1.4; sun.shadow_opacity = 0.88; sun.directional_shadow_fade_start = 0.75
	fill.light_color = c.call(v["dolgu"][0]); fill.light_energy = v["dolgu"][1]
	for k in v["gok"]: sky_mat.set_shader_parameter(k, c.call(v["gok"][k]) if v["gok"][k] is Array else v["gok"][k])
	var sky := Sky.new(); sky.sky_material = sky_mat; sky.radiance_size = Sky.RADIANCE_SIZE_64; sky.process_mode = Sky.PROCESS_MODE_QUALITY
	env.background_mode = Environment.BG_SKY; env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = c.call(v["ortam"][0]); env.ambient_light_energy = v["ortam"][1]
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC; env.tonemap_exposure = v["poz"]; env.tonemap_white = 4.0
	env.fog_enabled = true; env.fog_light_color = c.call(v["sis"][0]); env.fog_density = v["sis"][1]; env.fog_sky_affect = 0.0; env.fog_sun_scatter = 0.25; env.fog_aerial_perspective = 0.35
	env.glow_enabled = true; env.glow_intensity = v["parlama"]; env.glow_strength = 0.95; env.glow_bloom = 0.04; env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT; env.glow_hdr_threshold = 1.0
	env.adjustment_enabled = true; env.adjustment_contrast = 1.07; env.adjustment_saturation = v["doygun"]

func apply_setting() -> void:
	var k: String = EdinSettings.g("kalite")
	auto = k == "oto"
	scale3d = 1.0
	set_level({"dusuk": 0, "orta": 1, "yuksek": 2}.get(k, 1 if OS.has_feature("mobile") else 2))

func set_level(q: int) -> void:
	level = clampi(q, 0, 2)
	var vp := get_viewport()
	vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][level]
	env.glow_enabled = level > 0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if level == 2 else DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = [26.0, 38.0, 60.0][level]
	fill.visible = level > 0
	_scale()
	quality_changed.emit(level)

func _scale() -> void: get_viewport().scaling_3d_scale = clampf([0.62, 0.8, 1.0][level] * scale3d, 0.5, 1.0)

## Bozkır: ufukta şimşek; gök ve dolgu ışığı kısa süre parlar, gök gürültüsü gecikmeyle gelir
func _storm(dt: float) -> void:
	_next_flash -= dt
	if _next_flash <= 0.0: _next_flash = randf_range(9.0, 24.0); flash = randf_range(0.6, 1.0); get_tree().create_timer(randf_range(0.8, 2.2)).timeout.connect(func(): thunder.emit())
	if flash > 0.0: flash = maxf(0.0, flash - dt * 1.8); var f := flash * (0.6 + 0.4 * sin(flash * 40.0)); sky_mat.set_shader_parameter("simsek", f); fill.light_energy = float(V["dolgu"][1]) + f * 1.6

func _process(dt: float) -> void:
	if V.get("simsek", false): _storm(dt)
	if not auto or Engine.time_scale < 0.9 or DisplayServer.get_name() == "headless": return
	_acc += dt; _frames += 1
	if _acc < 2.5: return
	var fps := _frames / _acc; _acc = 0.0; _frames = 0
	if fps < 33.0:
		_good = 0
		if scale3d > 0.8: scale3d -= 0.1; _scale()
		elif level > 0: scale3d = 1.0; set_level(level - 1)
	elif fps > 56.0 and scale3d < 1.0:
		_good += 1
		if _good >= 4: scale3d = minf(1.0, scale3d + 0.1); _good = 0; _scale()
