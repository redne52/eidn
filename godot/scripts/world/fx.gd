# Edin — Görsel efekt fabrikası: parçacıklar, vuruş yayı, çarpma, toz, ateş, halka. CPUParticles3D her cihazda çalışır.
# Buradaki sayılar görüntüdür, oyun kuralı değildir.
class_name EdinFx
extends RefCounted

static var _mats := {}
static func mat(texname: String, add := true, billboard := true) -> StandardMaterial3D:
	var key := "%s%s%s" % [texname, add, billboard]
	if _mats.has(key): return _mats[key]
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = load("res://assets/tex/fx_%s.png" % texname); m.vertex_color_use_as_albedo = true
	if add: m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	if billboard: m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; m.billboard_keep_scale = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.disable_receive_shadows = true
	_mats[key] = m; return m

static func ramp(cols: Array) -> Gradient:
	var g := Gradient.new(); g.offsets = PackedFloat32Array(range(cols.size()).map(func(i): return float(i) / (cols.size() - 1))); g.colors = PackedColorArray(cols); return g

static func curve(vals: Array) -> Curve:
	var c := Curve.new(); c.max_value = 4.0
	for i in vals.size(): c.add_point(Vector2(float(i) / (vals.size() - 1), vals[i]))
	return c

static func particles(texname: String, n: int, life: float, col: Color, size: float, add := true) -> CPUParticles3D:
	var p := CPUParticles3D.new(); var q := QuadMesh.new(); q.size = Vector2.ONE * size; q.material = mat(texname, add); p.mesh = q
	p.amount = n; p.lifetime = life; p.color_ramp = ramp([Color(col, 0.0), col, Color(col, 0.0)]); p.scale_amount_min = 0.6; p.scale_amount_max = 1.3
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; p.randomness = 0.6; p.gravity = Vector3.ZERO; p.spread = 180.0
	p.visibility_aabb = AABB(Vector3(-4, -2, -4), Vector3(8, 8, 8)); return p

static func fire(s: float, blue := false) -> Node3D:
	var root := Node3D.new(); var hot := Color(0.3, 0.7, 1.0) if blue else Color(1.0, 0.62, 0.18)
	var f := particles("alev", 16, 0.75, Color.WHITE, 0.85 * s); f.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; f.emission_sphere_radius = 0.2 * s
	f.direction = Vector3.UP; f.spread = 8; f.initial_velocity_min = 0.7 * s; f.initial_velocity_max = 1.6 * s; f.angle_max = 360; f.angular_velocity_max = 60
	f.scale_amount_curve = curve([0.7, 1.0, 0.35]); f.color_ramp = ramp([Color(hot, 0), Color(hot, 0.75), Color(0.12, 0.3, 1.0, 0.5) if blue else Color(1, 0.28, 0.05, 0.5), Color(0.05, 0.02, 0.4, 0) if blue else Color(0.4, 0.05, 0.02, 0)]); root.add_child(f)
	var e := particles("parlama", 8, 1.8, hot, 0.07); e.direction = Vector3.UP; e.spread = 25; e.initial_velocity_min = 0.8; e.initial_velocity_max = 1.7; e.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; e.emission_sphere_radius = 0.25 * s; root.add_child(e)
	var g := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2.ONE * 2.6 * s; g.mesh = q; var gm: StandardMaterial3D = mat("parlama").duplicate(); gm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED; gm.albedo_color = Color(hot, 0.28)
	g.material_override = gm; g.position.y = 0.4 * s; g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; root.add_child(g)
	return root

static func burst(parent: Node, at: Vector3, texname: String, n: int, life: float, cols: Array, size: float, vmin: float, vmax: float, grav := -6.0, add := true, dir := Vector3.UP, spread := 180.0) -> CPUParticles3D:
	var p := particles(texname, n, life, Color.WHITE, size, add); p.one_shot = true; p.explosiveness = 0.92; p.color_ramp = ramp(cols); p.direction = dir; p.spread = spread
	p.initial_velocity_min = vmin; p.initial_velocity_max = vmax; p.gravity = Vector3(0, grav, 0); p.damping_min = 1.0; p.damping_max = 3.0; p.angle_max = 360.0; p.scale_amount_curve = curve([1.0, 0.8, 0.1] if add else [0.5, 1.0, 1.5])
	parent.add_child(p); p.global_position = at; p.emitting = true
	parent.get_tree().create_timer(life + 0.4).timeout.connect(p.queue_free)
	return p

## Isabet: yıldız çarpma + kıvılcım. kind: normal, agir, kritik, blok
static func impact(parent: Node, at: Vector3, kind: String) -> void:
	var col: Color = {"normal": Color(1, 0.9, 0.7), "agir": Color(1, 0.55, 0.2), "kritik": Color(1, 0.85, 0.2), "blok": Color(0.5, 0.8, 1.0)}.get(kind, Color.WHITE)
	var s: float = {"normal": 1.3, "agir": 2.1, "kritik": 2.6, "blok": 1.4}.get(kind, 1.3)
	flash(parent, at, "carpma", col, s, 0.16)
	burst(parent, at, "parlama", 10 if kind == "normal" else 22, 0.45, [Color.WHITE, col, Color(col, 0)], 0.16, 3.0, 8.0 if kind != "normal" else 5.5, -14.0)

static func flash(parent: Node, at: Vector3, texname: String, col: Color, size: float, dur: float) -> void:
	var mi := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2.ONE; mi.mesh = q
	var m: StandardMaterial3D = mat(texname).duplicate(); m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED; m.albedo_color = col; m.no_depth_test = true; m.billboard_keep_scale = true
	mi.material_override = m; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; parent.add_child(mi); mi.global_position = at; mi.scale = Vector3.ONE * size * 0.45
	var tw := mi.create_tween(); tw.tween_property(mi, "scale", Vector3.ONE * size, dur * 0.5).set_ease(Tween.EASE_OUT); tw.parallel().tween_property(m, "albedo_color:a", 0.0, dur).set_delay(dur * 0.3); tw.tween_callback(mi.queue_free)

## Pençe yayı: saldıranın önünde yatay hilal
static func slash(parent: Node, at: Vector3, yaw: float, col: Color, size: float, mirror := false, tilt := 0.35) -> void:
	var mi := MeshInstance3D.new(); var q := PlaneMesh.new(); q.size = Vector2.ONE; mi.mesh = q
	var m: StandardMaterial3D = mat("pence", true, false).duplicate(); m.albedo_color = col; mi.material_override = m; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi); mi.global_position = at
	var base := yaw - PI * 0.5; mi.rotation = Vector3(0, base - (0.9 if not mirror else -0.9), tilt * (-1 if mirror else 1)); mi.scale = Vector3(size, 1, size * (-1 if mirror else 1))
	var tw := mi.create_tween(); tw.tween_property(mi, "rotation:y", base + (0.7 if not mirror else -0.7), 0.13).set_ease(Tween.EASE_OUT); tw.tween_property(m, "albedo_color:a", 0.0, 0.14); tw.tween_callback(mi.queue_free)

static func dust(parent: Node, at: Vector3, n := 6, s := 1.0) -> void:
	burst(parent, at + Vector3(0, 0.15, 0), "duman", n, 0.7, [Color(0.86, 0.74, 0.56, 0.42), Color(0.86, 0.74, 0.56, 0.22), Color(0.86, 0.74, 0.56, 0)], 0.75 * s, 0.6 * s, 2.0 * s, 0.3, false, Vector3.UP, 85.0)

static func ring(parent: Node, at: Vector3, col: Color, from: float, to: float, dur: float) -> void:
	var mi := MeshInstance3D.new(); var q := PlaneMesh.new(); q.size = Vector2.ONE; mi.mesh = q; var m: StandardMaterial3D = mat("halka", true, false).duplicate(); m.albedo_color = col
	mi.material_override = m; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; parent.add_child(mi); mi.global_position = at + Vector3(0, 0.08, 0); mi.scale = Vector3.ONE * from
	var tw := mi.create_tween(); tw.tween_property(mi, "scale", Vector3.ONE * to, dur).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC); tw.parallel().tween_property(m, "albedo_color:a", 0.0, dur); tw.tween_callback(mi.queue_free)

const TUR := {"zehir": Color(0.45, 1.0, 0.2), "ates": Color(1.0, 0.5, 0.12), "su": Color(0.3, 0.72, 1.0), "toprak": Color(0.95, 0.72, 0.42), "yildirim": Color(0.62, 0.78, 1.0), "ruzgar": Color(0.85, 0.95, 1.0), "ruh": Color(0.72, 0.45, 1.0)}

## Telgraflı saldırının isabet görüntüsü (biçime ve türe göre)
static func strike(parent: Node, p: Dictionary, body: float) -> void:
	var s: Dictionary = p["p"]; var tur: String = s.get("tur", ""); var col: Color = TUR.get(tur, Color(1.0, 0.7, 0.4)); var o: Vector3 = p["origin"]; var dir: Vector3 = p["dir"]
	match s["sekil"]:
		"hedef": for c in p["pts"]: _blast(parent, c, tur, col, float(s["r"]))
		"daire", "halka":
			var r := float(s["r"]); ring(parent, o, Color(col, 0.95), r * 0.4, r * 2.1, 0.45); ring(parent, o, Color(1, 1, 1, 0.5), r * 0.2, r * 1.7, 0.3); dust(parent, o, 16, 1.0 + r * 0.25)
			var n := 6 if r < 6.0 else 9
			for i in n: var a := TAU * i / n; var k := r * (0.62 if s["sekil"] == "daire" else 0.75); _puff(parent, o + Vector3(cos(a), 0, sin(a)) * k, tur, col, 0.9 + r * 0.06)
		"kollar":
			ring(parent, o, Color(col, 0.95), 0.6, 5.0, 0.4)
			for v in arms(p):
				for k in ([0.35, 0.65, 0.95] if int(s["kol"]) < 6 else [0.45, 0.9]): _puff(parent, o + v * float(s["boy"]) * k, tur, col, 1.1)
				if tur == "yildirim": bolt(parent, o + v * float(s["boy"]) * 0.8, col)
		"koni":
			var tex := "alev" if tur in ["ates", "zehir", "ruh"] else ("parlama" if tur in ["su", "yildirim"] else "duman")
			burst(parent, o + dir * (0.8 + body) + Vector3(0, 0.9 + body * 0.5, 0), tex, 46, 0.7, [Color(col.lightened(0.5), 0.9), Color(col, 0.75), Color(col.darkened(0.5), 0)], 1.3, float(s["r"]) * 1.3, float(s["r"]) * 2.1, 0.6, tex != "duman", dir, float(s["aci"]) * 0.42)
		_: if tur != "": _puff(parent, o + dir * float(s["boy"]) * 0.7, tur, col, 1.4)

static func _puff(parent: Node, at: Vector3, tur: String, col: Color, k: float) -> void:
	if tur in ["ates", "zehir", "ruh"]: burst(parent, at + Vector3(0, 0.3, 0), "alev", 9, 0.6, [Color(col.lightened(0.4), 0.9), Color(col, 0.7), Color(col.darkened(0.6), 0)], 0.9 * k, 1.0, 3.5, 2.5)
	elif tur in ["su", "yildirim"]: burst(parent, at + Vector3(0, 0.2, 0), "parlama", 10, 0.5, [Color.WHITE, col, Color(col, 0)], 0.35 * k, 2.0, 6.0, -9.0)
	else: dust(parent, at, 5, k)

static func _blast(parent: Node, at: Vector3, tur: String, col: Color, r: float) -> void:
	ring(parent, at, Color(col, 0.9), r * 0.5, r * 2.2, 0.4)
	if tur == "yildirim": bolt(parent, at, col)
	else: burst(parent, at + Vector3(0, 0.3, 0), "alev", 20, 0.7, [Color(col.lightened(0.5), 1), Color(col, 0.8), Color(col.darkened(0.6), 0)], 1.2, 2.0, 5.0, 3.0, true, Vector3.UP, 55.0)
	flash(parent, at + Vector3(0, 0.8, 0), "parlama", col, r * 2.4, 0.25)

## Gökten inen yıldırım: kırık çizgi şerit
static func bolt(parent: Node, at: Vector3, col: Color) -> void:
	var m := ImmediateMesh.new(); var mt: StandardMaterial3D = mat("parlama", true, false).duplicate(); mt.albedo_texture = null; mt.albedo_color = Color(col.lightened(0.5), 1.0)
	m.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, mt); var off := Vector3.ZERO
	for i in 11:
		var y := 16.0 * (1.0 - i / 10.0); var w := 0.10 + 0.12 * (i / 10.0)
		off = Vector3.ZERO if i == 10 else Vector3(randf_range(-0.9, 0.9), 0, randf_range(-0.9, 0.9)) * (y / 16.0 + 0.25)
		m.surface_set_color(Color.WHITE); m.surface_add_vertex(off + Vector3(-w, y, w * 0.5)); m.surface_set_color(Color.WHITE); m.surface_add_vertex(off + Vector3(w, y, -w * 0.5))
	m.surface_end(); var mi := MeshInstance3D.new(); mi.mesh = m; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; parent.add_child(mi); mi.global_position = at
	var tw := mi.create_tween(); tw.tween_property(mt, "albedo_color:a", 0.25, 0.06); tw.tween_property(mt, "albedo_color:a", 1.0, 0.04); tw.tween_property(mt, "albedo_color:a", 0.0, 0.22); tw.tween_callback(mi.queue_free)
	burst(parent, at + Vector3(0, 0.2, 0), "parlama", 14, 0.45, [Color.WHITE, col, Color(col, 0)], 0.25, 4.0, 9.0, -14.0)

## "kollar" saldırısının yönleri: ilki p["dir"], kalanı eşit aralıkla (canavar uyarısı ve efekti ortak kullanır)
static func arms(p: Dictionary) -> Array: return range(int(p["p"]["kol"])).map(func(i): return (p["dir"] as Vector3).rotated(Vector3.UP, TAU * i / float(p["p"]["kol"])))
