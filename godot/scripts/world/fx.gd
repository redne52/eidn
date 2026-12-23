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

static func fire(s: float) -> Node3D:
	var root := Node3D.new()
	var f := particles("alev", 16, 0.75, Color.WHITE, 0.85 * s); f.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; f.emission_sphere_radius = 0.2 * s
	f.direction = Vector3.UP; f.spread = 8; f.initial_velocity_min = 0.7 * s; f.initial_velocity_max = 1.6 * s; f.angle_max = 360; f.angular_velocity_max = 60
	f.scale_amount_curve = curve([0.7, 1.0, 0.35]); f.color_ramp = ramp([Color(1, 0.75, 0.25, 0), Color(1, 0.62, 0.18, 0.75), Color(1, 0.28, 0.05, 0.5), Color(0.4, 0.05, 0.02, 0)]); root.add_child(f)
	var e := particles("parlama", 8, 1.8, Color(1, 0.6, 0.2), 0.07); e.direction = Vector3.UP; e.spread = 25; e.initial_velocity_min = 0.8; e.initial_velocity_max = 1.7; e.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; e.emission_sphere_radius = 0.25 * s; root.add_child(e)
	var g := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2.ONE * 2.6 * s; g.mesh = q; var gm: StandardMaterial3D = mat("parlama").duplicate(); gm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED; gm.albedo_color = Color(1, 0.5, 0.15, 0.28)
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
