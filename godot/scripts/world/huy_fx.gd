# Edin — Huy görüntüleri ve yerde kalan zehir gölü.
class_name EdinHuyFx
extends Node3D

var ctl
var left := 5.0
var H: Dictionary
var _next := 0.0

## Kulullu'nun su topu: ağzından çıkar, uyarı dolduğu an yere iner
static func orb(e, to: Vector3, dur: float) -> void:
	if e.get_parent().get("fast") == true: return
	var m := MeshInstance3D.new(); var s := SphereMesh.new(); s.radius = 0.26; s.height = 0.52; s.radial_segments = 12; s.rings = 6; m.mesh = s; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mt := StandardMaterial3D.new(); mt.albedo_color = Color(0.35, 0.75, 1.0); mt.emission_enabled = true; mt.emission = Color(0.2, 0.6, 1.0); mt.emission_energy_multiplier = 1.4; mt.roughness = 0.1; m.material_override = mt
	e.get_parent().add_child(m); var a: Vector3 = e.global_position + Vector3(0, 1.3, 0); m.global_position = a; m.scale = Vector3.ONE * 0.2
	var tw := m.create_tween(); tw.tween_property(m, "scale", Vector3.ONE, dur * 0.4)   # önce ağzında büyür
	tw.tween_method(func(k: float): m.global_position = a.lerp(to, k) + Vector3(0, sin(k * PI) * 1.8, 0), 0.0, 1.0, dur * 0.6); tw.tween_callback(m.queue_free)

## Zehir gölü: yerde kalır, üstünde duran ejderhanın canını yavaş yavaş alır
static func pool(c, at: Vector3, h: Dictionary) -> void:
	var olds: Array = c.main.get_children().filter(func(n): return n is EdinHuyFx)
	if olds.size() >= int(h["enCok"]): olds[0].queue_free()
	var n := EdinHuyFx.new(); n.ctl = c; n.H = h; n.left = float(h["sure"]); c.main.add_child(n); n.global_position = at

func _ready() -> void:
	var r := float(H["r"]); var mi := MeshInstance3D.new(); var q := PlaneMesh.new(); q.size = Vector2.ONE * r * 2.0; mi.mesh = q; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.name = "Yer"; mi.position.y = 0.13
	mi.material_override = EdinMaterials.shader_mat("telgraf", {"sekil": 2, "boyut": Vector2.ONE * r * 2.0, "renk": Color(0.2, 0.5, 0.05), "dolum": 1.1}); add_child(mi)
	if ctl.main.fast: return
	var b := EdinFx.particles("duman", 7, 1.3, Color(0.5, 0.9, 0.2, 0.45), 0.8); b.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; b.emission_sphere_radius = r * 0.7; b.direction = Vector3.UP; b.initial_velocity_min = 0.2; b.initial_velocity_max = 0.6; b.gravity = Vector3.ZERO; b.position.y = 0.3; add_child(b); b.emitting = true

func _process(dt: float) -> void:
	left -= dt; if left <= 0.0 or not ctl.in_fight(): queue_free(); return
	_next -= dt; var d: Vector3 = ctl.player.global_position - global_position
	if _next > 0.0 or Vector2(d.x, d.z).length() > float(H["r"]) or ctl.now() < ctl.iframe_until: return
	_next = float(H["her"]); ctl.on_pool(ctl.field.hazard(float(H["pay"])))
