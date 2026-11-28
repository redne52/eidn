# Edin — Ejderha GLB yükleyici. Model yoksa yer tutucu kapsül gösterir (oyun hiç kırılmaz).
# Yol düzeni: res://assets/models/<creature_id>/<creature_id>.glb  (Tripo/Meshy çıktıları buraya).
# Ölçek: hedef boy rules.json yerine görsel ayardır (export) — oyun sayısı değil.
extends Node3D

@export var creature_id := "ejder_ates"
@export var target_height := 1.6
var model: Node3D

func model_path() -> String:
	return "res://assets/models/%s/%s.glb" % [creature_id, creature_id]

func _ready() -> void:
	var p := model_path()
	if ResourceLoader.exists(p):
		model = (load(p) as PackedScene).instantiate()
	else:
		var mi := MeshInstance3D.new()
		var cap := CapsuleMesh.new(); cap.height = target_height; cap.radius = 0.4
		mi.mesh = cap; mi.position.y = target_height / 2.0
		model = mi
	add_child(model)
	_fit_height()
	var ap := _find_anim(model)
	if ap and ap.get_animation_list().size() > 0:
		ap.play(ap.get_animation_list()[0])

func _fit_height() -> void:
	var aabb := _aabb(model)
	if aabb.size.y > 0.001:
		var k := target_height / aabb.size.y
		model.scale = Vector3.ONE * k
		model.position.y = -aabb.position.y * k

func _aabb(n: Node) -> AABB:
	var out := AABB(); var first := true
	for c in n.find_children("*", "MeshInstance3D", true, false) + ([n] if n is MeshInstance3D else []):
		var a: AABB = (c as MeshInstance3D).get_aabb()
		if first: out = a; first = false
		else: out = out.merge(a)
	return out

func _find_anim(n: Node) -> AnimationPlayer:
	var r := n.find_children("*", "AnimationPlayer", true, false)
	return r[0] if r.size() > 0 else null
