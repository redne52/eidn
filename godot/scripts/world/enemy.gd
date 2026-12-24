# Edin — Haritadaki canavar. Tip ve seviye rules.json zones[].monsters'tan.
# Saha savaşı davranışı (rules.json field.monster): yuvasında dolaşır → yaklaşan oyuncuya saldırıya geçer →
# kovalar → ısırır ya da yerde kırmızı alanla telgraflı atılma yapar → oyuncu çok uzaklaşırsa yuvaya döner.
# Hasar ve sonuç EdinField (v2 kuralları) ile hesaplanır; bu betik yalnız zamanlama, hareket ve görüntüdür.
extends Node3D

@export var type_id := "basmu"
@export var zone_id := "kiyi"
var world: EdinKiyiWorld
var loc_scale := 1.0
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
var _tele_mat: ShaderMaterial
var bar_bg: MeshInstance3D
var bar_fg: MeshInstance3D
var hp_frac := 1.0
var top := 2.0                # isim ve can çubuğunun yüksekliği (görsel)
var bar_lag := 1.0

var engaged_hide := false   # savaşta adlar üst üste binmesin; hedefin adı ekranın üstünde

func setup(rng: EdinRng, max_level := 99) -> void:
	for z in Rules.data["zones"]:
		if z["id"] == zone_id:
			for m in z["monsters"]:
				if m["id"] == type_id: def = m
	level = mini(rng.int_range(int(def["levels"][0]), int(def["levels"][1])), maxi(max_level, int(def["levels"][0])))
	home = position
	wander_to = home

func _ready() -> void:
	model = Node3D.new(); model.set_script(load("res://scripts/world/dragon_model.gd"))
	model.creature_id = type_id; model.target_height = 1.2; model.fallback_color = Color(0.35, 0.55, 0.3)
	add_child(model)
	top = float(model.target_height) + 0.35
	label = Label3D.new(); label.position.y = top + 0.28; label.pixel_size = 0.0042; label.font = load("res://assets/fonts/baslik.ttf") if ResourceLoader.exists("res://assets/fonts/baslik.ttf") else null; label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 44; label.outline_size = 8; label.no_depth_test = true; add_child(label)
	_build_bar()
	_build_decal()

func info() -> Dictionary:
	return {"typeId": type_id, "level": level, "rare": def.get("rare", false), "isGuardian": false,
		"pos": {"x": (position.x + 120.0) * loc_scale, "z": (position.z + 120.0) * loc_scale}}

func refresh_label(player_level: int) -> void:
	var colors := {"kirmizi": Color(1.0, 0.36, 0.28), "turuncu": Color(1.0, 0.65, 0.3), "sari": Color(1.0, 0.88, 0.5), "yesil": Color(0.72, 0.92, 0.55), "gri": Color(0.75, 0.72, 0.66)}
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
			if model: model.revive()
			state = "idle"; wander_to = home

# ---------------------------------------------------------------- saha davranışı (field_controller çağırır)
func M() -> Dictionary: return Rules.data["field"]["monster"]

## Her kare: ctl = field_controller. now = saha saati (EdinField.time).
func field_update(dt: float, ctl, now: float) -> void:
	if not alive: return
	if decal.visible: _tele_mat.set_shader_parameter("dolum", clampf((now - pending.get("start", now)) / maxf(0.01, pending.get("at", now) - pending.get("start", now)), 0.0, 1.0))
	var pp: Vector3 = ctl.player.global_position
	var to_p := Vector3(pp.x - global_position.x, 0, pp.z - global_position.z)
	var d := to_p.length()
	var near := d < 62.0 or state != "idle"      # uzaktakiler çizilmez ve canlandırılmaz
	if model: model.visible = near
	label.visible = d < 20.0 and state != "dying" and not engaged_hide
	if not near: return
	match state:
		"idle":
			_wander(dt)
			if d < float(M()["aggroRadius"]) and ctl.can_engage(): ctl.engage(self)
		"chase":
			if global_position.distance_to(home) > float(M()["leashRadius"]) or not ctl.engaged(self):
				ctl.disengage(self); state = "return"; pending = {}; _show_decal(false); return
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
		if ctl.main.has_method("sfx"): ctl.main.sfx("uyari")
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
		if world: to = world.resolve(to, 0.7)
		tw.tween_property(self, "global_position", to, 0.12)
		if visible: EdinFx.dust(get_parent(), to, 9, 1.5)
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
	global_position = world.resolve(global_position + v, 0.7) if world else global_position + v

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
	bar_bg.material_override = _bar_mat(Color(0.1, 0.05, 0.04, 0.85)); bar_bg.position.y = top; add_child(bar_bg)
	bar_fg = MeshInstance3D.new(); var q2 := QuadMesh.new(); q2.size = Vector2(1.16, 0.08); bar_fg.mesh = q2
	var fm := _bar_mat(Color(0.9, 0.25, 0.2)); fm.render_priority = 3
	bar_fg.material_override = fm; bar_fg.position.y = top; add_child(bar_fg)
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
	_tele_mat = EdinMaterials.shader_mat("telgraf", {"boyut": Vector2(W, L)}); decal.material_override = _tele_mat; decal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	decal.top_level = true
	add_child(decal)
	decal.visible = false

func _place_decal(dir: Vector3) -> void:
	# alan araziye yatırılır: uçtaki yükseklik farkı kadar eğilir
	var L := float(M()["telegraphLength"]); var a := global_position; var y0 := a.y; var y1 := a.y
	if world: y0 = world.height_at(a.x, a.z); y1 = world.height_at(a.x + dir.x * L, a.z + dir.z * L); y0 = maxf(y0, world.height_at(a.x + dir.x * L * 0.5, a.z + dir.z * L * 0.5) - (y1 - y0) * 0.5)
	decal.global_position = Vector3(a.x, y0 + 0.12, a.z)
	decal.rotation = Vector3(-atan2(y1 - y0, L), atan2(dir.x, dir.z), 0)
	_tele_mat.set_shader_parameter("dolum", 0.0)

func _show_decal(on: bool) -> void:
	if decal: decal.visible = on
