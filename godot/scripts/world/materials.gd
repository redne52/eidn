# Edin — Ortak malzemeler. Modellerdeki malzeme adları (kerpic, sirli, tas…) burada oyun malzemesine bağlanır;
# aynı malzemeyi paylaşan nesneler telefonda az durum değişikliğiyle çizilir. Sayılar görseldir, oyun kuralı değildir.
class_name EdinMaterials
extends RefCounted

const TEX := "res://assets/tex/"
static var _cache := {}
const DOKU := {   # ad: [doku, ton, pürüz, metal, normal gücü]
	"kerpic": ["kerpic", Color(1.0, 0.97, 0.92), 0.92, 0.0, 1.0], "sirli": ["sirli", Color(1.05, 1.05, 1.05), 0.32, 0.05, 0.8],
	"tas": ["tas", Color.WHITE, 0.9, 0.0, 1.0], "kaya": ["kaya", Color(1.0, 0.95, 0.9), 0.95, 0.0, 1.2], "ahsap": ["ahsap", Color.WHITE, 0.85, 0.0, 1.0],
	"govde": ["govde", Color.WHITE, 0.95, 0.0, 1.2], "tunc": ["tunc", Color(1.1, 1.0, 0.9), 0.42, 0.7, 0.8], "altin": ["tunc", Color(1.7, 1.35, 0.62), 0.32, 0.75, 0.5],
	"patika": ["patika", Color(0.95, 0.92, 0.88), 0.95, 0.0, 1.0], "hasir": ["ahsap", Color(1.7, 1.55, 1.1), 0.95, 0.0, 0.6], "deri": ["pul", Color(1.0, 0.98, 0.95), 0.5, 0.0, 1.3], "kil": ["tas", Color(1.0, 0.62, 0.42), 0.85, 0.0, 0.6]}
const DUZ := {"koyu": Color(0.06, 0.045, 0.04), "bez": Color(0.80, 0.68, 0.50), "bez_kirmizi": Color(0.55, 0.10, 0.07), "yesil": Color(0.32, 0.45, 0.16),
	"mantar_sap": Color(0.86, 0.80, 0.70), "et": Color(0.62, 0.20, 0.16), "kemik": Color(0.90, 0.85, 0.74), "boynuz": Color.WHITE, "tuy": Color.WHITE, "zar": Color.WHITE}
const ISIYAN := {"goz": [Color(1.0, 0.85, 0.25), 3.0], "kor": [Color(1.0, 0.42, 0.10), 2.6], "cicek": [Color(0.75, 0.95, 0.45), 0.5], "mantar": [Color(0.30, 0.75, 1.0), 1.5], "meyve": [Color(0.95, 0.42, 0.08), 0.25], "zehir": [Color(0.45, 1.0, 0.12), 1.8], "kil_isik": [Color(0.30, 0.66, 1.0), 2.4], "kor_mavi": [Color(0.22, 0.62, 1.0), 2.8]}
# bölgeye göre renk: ışıklı bitkiler yalnız Derin Edin'de; kerpiç ve taş gecede soğur
const BOLGE := {"derin": {"tas": Color(0.62, 0.70, 0.98), "kaya": Color(0.48, 0.52, 0.80), "kerpic": Color(0.60, 0.62, 0.90), "govde": Color(0.55, 0.55, 0.80), "patika": Color(0.62, 0.66, 0.95)}, "bozkir": {"kaya": Color(0.95, 0.84, 0.78)}}
static var zone := "kiyi"
static var look := {}

## Bölge değişince malzemeler o bölgenin tonlarıyla yeniden kurulur (sahne yüklenmeden önce çağrılır)
static var _age := ""
static func set_zone(id: String, v: Dictionary, age := "") -> void:
	if id != zone or age != _age: _cache.clear()
	zone = id; _age = age; look = v

static func arr(a) -> Color: return Color(a[0], a[1], a[2])

static func tex(n: String) -> Texture2D: return load(TEX + n + ".png")

static func shader_mat(path: String, params := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/%s.gdshader" % path)
	for k in params: m.set_shader_parameter(k, params[k])
	return m

static func plant(name: String, sway: float, h: float, tint: Color, up: float) -> ShaderMaterial:
	if not _cache.has(name): _cache[name] = shader_mat("bitki", {"doku": tex("bitki"), "salinim": sway, "boy": h, "ton": tint, "dik_normal": up}); _cache[name].set_shader_parameter("gri", float(look.get("gri", 0.0))); _cache[name].resource_name = name
	return _cache[name]

static func by_name(n: String) -> Material:
	if _cache.has(n): return _cache[n]
	var out: Material
	if n == "portal": out = shader_mat("gecit", {"gurultu": tex("gurultu")})
	elif n == "yaprak": return plant("yaprak", 0.16, 6.5, arr(look.get("yaprak", [1.0, 0.93, 0.85])), 0.0)
	elif n == "yaprak_isik": out = plant(n, 0.14, 8.0, Color(0.25, 0.75, 0.95), 0.0); (out as ShaderMaterial).set_shader_parameter("isik", Vector3(0.12, 0.85, 1.15)); return out
	else:
		var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true
		if DOKU.has(n):
			var d: Array = DOKU[n]
			m.albedo_texture = tex(d[0]); m.albedo_color = d[1]; m.roughness = d[2]; m.metallic = d[3]
			m.normal_enabled = true; m.normal_texture = tex(d[0] + "_n"); m.normal_scale = d[4]
			m.metallic_specular = 0.3
			if n in ["govde", "ahsap", "kerpic", "tas", "kaya"]:   # kameraya giren gövde noktalı saydamlaşır
				m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER; m.distance_fade_min_distance = 1.2; m.distance_fade_max_distance = 3.2
		elif ISIYAN.has(n):
			m.albedo_color = ISIYAN[n][0]; m.emission_enabled = true; m.emission = ISIYAN[n][0]; m.emission_energy_multiplier = ISIYAN[n][1]; m.vertex_color_use_as_albedo = false
		elif DUZ.has(n):
			m.albedo_color = DUZ[n]; m.roughness = 0.95; m.metallic_specular = 0.1
			if n == "boynuz": m.roughness = 0.42; m.metallic_specular = 0.45
			elif n in ["tuy", "zar"]: m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.backlight_enabled = true; m.backlight = Color(0.30, 0.10, 0.05) if n == "zar" else Color(0.08, 0.07, 0.06)
			if n.begins_with("bez"): m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.backlight_enabled = true; m.backlight = DUZ[n] * 0.5
		elif n == "kristal": m.albedo_color = Color(0.42, 0.55, 1.0); m.roughness = 0.12; m.metallic_specular = 0.8; m.emission_enabled = true; m.emission = Color(0.16, 0.34, 1.0); m.emission_energy_multiplier = 1.1; m.rim_enabled = true; m.rim = 0.8
		elif n == "mantar_deri": m.albedo_color = Color(0.36, 0.50, 0.85); m.roughness = 0.55; m.emission_enabled = true; m.emission = Color(0.08, 0.42, 0.62); m.emission_energy_multiplier = 0.65; m.backlight_enabled = true; m.backlight = Color(0.1, 0.4, 0.5)
		else: return null
		if BOLGE.has(zone) and BOLGE[zone].has(n): m.albedo_color *= BOLGE[zone][n]
		out = m
	out.resource_name = n; _cache[n] = out     # ad korunur: bölge değişince aynı yüzey yeniden bağlanabilir
	return out

## GLB sahnesindeki yüzeylere ad eşleşmesiyle ortak malzemeleri takar
static func apply(root: Node) -> void:
	var list := root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D: list.append(root)
	for mi in list: mesh_materials(mi.mesh)

static func mesh_materials(mesh: Mesh) -> void:
	for i in mesh.get_surface_count():
		var old := mesh.surface_get_material(i)
		if old == null: continue
		var m := by_name(old.resource_name)
		if m: mesh.surface_set_material(i, m)
