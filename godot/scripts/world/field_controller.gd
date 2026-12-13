# Edin — Saha savaşı denetleyicisi (gerçek zamanlı). Kontroller, hedef kilidi, saldırı zamanlaması, canavar
# davranışının sürülmesi, vuruş hissi (duraklama, sarsılma, hasar sayıları, kamera titremesi), nefes alevi, arayüz.
# Kurallar ve sonuçlar EdinField'dadır (v2 formülleri); bu betik yalnız "ne zaman" ve "nasıl görünür".
# Kontroller: Saldır (J / sol tık, basılı tutunca seri), Ağır (K / sağ tık), Kaçınma (Boşluk), Ejder Nefesi (R),
# hedef değiştir (Tab / canavara dokun). Telefonda sağ altta 4 düğme.
extends Node

var main
var player: CharacterBody3D
var field: EdinField
var P: Dictionary
var MF: Dictionary
var FEEL: Dictionary
var enabled := true

# oyuncu eylem durumu
var busy_until := 0.0
var heavy_cd_until := 0.0
var dodge_cd_until := 0.0
var iframe_until := -1.0
var last_dodge_t := -99.0
var sched := {}            # bekleyen isabet: {at, kind, tg}
var buffered := ""
var buffered_t := -99.0
var approach := {}         # hedefe yürüyerek yaklaşma: {kind, until}
var target: Node3D = null
var held_quick := false
var dying := false

# arayüz
var hud: Control
var btn := {}
var hp_bar: ProgressBar
var name_lbl: Label
var pts_lbl: Label
var popup: Label
var toast: Label
var fps_lbl: Label
var ring: MeshInstance3D
var _hitstop_n := 0
var touch := false
var loots := []            # yerdeki ganimet: {node, item, t0, warned}
var gear_ui: Control = null
var btn_bag: Button

func open_gear() -> void:
	if in_fight(): _toast("Savaştayken çanta açılmaz", Color(1.0, 0.6, 0.4)); return
	if dying or main.battle != null: return
	gear_ui.open()
const LOOT_HEIGHT := {"gri": 1.0, "yesil": 1.6, "mavi": 2.4, "mor": 3.2, "altin": 4.2, "kizil": 5.2}

const KEYS := {"quick": "J", "heavy": "K", "dodge": "Boşluk", "breath": "R"}
const NAMES := {"quick": "Saldır", "heavy": "Ağır", "dodge": "Kaçın", "breath": "Nefes"}

func setup(m) -> void:
	main = m; player = m.player
	P = Rules.data["field"]["player"]; MF = Rules.data["field"]["monster"]; FEEL = Rules.data["field"]["feel"]
	field = EdinField.new(Rules.data, m.save, m.ZONE, m.rng)
	touch = DisplayServer.is_touchscreen_available()
	for i in m.enemies.size(): m.enemies[i].key = "e%d" % i
	_build_hud()
	_build_ring()

func now() -> float: return field.time

func active() -> bool:
	return enabled and main.battle == null and not dying and not player.locked

func in_fight() -> bool: return field.in_fight()

# ---------------------------------------------------------------- çatışma
func can_engage() -> bool: return active()

func engaged(e) -> bool: return field.foes.has(e.key) and not field.foes[e.key]["done"]

func engage(e) -> void:
	if engaged(e) or not e.alive: return
	field.engage(e.key, e.info())
	e.state = "chase"
	e.next_attack = now() + float(MF["firstAttackDelay"]) + field.rng.range_f(0.0, float(MF["attackInterval"]) * 0.5)
	if target == null or not target.alive: target = e
	for o in main.enemies:   # sürü: yakındaki boştaki canavarlar da katılır
		if o != e and o.alive and o.state == "idle" and o.global_position.distance_to(e.global_position) <= float(MF["packRadius"]):
			engage(o)

func disengage(e) -> void:
	field.disengage(e.key)
	if target == e: target = null

## Canavarın saldırısı oyuncuya değer mi (kaçınma dokunulmazlığı, telgraf alanı, ısırık menzili)
func player_hittable(e, p: Dictionary) -> bool:
	if now() < iframe_until: return false
	if p["tele"]: return e.in_telegraph(p, player.global_position)
	return _flat(e.global_position - player.global_position).length() <= float(MF["attackRange"]) + 0.6

func dodged_since(t0: float) -> bool: return last_dodge_t >= t0 - 0.05

func on_counter_window(e) -> void:
	target = e
	_popup("KARŞI SALDIRI!", Color(1.0, 0.85, 0.2))

# ---------------------------------------------------------------- girdi
func _unhandled_input(ev: InputEvent) -> void:
	if not active(): return
	if ev is InputEventKey:
		if ev.keycode == KEY_J and not ev.pressed: held_quick = false
		if not ev.pressed or ev.echo: return
		match ev.keycode:
			KEY_J: held_quick = true; press("quick")
			KEY_K: press("heavy")
			KEY_SPACE: press("dodge")
			KEY_R: press("breath")
			KEY_TAB: cycle_target()
			KEY_I: open_gear()
			_: return
		get_viewport().set_input_as_handled()
	elif ev is InputEventMouseButton and not touch:
		if ev.button_index == MOUSE_BUTTON_LEFT:
			held_quick = ev.pressed
			if ev.pressed: press("quick")
		elif ev.button_index == MOUSE_BUTTON_RIGHT and ev.pressed: press("heavy")
	elif ev is InputEventScreenTouch and ev.pressed:
		_tap_select(ev.position)

func press(kind: String) -> void:
	if not active(): return
	if kind == "dodge": _dodge(); return
	if now() < busy_until or not sched.is_empty() or not approach.is_empty():
		buffered = kind; buffered_t = now(); return
	_do(kind)

func _do(kind: String) -> void:
	if kind == "heavy" and now() < heavy_cd_until: return
	if kind == "breath" and not field.can_breathe(): return
	var tg = _pick_target()
	if tg == null:
		if kind == "quick":   # boşa ısırık: his için
			_model().act("quick"); busy_until = now() + float(P["quickInterval"])
		return
	if not engaged(tg): engage(tg)
	target = tg
	if _flat(tg.global_position - player.global_position).length() > float(P["attackRange"]):
		approach = {"kind": kind, "until": now() + 1.2}
		return
	_execute(kind, tg)

func _execute(kind: String, tg) -> void:
	player.face_dir = _flat(tg.global_position - player.global_position).normalized()
	player.move_scale = 0.35
	var t := now()
	match kind:
		"quick":
			_model().act("quick")
			sched = {"at": t + 0.12, "kind": "quick", "tg": tg}
			busy_until = t + float(P["quickInterval"])
		"heavy":
			_model().act("heavy")
			sched = {"at": t + float(P["heavyWindup"]), "kind": "heavy", "tg": tg}
			busy_until = t + float(P["heavyWindup"]) + float(P["heavyRecover"])
			heavy_cd_until = t + float(P["heavyCooldown"])
		"breath":
			_model().act("finisher")
			sched = {"at": t + float(P["breathWindup"]), "kind": "breath", "tg": tg}
			busy_until = t + float(P["breathWindup"]) + 0.35

func _dodge() -> void:
	if now() < dodge_cd_until: return
	var dir: Vector3 = player.move_dir()
	if dir == Vector3.ZERO:
		dir = -_flat(target.global_position - player.global_position).normalized() if target and target.alive else -player.forward()
	var dur := float(P["dodgeTime"])
	player.dash(dir * float(P["dodgeDistance"]) / dur, dur)
	iframe_until = now() + float(P["iframeTime"])
	dodge_cd_until = now() + float(P["dodgeCooldown"])
	last_dodge_t = now()
	busy_until = now() + dur
	sched = {}; approach = {}; buffered = ""
	player.auto_dir = Vector3.ZERO; player.face_dir = Vector3.ZERO; player.move_scale = 1.0
	_model().act("dodge")

func _pick_target():
	var lock := float(P["lockRange"])
	if target and target.alive and _flat(target.global_position - player.global_position).length() <= lock: return target
	var best = null; var bd := INF
	for e in main.enemies:
		if not e.alive or e.state == "return": continue
		var d := _flat(e.global_position - player.global_position).length()
		if engaged(e): d -= 2.0   # savaştakiler öncelikli
		if d < bd and _flat(e.global_position - player.global_position).length() <= lock: bd = d; best = e
	return best

func cycle_target() -> void:
	var list := []
	for e in main.enemies:
		if e.alive and _flat(e.global_position - player.global_position).length() <= float(P["lockRange"]): list.append(e)
	if list.is_empty(): return
	list.sort_custom(func(a, b): return a.global_position.distance_to(player.global_position) < b.global_position.distance_to(player.global_position))
	var i := list.find(target)
	target = list[(i + 1) % list.size()]

func _tap_select(pos: Vector2) -> void:
	var cam: Camera3D = main.cam
	for e in main.enemies:
		if not e.alive or cam.is_position_behind(e.global_position): continue
		if cam.unproject_position(e.global_position + Vector3(0, 0.8, 0)).distance_to(pos) < 90.0:
			target = e
			return

# ---------------------------------------------------------------- kare döngüsü
func _process(dt: float) -> void:
	if not enabled: return
	var evs := field.tick(dt)
	hud.visible = main.battle == null and not (gear_ui and gear_ui.visible)
	if main.battle != null: return
	if not evs.is_empty(): on_events(evs)
	for e in main.enemies: e.field_update(dt, self, now())
	_step_player()
	for res in field.results: _on_result(res)
	field.results.clear()
	_step_loot(dt)
	_update_hud()

func _step_player() -> void:
	var t := now()
	if not approach.is_empty():
		if target == null or not target.alive or t > approach["until"]:
			approach = {}; player.auto_dir = Vector3.ZERO
		else:
			var to := _flat(target.global_position - player.global_position)
			if to.length() <= float(P["attackRange"]) * 0.95:
				var k: String = approach["kind"]; approach = {}; player.auto_dir = Vector3.ZERO
				_execute(k, target)
			else:
				player.auto_dir = to.normalized(); player.face_dir = to.normalized()
	if not sched.is_empty() and t >= sched["at"]:
		var s := sched; sched = {}
		var tg = s["tg"]
		if tg and tg.alive and engaged(tg):
			if s["kind"] == "breath": _breath(tg)
			elif _flat(tg.global_position - player.global_position).length() <= float(P["attackRange"]) + 1.2:
				on_events(field.player_attack(tg.key, s["kind"]))
	if t >= busy_until and sched.is_empty() and approach.is_empty():
		player.move_scale = 1.0; player.face_dir = Vector3.ZERO
		if buffered != "" and t - buffered_t < 0.45:
			var k2 := buffered; buffered = ""; _do(k2)
		elif held_quick or (btn.has("quick") and btn["quick"].held):
			_do("quick")

func _breath(tg) -> void:
	var fwd: Vector3 = player.forward()
	var keys := [tg.key]
	var half := deg_to_rad(float(P["breathAngleDeg"]) * 0.5)
	for e in main.enemies:
		if e == tg or not e.alive or not engaged(e): continue
		var to := _flat(e.global_position - player.global_position)
		if to.length() <= float(P["breathRange"]) and fwd.angle_to(to.normalized()) <= half: keys.append(e.key)
	_fire_fx(fwd)
	on_events(field.player_breath(tg.key, keys))

# ---------------------------------------------------------------- olaylar → görüntü
func on_events(events: Array, _src = null) -> void:
	for ev in events:
		var e = main.enemy_by_key(ev.get("key", ""))
		match ev["type"]:
			"hit":
				if ev["by"] == "player":
					if e == null: continue
					var heavy: bool = ev["move"] in ["heavy", "finisher", "counter"]
					_hit_number(e.global_position, ev)
					if ev["result"] != "dodge":
						_hitstop(int(FEEL["hitstopHeavyMs"] if heavy or ev["result"] == "crit" else FEEL["hitstopMs"]))
						_knock(e, float(FEEL["knockback"]) * (1.6 if heavy else 1.0))
						if e.model: e.model.act("hit")
						if ev["result"] == "crit": main.cam.shake(float(FEEL["shakeCrit"]))
						elif heavy: main.cam.shake(float(FEEL["shakeHeavy"]))
					_sync_bar(e)
				else:
					_hit_number(player.global_position, ev, true)
					if ev["result"] == "dodge": continue
					_model().act("hit_heavy" if ev["move"] in ["heavy", "finisher"] or ev["result"] == "crit" else "hit")
					main.cam.shake(float(FEEL["shakeHeavy"]) * (1.5 if ev["move"] != "quick" else 0.6))
			"combo": if ev["by"] == "player": _popup(ev["name"] + "!", Color(1.0, 0.6, 0.2))
			"finisher": _popup(("Ejder Nefesi: " if ev["by"] == "player" else "") + str(ev["name"]), Color(1.0, 0.35, 0.15))
			"counter": _popup("Karşı saldırı!", Color(1.0, 0.85, 0.2))
			"status":
				var pos: Vector3 = player.global_position if ev["on"] == "player" else (e.global_position if e else player.global_position)
				_num(pos + Vector3(0, 0.4, 0), EdinCombat.STATUS_NAMES.get(ev["status"], ev["status"]), Color(0.8, 0.6, 1.0), 40)
			"dot":
				var pos2: Vector3 = player.global_position if ev["on"] == "player" else (e.global_position if e else player.global_position)
				_num(pos2, "-%d" % int(ev["dmg"]), Color(0.7, 0.4, 1.0), 48)
				if ev["on"] != "player" and e: _sync_bar(e)
			"heal":
				_num(player.global_position, "+%d" % int(ev["amount"]), Color(0.4, 1.0, 0.5), 48)

func _on_result(res: Dictionary) -> void:
	var e = main.enemy_by_key(res.get("key", ""))
	if res["winner"] == "player":
		var msg := "+%d ruh özü   +%d şekel" % [int(res["oz"]), int(res["sekel"])]
		for d in res["drops"]: msg += "   " + Rules.data["items"][d]["name"]
		_toast(msg, Color(0.6, 0.9, 1.0))
		if res.get("gear") != null and e: spawn_loot(e.global_position, res["gear"])
		if target == e: target = null
		if e:
			e.state = "dying"
			if main.fast: e.kill()
			else:
				var fx := Node3D.new(); fx.set_script(load("res://scripts/world/soul_absorb.gd")); main.add_child(fx)
				var ab: Dictionary = res["absorb"]
				fx.play(e.global_position, player, e, ab["kind"], float(ab["dur"]) * 0.6, float(ab["oz"]))
				fx.finished.connect(func(): e.kill(); fx.queue_free())
		if not field.in_fight(): _model().act("victory")
		main.persist(); main._refresh_hud()
	elif res["winner"] == "enemy":
		_die(res)

func _die(res: Dictionary) -> void:
	dying = true; player.locked = true
	sched = {}; approach = {}; buffered = ""; held_quick = false
	player.auto_dir = Vector3.ZERO; player.face_dir = Vector3.ZERO; player.move_scale = 1.0
	target = null
	for e in main.enemies:
		if e.alive and e.state in ["chase", "windup", "recover"]: e.state = "return"; e._show_decal(false)
	_model().act("die")
	_toast("Yenildin… Kapıya döndün. Kaybedilen öz: %d" % int(res.get("lost", 0)), Color(1.0, 0.5, 0.45))
	if not main.fast: await get_tree().create_timer(1.6).timeout
	player.global_position = main.gate_pos + Vector3(0, 0.1, -2)
	_model().revive()
	main.save["inRun"] = true
	player.locked = false; dying = false
	main.persist(); main._refresh_hud()

# ---------------------------------------------------------------- ganimet (Adım 4)
func spawn_loot(pos: Vector3, item: Dictionary) -> void:
	var q: Dictionary = Rules.data["gear"]["qualities"][item["quality"]]
	var col := Color(q["color"])
	var n := Node3D.new(); main.add_child(n)
	n.global_position = Vector3(pos.x + randf_range(-0.6, 0.6), 0.0, pos.z + randf_range(-0.6, 0.6))
	var h: float = LOOT_HEIGHT.get(item["quality"], 1.0)
	var beam := MeshInstance3D.new(); var cm := CylinderMesh.new()
	cm.top_radius = 0.12; cm.bottom_radius = 0.32; cm.height = h; beam.mesh = cm; beam.position.y = h * 0.5
	var bm := StandardMaterial3D.new(); bm.albedo_color = Color(col.r, col.g, col.b, 0.38)
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam.material_override = bm; n.add_child(beam)
	var gem := MeshInstance3D.new(); var pm := PrismMesh.new(); pm.size = Vector3(0.35, 0.45, 0.35); gem.mesh = pm
	var gm := StandardMaterial3D.new(); gm.albedo_color = col; gm.emission_enabled = true; gm.emission = col; gm.emission_energy_multiplier = 1.5
	gem.material_override = gm; gem.position.y = 0.6; gem.name = "Gem"; n.add_child(gem)
	var lbl := Label3D.new(); lbl.text = EdinGear.display_name(item); lbl.modulate = col; lbl.font_size = 46; lbl.outline_size = 12
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED; lbl.no_depth_test = true; lbl.position.y = min(h, 2.4) + 0.3; n.add_child(lbl)
	loots.append({"node": n, "item": item, "t0": now(), "warned": false})
	if item["quality"] in ["mor", "altin", "kizil"]:
		_popup("%s ganimet!" % q["name"], col); main.cam.shake(float(FEEL["shakeHeavy"]))

func _step_loot(dt: float) -> void:
	var life := float(Rules.c()["groundItemSeconds"])
	for L in loots.duplicate():
		var n: Node3D = L["node"]
		var gem := n.get_node("Gem") as Node3D
		gem.rotation.y += dt * 2.0; gem.position.y = 0.6 + sin(now() * 3.0) * 0.08
		if dying: continue
		if _flat(n.global_position - player.global_position).length() < 1.7:
			if EdinGear.add_item(Rules.data, main.save, L["item"]):
				var q: Dictionary = Rules.data["gear"]["qualities"][L["item"]["quality"]]
				_toast("%s: %s" % [q["name"], EdinGear.display_name(L["item"])], Color(q["color"]))
				n.queue_free(); loots.erase(L)
				main.persist(); main._refresh_hud()
				continue
			elif not L["warned"]:
				L["warned"] = true
				_toast("Çanta dolu — eşya %d sn yerde bekler" % int(life), Color(1.0, 0.6, 0.4))
		if now() - L["t0"] > life:
			n.queue_free(); loots.erase(L)

# ---------------------------------------------------------------- vuruş hissi
func _hitstop(ms: int) -> void:
	if main.fast or ms <= 0: return
	_hitstop_n += 1
	Engine.time_scale = 0.05
	await get_tree().create_timer(ms / 1000.0, true, false, true).timeout
	_hitstop_n -= 1
	if _hitstop_n <= 0: _hitstop_n = 0; Engine.time_scale = 1.0

func _knock(e, dist: float) -> void:
	var dir := _flat(e.global_position - player.global_position).normalized()
	var tw: Tween = e.create_tween()
	tw.tween_property(e, "global_position", e.global_position + dir * dist, 0.08)
	var s: Vector3 = e.scale
	var tw2: Tween = e.create_tween()
	tw2.tween_property(e, "scale", s * Vector3(1.12, 0.9, 1.12), 0.05)
	tw2.tween_property(e, "scale", Vector3.ONE, 0.1)

func _hit_number(pos: Vector3, ev: Dictionary, on_player := false) -> void:
	match ev["result"]:
		"dodge": _num(pos, "Kaçtın" if on_player else "Kaçtı", Color(0.75, 0.75, 0.75), 44)
		"crit": _num(pos, "%d!" % int(ev["dmg"]), Color(1.0, 0.85, 0.15), 88)
		"block": _num(pos, "%d" % int(ev["dmg"]), Color(0.55, 0.8, 1.0), 52)
		_: _num(pos, "%d" % int(ev["dmg"]), Color(1.0, 0.35, 0.3) if on_player else Color.WHITE, 60 if ev["move"] != "quick" else 52)

func _num(pos: Vector3, text: String, col: Color, size: int) -> void:
	var lbl := Label3D.new(); lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED; lbl.font_size = size; lbl.outline_size = 12
	lbl.no_depth_test = true; lbl.text = text; lbl.modulate = col
	main.add_child(lbl)
	lbl.global_position = pos + Vector3(randf_range(-0.3, 0.3), 1.9, randf_range(-0.2, 0.2))
	var tw := lbl.create_tween()
	tw.tween_property(lbl, "global_position:y", lbl.global_position.y + 1.0, 0.7)
	tw.parallel().tween_property(lbl, "modulate:a", 0.0, 0.7).set_delay(0.3)
	tw.tween_callback(lbl.queue_free)

func _fire_fx(fwd: Vector3) -> void:
	var p := CPUParticles3D.new()
	var mesh := SphereMesh.new(); mesh.radius = 0.12; mesh.height = 0.24
	var mat := StandardMaterial3D.new(); mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true; mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mesh.material = mat; p.mesh = mesh
	p.amount = 160; p.lifetime = 0.6; p.one_shot = true; p.explosiveness = 0.35
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; p.emission_sphere_radius = 0.25
	p.direction = Vector3(0, 0.05, 1); p.spread = float(P["breathAngleDeg"]) * 0.35
	p.initial_velocity_min = 7.0; p.initial_velocity_max = 11.0; p.gravity = Vector3(0, 1.5, 0)
	p.damping_min = 4.0; p.damping_max = 7.0
	p.scale_amount_min = 1.6; p.scale_amount_max = 3.6
	var sc := Curve.new(); sc.add_point(Vector2(0, 0.4)); sc.add_point(Vector2(0.5, 1.0)); sc.add_point(Vector2(1, 1.4))
	p.scale_amount_curve = sc
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.92, 0.45, 1.0)); g.set_color(1, Color(0.35, 0.05, 0.02, 0.0))
	g.add_point(0.3, Color(1.0, 0.5, 0.08, 0.95)); g.add_point(0.7, Color(0.85, 0.15, 0.03, 0.6))
	p.color_ramp = g
	main.add_child(p)
	p.global_position = player.global_position + fwd * 1.1 + Vector3(0, 0.9, 0)
	p.rotation.y = atan2(fwd.x, fwd.z)
	p.emitting = true
	main.cam.shake(float(FEEL["shakeHeavy"]))
	get_tree().create_timer(1.4).timeout.connect(p.queue_free)

# ---------------------------------------------------------------- arayüz
func _build_hud() -> void:
	hud = Control.new(); hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main.get_node("HUD").add_child(hud)
	# sol üst: ad, can, Kan Ateşi
	var panel := PanelContainer.new(); panel.position = Vector2(16, 16); panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new(); sb.bg_color = Color(0.08, 0.06, 0.05, 0.55); sb.set_corner_radius_all(10)
	sb.content_margin_left = 12; sb.content_margin_right = 12; sb.content_margin_top = 8; sb.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", sb); hud.add_child(panel)
	var v := VBoxContainer.new(); panel.add_child(v)
	name_lbl = Label.new(); v.add_child(name_lbl)
	hp_bar = ProgressBar.new(); hp_bar.custom_minimum_size = Vector2(320, 18); hp_bar.show_percentage = false
	var fill := StyleBoxFlat.new(); fill.bg_color = Color(0.3, 0.8, 0.4); hp_bar.add_theme_stylebox_override("fill", fill); v.add_child(hp_bar)
	pts_lbl = Label.new(); pts_lbl.add_theme_font_size_override("font_size", 22); pts_lbl.add_theme_color_override("font_color", Color(1.0, 0.6, 0.25)); v.add_child(pts_lbl)
	# sağ alt: eylem düğmeleri
	var specs := {"quick": [Vector4(-250, -250, -40, -40), 34, Color(0.95, 0.75, 0.35)],
		"heavy": [Vector4(-410, -180, -270, -40), 26, Color(0.95, 0.45, 0.3)],
		"dodge": [Vector4(-200, -410, -60, -270), 26, Color(0.5, 0.8, 1.0)],
		"breath": [Vector4(-385, -365, -245, -225), 26, Color(1.0, 0.35, 0.15)]}
	for id in specs:
		var b := Button.new(); b.set_script(load("res://scripts/world/touch_button.gd"))
		var o: Vector4 = specs[id][0]
		b.anchor_left = 1.0; b.anchor_top = 1.0; b.anchor_right = 1.0; b.anchor_bottom = 1.0
		b.offset_left = o.x; b.offset_top = o.y; b.offset_right = o.z; b.offset_bottom = o.w
		b.add_theme_font_size_override("font_size", specs[id][1])
		var st := StyleBoxFlat.new(); st.bg_color = Color(0.1, 0.07, 0.05, 0.55)
		st.set_corner_radius_all(int((o.z - o.x) / 2) - 3); st.corner_detail = 16; st.anti_aliasing = true  # tam yarıçap ortada çizgi bırakıyor
		st.border_color = specs[id][2]; st.set_border_width_all(4)
		for sname in ["normal", "hover", "pressed", "disabled", "focus"]: b.add_theme_stylebox_override(sname, st)
		b.text = NAMES[id] if touch else "%s\n[%s]" % [NAMES[id], KEYS[id]]
		hud.add_child(b)
		b.tapped.connect(press.bind(id))
		btn[id] = b
	# orta: zincir/karşı saldırı yazısı, ödül bildirimi
	popup = _center_label(130, 44)
	toast = _center_label(190, 26)
	# sağ üst: FPS (test sürümü)
	fps_lbl = Label.new(); fps_lbl.anchor_left = 1.0; fps_lbl.anchor_right = 1.0
	fps_lbl.offset_left = -140; fps_lbl.offset_top = 12; fps_lbl.offset_right = -16
	fps_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	fps_lbl.add_theme_color_override("font_color", Color(1, 1, 1, 0.7)); hud.add_child(fps_lbl)
	# sağ üst: çanta (ekipman ekranı)
	var bag := Button.new(); bag.text = "Çanta" if touch else "Çanta [I]"; bag.focus_mode = Control.FOCUS_NONE
	bag.anchor_left = 1.0; bag.anchor_right = 1.0; bag.offset_left = -190; bag.offset_top = 44; bag.offset_right = -16; bag.offset_bottom = 104
	bag.add_theme_font_size_override("font_size", 24); bag.pressed.connect(open_gear); hud.add_child(bag); btn_bag = bag
	gear_ui = Control.new(); gear_ui.set_script(load("res://scripts/world/gear_ui.gd"))
	main.get_node("HUD").add_child(gear_ui); gear_ui.setup(main)

func _center_label(y: float, size: int) -> Label:
	var l := Label.new(); l.anchor_left = 0.5; l.anchor_right = 0.5
	l.offset_left = -420; l.offset_right = 420; l.offset_top = y; l.offset_bottom = y + size * 1.6
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size); l.add_theme_constant_override("outline_size", 10)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.modulate.a = 0.0; l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(l)
	return l

func _popup(text: String, col: Color) -> void: _flash_label(popup, text, col, 0.9)
func _toast(text: String, col: Color) -> void: _flash_label(toast, text, col, 2.2)

func _flash_label(l: Label, text: String, col: Color, dur: float) -> void:
	l.text = text; l.add_theme_color_override("font_color", col); l.modulate.a = 1.0
	l.scale = Vector2(1.15, 1.15); l.pivot_offset = l.size / 2
	var tw := l.create_tween()
	tw.tween_property(l, "scale", Vector2.ONE, 0.12)
	tw.tween_property(l, "modulate:a", 0.0, 0.4).set_delay(dur)

func _update_hud() -> void:
	var c: Dictionary = main.save["creature"]
	var maxhp := float(main.fr.max_hp(main.save))
	var hp: float = field.player["hp"] if field.player != null else float(c["hp"])
	name_lbl.text = "%s  Sv %d   %d / %d" % [Rules.data["creatures"][c["id"]]["name"], c["level"], hp, maxhp]
	hp_bar.max_value = maxhp; hp_bar.value = hp
	var pts := int(field.player["points"]) if field.player != null else 0
	var mx := int(Rules.data["combat2"]["maxPoints"])
	pts_lbl.text = "Kan Ateşi " + "●".repeat(pts) + "○".repeat(mx - pts)
	var t := now()
	btn["heavy"].modulate.a = 0.45 if t < heavy_cd_until else 1.0
	btn["dodge"].modulate.a = 0.45 if t < dodge_cd_until else 1.0
	btn["breath"].modulate.a = 1.0 if field.can_breathe() else 0.4
	btn["breath"].text = ("Nefes" if touch else "Nefes [R]") + ("\n" + "●".repeat(pts) if pts > 0 else "")
	var counter: bool = target != null and field.foes.has(target.key) and t <= float(field.foes[target.key]["counter_until"])
	btn["quick"].modulate = Color(1.4, 1.2, 0.5) if counter else Color.WHITE
	fps_lbl.text = "FPS %d" % Engine.get_frames_per_second()
	var show_ring: bool = target != null and target.alive and target.state != "dying"
	ring.visible = show_ring
	if show_ring: ring.global_position = Vector3(target.global_position.x, 0.04, target.global_position.z)

func _build_ring() -> void:
	ring = MeshInstance3D.new(); var tm := TorusMesh.new(); tm.inner_radius = 0.75; tm.outer_radius = 0.9; ring.mesh = tm
	ring.scale = Vector3(1, 0.05, 1)
	var m := StandardMaterial3D.new(); m.albedo_color = Color(1.0, 0.55, 0.15, 0.8)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring.material_override = m; ring.visible = false
	main.add_child(ring)

# ---------------------------------------------------------------- yardımcılar
func _model(): return player.get_node("Model")

static func _flat(v: Vector3) -> Vector3: return Vector3(v.x, 0, v.z)

func _sync_bar(e) -> void:
	if field.foes.has(e.key):
		var en: Dictionary = field.foes[e.key]["e"]
		e.set_hp_frac(en["hp"] / en["maxHp"])
