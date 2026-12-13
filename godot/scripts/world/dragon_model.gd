# Edin — Yaratık/canavar GLB yükleyici. Model yoksa yer tutucu gösterir (oyun hiç kırılmaz).
# Yol düzeni: res://assets/models/<id>/<id>.glb  (Tripo/Meshy çıktıları buraya).
# target_height görsel ayardır (oyun sayısı değil). Model yönü ve kemik haritası data/models.json'da;
# kemik haritası varsa dragon_rig.gd ile kemik kemik prosedürel animasyon (yürüyüş, kanat, kuyruk, eylemler).
extends Node3D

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
	return "res://assets/models/%s/%s.glb" % [creature_id, creature_id]

func _ready() -> void:
	var p := model_path()
	if ResourceLoader.exists(p):
		model = (load(p) as PackedScene).instantiate()
	else:
		model = _placeholder()
	var cfg := model_cfg(creature_id)
	model.rotation.y = float(cfg.get("rotY", 0.0))
	add_child(model)
	_fit_height()
	anim = _find_anim(model)
	if cfg.has("rig") and FileAccess.file_exists(cfg["rig"]):
		rig = Node.new(); rig.set_script(load("res://scripts/world/dragon_rig.gd")); add_child(rig)
		if not rig.setup(model, JSON.parse_string(FileAccess.get_file_as_string(cfg["rig"]))):
			rig.queue_free(); rig = null
	play_anim("idle")

## 0..1 yürüyüş şiddeti (iskeletli modelde bacaklar ve kuyruk buna göre oynar)
func walk(amount: float) -> void:
	if rig: rig.walk(amount)

# ---------------------------------------------------------------- görünen ekipman (Adım 4)
# Tripo zırh modelleri gelene kadar geçici plakalar: kemiğe bağlı (BoneAttachment3D), boyu kemiğin kendi
# uzunluğundan, rengi eşyanın kalitesinden.
var gear_nodes := []

func set_gear(R: Dictionary, save: Dictionary) -> void:
	for n in gear_nodes: if is_instance_valid(n): n.queue_free()
	gear_nodes.clear()
	if rig == null or not rig.ready_ok: return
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
