# Edin — Yaratık/canavar GLB yükleyici. Model yoksa yer tutucu gösterir (oyun hiç kırılmaz).
# Yol düzeni: res://assets/models/<id>/<id>.glb  (Tripo/Meshy çıktıları buraya).
# target_height görsel ayardır (oyun sayısı değil).
extends Node3D

@export var creature_id := "ejder_ates"
@export var target_height := 1.6
@export var fallback_color := Color(0.8, 0.3, 0.2)
var model: Node3D
var anim: AnimationPlayer

func model_path() -> String:
	return "res://assets/models/%s/%s.glb" % [creature_id, creature_id]

func _ready() -> void:
	var p := model_path()
	if ResourceLoader.exists(p):
		model = (load(p) as PackedScene).instantiate()
	else:
		model = _placeholder()
	add_child(model)
	_fit_height()
	anim = _find_anim(model)
	play_anim("idle")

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
		model.scale = Vector3.ONE * k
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
