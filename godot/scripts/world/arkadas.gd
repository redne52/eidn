# Edin — Kan Kardeşi: arkadaşın ejderhası. Yeri ve hareketleri onun telefonundan gelir (birlik.gd); burada yalnız yumuşatılır ve çizilir.
extends Node3D

const RENK := Color(0.42, 0.86, 1.0)
var model: Node3D
var label: Label3D
var hp := 1.0
var down := false
var taken := false     # taç onda
var _p := Vector3.ZERO; var _v := Vector3.ZERO; var _r := 0.0; var _w := 0.0; var _t := 9.0
var _crown: Node3D

func setup(es: Dictionary) -> void:
	var id: String = es["id"] if Rules.data["creatures"].has(es.get("id")) else "ejder_ates"
	model = Node3D.new(); model.set_script(load("res://scripts/world/dragon_model.gd")); model.creature_id = id; add_child(model)
	label = Label3D.new(); label.pixel_size = 0.0055; label.outline_modulate = Color(0.03, 0.05, 0.08); label.font = EdinUi.title_font(); label.font_size = 46; label.outline_size = 16; label.billboard = BaseMaterial3D.BILLBOARD_ENABLED; label.no_depth_test = true; label.modulate = RENK
	label.position.y = float(model.target_height) + 0.45; add_child(label); say(""); visible = false

func say(extra: String) -> void: label.text = EdinUi.title_text(get_meta("ad", "Arkadaşın")) + ("\n" + extra if extra != "" else "")
func forward() -> Vector3: return Vector3(sin(rotation.y), 0, cos(rotation.y))

func net(p: Vector3, r: float, w: float, h: float, hz: float) -> void:
	_v = (p - _p) * hz if visible and p.distance_to(_p) < 4.0 else Vector3.ZERO
	if not visible or p.distance_to(global_position) > 9.0: global_position = p; rotation.y = r
	_p = p; _r = r; _w = w; _t = 0.0; hp = h; visible = true

func _process(dt: float) -> void:
	if not visible: return
	_t += dt; global_position = global_position.lerp(_p + _v * minf(_t, 0.2), 1.0 - exp(-14.0 * dt)); rotation.y = lerp_angle(rotation.y, _r, 1.0 - exp(-14.0 * dt))
	model.walk(0.0 if down else _w); model.outline(Color(RENK, 0.9)); if _crown: _crown.rotation.y += dt * 1.2

func fall() -> void: down = true; model.act("die")
func rise() -> void:
	if not down: return
	down = false; model.revive(); EdinFx.ring(get_parent(), global_position, Color(RENK, 0.9), 0.5, 6.0, 0.7)

func crown(on: bool) -> void:
	if _crown: _crown.queue_free(); _crown = null
	if on: _crown = make_crown(); add_child(_crown); _crown.position.y = float(model.target_height) + 0.12
	label.position.y = float(model.target_height) + (0.85 if on else 0.45)

## Katın Aslanı'nın tacı: altın halka ve sivri uçlar
static func make_crown(col := Color(1.0, 0.8, 0.3)) -> Node3D:
	var n := Node3D.new(); var m := StandardMaterial3D.new(); m.albedo_color = col; m.metallic = 0.9; m.roughness = 0.25; m.emission_enabled = true; m.emission = col.darkened(0.15); m.emission_energy_multiplier = 0.9
	var t := MeshInstance3D.new(); var tm := CylinderMesh.new(); tm.top_radius = 0.25; tm.bottom_radius = 0.22; tm.height = 0.12; tm.radial_segments = 14; tm.cap_top = false; tm.cap_bottom = false; t.mesh = tm; m.cull_mode = BaseMaterial3D.CULL_DISABLED; t.material_override = m; n.add_child(t)
	for i in 7:
		var a := TAU * i / 7.0; var c := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.0; cm.bottom_radius = 0.07; cm.height = 0.2; cm.radial_segments = 6; c.mesh = cm; c.material_override = m
		c.position = Vector3(sin(a) * 0.235, 0.14, cos(a) * 0.235); n.add_child(c)
	return n
