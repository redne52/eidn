# Edin — Arayüz içinde dönen 3B yaratık görüntüsü (çekirdek açılışı, kadro). Kendi küçük dünyası ve ışığı vardır.
class_name EdinPreview
extends SubViewportContainer

var vp: SubViewport
var pivot: Node3D
var model: Node3D = null
var spin := 0.5

func _init(sz: Vector2) -> void:
	custom_minimum_size = sz; stretch = true; mouse_filter = Control.MOUSE_FILTER_IGNORE
	vp = SubViewport.new(); vp.own_world_3d = true; vp.transparent_bg = true; vp.msaa_3d = Viewport.MSAA_2X; vp.size = Vector2i(sz); add_child(vp)
	var cam := Camera3D.new(); cam.fov = 34.0; cam.position = Vector3(0, 1.45, 5.0); cam.rotation.x = -0.10; vp.add_child(cam)
	var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0, 0, 0, 0); e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.65, 0.62, 0.8); e.ambient_light_energy = 0.7; e.tonemap_mode = Environment.TONE_MAPPER_ACES; cam.environment = e
	var k := DirectionalLight3D.new(); k.rotation_degrees = Vector3(-35, -40, 0); k.light_color = Color(1.0, 0.86, 0.68); k.light_energy = 1.9; vp.add_child(k)
	var b := DirectionalLight3D.new(); b.rotation_degrees = Vector3(-15, 150, 0); b.light_color = Color(0.5, 0.7, 1.0); b.light_energy = 1.4; vp.add_child(b)
	pivot = Node3D.new(); vp.add_child(pivot)

## Yaratığı gösterir; hepsi aynı boya getirilir
func show_creature(id: String, act := "") -> void:
	if model: model.queue_free()
	model = Node3D.new(); model.set_script(load("res://scripts/world/dragon_model.gd")); model.creature_id = id; pivot.add_child(model); pivot.rotation.y = 0.5
	var h: float = model.target_height; model.scale = Vector3.ONE * (1.9 / maxf(0.5, h)) * (1.0 if h > 1.9 else 0.92)
	if act != "": model.act(act)

func _process(dt: float) -> void: pivot.rotation.y += dt * spin
