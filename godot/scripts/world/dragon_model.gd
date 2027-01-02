# Edin — Yaratık/canavar GLB yükleyici. Model yoksa yer tutucu gösterir (oyun hiç kırılmaz).
# Yol düzeni: res://assets/models/<id>/<id>.glb  (Tripo/Meshy çıktıları buraya).
# target_height görsel ayardır (oyun sayısı değil). Model yönü ve kemik haritası data/models.json'da;
# kemik haritası varsa dragon_rig.gd ile kemik kemik prosedürel animasyon (yürüyüş, kanat, kuyruk, eylemler).
extends Node3D

signal acted(action: String)   # arkadaşın ekranındaki kopya da aynı hareketi yapsın (birlik.gd)
static var _models_cfg: Dictionary = {}

@export var creature_id := "ejder_ates"
@export var target_height := 1.6
@export var fallback_color := Color(0.8, 0.3, 0.2)
var model: Node3D
var anim: AnimationPlayer
var rig: Node = null   # dragon_rig.gd (iskeletli ve haritalı modellerde)

static func model_cfg(id: String) -> Dictionary:
	if _models_cfg.is_empty() and FileAccess.file_exists("res://data/models.json"):
		_models_cfg = JSON.parse_string(FileAccess.get_file_as_string("res://data/models.json"))
	return _models_cfg.get(id, {})

func model_path() -> String:
	var f: String = model_cfg(creature_id).get("dosya", creature_id); return "res://assets/models/%s/%s.glb" % [f, f]

func _ready() -> void:
	var p := model_path()
	if ResourceLoader.exists(p):
		model = (load(p) as PackedScene).instantiate()
	else:
		model = _placeholder()
	var cfg := model_cfg(creature_id)
	model.rotation.y = float(cfg.get("rotY", 0.0))
	target_height = float(cfg.get("height", target_height))
	if cfg.get("ortak", false): EdinMaterials.apply(model)
	if cfg.has("ton"): _tint(Color(cfg["ton"][0], cfg["ton"][1], cfg["ton"][2]))
	add_child(model)
	_fit_height()
	anim = _find_anim(model)
	if cfg.has("rig") and FileAccess.file_exists(cfg["rig"]):
		rig = Node.new(); rig.set_script(load("res://scripts/world/%s_rig.gd" % cfg.get("surus", "dragon"))); add_child(rig)
		var rm: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(cfg["rig"]))
		if cfg.has("tur"): rm["frame"]["tur"] = cfg["tur"]
		if not rig.setup(model, rm):
			rig.queue_free(); rig = null
	_base_pos = model.position; _base_basis = model.transform.basis
	for mi in model.find_children("*", "MeshInstance3D", true, false): _meshes.append(mi)
	play_anim("idle")

## Aynı modelin renk çeşidi: gövde malzemesinin kopyası boyanır
func _tint(c: Color) -> void:
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i)
			if m is StandardMaterial3D and not m.emission_enabled: var k: StandardMaterial3D = m.duplicate(); k.albedo_color = m.albedo_color * c; mi.set_surface_override_material(i, k)

# ---------------------------------------------------------------- görsel vurgu: vuruş parlaması, kenar ışığı, gövde hamlesi
var _meshes := []
var _over: ShaderMaterial
var _flash_tw: Tween
var _base_pos := Vector3.ZERO
var _base_basis := Basis.IDENTITY
var _lean := 0.0
var _off := Vector3.ZERO      # gövde hamlesi (yerel, +Z ileri)
var _pitch := 0.0
var _twist := 0.0
var _side := 1.0
var _body_tw: Tween

func flash(col: Color, strength := 0.75, dur := 0.16, rim := 0.6) -> void:
	if _over == null: _over = EdinMaterials.shader_mat("karakter_vurgu")
	for m in _meshes: m.material_overlay = _over
	_over.set_shader_parameter("renk", col)
	if _flash_tw: _flash_tw.kill()
	_flash_tw = create_tween()
	_flash_tw.tween_method(func(k: float): _over.set_shader_parameter("guc", strength * k); _over.set_shader_parameter("kenar", rim * k), 1.0, 0.0, dur)
	_over.next_pass = _line
	_flash_tw.tween_callback(func(): for m in _meshes: if is_instance_valid(m): m.material_overlay = _line)

## Kontur: siluet zeminden ayrılsın diye bölgeye göre koyu ya da açık çizgi; savaş hedefinde turuncu. Saydam renk kapatır.
var _line: ShaderMaterial
var _line_col := Color(0, 0, 0, 0)
func outline(col: Color, bold := false) -> void:
	if col == _line_col: return
	_line_col = col
	if col.a < 0.01: _line = null
	else:
		if _line == null: _line = EdinMaterials.shader_mat("kontur")
		_line.set_shader_parameter("renk", col); _line.set_shader_parameter("kalin", 0.0026 if bold else 0.0017)
	if _over: _over.next_pass = _line
	for m in _meshes: if is_instance_valid(m) and (_over == null or m.material_overlay != _over): m.material_overlay = _line

## Dönüşte yana yatma (yalnız ejderha; canavar animatörü gövdeyi kendisi taşır)
func lean(turn: float, dt: float) -> void: _lean = lerpf(_lean, clampf(turn, -0.8, 0.8) * -0.28, minf(1.0, dt * 6.0))

func _thrust(dist: float, up: float, pitch: float, tw_in: float, tw_out: float, twist := 0.0) -> void:
	if _body_tw: _body_tw.kill()
	_body_tw = create_tween().set_parallel(true)
	_body_tw.tween_property(self, "_off", Vector3(0, up, dist), tw_in).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	_body_tw.tween_property(self, "_pitch", pitch, tw_in); _body_tw.tween_property(self, "_twist", twist, tw_in)
	_body_tw.chain().tween_property(self, "_off", Vector3.ZERO, tw_out).set_ease(Tween.EASE_IN_OUT); _body_tw.tween_property(self, "_pitch", 0.0, tw_out); _body_tw.tween_property(self, "_twist", 0.0, tw_out)

func _process(_dt: float) -> void:
	if rig == null or rig.get("node") != null or model == null: return
	var bob: float = absf(sin(rig.walk_ph)) * 0.07 * rig.walk_amp
	model.transform = Transform3D(Basis(Vector3.RIGHT, _pitch + 0.10 * rig.walk_amp) * Basis(Vector3.UP, _twist) * Basis(Vector3.BACK, _lean) * _base_basis, _base_pos + _off + Vector3(0, bob, 0))

## 0..1 yürüyüş şiddeti (iskeletli modelde bacaklar ve kuyruk buna göre oynar)
func walk(amount: float) -> void:
	if rig: rig.walk(amount)

# ---------------------------------------------------------------- görünen ekipman (Adım 4)
# Tripo zırh modelleri gelene kadar geçici plakalar: kemiğe bağlı (BoneAttachment3D), boyu kemiğin kendi
# uzunluğundan, rengi eşyanın kalitesinden.
var gear_nodes := []

func set_gear(R: Dictionary, save: Dictionary) -> void:
	for n in gear_nodes: if is_instance_valid(n): n.queue_free()
	gear_nodes.clear(); _power_traces(R, save)
	if rig == null or not rig.get("ready_ok") or not rig.get("map") is Dictionary or not rig.map.has("wingL"): return   # yalnız ejderha iskeleti
	var map: Dictionary = rig.map
	for it in EdinGear.equipped_items(save):
		if int(it["dur"]) <= 0 or not R["gear"]["slots"][it["slot"]].get("visible", false): continue
		var col := Color(R["gear"]["qualities"][it["quality"]]["color"])
		# Şimdilik yalnız kanat zırhı: kanat kemikleri gövde dışında olduğu için plaka görünür.
		# Baş/boyun/göğüs/bacak kemikleri gövdenin içinden geçer; o yuvalar Tripo zırh modelleri gelince görünecek.
		if it["slot"] == "kanat":
			for side in ["wingL", "wingR"]:
				for k in ["upper", "fore", "hand"]:
					if map[side].has(k): _plate(map[side][k], col, 0.6, 0.16, it["quality"])

## Çalışan güçlerin izi: eşyanın yuvasındaki kemikten süzülen kıvılcımlar (başka gövdelerde sırttan)
const TRACE := {"migfer": ["head"], "boyun": ["neck"], "gogus": ["chest"], "tilsim": ["chest"], "kanat": ["wingL", "wingR"], "pence": ["legL", "legR"], "bacak": ["legL", "legR"], "kuyruk": ["tail"]}
var trace_nodes := []
func _power_traces(R: Dictionary, save: Dictionary) -> void:
	for n in trace_nodes: if is_instance_valid(n): n.queue_free()
	trace_nodes.clear()
	var ids := EdinGear.active_powers(R, save)
	for it in EdinGear.equipped_items(save):
		if not it.get("guc", "") in ids or int(it["dur"]) <= 0: continue
		var col := Color(R["gear"]["powers"][it["guc"]]["color"]); var map: Dictionary = rig.map if rig != null and rig.get("map") is Dictionary else {}; var bones := []
		if map.has("wingL"):
			for k in TRACE[it["slot"]]:
				var v = map[k]; bones.append(v if v is String else (v[v.size() - (3 if k == "tail" else 1)] if v is Array else v.get("hand", v.get("ankle", ""))))
		if bones.is_empty(): _trace(col, "")
		for b in bones: if b != "": _trace(col, b)

func _trace(col: Color, raw_bone: String) -> void:
	var p := EdinFx.particles("parlama", 8, 1.0, Color(col, 0.9), 0.2); p.local_coords = false; p.gravity = Vector3(0, 0.9, 0); p.initial_velocity_max = 0.35; p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; p.emission_sphere_radius = 0.12
	add_child(p); p.position = Vector3(0, target_height * 0.7, 0); p.emitting = true; trace_nodes.append(p)
	if raw_bone == "": return
	var bname := EdinDragonRigNames.godot_name(raw_bone); var sk: Skeleton3D = rig.sk
	if sk.find_bone(bname) < 0: return
	var att := BoneAttachment3D.new(); att.bone_name = bname; sk.add_child(att); trace_nodes.append(att)
	var rt := RemoteTransform3D.new(); rt.update_rotation = false; rt.update_scale = false; att.add_child(rt); rt.remote_path = rt.get_path_to(p)

func _plate(raw_bone: String, col: Color, wfrac: float, tfrac: float, quality: String) -> void:
	var sk: Skeleton3D = rig.sk
	var bname := EdinDragonRigNames.godot_name(raw_bone)
	var i := sk.find_bone(bname)
	if i < 0: return
	var kids := sk.get_bone_children(i)
	var v := sk.get_bone_rest(kids[0]).origin if kids.size() > 0 else Vector3(0, 0.08, 0)
	var L := v.length()
	if L < 0.0001: return
	var att := BoneAttachment3D.new(); att.bone_name = bname; sk.add_child(att)
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(L * wfrac, L * tfrac, L * 0.92); mi.mesh = bm
	mi.position = v * 0.5
	mi.basis = Basis.looking_at(v.normalized(), Vector3.UP if absf(v.normalized().dot(Vector3.UP)) < 0.95 else Vector3.FORWARD)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.55, 0.38, 0.2).lerp(col, 0.6); m.metallic = 0.75; m.roughness = 0.35
	if quality in ["mor", "altin", "kizil"]: m.emission_enabled = true; m.emission = col; m.emission_energy_multiplier = 0.4
	mi.material_override = m
	att.add_child(mi)
	gear_nodes.append(att)

## Ölümden sonra ayağa kalkar (kapıda)
func revive() -> void:
	if rig: rig.revive()

## Savaş/olay eylemi: quick, heavy, finisher, hit, hit_heavy, block, dodge, victory, absorb, die
func act(action: String) -> void:
	acted.emit(action)
	if rig and rig.get("node") == null:   # ejderha: iskelet eylemine gövde hamlesi eklenir
		match action:
			"quick": _side = -_side; _thrust(0.6, 0.0, 0.26, 0.10, 0.2, 0.42 * _side)
			"quick3": _side = -_side; _thrust(1.0, 0.22, 0.38, 0.11, 0.26, 0.75 * _side)
			"heavy": _thrust(-0.35, 0.35, -0.3, 0.3, 0.12); _body_tw.chain().tween_callback(func(): _thrust(1.0, 0.0, 0.42, 0.09, 0.3))
			"finisher": _thrust(-0.2, 0.3, -0.3, 0.35, 0.2)
			"hit": _thrust(-0.2, 0.0, -0.14, 0.05, 0.2)
			"hit_heavy": _thrust(-0.45, 0.0, -0.3, 0.06, 0.32)
			"dodge": _thrust(0.0, 0.35, 0.3, 0.1, 0.16)
	if action == "quick3": action = "quick"   # serinin üçüncü vuruşu: aynı ısırık, daha uzun hamle
	if rig: rig.act(action)
	elif action in ["quick", "heavy", "finisher"]: play_anim("attack")
	elif action.begins_with("hit"): play_anim("hit")

## GLB içinde ad içeren ilk animasyonu oynatır (idle/walk/attack/hit/die); yoksa sessizce geçer.
func play_anim(hint: String) -> void:
	if not anim: return
	for a in anim.get_animation_list():
		if hint in String(a).to_lower(): anim.play(a); return
	if anim.get_animation_list().size() > 0 and not anim.is_playing(): anim.play(anim.get_animation_list()[0])

func _placeholder() -> Node3D:
	var root := Node3D.new()
	var mat := StandardMaterial3D.new(); mat.albedo_color = fallback_color
	var body := MeshInstance3D.new(); var cap := CapsuleMesh.new()
	cap.radius = 0.45; cap.height = target_height; body.mesh = cap; body.position.y = target_height / 2.0
	body.material_override = mat; root.add_child(body)
	for sx in [-1, 1]:  # boynuzlar: yönü belli olsun
		var horn := MeshInstance3D.new(); var cn := CylinderMesh.new()
		cn.top_radius = 0.0; cn.bottom_radius = 0.08; cn.height = 0.35; horn.mesh = cn
		horn.position = Vector3(0.18 * sx, target_height * 0.95, 0.15); horn.rotation_degrees = Vector3(40, 0, -20 * sx)
		horn.material_override = mat; root.add_child(horn)
	return root

func _fit_height() -> void:
	var aabb := _aabb(model)
	if aabb.size.y > 0.001:
		var k := target_height / aabb.size.y
		model.scale = model.scale * k
		model.position.y = -aabb.position.y * k

func _aabb(n: Node) -> AABB:
	var out := AABB(); var first := true
	var list := n.find_children("*", "MeshInstance3D", true, false)
	if n is MeshInstance3D: list.append(n)
	for c in list:
		var mi := c as MeshInstance3D
		var a: AABB = mi.get_aabb()
		if mi != n and n.is_inside_tree(): a = (n as Node3D).global_transform.affine_inverse() * mi.global_transform * a
		if first: out = a; first = false
		else: out = out.merge(a)
	return out

func _find_anim(n: Node) -> AnimationPlayer:
	var r := n.find_children("*", "AnimationPlayer", true, false)
	return r[0] if r.size() > 0 else null
