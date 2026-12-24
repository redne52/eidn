# Edin — Haritadaki canavar. Tip ve seviye rules.json zones[].monsters'tan.
# Saha savaşı davranışı (rules.json field.monster): yuvasında dolaşır → yaklaşan oyuncuya saldırıya geçer →
# kovalar → ısırır ya da yerde kırmızı alanla telgraflı atılma yapar → oyuncu çok uzaklaşırsa yuvaya döner.
# Hasar ve sonuç EdinField (v2 kuralları) ile hesaplanır; bu betik yalnız zamanlama, hareket ve görüntüdür.
extends Node3D

@export var type_id := "basmu"
@export var zone_id := "kiyi"
var key := ""                 # EdinField anahtarı (sahnede benzersiz)
var level := 1
var def: Dictionary
var alive := true
var respawn_left := 0.0
var home := Vector3.ZERO
var model: Node3D
var label: Label3D
var t := 0.0

# saha savaşı
var state := "idle"           # idle, chase, windup, recover, return
var next_attack := 0.0
var pending := {}             # {intent, at, tele, dir, start}
var recover_until := 0.0
var wander_to := Vector3.ZERO
var wander_wait := 0.0
var decal: MeshInstance3D
var decal_fill: MeshInstance3D
var bar_bg: MeshInstance3D
var bar_fg: MeshInstance3D
var hp_frac := 1.0

func setup(rng: EdinRng) -> void:
	for z in Rules.data["zones"]:
		if z["id"] == zone_id:
			for m in z["monsters"]:
				if m["id"] == type_id: def = m
	level = rng.int_range(int(def["levels"][0]), int(def["levels"][1]))
	home = position
	wander_to = home

func _ready() -> void:
	model = Node3D.new(); model.set_script(load("res://scripts/world/dragon_model.gd"))
	model.creature_id = type_id; model.target_height = 1.2; model.fallback_color = Color(0.35, 0.55, 0.3)
	add_child(model)
	label = Label3D.new(); label.position.y = 2.05; label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 44; label.outline_size = 8; label.no_depth_test = true; add_child(label)
	_build_bar()
	_build_decal()

func info() -> Dictionary:
	return {"typeId": type_id, "level": level, "rare": def.get("rare", false), "isGuardian": false,
		"pos": {"x": position.x + 30.0, "z": position.z + 30.0}}

func refresh_label(player_level: int) -> void:
	var colors := {"kirmizi": Color.RED, "turuncu": Color.ORANGE, "sari": Color.YELLOW, "yesil": Color.GREEN, "gri": Color.GRAY}
	var diff := level - player_level
	var col := "gri"
	for row in Rules.data["levelDiff"]:
		if diff >= row["minDiff"]: col = row["color"]; break
	label.text = "%s  Sv %d" % [def.get("name", type_id), level]
	label.modulate = colors.get(col, Color.WHITE)

func kill() -> void:
	alive = false
	state = "idle"; pending = {}; _show_decal(false)
	respawn_left = float(Rules.c()["monsterRespawnSeconds"])
	visible = false

func _process(delta: float) -> void:
	t += delta
	if not alive:
		respawn_left -= delta
		if respawn_left <= 0.0:
			alive = true; visible = true; scale = Vector3.ONE; position = home; hp_frac = 1.0; _bar(1.0)
			state = "idle"; wander_to = home

# ---------------------------------------------------------------- saha davranışı (field_controller çağırır)
func M() -> Dictionary: return Rules.data["field"]["monster"]

## Her kare: ctl = field_controller. now = saha saati (EdinField.time).
func field_update(dt: float, ctl, now: float) -> void:
	if not alive: return
	var pp: Vector3 = ctl.player.global_position
	var to_p := Vector3(pp.x - global_position.x, 0, pp.z - global_position.z)
	var d := to_p.length()
	match state:
		"idle":
			_wander(dt)
			if d < float(M()["aggroRadius"]) and ctl.can_engage(): ctl.engage(self)
		"chase":
			if global_position.distance_to(home) > float(M()["leashRadius"]) or not ctl.engaged(self):
				ctl.disengage(self); state = "return"; return
			_face(to_p, dt)
			var reach := float(M()["attackRange"])
			if d > reach * 0.85:
				_move(to_p.normalized() * float(M()["chaseSpeed"]) * dt)
				if model: model.walk(1.0)
			elif model: model.walk(0.0)
			_separate(ctl, dt)
			if now >= next_attack and d <= reach + 0.4:
				if not ctl.field.enemy_ready(key):
					next_attack = now + 0.5
				else:
					_begin_attack(ctl, now, to_p)
		"windup":
			if model: model.walk(0.0)
			if not pending["tele"]: _face(to_p, dt)
			var k: float = clampf((now - pending["start"]) / max(0.01, pending["at"] - pending["start"]), 0.0, 1.0)
			if decal_fill and pending["tele"]: decal_fill.scale = Vector3(1, 1, max(0.02, k))
			if now >= pending["at"]: _resolve(ctl, now)
		"recover":
			if now >= recover_until: state = "chase"
		"return":
			var to_h := Vector3(home.x - global_position.x, 0, home.z - global_position.z)
			if to_h.length() < 0.5:
				state = "idle"; if model: model.walk(0.0)
			else:
				_face(to_h, dt); _move(to_h.normalized() * float(M()["returnSpeed"]) * dt)
				if model: model.walk(1.0)
			hp_frac = 1.0; _bar(1.0)

func _begin_attack(ctl, now: float, to_p: Vector3) -> void:
	var intent: String = ctl.field.enemy_intent(key)
	var tele := intent != "quick"
	var wind := float(M()["telegraphTime"]) if tele else float(M()["biteWindup"])
	pending = {"intent": intent, "at": now + wind, "tele": tele, "dir": to_p.normalized(), "start": now, "origin": global_position}
	state = "windup"
	if tele:
		_place_decal(pending["dir"])
		_show_decal(true)
		if model: model.act("heavy")
	elif model: model.act("quick")

func _resolve(ctl, now: float) -> void:
	var p: Dictionary = pending
	_show_decal(false)
	var hit: bool = ctl.player_hittable(self, p)
	# atılma: telgraflı saldırıda ileri fırlar
	if p["tele"]:
		var tw := create_tween()
		var to: Vector3 = global_position + p["dir"] * float(M()["lungeDistance"])
		tw.tween_property(self, "global_position", to, 0.12)
	var events: Array = ctl.field.enemy_strike(key, p["intent"], hit)
	if not hit and p["tele"] and ctl.dodged_since(p["start"]):
		ctl.field.dodged_telegraph(key)
		ctl.on_counter_window(self)
	ctl.on_events(events, self)
	pending = {}
	next_attack = now + float(M()["attackInterval"]) * ctl.field.rng.range_f(0.8, 1.2)
	recover_until = now + 0.35
	state = "recover"

## Telgraf alanı: düşmanın önünden başlayan dikdörtgen (uzunluk × genişlik). Oyuncu içindeyse vurulur.
func in_telegraph(p: Dictionary, point: Vector3) -> bool:
	var o: Vector3 = p["origin"]; var dir: Vector3 = p["dir"]
	var rel := Vector3(point.x - o.x, 0, point.z - o.z)
	var along := rel.dot(dir)
	var side := absf(rel.dot(Vector3(-dir.z, 0, dir.x)))
	return along >= -0.5 and along <= float(M()["telegraphLength"]) and side <= float(M()["telegraphWidth"]) * 0.5

func _wander(dt: float) -> void:
	var c := Rules.c()
	wander_wait -= dt
	var to_w := Vector3(wander_to.x - global_position.x, 0, wander_to.z - global_position.z)
	if to_w.length() < 0.3:
		if model: model.walk(0.0)
		if wander_wait <= 0.0:
			var r := float(c["monsterWanderRadius"]) * 0.5
			wander_to = home + Vector3(randf_range(-r, r), 0, randf_range(-r, r))
			wander_wait = randf_range(2.0, 4.0)
	else:
		_face(to_w, dt); _move(to_w.normalized() * float(c["monsterWanderSpeed"]) * dt)
		if model: model.walk(0.3)

func _separate(ctl, dt: float) -> void:
	for o in ctl.main.enemies:
		if o == self or not o.alive: continue
		var v := Vector3(global_position.x - o.global_position.x, 0, global_position.z - o.global_position.z)
		var l := v.length()
		if l > 0.01 and l < 1.6: _move(v / l * (1.6 - l) * 3.0 * dt)

func _move(v: Vector3) -> void:
	global_position += v
	global_position.y = 0.0

func _face(dir: Vector3, dt: float) -> void:
	if dir.length() < 0.01: return
	var target := atan2(dir.x, dir.z)
	rotation.y = lerp_angle(rotation.y, target, clampf(10.0 * dt, 0.0, 1.0))

# ---------------------------------------------------------------- can çubuğu ve telgraf görüntüsü
func set_hp_frac(f: float) -> void:
	hp_frac = clampf(f, 0.0, 1.0); _bar(hp_frac)

func _bar_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.no_depth_test = true; m.render_priority = 2
	return m

func _build_bar() -> void:
	bar_bg = MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2(1.2, 0.12); bar_bg.mesh = q
	bar_bg.material_override = _bar_mat(Color(0.1, 0.05, 0.04, 0.85)); bar_bg.position.y = 1.75; add_child(bar_bg)
	bar_fg = MeshInstance3D.new(); var q2 := QuadMesh.new(); q2.size = Vector2(1.16, 0.08); bar_fg.mesh = q2
	var fm := _bar_mat(Color(0.9, 0.25, 0.2)); fm.render_priority = 3
	bar_fg.material_override = fm; bar_fg.position.y = 1.75; add_child(bar_fg)
	_bar(1.0)

func _bar(f: float) -> void:
	if not bar_fg: return
	var vis := f < 0.999
	bar_bg.visible = vis; bar_fg.visible = vis
	(bar_fg.mesh as QuadMesh).size = Vector2(max(0.001, 1.16 * f), 0.08)
	(bar_fg.mesh as QuadMesh).center_offset = Vector3(-(1.16 - 1.16 * f) * 0.5, 0, 0)

func _build_decal() -> void:
	var L := float(M()["telegraphLength"]); var W := float(M()["telegraphWidth"])
	decal = MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(W, L); pm.center_offset = Vector3(0, 0, L * 0.5)
	decal.mesh = pm
	var m := StandardMaterial3D.new(); m.albedo_color = Color(0.9, 0.1, 0.05, 0.28)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	decal.material_override = m
	decal_fill = MeshInstance3D.new(); var pf := PlaneMesh.new(); pf.size = Vector2(W, L); pf.center_offset = Vector3(0, 0, L * 0.5)
	decal_fill.mesh = pf
	var mf := m.duplicate(); mf.albedo_color = Color(1.0, 0.2, 0.05, 0.45); decal_fill.material_override = mf
	decal_fill.position.y = 0.005
	decal.add_child(decal_fill)
	decal.top_level = true
	add_child(decal)
	decal.visible = false

func _place_decal(dir: Vector3) -> void:
	decal.global_position = Vector3(global_position.x, 0.03, global_position.z)
	decal.rotation = Vector3(0, atan2(dir.x, dir.z), 0)
	decal_fill.scale = Vector3(1, 1, 0.02)

func _show_decal(on: bool) -> void:
	if decal: decal.visible = on
