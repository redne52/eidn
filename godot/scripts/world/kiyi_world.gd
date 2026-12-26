# Edin — Bölge sahnesi (Kıyı, Bozkır, Derin Edin). Pişirilmiş arazi ve yerleşim (tools/art/bake_kiyi.py, bake_bolge.py ← data/<bölge>_layout.json) okunur:
# arazi parçaları, su, yapılar, bitkiler, ışıklar. Çarpışma, engele uzaklık ızgarasıyla (yürünebilirlik) çözülür:
# fizik gövdesi yok, telefonda çok ucuz. Dünya koordinatı = bölge koordinatı − 120.
class_name EdinKiyiWorld
extends Node3D

const HALF := 120.0
var zone := "kiyi"
var V := {}                    # görünüş (data/bolgeler.json)
var bake: Dictionary
var layout: Dictionary
var props: Array
var scatter: Dictionary
var grid := 0
var gstep := 2.0
var gorg := 0.0                # yükseklik ızgarasının ilk örneği (dünya)
var heights: PackedFloat32Array
var walk_n := 0
var walk: PackedByteArray      # işaretli bayt: engele uzaklık × 127/4 m
var ground_mat: ShaderMaterial
var grass_nodes := []
var lights := []               # titreşen ateş ışıkları
var cam_boxes := []            # kameranın içine girmemesi gereken yapılar: [merkez, yarım genişlik (x, z), yükseklik]
const SLAB := {"ruh_kapisi": 1.7, "mavi_duvar": 1.5, "son_kapi": 1.8, "raf": 0.9}   # ince uzun yapılar: yarım derinlik
var visual := true
var tint := {}                 # çağın görünüşü (data/caglar.json → gorunum), build öncesi verilir
var dry := false               # Kuraklık Çağı: nehir yatağı yürünür (data/<bölge>/kurak.bin)
var _t := 0.0
var su_y := -0.42
const TALL := {"arsa": [3.9, 4.2], "zigurat": [23.5, 24.0], "ev": [3.9, 4.2], "harabe_a": [4.0, 3.0], "harabe_c": [4.0, 3.4], "ruh_kapisi": [6.6, 13.0], "lamassu": [3.8, 10.0], "magara": [3.6, 5.0], "kule": [4.2, 13.0], "yurt": [3.2, 3.8], "yuva": [5.6, 3.0], "istar_kapisi": [9.0, 15.0], "mavi_duvar": [4.1, 5.5], "kiskanu": [2.0, 9.0], "son_kapi": [6.0, 12.0], "raf": [2.0, 3.6]}
const BIG := ["zigurat", "ruh_kapisi", "lamassu", "kule", "istar_kapisi", "kiskanu", "son_kapi", "yuva"]

func line_color(foe := false) -> Color: var c: Array = V["kontur_hedef" if foe else "kontur"]; return Color(c[0], c[1], c[2])

static func zone_view(id: String) -> Dictionary: return JSON.parse_string(FileAccess.get_file_as_string("res://data/bolgeler.json"))[id]

func load_data() -> void:
	var DIR := "res://data/%s/" % zone; V = zone_view(zone)
	bake = JSON.parse_string(FileAccess.get_file_as_string(DIR + "bake.json"))
	layout = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s_layout.json" % zone))
	var pj: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "props.json"))
	props = pj["props"]; scatter = pj["scatter"]
	grid = int(bake["grid"]); gstep = float(bake["gridStep"]); gorg = float(bake["cell"]) * 0.5 - float(bake["pad"]) - HALF
	var raw := FileAccess.get_file_as_bytes(DIR + "arazi.bin")
	heights = raw.slice(0, grid * grid * 4).to_float32_array()
	walk_n = int(bake["walk"]); walk = raw.slice(grid * grid * 4)
	if dry: walk = FileAccess.get_file_as_bytes(DIR + "kurak.bin"); su_y = -99.0
	else: su_y = float(bake["water"])
	if zone == "kiyi":   # Kapı Şehri'nin arsaları: evlerin yerini sehir.gd doldurur
		for p in props: if p["k"] == "ev" and absf(float(p["x"]) - 120.0) < 25.0 and float(p["z"]) > 198.0: p["k"] = "arsa"

func build(with_visuals := true) -> void:
	visual = with_visuals
	load_data()
	for p in props:
		if TALL.has(p["k"]): _add_cam_box(p)
	if not visual: return
	if zone == "kat": V = V.duplicate(); V.merge(V["katlar"][0], true)
	if not tint.is_empty(): V = EdinCagView.tinted(V, tint, zone)
	EdinMaterials.set_zone(zone, V, tint.get("ad", "")); _build_ground(); _build_water(); _build_props(); _build_scatter()

# ---------------------------------------------------------------- zemin bilgisi (oynanış)
func height_at(x: float, z: float) -> float:
	var u := clampf((x - gorg) / gstep, 0.0, grid - 1.001); var v := clampf((z - gorg) / gstep, 0.0, grid - 1.001)
	var i := int(u); var j := int(v); var fu := u - i; var fv := v - j; var o := j * grid + i
	# arazi üçgenleriyle aynı bölme: (i,j)-(i+1,j+1) köşegeni
	var a := heights[o]; var d := heights[o + grid + 1]
	if fu > fv: return a + (heights[o + 1] - a) * fu + (d - heights[o + 1]) * fv
	return a + (d - heights[o + grid]) * fu + (heights[o + grid] - a) * fv

## Ayak basılan yükseklik: arazi, köprü üstünde tahtalar
func ground_y(x: float, z: float) -> float:
	return height_at(x, z)

func _w(i: int, j: int) -> float:
	var b := walk[clampi(j, 0, walk_n - 1) * walk_n + clampi(i, 0, walk_n - 1)]
	return (b if b < 128 else b - 256) * (4.0 / 127.0)

## En yakın engele uzaklık (m); negatif: engelin içinde
func walk_dist(x: float, z: float) -> float:
	var c := float(bake["cell"]); var u := (x + HALF) / c - 0.5; var v := (z + HALF) / c - 0.5
	var i := floori(u); var j := floori(v); var fu := u - i; var fv := v - j
	return lerpf(lerpf(_w(i, j), _w(i + 1, j), fu), lerpf(_w(i, j + 1), _w(i + 1, j + 1), fu), fv)

## Konumu yürünebilir alana iter (engel boyunca kayar). r: gövde yarıçapı
func resolve(p: Vector3, r := 0.55) -> Vector3:
	for k in 5:
		var d := walk_dist(p.x, p.z)
		if d >= r: break
		var g := Vector2(walk_dist(p.x + 0.4, p.z) - walk_dist(p.x - 0.4, p.z), walk_dist(p.x, p.z + 0.4) - walk_dist(p.x, p.z - 0.4))
		if g.length() < 0.0001: g = Vector2(-p.x, -p.z)
		g = g.normalized() * minf(r - d + 0.01, 1.0); p.x += g.x; p.z += g.y
	p.y = ground_y(p.x, p.z)
	return p

func can_stand(p: Vector3, r := 0.5) -> bool: return walk_dist(p.x, p.z) >= r

## Kameranın noktası bir yapının ya da arazinin içinde mi
func _add_cam_box(p: Dictionary) -> void:
	var c := Vector2(p["x"] - HALF, p["z"] - HALF); var r: float = TALL[p["k"]][0]; var top: float = TALL[p["k"]][1] + height_at(c.x, c.y)
	if p["k"] == "istar_kapisi":   # kemerin altından geçilir: yalnız iki kule engeldir
		for q in [-1, 1]: cam_boxes.append([c + Vector2(q * 6.4, 0), Vector2(2.8, 3.2), top])
		return
	var half := Vector2(r, SLAB.get(p["k"], r)); if absf(sin(float(p["yaw"]))) > 0.7: half = Vector2(half.y, half.x)
	cam_boxes.append([c, half, top])

func cam_blocked(p: Vector3) -> bool:
	if p.y < height_at(p.x, p.z) + 0.5: return true
	for b in cam_boxes:
		if p.y < b[2] and absf(p.x - b[0].x) < b[1].x and absf(p.z - b[0].y) < b[1].y: return true
	return false

func poi(id: String) -> Vector3:
	for p in layout["pois"]: if p["id"] == id: return on_ground(p["pos"])
	return Vector3.ZERO

func on_ground(a: Array) -> Vector3:
	return Vector3(a[0] - HALF, height_at(a[0] - HALF, a[1] - HALF), a[1] - HALF)

# ---------------------------------------------------------------- görüntü
func _build_ground() -> void:
	var T := EdinMaterials
	var pad := float(bake["pad"])
	ground_mat = T.shader_mat("arazi", {"karisim": load("res://assets/%s/karisim.png" % zone), "arazi_n": load("res://assets/%s/arazi_n.png" % zone),
		"kum": T.tex("kum"), "patika": T.tex("patika"), "cimen": T.tex("cimen"), "kaya": T.tex("kaya"), "kum_n": T.tex("kum_n"), "patika_n": T.tex("patika_n"),
		"kaya_n": T.tex("kaya_n"), "gurultu": T.tex("gurultu"), "su": T.tex("su"), "alan": HALF * 2 + pad * 2, "bas": -HALF - pad, "su_y": su_y, "kuru": 1.0 if dry else 0.0})
	ground_mat.set_shader_parameter("gri", float(V.get("gri", 0.0)))
	apply_view(V)
	var C := 20; var n := int(ceil(float(grid - 1) / C))
	for cj in n:
		for ci in n:
			var i1 := mini((ci + 1) * C, grid - 1); var j1 := mini((cj + 1) * C, grid - 1); var w := i1 - ci * C + 1; var h := j1 - cj * C + 1
			var vs := PackedVector3Array(); vs.resize(w * h); var ns := PackedVector3Array(); ns.resize(w * h); ns.fill(Vector3.UP)
			var idx := PackedInt32Array(); var k := 0
			for j in range(cj * C, j1 + 1):
				for i in range(ci * C, i1 + 1): vs[k] = Vector3(gorg + i * gstep, heights[j * grid + i], gorg + j * gstep); k += 1
			for j in h - 1:
				for i in w - 1: var o := j * w + i; idx.append_array([o, o + 1, o + w + 1, o, o + w + 1, o + w])
			var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = vs; a[Mesh.ARRAY_NORMAL] = ns; a[Mesh.ARRAY_INDEX] = idx
			var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); m.surface_set_material(0, ground_mat)
			var mi := MeshInstance3D.new(); mi.mesh = m; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)

## Zemin tonları (iniş katları sahne açıkken değiştirir)
func apply_view(v: Dictionary) -> void:
	V = v; for k in V["arazi"]: ground_mat.set_shader_parameter(k, _v3(V["arazi"][k]))

func _build_water() -> void:
	if float(bake["water"]) < -20.0 or dry: return   # susuz harita (Yedi Kat) ya da Kuraklık Çağı
	var pm := PlaneMesh.new(); pm.size = Vector2(360, 360)
	var mi := MeshInstance3D.new(); mi.mesh = pm; mi.position.y = su_y; mi.name = "Su"; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.material_override = EdinMaterials.shader_mat("su", {"arazi_n": load("res://assets/%s/arazi_n.png" % zone), "su": EdinMaterials.tex("su")}); add_child(mi)
	for k in V["su"]: mi.material_override.set_shader_parameter(k, _v3(V["su"][k]))

static func _v3(a: Array) -> Vector3: return Vector3(a[0], a[1], a[2])

static func model_scene(id: String) -> PackedScene:
	for p in ["res://assets/models/%s/%s.glb" % [id, id], "res://assets/props/%s.glb" % id]:   # Tripo modeli gelince o kullanılır
		if ResourceLoader.exists(p): return load(p)
	return null

static func model_mesh(id: String) -> Mesh:
	var s := model_scene(id)
	if s == null: return null
	var n := s.instantiate(); var l := n.find_children("*", "MeshInstance3D", true, false); if n is MeshInstance3D: l.append(n)
	var m: Mesh = l[0].mesh if l.size() > 0 else null; n.free()
	if m: EdinMaterials.mesh_materials(m)
	return m

## Kamerayla ejderha (ve hedefi) arasına giren ince uzun engeller saydamlaşır: örneği toplu çizimden çıkarılıp solan bir kopyayla değiştirilir
const INCE := {"sutun": [0.9, 6.5], "sutun_kirik": [0.9, 3.0], "hurma": [1.0, 7.0], "akasya": [2.2, 5.5], "kuru_agac": [1.0, 6.0], "sancak": [0.4, 5.5], "dikit_a": [1.0, 6.0], "dikit_b": [1.0, 6.0], "dev_mantar": [1.5, 5.0], "lamba": [0.5, 3.5], "kristal_a": [1.2, 4.5], "mavi_duvar_kirik": [3.0, 4.0]}
const SOLUK := 0.78
var occ := []

func _between(o: Dictionary, a: Vector3, b: Vector3) -> bool:
	var d := Vector2(b.x - a.x, b.z - a.z); var l2 := d.length_squared()
	if l2 < 1.0: return false
	var t := (Vector2(o.at.x - a.x, o.at.z - a.z)).dot(d) / l2
	if t < -0.05 or t > 0.93: return false
	return absf(Vector2(o.at.x - a.x, o.at.z - a.z).cross(d)) / sqrt(l2) < o.r + 0.7 and lerpf(a.y, b.y, t) < o.at.y + o.top

## Solabilen kopya: Mobile çizicide GeometryInstance3D.transparency çalışmadığı için malzemeler çoğaltılır; yaprak gölgelendiricisinin yerine aynı dokulu saydam malzeme geçer
func _ghost(mesh: Mesh) -> MeshInstance3D:
	var n := MeshInstance3D.new(); n.mesh = mesh; var mats := []
	for i in mesh.get_surface_count():
		var src := mesh.surface_get_material(i); var m: StandardMaterial3D
		if src is StandardMaterial3D: m = src.duplicate(); m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_DISABLED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
		else: m = StandardMaterial3D.new(); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.albedo_texture = src.get_shader_parameter("doku") if src is ShaderMaterial else null; m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.vertex_color_use_as_albedo = true; m.roughness = 1.0
		mats.append(m); n.set_surface_override_material(i, m)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; var g := MeshInstance3D.new(); g.mesh = mesh; g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY; n.add_child(g)   # gölge özgün malzemeyle kalır
	n.set_meta("mats", mats); return n

func fade_occluders(eye: Vector3, points: Array, dt: float) -> void:
	for o in occ:
		var want := 0.0
		if absf(o.at.x - eye.x) < 22.0 and absf(o.at.z - eye.z) < 22.0:
			for q in points: if _between(o, eye, q): want = SOLUK; break
		if want == 0.0 and o.node == null: continue
		if o.node == null:
			o.node = _ghost(o.mm.mesh); o.node.transform = o.xf; o.a = 0.0; add_child(o.node); o.mm.set_instance_transform(o.i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), o.xf.origin))
		o.a = move_toward(o.a, want, dt * 3.5)
		for m in o.node.get_meta("mats"): m.albedo_color.a = 1.0 - o.a
		if want == 0.0 and o.a <= 0.0: o.node.queue_free(); o.node = null; o.mm.set_instance_transform(o.i, o.xf)

func _build_props() -> void:
	var groups := {}
	for p in props:
		if p["k"] in ["sandik", "tablet", "arsa"]: continue    # etkileşimli: explore.gd kurar
		var key: String = p["k"] + ("" if p["k"] in BIG else "|%d|%d" % [int(p["x"] / 48.0), int(p["z"] / 48.0)])
		if not groups.has(key): groups[key] = []
		groups[key].append(p)
	for key in groups:
		var id: String = key.split("|")[0]; var mesh := model_mesh(id)
		if mesh == null: continue
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mesh; mm.instance_count = groups[key].size()
		for i in groups[key].size():
			var p: Dictionary = groups[key][i]; var x: float = p["x"] - HALF; var z: float = p["z"] - HALF; var s: float = p["s"]
			var y := height_at(x, z)
			if id.begins_with("kaya"): y -= 0.12 * s
			elif id == "kopru": y = maxf(y, -0.02); s = 1.0
			var b := Basis(Vector3.UP, p["yaw"]).scaled(Vector3.ONE * s)
			if id == "kopru": b = b * Basis.from_scale(Vector3(p["s"], 1, 1))
			mm.set_instance_transform(i, Transform3D(b, Vector3(x, y, z)))
			if INCE.has(id): occ.append({"at": Vector3(x, y, z), "r": INCE[id][0] * s, "top": INCE[id][1] * s, "mm": mm, "i": i, "xf": Transform3D(b, Vector3(x, y, z)), "node": null, "a": 0.0})
			_prop_extras(id, Vector3(x, y, z), p)
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.name = key.replace("|", "_"); add_child(mi)
		if not id in BIG and not id in ["hurma", "sancak", "akasya", "mavi_duvar", "mavi_duvar_kirik", "dikit_kemer"]: mi.visibility_range_end = 95.0
		if id in ["cali", "kup"]: mi.visibility_range_end = 55.0
		if id == "cali": mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _prop_extras(id: String, at: Vector3, p: Dictionary) -> void:
	match id:
		"kamp_atesi": add_fire(at + Vector3(0, 0.25, 0), 1.0, 9.0)
		"ruh_kapisi":
			var l := OmniLight3D.new(); l.light_color = Color(0.35, 0.75, 1.0); l.light_energy = 2.4; l.omni_range = 13; l.position = at + Vector3(0, 4, 2.5); add_child(l)
			for s in [-1, 1]: add_fire(at + Vector3(s * 6.9, 2.3, 2.9), 0.75, 7.0)
			add_child(_motes(at + Vector3(0, 3.5, 1.2), Vector3(2.6, 3.2, 1.0), Color(0.5, 0.9, 1.0), 26))
		"zigurat": for s in [-1, 1]: add_fire(at + Vector3(s * 5.2, 3.3, 31), 0.8, 8.0)
		"lamba":
			_lamp += 1; if _lamp % 2 == 0: _glow(at + Vector3(0, 2.6, 0), Color(0.30, 0.62, 1.0), 7.5, 1.7)
		"kiskanu":
			_glow(at + Vector3(0, 5.0, 0), Color(0.25, 0.9, 1.0), 17.0, 2.6); add_child(_motes(at + Vector3(0, 4.5, 0), Vector3(5.0, 3.5, 5.0), Color(0.45, 1.0, 1.0), 40))
		"dev_mantar":
			_lamp += 1; if _lamp % 3 == 0: _glow(at + Vector3(0, 1.8, 0), Color(0.25, 0.8, 1.0), 5.5, 1.1)
		"son_kapi":
			_glow(at + Vector3(0, 4.5, 3.0), Color(1.0, 0.78, 0.45), 16.0, 2.6); add_child(_motes(at + Vector3(0, 3.5, 1.5), Vector3(3.0, 3.2, 1.0), Color(1.0, 0.85, 0.5), 30))
		"kule": add_fire(at + Vector3(0, 12.3, 0), 1.2, 14.0)
		"sunak": add_fire(at + Vector3(0, 1.45, 0), 0.35, 4.0)
		"ors": add_fire(at + Basis(Vector3.UP, p["yaw"]) * Vector3(-1.5, 1.0, -0.8), 0.3, 4.0)

func add_fire(at: Vector3, s: float, rng: float) -> void:
	var blue: bool = V["ates"] == "kor_mavi"; var f := EdinFx.fire(s, blue); f.position = at; add_child(f)
	var l := OmniLight3D.new(); l.light_color = Color(0.30, 0.62, 1.0) if blue else Color(1.0, 0.58, 0.24); l.omni_range = rng; l.light_energy = 2.2; l.position = at + Vector3(0, 0.6 * s + 0.2, 0)
	l.distance_fade_enabled = true; l.distance_fade_begin = 35.0; l.distance_fade_length = 10.0; add_child(l); lights.append([l, randf() * 9.0, 2.2])

var _lamp := 0
func _glow(at: Vector3, col: Color, rng: float, e: float) -> void:
	var l := OmniLight3D.new(); l.light_color = col; l.omni_range = rng; l.light_energy = e; l.position = at; l.distance_fade_enabled = true; l.distance_fade_begin = 38.0; l.distance_fade_length = 12.0; add_child(l)

func _motes(at: Vector3, ext: Vector3, col: Color, n: int) -> CPUParticles3D:
	var p := EdinFx.particles("parlama", n, 3.0, col, 0.16); p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; p.emission_box_extents = ext
	p.gravity = Vector3(0, 0.25, 0); p.initial_velocity_max = 0.3; p.position = at; return p

static func _card_mesh(col: int, w: float, h: float, cards: int, mat: Material) -> ArrayMesh:
	var vs := PackedVector3Array(); var uv := PackedVector2Array(); var ns := PackedVector3Array(); var cs := PackedColorArray(); var idx := PackedInt32Array()
	for c in cards:
		var a := PI * c / cards; var d := Vector3(cos(a), 0, sin(a)) * w * 0.5; var o := vs.size()
		vs.append_array([-d, d, d + Vector3(0, h, 0), -d + Vector3(0, h, 0)])
		uv.append_array([Vector2(col * 0.25 + 0.004, 0.995), Vector2(col * 0.25 + 0.246, 0.995), Vector2(col * 0.25 + 0.246, 0.02), Vector2(col * 0.25 + 0.004, 0.02)])
		for k in 4: ns.append(Vector3.UP); cs.append(Color.WHITE)
		idx.append_array([o, o + 1, o + 2, o, o + 2, o + 3])
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = vs; arr[Mesh.ARRAY_TEX_UV] = uv; arr[Mesh.ARRAY_NORMAL] = ns; arr[Mesh.ARRAY_COLOR] = cs; arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); m.surface_set_material(0, mat); return m

func _build_scatter() -> void:
	var M := EdinMaterials
	var kinds := {"cimen": [_card_mesh(0, 1.15, 0.62, 3, M.plant("cimen_ot", 0.10, 0.62, EdinMaterials.arr(V["ot"]), 1.0)), 46.0],
		"kuru": [_card_mesh(1, 0.95, 0.5, 3, M.plant("kuru_ot", 0.08, 0.5, EdinMaterials.arr(V["kuru"]), 1.0)), 42.0],
		"saz": [_card_mesh(2, 1.7, 2.5, 2, M.plant("saz_ot", 0.22, 2.4, EdinMaterials.arr(V["ot"]), 1.0)), 75.0]}
	for kind in scatter:
		for tile in scatter[kind]:
			var a: Array = scatter[kind][tile]; var n := a.size() / 4
			var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = kinds[kind][0]; mm.instance_count = n
			for i in n:
				var x: float = a[i * 4] - HALF; var z: float = a[i * 4 + 1] - HALF
				mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, a[i * 4 + 2]).scaled(Vector3.ONE * a[i * 4 + 3]), Vector3(x, height_at(x, z) - 0.03, z)))
			var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = kinds[kind][1]; add_child(mi); grass_nodes.append([mi, n, kinds[kind][1]])

## Kalite: 0 düşük, 1 orta, 2 yüksek
func set_quality(q: int) -> void:
	if not visual: return
	ground_mat.set_shader_parameter("ayrinti", q > 0)
	for g in grass_nodes:
		g[0].multimesh.visible_instance_count = int(g[1] * [0.4, 0.75, 1.0][q]); g[0].visibility_range_end = g[2] * [0.6, 0.85, 1.0][q]

func _process(dt: float) -> void:
	_t += dt
	for l in lights: l[0].light_energy = l[2] * (0.85 + 0.12 * sin(_t * 9.0 + l[1]) + 0.08 * sin(_t * 23.0 + l[1] * 3.0))
