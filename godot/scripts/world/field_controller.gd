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
var dodge2_until := 0.0
var iframe_until := -1.0
var last_dodge_t := -99.0
var sched := {}            # bekleyen isabet: {at, kind, tg}
var buffered := ""
var buffered_t := -99.0
var approach := {}         # hedefe yürüyerek yaklaşma: {kind, until}
var target: Node3D = null
var held_quick := false
var dying := false
var birlik = null           # Kan Kardeşi (world/birlik.gd): arkadaş yanındayken dolu

# arayüz
var hud: Control
var btn := {}
var vit: Control
var _foe_last := ""
var popup: Label
var toast: Label
var fps_lbl: Label
var ring: MeshInstance3D
var _hitstop_n := 0
var touch := false
var loots := []            # yerdeki ganimet: {node, item, t0, warned}
var gear_ui: Control = null
var rehber: PanelContainer = null   # ilk savaş rehberi

func open_gear() -> void:
	if dying or main.battle != null: return
	if busy_fighting(): _toast("Canavar yakındayken çanta açılmaz", Color(1.0, 0.6, 0.4)); return
	gear_ui.open()
const LOOT_HEIGHT := {"gri": 1.0, "yesil": 1.6, "mavi": 2.4, "mor": 3.2, "altin": 4.2, "kizil": 5.2}

const BEAT_PITCH := [0.94, 1.05, 1.18]
const KEYS := {"quick": "J", "heavy": "K", "dodge": "Boşluk", "breath": "R"}
const NAMES := {"quick": "Saldır", "heavy": "Ağır", "dodge": "Kaçın", "breath": "Nefes"}

func setup(m) -> void:
	main = m; player = m.player
	P = Rules.data["field"]["player"]; MF = Rules.data["field"]["monster"]; FEEL = Rules.data["field"]["feel"]
	field = EdinField.new(Rules.data, m.save, m.ZONE, m.rng); field.near = _is_near
	touch = DisplayServer.is_touchscreen_available()
	for i in m.enemies.size(): m.enemies[i].key = "e%d" % i
	_build_hud()
	_build_ring()

func now() -> float: return field.time

func active() -> bool:
	return enabled and main.battle == null and not dying and not player.locked

func in_fight() -> bool: return field.in_fight()

# ---------------------------------------------------------------- savaşın bitmesi (kaçış, güvenli halka, yalancı savaş)
var contact_t := -99.0   # son temas: canavar menzildeydi ya da vuruş oldu

## Savaştaki canavarlardan biri gerçekten yakında mı. Kapı, toplama ve dönüş büyüsü yalnız bu durumda kapanır.
func threatened() -> bool:
	var r := float(Rules.data["field"]["world"]["threatRadius"])
	for e in main.enemies: if engaged(e) and e.fighting() and _flat(e.global_position - player.global_position).length() <= r + e.body: return true
	return false

## Kapı ve kamp çevresi güvenlidir: canavar kovalamayı bırakır (world.js inSafeRing)
func in_safe_ring() -> bool:
	if _flat(main.gate_pos - player.global_position).length() < float(Rules.data["field"]["world"]["gateRadius"]): return true
	if main.explore: for it in main.explore.items: if it["kind"] == "camp" and _flat(it["pos"] - player.global_position).length() < float(Rules.data["camps"]["safeRadius"]): return true
	return false

## Bütün savaşları ödülsüz kapatır, canavarlar yuvasına döner
func break_off() -> void:
	for e in main.enemies: if engaged(e): e.give_up(self, now())
	for k in field.engaged_keys(): field.disengage(k)

## Canavar yakındaysa true; uzaktaysa süren kovalamacayı kapatıp yolu açar
func busy_fighting() -> bool:
	if threatened(): return true
	if in_fight(): break_off()
	return false

func _watch_fight() -> void:
	if not in_fight(): return
	var patience := 0.0; var near_foe := false
	for k in field.engaged_keys():
		var e = main.enemy_by_key(k)
		if e == null or not e.fighting(): field.disengage(k); continue   # sahnede savaşmayan canavarla savaş sürmez
		var d := _flat(e.global_position - player.global_position).length()
		if d > float(e.MP["giveUpDistance"]): e.give_up(self, now()); continue
		if d <= float(e.MP["attackRange"]) + 2.0: near_foe = true
		patience = maxf(patience, float(e.MP["giveUpSec"]))
	if near_foe: contact_t = now()
	if in_fight() and (in_safe_ring() or now() - contact_t > patience): break_off()
	if not in_fight() and not dying: _toast("Savaştan uzaklaştın.", Color(0.75, 0.95, 0.8))
	if in_fight() and (target == null or not target.alive or target.state == "dying"):   # hedef düştü ya da vazgeçti: dövüşülen en yakın canavar hedef olur
		var bd := INF
		for k in field.engaged_keys(): var o = main.enemy_by_key(k); if o != null and o.global_position.distance_to(player.global_position) < bd: bd = o.global_position.distance_to(player.global_position); target = o

# ---------------------------------------------------------------- çatışma
func can_engage() -> bool: return active() and not in_safe_ring() if birlik == null else not dying and not main.descent.moving   # arkadaş yanındayken menü de savaşı durdurmaz

func engaged(e) -> bool: return field.foes.has(e.key) and not field.foes[e.key]["done"]

func engage(e) -> void:
	if engaged(e) or not e.alive or e.state == "dying": return
	contact_t = now(); field.engage(e.key, e.info()); if e.boss: _on_boss_engage(e)
	e.state = "chase"
	e.next_attack = now() + float(e.MP["firstAttackDelay"]) + field.rng.range_f(0.0, float(e.MP["attackInterval"]) * 0.5)
	if target == null or not target.alive: target = e
	for o in main.enemies:   # sürü: yakındaki boştaki canavarlar da katılır
		if o != e and not o.boss and not e.boss and o.kan.is_empty() and e.kan.is_empty() and o.alive and o.state == "idle" and o.global_position.distance_to(e.global_position) <= float(MF["packRadius"]) * float(EdinAge.kind(Rules.data, main.save).get("suruYaricap", 1.0) if main.descent == null else 1.0):
			engage(o)

func disengage(e) -> void:
	field.disengage(e.key)
	if target == e: target = null

## Canavarın saldırısı oyuncuya değer mi (kaçınma dokunulmazlığı, telgraf alanı, ısırık menzili)
func player_hittable(e, p: Dictionary) -> bool:
	if now() < iframe_until or field.down or not (p["tele"] or p.get("bana", true)): return false
	if p["tele"]: return e.in_telegraph(p, player.global_position)
	return _flat(e.global_position - player.global_position).length() <= float(e.MP["attackRange"]) + 0.6

func dodged_since(t0: float) -> bool: return last_dodge_t >= t0 - 0.05

# ---------------------------------------------------------------- patronlar
func _on_boss_engage(e) -> void:
	if e.model: e.model.act("roar")
	main.sfx("kukreme", 0.8 if e.guardian else 1.0); main.cam.shake(float(FEEL["shakeHeavy"]))
	if main.explore: main.explore.show_place(e.display_name(), ("Bölge bekçisi" if e.guardian else "Ara patron") + " · Seviye %d" % e.level, true)

func on_rage(e) -> void:
	if e.haftalik != null and e.haftalik["kural"] == "suru": main.call_pack(e, int(Rules.data["liste"]["haftalik"]["kurallar"]["suru"]["cagir"]))
	if e.model: e.model.act("roar"); e.model.flash(Color(1.0, 0.2, 0.05), 0.35, 1.2, 1.8)
	main.sfx("kukreme", 0.7); main.cam.shake(float(FEEL["shakeCrit"]) * 1.5); EdinFx.ring(main, e.global_position, Color(1.0, 0.25, 0.08), 1.0, 12.0, 0.8); _popup("%s öfkelendi!" % e.display_name(), Color(1.0, 0.3, 0.15))

func on_boss_finisher(e) -> void:
	main.sfx("kukreme", 0.9); _popup("%s: %s" % [e.display_name(), e.def.get("finisher", {}).get("name", "Bitirici") if e.def.get("finisher") is Dictionary else "Büyük saldırı"], Color(1.0, 0.2, 0.3))

func on_strike(e, p: Dictionary) -> void:
	var tur: String = p["p"].get("tur", ""); main.sfx({"yildirim": "yildirim", "ates": "patlama", "zehir": "patlama", "ruh": "patlama", "su": "patlama"}.get(tur, "carpma_yer"), randf_range(0.9, 1.1))
	if e.boss and e.global_position.distance_to(player.global_position) < 16.0: main.cam.shake(float(FEEL["shakeHeavy"]) * (1.8 if p["intent"] == "finisher" else 1.0))

## Hücum eden canavar kayaya çarptı
func on_crash(e) -> void:
	if birlik and not e.kukla: birlik.tell({"t": "carp", "k": e.key})
	main.sfx("carpma_yer", 0.85); main.cam.shake(float(FEEL["shakeHeavy"])); EdinFx.dust(main, e.global_position, 18, 2.0); EdinFx.ring(main, e.global_position, Color(1.0, 0.85, 0.4, 0.9), 0.6, 3.6, 0.5)
	if e.model: e.model.act("hit_heavy"); e.model.flash(Color(1.0, 0.85, 0.5), 0.5, 0.6, 1.3)
	_num(e.global_position + Vector3(0, 0.6, 0), "Sersemledi!", Color(1.0, 0.85, 0.3), 56); main.buzz(30)

## Zehir gölünde durmak: büyük vuruş gibi savurmaz, yalnız can alır
func on_pool(evs: Array) -> void:
	for ev in evs:
		if ev["type"] == "hit": _num(player.global_position, "-%d" % int(ev["dmg"]), Color(0.6, 0.95, 0.25), 48); _model().flash(Color(0.5, 0.9, 0.2), 0.3, 0.3)
		else: on_events([ev])

## Hedefin gövde yarıçapı kadar uzaktan vurulabilir (büyük patronlar)
func reach(tg) -> float: return float(P["attackRange"]) + tg.body

func on_counter_window(e) -> void:
	target = e; main.scribe("kacin")
	main.sfx("karsi"); EdinFx.ring(main, player.global_position, Color(1.0, 0.85, 0.3, 0.9), 1.0, 5.0, 0.45)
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
	if _flat(tg.global_position - player.global_position).length() > reach(tg):
		approach = {"kind": kind, "until": now() + 1.2}
		return
	_execute(kind, tg)

func _execute(kind: String, tg) -> void:
	player.face_dir = _flat(tg.global_position - player.global_position).normalized()
	player.move_scale = 0.35; rehber.did(kind)
	var t := now()
	match kind:
		"quick":
			_beat = _beat % 3 + 1 if t - _beat_t < 1.3 else 1; _beat_t = t; _strong = _beat == 3
			_model().act("quick3" if _strong else "quick"); _swipe("quick")
			sched = {"at": t + 0.12, "kind": "quick", "tg": tg}
			busy_until = t + float(P["quickInterval"])
		"heavy":
			_model().act("heavy"); _swipe("heavy", float(P["heavyWindup"]))
			sched = {"at": t + float(P["heavyWindup"]), "kind": "heavy", "tg": tg}
			busy_until = t + float(P["heavyWindup"]) + float(P["heavyRecover"])
			heavy_cd_until = t + float(P["heavyCooldown"]); field.pw.brace(float(P["heavyWindup"]) + 0.1)
		"breath":
			_model().act("finisher"); _charge(float(P["breathWindup"]))
			sched = {"at": t + float(P["breathWindup"]), "kind": "breath", "tg": tg}
			busy_until = t + float(P["breathWindup"]) + 0.35

## Vuruş ritmi (yalnız his; hasar v2 kurallarında): art arda hızlı vuruşların üçüncüsü daha büyük, sesleri adım adım tizleşir
var _beat := 0
var _beat_t := -99.0
var _strong := false

func _dodge() -> void:
	var second := now() < dodge_cd_until   # Rüzgâr Me'si: bekleme sürerken bir hak daha
	if second and (field.pw.extra_dodges() < 1 or now() < dodge2_until): return
	var dir: Vector3 = player.move_dir()
	if dir == Vector3.ZERO:
		dir = -_flat(target.global_position - player.global_position).normalized() if target and target.alive else -player.forward()
	var dur := float(P["dodgeTime"])
	player.dash(dir * float(P["dodgeDistance"]) / dur, dur)
	iframe_until = now() + float(P["iframeTime"])
	if second: dodge2_until = now() + field.pw.dodge_cooldown() * 2.0
	else: dodge_cd_until = now() + field.pw.dodge_cooldown()
	last_dodge_t = now(); if in_fight() and rehber.now_on == "dodge": rehber.did("dodge")
	busy_until = now() + dur
	sched = {}; approach = {}; buffered = ""
	player.auto_dir = Vector3.ZERO; player.face_dir = Vector3.ZERO; player.move_scale = 1.0
	_model().act("dodge"); main.sfx("kacin"); EdinFx.dust(main, player.global_position, 8, 1.2)

func _pick_target():
	var lock := float(P["lockRange"])
	if target and target.alive and target.state != "dying" and _flat(target.global_position - player.global_position).length() <= lock: return target
	var best = null; var bd := INF
	for e in main.enemies:
		if not e.alive or e.state in ["return", "dying"]: continue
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
	_flush_results()   # yanık/zehirle ölen canavar, oyuncu aynı karede yeniden saldırmadan önce sonuçlanır
	for e in main.enemies: e.field_update(dt, self, now())
	_step_player()
	_flush_results(); _watch_fight()
	_step_loot(dt)
	_update_hud()

func _flush_results() -> void:
	var rs: Array = field.results.duplicate(); field.results.clear()
	for res in rs: _on_result(res)

func _step_player() -> void:
	var t := now()
	if not approach.is_empty():
		if target == null or not target.alive or t > approach["until"]:
			approach = {}; player.auto_dir = Vector3.ZERO
		else:
			var to := _flat(target.global_position - player.global_position)
			if to.length() <= reach(target) * 0.95:
				var k: String = approach["kind"]; approach = {}; player.auto_dir = Vector3.ZERO
				_execute(k, target)
			else:
				player.auto_dir = to.normalized(); player.face_dir = to.normalized()
	if not sched.is_empty() and t >= sched["at"]:
		var s := sched; sched = {}
		var tg = s["tg"]
		if tg and tg.alive and engaged(tg):
			if s["kind"] == "breath": _breath(tg)
			elif _flat(tg.global_position - player.global_position).length() <= reach(tg) + 1.2:
				var evs := field.player_attack(tg.key, s["kind"]); on_events(evs)
				if field.pw.heavy_reset(evs): heavy_cd_until = 0.0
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
		if to.length() <= field.breath_range() + e.body and fwd.angle_to(to.normalized()) <= half: keys.append(e.key)
	_fire_fx(fwd)
	for k in keys:
		var en = main.enemy_by_key(k); if en: EdinFx.burst(main, en.global_position + Vector3(0, 0.8, 0), "alev", 14, 0.7, [Color(elem().lightened(0.5), 0.9), Color(elem(), 0.6), Color(elem().darkened(0.7), 0)], 1.0, 0.5, 2.5, 2.0)
	main.scribe("nefes"); on_events(field.player_breath(tg.key, keys))

# ---------------------------------------------------------------- olaylar → görüntü
func on_events(events: Array, _src = null) -> void:
	for ev in events:
		var e = main.enemy_by_key(ev.get("key", ""))
		match ev["type"]:
			"hit":
				contact_t = now()
				if ev["by"] == "player":
					if e == null: continue
					var heavy: bool = ev["move"] in ["heavy", "finisher", "counter"]
					_hit_number(e.global_position, ev)
					if ev["result"] != "dodge":
						if birlik: birlik.my_hit(e.key, ev["move"])
						var third: bool = _strong and ev["move"] == "quick"; _hitstop(int(FEEL["hitstopHeavyMs"] if heavy or third or ev["result"] == "crit" else FEEL["hitstopMs"]))
						_knock(e, float(FEEL["knockback"]) * (1.6 if heavy else (1.35 if third else 1.0)))
						if e.model:
							if not e.boss or (heavy and e.state != "windup"): e.model.act("hit")
							e.model.flash(Color(1.0, 0.85, 0.65), 0.85)
						var kind: String = "kritik" if ev["result"] == "crit" else ("blok" if ev["result"] == "block" else ("agir" if heavy else "normal"))
						EdinFx.impact(main, e.global_position + Vector3(0, 1.0, 0) + _flat(player.global_position - e.global_position).normalized() * (0.5 + e.body), kind); main.sfx("vurus_" + kind, randf_range(0.93, 1.08) if heavy else BEAT_PITCH[clampi(_beat - 1, 0, 2)] * randf_range(0.98, 1.02)); main.buzz(18 if kind == "normal" else 38)
						if ev["result"] == "crit" or heavy: main.cam.kick(3.0)
						if ev["result"] == "crit": main.cam.shake(float(FEEL["shakeCrit"]))
						elif heavy: main.cam.shake(float(FEEL["shakeHeavy"]))
					_sync_bar(e); if e.huy and heavy and ev["result"] != "dodge": e.huy.hurt(now())
				else:
					_hit_number(player.global_position, ev, true)
					if ev["result"] == "dodge": continue
					_model().flash(Color(1.0, 0.2, 0.12), 0.55, 0.22); EdinFx.impact(main, player.global_position + Vector3(0, 1.1, 0), "normal"); main.sfx("yaralan"); main.buzz(45); main.hud_hurt()
					_model().act("hit_heavy" if ev["move"] in ["heavy", "finisher"] or ev["result"] == "crit" else "hit")
					main.cam.shake(float(FEEL["shakeHeavy"]) * (1.5 if ev["move"] != "quick" else 0.6))
			"dustu": birlik.fell()
			"kardes": birlik.bond(e)
			"combo": if ev["by"] == "player": main.scribe("zincir"); main.sfx("zincir"); _popup(ev["name"] + "!", Color(1.0, 0.6, 0.2))
			"finisher": _popup(("Ejder Nefesi: " if ev["by"] == "player" else "") + str(ev["name"]), Color(1.0, 0.35, 0.15))
			"counter": _popup("Karşı saldırı!", Color(1.0, 0.85, 0.2))
			"status":
				var pos: Vector3 = player.global_position if ev["on"] == "player" else (e.global_position if e else player.global_position)
				_num(pos + Vector3(0, 0.4, 0), EdinCombat.STATUS_NAMES.get(ev["status"], ev["status"]), Color(0.8, 0.6, 1.0), 40)
			"power": _power_fx(ev, e)
			"dot":
				var pos2: Vector3 = player.global_position if ev["on"] == "player" else (e.global_position if e else player.global_position)
				_num(pos2, "-%d" % int(ev["dmg"]), Color(0.7, 0.4, 1.0), 48)
				if ev["on"] != "player" and e: _sync_bar(e)
			"heal":
				_num(player.global_position, "+%d" % int(ev["amount"]), Color(0.4, 1.0, 0.5), 48)

## İki canavar yakın mı (güçlerin çevre etkisi)
func _is_near(a: String, b: String, r: float) -> bool:
	var x = main.enemy_by_key(a); var y = main.enemy_by_key(b)
	return x != null and y != null and _flat(x.global_position - y.global_position).length() <= r + y.body

const YILDIRIM := Color(0.62, 0.78, 1.0)
func power_color(id: String) -> Color: return YILDIRIM if id == "yildirim" else Color(Rules.data["me"]["levhalar"][id.substr(3)]["color"] if id.begins_with("me:") else Rules.data["gear"]["powers"][id]["color"])

## Eşya gücü tetiklendi: kendi renginde kısa bir iz; hasar sayısı da o renkte
func _power_fx(ev: Dictionary, e) -> void:
	var id: String = ev["id"]; var col := power_color(id); var me: bool = ev.get("on", "") == "player" or e == null; var at: Vector3 = player.global_position if me else e.global_position
	match id:
		"anzu_kanat": EdinFx.bolt(main, at, col); EdinFx.flash(main, at + Vector3(0, 0.8, 0), "parlama", col, 4.0, 0.25); main.sfx("yildirim", 1.2); main.cam.shake(float(FEEL["shakeHeavy"]))
		"lahmu_kapi": EdinFx.ring(main, at, Color(col, 0.9), 0.6, 5.0, 0.4); EdinFx.dust(main, at, 12, 1.8); main.sfx("carpma_yer"); main.cam.shake(float(FEEL["shakeHeavy"]))
		"basmu_dis": EdinFx.burst(main, at + Vector3(0, 0.7, 0), "alev", 9, 0.6, [Color(col, 0.9), Color(col, 0.6), Color(col.darkened(0.6), 0)], 0.7, 1.0, 3.0, 2.0)
		"diken": EdinFx.burst(main, at + Vector3(0, 0.9, 0), "parlama", 10, 0.35, [Color.WHITE, col, Color(col, 0)], 0.16, 3.0, 6.0, -10.0)
		"usumgallu_tac", "yildirim": pass
		"me:alev": EdinFx.burst(main, at + Vector3(0, 0.8, 0), "alev", 12, 0.6, [Color(elem().lightened(0.5), 0.9), Color(elem(), 0.6), Color(elem().darkened(0.7), 0)], 0.9, 0.5, 2.5, 2.0)
		"me:golge": EdinFx.ring(main, at, Color(col, 0.9), 3.4, 0.6, 0.5); if e and e.model: e.model.flash(col, 0.6, 0.6, 1.6)
		"kor_zinciri": EdinFx.burst(main, player.global_position + Vector3(0, 1.0, 0), "parlama", 10, 0.5, [Color.WHITE, col, Color(col, 0)], 0.2, 1.0, 3.0, 2.0)
		"inanna", "kralice_pul": EdinFx.ring(main, at, Color(col, 0.95), 0.5, 6.0, 0.7); EdinFx.flash(main, at + Vector3(0, 1.0, 0), "parlama", col, 5.0, 0.5); _popup(Rules.data["gear"]["powers"][id]["name"], col); main.sfx("seviye" if id == "inanna" else "karsi")
		_: EdinFx.ring(main, at, Color(col, 0.8), 0.6, 3.4, 0.4)
	if ev.has("dmg"): _num(at + Vector3(0, 0.35, 0), "%d" % int(ev["dmg"]), col, 60)
	if not me: _sync_bar(e)

func _on_result(res: Dictionary) -> void:
	var e = main.enemy_by_key(res.get("key", ""))
	if birlik and res["winner"] == "player": birlik.killed(res.get("key", ""))
	if res["winner"] == "player":
		var deep: bool = res.get("inis", false); var msg := "+%d ruh özü   +%d şekel" % [int(res["oz"]), int(res["sekel"])]; if deep: msg = "+%d ruh özü" % int(res["oz"])
		for d in res["drops"]: msg += "   " + Rules.data["items"][d]["name"]
		_toast(msg, Color(0.6, 0.9, 1.0))
		if res.get("gear") != null:
			var own := (EdinGear.has_power(res["gear"]) or deep) and EdinGear.add_item(Rules.data, main.save, res["gear"])   # güçlü eşya hemen çantaya yazılır: oyun kapansa da kaybolmaz
			if e: spawn_loot(e.global_position, res["gear"], own)
		if target == e: target = null
		if e:
			e.state = "dying"
			if main.fast: e.kill()
			else:
				var fx := Node3D.new(); fx.set_script(load("res://scripts/world/soul_absorb.gd")); fx.main_text = false; main.add_child(fx)
				var ab: Dictionary = res["absorb"]
				if e.model: e.model.act("die")
				e.label.visible = false; e._show_decal(false); main.sfx("ol_buyuk" if e.boss else ("ol_yilan" if e.type_id == "basmu" else "ol_kulullu"), {"ugallu_yabani": 0.85, "kusarikku_yabani": 0.7, "uridimmu": 0.8, "mushussu": 0.75}.get(e.type_id, 1.0))
				fx.play(e.global_position, player, e, ab["kind"], float(ab["dur"]) * 0.6, float(ab["oz"]))
				fx.finished.connect(func(): e.kill(); fx.queue_free())
		var extra := 0
		if e and not deep: extra = EdinCamp.on_win(Rules.data, main.save, main.ZONE, e.info())
		if extra > 0: _toast(msg.replace("+%d şekel" % int(res["sekel"]), "+%d şekel" % (int(res["sekel"]) + extra)), Color(0.6, 0.9, 1.0))
		_core_news(res, e); _feud_news(res, e)
		if not field.in_fight() and (main.descent == null or main.descent.last_wave()): _model().act("victory"); _slowmo(int(FEEL["lastKillSlowMs"]), float(FEEL["lastKillSlowScale"]))
		main.persist(); main._refresh_hud()
	elif res["winner"] == "enemy":
		_die(res)

## Kan davası, haftanın patronu ve Kâtibin Listesi'ne işlenen zafer
func _feud_news(res: Dictionary, e) -> void:
	var mu := int(res.get("muhur", 0)); if mu > 0: main.news("Mühür kırıldı  %d / 3" % mu, "Son Kapı açıldı: Derin Edin'in sonunda seni bekliyor" if mu >= 3 else "Üç bekçi de yenilince Son Kapı yeniden açılır", EdinUi.RUH); main.sfx("seviye")
	var k = res.get("kan"); var h = res.get("hafta")
	if k != null: main.news("İntikam alındı", "%s öldü   +%d öz%s" % [EdinUi.monster_name(k["ad"]), int(k["geri"] + k["oz"]), "  (%d senindi)" % int(k["geri"]) if k["geri"] > 0 else ""], Color(1.0, 0.5, 0.42)); main.sfx("gorev")
	if h != null: main.news("Haftanın patronu yenildi", "+%d öz   +%d şekel" % [h["oz"], h["sekel"]], EdinUi.ALTIN); main.sfx("gorev")
	if e == null: return
	if e.boss: main.scribe("patron")
	else: main.scribe("av", e.type_id)

## Çekirdek düşmesi, çatlayan eski yumurta, açılan bölge: ekranda haber verilir
func _core_news(res: Dictionary, e) -> void:
	var SC: Dictionary = Rules.data["soulCores"]; var cs: Array = res.get("cores", [])
	for i in cs.size():
		var t: Dictionary = SC["types"][cs[i]["type"]]; var col := Color(t["color"]).lightened(0.25)
		if e and not main.fast: _core_fly(e.global_position, col, 0.5 + i * 0.35)
	if not cs.is_empty():
		var names := {}
		for c in cs: names[c["type"]] = int(names.get(c["type"], 0)) + 1
		var l := []; for k in names: l.append(("%d× " % names[k] if names[k] > 1 else "") + SC["types"][k]["name"])
		var full: bool = cs.any(func(c): return not c["toBag"])
		main.news(", ".join(l) + ("  (çekirdek çantan dolu, bir kısmı kayboldu)" if full else ""), "Kapıda aç: yeni ejderha ya da mitolojik yaratık", Color(SC["types"][cs[-1]["type"]]["color"]).lightened(0.35)); main.sfx("cekirdek")
	if e and e.guardian and e.type_id == Rules.data["inis"]["acan"] and int(EdinDescent.ensure(main.save)["giris"]) == 0 and not res.get("inis", false): main.news("Yedi Kat açıldı", "Ruh Kapısı'nın altına in: her kapıda bir kut al, bir şey bırak", Color(0.72, 0.85, 1.0))
	if e and e.guardian and e.type_id == Rules.data["sehir"]["acan"] and EdinCity.total(main.save) == 0 and not res.get("inis", false): main.news("Kapı Şehri", "Kapı avlusundaki harabeleri artık onarabilirsin", EdinUi.ALTIN)
	if res.get("hatched") != null: main.news("Yumurta çatladı", "Sonucu kapıda, Ruh Çekirdekleri ekranında gör", EdinUi.ALTIN)
	if res.get("unlocked") != null:
		var z := EdinKiyiWorld.zone_view(res["unlocked"]); main.news("%s açıldı" % z["ad"], "Bekçinin ardındaki geçitten ya da Ruh Kapısı'ndan git", EdinUi.ALTIN); main.sfx("seviye"); if main.explore: main.explore.refresh_pass()

func _core_fly(from: Vector3, col: Color, delay: float) -> void:
	await get_tree().create_timer(delay).timeout
	var n := Node3D.new(); main.add_child(n); n.global_position = from + Vector3(0, 0.6, 0)
	var g := MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = 0.28; sm.height = 0.62; sm.radial_segments = 8; sm.rings = 4; g.mesh = sm; var m := StandardMaterial3D.new(); m.albedo_color = col; m.emission_enabled = true; m.emission = col; m.emission_energy_multiplier = 1.6; m.metallic = 0.4; m.roughness = 0.25; g.material_override = m; n.add_child(g)
	var p := EdinFx.particles("parlama", 14, 0.9, col, 0.24); p.local_coords = false; n.add_child(p); p.emitting = true; EdinFx.flash(main, n.global_position, "parlama", col, 3.0, 0.5)
	var tw := n.create_tween(); tw.tween_property(n, "global_position", from + Vector3(0, 2.6, 0), 0.7).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC); tw.parallel().tween_property(g, "rotation:y", 9.0, 1.6); tw.tween_interval(0.5)
	var s := n.global_position + Vector3(0, 2.0, 0); tw.tween_method(func(k: float): n.global_position = s.lerp(player.global_position + Vector3(0, 1.2, 0), k); n.scale = Vector3.ONE * (1.0 - k * 0.7), 0.0, 1.0, 0.45).set_ease(Tween.EASE_IN)
	tw.tween_callback(func(): EdinFx.ring(main, player.global_position, Color(col, 0.9), 0.5, 4.0, 0.5); n.queue_free())

func _die(res: Dictionary) -> void:
	if res.get("inis", false): _die_deep(res); return
	dying = true; player.locked = true
	sched = {}; approach = {}; buffered = ""; held_quick = false
	player.auto_dir = Vector3.ZERO; player.face_dir = Vector3.ZERO; player.move_scale = 1.0
	target = null
	for e in main.enemies:
		if e.alive and e.state in ["chase", "windup", "recover"]: e.state = "return"; e._show_decal(false)
	var by = main.enemy_by_key(res.get("key", "")); var broken := EdinGear.equipped_items(main.save).any(func(x): return int(x["dur"]) <= 0)
	if main.explore and (broken or (by and by.boss)): main.explore.news("Yenildin", "Takımın kırıldı: Çanta'dan tamir et" if broken else "Yerdeki kırmızı alan dolmadan Kaçın ile dışına çık", Color(1.0, 0.55, 0.4))
	var kn = res.get("kan"); if kn != null:
		var ad := EdinUi.monster_name(EdinFeud.title(Rules.data, kn["dava"])); var oz := int(kn["dava"]["oz"]); var tail := "Özünden %d taşıyor. Bul ve geri al" % oz if oz > 0 else "Bölgede dolaşıyor. Bul ve intikamını al"
		main.news({"dogdu": "Kan davası", "buyudu": "Düşmanın büyüdü" if kn.get("kademe", false) else "Yine kazandı", "topladi": "Özünü o topladı"}[kn["tur"]], ad + ": " + tail, Color(1.0, 0.4, 0.35))
	_model().act("die"); main.sfx("yenilgi")
	_toast("Yenildin… Kapıya döndün. Kaybedilen öz: %d%s" % [int(res.get("lost", 0)), _lost_cores(res)], Color(1.0, 0.5, 0.45))
	if not main.fast: await get_tree().create_timer(1.6).timeout
	if kn != null: main.feud_changed(res.get("key", ""), kn["tur"])
	player.global_position = main.spawn_point(); main.cam.snap()
	_model().revive()
	main.save["inRun"] = true
	player.locked = false; dying = false
	main.persist(); main._refresh_hud()

## İnişte yenilgi: özet penceresi açılır, oyuncu Ruh Kapısı'na döner (main.descent)
func _die_deep(res: Dictionary) -> void:
	dying = true; player.locked = true; sched = {}; approach = {}; buffered = ""; held_quick = false; target = null
	player.auto_dir = Vector3.ZERO; player.face_dir = Vector3.ZERO
	for e in main.enemies: if e.alive: e.state = "return"; e.pending = {}; e._show_decal(false)
	_model().act("die"); main.sfx("yenilgi"); main.persist()
	if not main.fast: await get_tree().create_timer(1.6).timeout
	main.descent.over(res)

func _lost_cores(res: Dictionary) -> String:
	var c = res.get("coresLost"); var n := 0
	if c is Dictionary: for t in Rules.data["soulCores"]["order"]: n += int((c["lost"] if c.has("lost") else c).get(t, 0))
	return ", çekirdek: %d" % n if n > 0 else ""

## Oyuncunun elementi: nefes, alev ve ağır vuruş rengi
const ELEM := {"ates": Color(1.0, 0.45, 0.10), "su": Color(0.20, 0.60, 1.0), "zehir": Color(0.66, 0.34, 1.0), "tas": Color(1.0, 0.72, 0.30)}
func elem() -> Color:
	var c: Dictionary = Rules.data["creatures"][main.save["creature"]["id"]]; return ELEM.get(c.get("element"), {"ugallu": Color(0.7, 0.8, 1.0), "girtablullu": Color(0.6, 0.95, 0.3), "kulullu": Color(0.2, 0.75, 0.95), "kusarikku": Color(1.0, 0.6, 0.25)}.get(main.save["creature"]["id"], Color(1.0, 0.45, 0.10)))

# ---------------------------------------------------------------- ganimet (Adım 4)
func spawn_loot(pos: Vector3, item: Dictionary, own := false) -> void:
	var q: Dictionary = Rules.data["gear"]["qualities"][item["quality"]]
	var col := Color(q["color"])
	var n := Node3D.new(); main.add_child(n)
	n.global_position = main.world.resolve(Vector3(pos.x + randf_range(-0.6, 0.6), 0.0, pos.z + randf_range(-0.6, 0.6)), 0.7); main.sfx("ganimet")
	var h: float = LOOT_HEIGHT.get(item["quality"], 1.0)
	var beam := MeshInstance3D.new(); var cm := QuadMesh.new(); cm.size = Vector2(1.5, h * 2.4); beam.mesh = cm; beam.position.y = h * 0.35; beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bm := StandardMaterial3D.new(); bm.albedo_color = Color(col.r, col.g, col.b, 0.38)
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.albedo_texture = load("res://assets/tex/fx_parlama.png"); bm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; bm.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y; bm.albedo_color.a = 0.85
	beam.material_override = bm; n.add_child(beam)
	var gem := MeshInstance3D.new(); var pm := PrismMesh.new(); pm.size = Vector3(0.35, 0.45, 0.35); gem.mesh = pm
	var gm := StandardMaterial3D.new(); gm.albedo_color = col; gm.emission_enabled = true; gm.emission = col; gm.emission_energy_multiplier = 1.5
	gem.material_override = gm; gem.position.y = 0.6; gem.name = "Gem"; n.add_child(gem)
	var lbl := Label3D.new(); lbl.text = EdinGear.display_name(item); lbl.modulate = col.lightened(0.35 if item["quality"] == "kizil" else 0.0); lbl.font_size = 46; lbl.outline_size = 12
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED; lbl.no_depth_test = true; lbl.position.y = min(h, 2.4) + 0.3; n.add_child(lbl)
	loots.append({"node": n, "item": item, "t0": now(), "warned": false, "own": own})
	if own and not main.fast and EdinGear.has_power(item): _power_find(n, item, col)
	if item["quality"] in ["mor", "altin", "kizil"]:
		_popup("%s ganimet!" % q["name"], col.lightened(0.35 if item["quality"] == "kizil" else 0.0)); main.cam.shake(float(FEEL["shakeHeavy"]))

## Güçlü eşyanın adı ve ne yaptığı (savaş sürüyorsa haber bitmesini bekler)
func tell_power(item: Dictionary) -> void:
	main.news(item["name"], EdinPowers.text(Rules.data, item["guc"]), Color(Rules.data["gear"]["qualities"][item["quality"]]["color"]).lightened(0.25))

## Bulma anı: ışık sütunu, halkalar, özel ses, kısa ağır çekim
func _power_find(n: Node3D, item: Dictionary, col: Color) -> void:
	main.sfx("mistik"); main.buzz(120); _slowmo(500, 0.35)
	var l := OmniLight3D.new(); l.light_color = col; l.omni_range = 12.0; l.light_energy = 6.0; l.position.y = 1.5; n.add_child(l)
	var c := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2(1.0, 26.0); c.mesh = q; c.position.y = 9.0; c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y; m.albedo_texture = load("res://assets/tex/fx_parlama.png"); m.albedo_color = Color(col.lightened(0.2), 1.0); m.disable_fog = true; c.material_override = m; n.add_child(c)
	var p := EdinFx.particles("parlama", 26, 1.1, col.lightened(0.3), 0.2); p.direction = Vector3.UP; p.spread = 12.0; p.initial_velocity_min = 2.0; p.initial_velocity_max = 5.0; p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; p.emission_sphere_radius = 0.6; n.add_child(p); p.emitting = true
	for i in 3:
		get_tree().create_timer(0.15 + i * 0.35).timeout.connect(func(): if is_instance_valid(n): EdinFx.ring(main, n.global_position, Color(col, 0.9), 0.4, 7.0, 0.8))

func _step_loot(dt: float) -> void:
	var life := float(Rules.c()["groundItemSeconds"])
	for L in loots.duplicate():
		var n: Node3D = L["node"]
		var gem := n.get_node("Gem") as Node3D
		gem.rotation.y += dt * 2.0; gem.position.y = 0.6 + sin(now() * 3.0) * 0.08
		if L["own"]:   # güçlü eşya: kısa süre parlar, sonra ejderhaya uçar
			var age: float = now() - L["t0"]
			if age > 1.8: n.global_position = n.global_position.lerp(player.global_position + Vector3(0, 0.4, 0), minf(1.0, dt * 6.0 * (age - 1.4)))
			if main.fast or age > 5.0 or (age > 1.8 and n.global_position.distance_to(player.global_position) < 1.3):
				main.sfx("al"); EdinFx.ring(main, player.global_position, Color(Rules.data["gear"]["qualities"][L["item"]["quality"]]["color"]), 0.5, 5.0, 0.6)
				n.queue_free(); loots.erase(L)
				if EdinGear.has_power(L["item"]): tell_power(L["item"])
				else: var q2: Dictionary = Rules.data["gear"]["qualities"][L["item"]["quality"]]; _toast("%s: %s" % [q2["name"], EdinGear.display_name(L["item"])], Color(q2["color"]))
			continue
		if dying: continue
		if _flat(n.global_position - player.global_position).length() < 1.7:
			if EdinGear.add_item(Rules.data, main.save, L["item"]):
				var q: Dictionary = Rules.data["gear"]["qualities"][L["item"]["quality"]]
				main.sfx("al"); EdinFx.burst(main, n.global_position + Vector3(0, 0.6, 0), "parlama", 16, 0.6, [Color.WHITE, Color(q["color"]), Color(q["color"], 0)], 0.2, 1.5, 4.0, 2.0)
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

## Son düşman düşerken kısa ağır çekim
func _slowmo(ms: int, k: float) -> void:
	if main.fast or ms <= 0: return
	_hitstop_n += 1; Engine.time_scale = k
	await get_tree().create_timer(ms / 1000.0, true, false, true).timeout
	_hitstop_n -= 1
	if _hitstop_n <= 0: _hitstop_n = 0; Engine.time_scale = 1.0

func _knock(e, dist: float) -> void:
	if e.boss: dist *= 0.0 if e.state == "windup" else 0.2   # patronlar kolay itilmez; uyarı alanı yerinde kalır
	var dir := _flat(e.global_position - player.global_position).normalized()
	var tw: Tween = e.create_tween()
	tw.tween_property(e, "global_position", main.world.resolve(e.global_position + dir * dist, 0.7), 0.08)
	var s: Vector3 = e.scale
	var tw2: Tween = e.create_tween()
	tw2.tween_property(e, "scale", Vector3.ONE * Vector3(1.03, 0.98, 1.03) if e.boss else s * Vector3(1.12, 0.9, 1.12), 0.05)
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

## Pençe izi: ısırık/pençe hamlesinin görünen yayı
var _sw := false
func _swipe(kind: String, delay := 0.0) -> void:
	_sw = not _sw; var mir := _sw
	if delay > 0.0: await get_tree().create_timer(maxf(0.0, delay - 0.05)).timeout
	if dying or not is_inside_tree(): return
	var f: Vector3 = player.face_dir if player.face_dir.length() > 0.01 else player.forward()
	var yaw := atan2(f.x, f.z); var at := player.global_position + f * 1.5 + Vector3(0, 1.0, 0)
	if kind == "heavy":
		EdinFx.slash(main, at, yaw, elem(), 4.6, mir, 0.6); EdinFx.slash(main, at, yaw, elem().lightened(0.35), 4.0, not mir, 0.5); EdinFx.dust(main, player.global_position + f, 10, 1.6); main.sfx("savur_agir")
	else: EdinFx.slash(main, at, yaw, elem().lightened(0.45) if _strong else Color(1.0, 0.8, 0.5), 4.2 if _strong else 3.2, mir); main.sfx("savur", BEAT_PITCH[clampi(_beat - 1, 0, 2)])

func _charge(dur: float) -> void:
	main.sfx("nefes")
	var p := EdinFx.particles("parlama", 24, dur, elem(), 0.22); p.one_shot = true; p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; p.emission_sphere_radius = 1.4; p.radial_accel_min = -9.0; p.radial_accel_max = -6.0
	player.add_child(p); p.position = Vector3(0, 1.5, 0.7); p.emitting = true
	get_tree().create_timer(dur + 0.5).timeout.connect(p.queue_free)

func _fire_fx(fwd: Vector3) -> void:
	var root := Node3D.new(); main.add_child(root); var p: CPUParticles3D = null; var k := elem()
	for layer in 3:   # çekirdek alev, dış alev, duman
		var q := EdinFx.particles(["alev", "alev", "duman"][layer], [70, 60, 24][layer], [0.55, 0.75, 1.1][layer], Color.WHITE, [0.7, 1.15, 1.3][layer], layer < 2)
		q.one_shot = true; q.explosiveness = 0.15; q.direction = Vector3(0, 0.02, 1); q.spread = float(P["breathAngleDeg"]) * [0.18, 0.36, 0.3][layer]; q.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; q.emission_sphere_radius = 0.15
		q.initial_velocity_min = 8.0; q.initial_velocity_max = 13.0; q.damping_min = 5.0; q.damping_max = 8.0; q.gravity = Vector3(0, 1.8, 0); q.angle_max = 360.0; q.angular_velocity_max = 220.0; q.scale_amount_curve = EdinFx.curve([0.35, 1.0, 1.7])
		q.color_ramp = EdinFx.ramp([[Color(k.lightened(0.75), 1), Color(k.lightened(0.35), 0.9), Color(k, 0.5), Color(k.darkened(0.7), 0)], [Color(k.lightened(0.2), 0.8), Color(k, 0.7), Color(k.darkened(0.3), 0.4), Color(k.darkened(0.8), 0)], [Color(0.2, 0.15, 0.12, 0), Color(0.2, 0.15, 0.12, 0.3), Color(0.25, 0.2, 0.18, 0.15), Color(0.3, 0.25, 0.2, 0)]][layer])
		root.add_child(q); p = q
	var gl := OmniLight3D.new(); gl.light_color = k; gl.omni_range = 11.0; gl.light_energy = 5.0; gl.position = Vector3(0, 0.6, 2.5); root.add_child(gl); gl.create_tween().tween_property(gl, "light_energy", 0.0, 0.9)
	root.global_position = player.global_position + fwd * 1.25 + Vector3(0, 1.35, 0); root.rotation.y = atan2(fwd.x, fwd.z)
	for c in root.get_children(): if c is CPUParticles3D: c.emitting = true
	main.cam.kick(5.0)
	main.cam.shake(float(FEEL["shakeHeavy"]))
	get_tree().create_timer(1.4).timeout.connect(root.queue_free)

# ---------------------------------------------------------------- arayüz
func _build_hud() -> void:
	hud = Control.new(); hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main.get_node("HUD").add_child(hud)
	vit = Control.new(); vit.set_script(load("res://scripts/world/vitals.gd")); hud.add_child(vit)
	# sağ alt: eylem düğmeleri (baş parmak yayı)
	var specs := {"quick": [Vector4(-206, -206, -26, -26), "pence", Color(1.0, 0.84, 0.55)], "heavy": [Vector4(-340, -152, -214, -26), "agir", Color(1.0, 0.58, 0.36)],
		"dodge": [Vector4(-144, -340, -18, -214), "kanat", Color(0.62, 0.86, 1.0)], "breath": [Vector4(-306, -306, -176, -176), "alev", Color(1.0, 0.45, 0.14)]}
	for id in specs:
		var b := Button.new(); b.set_script(load("res://scripts/world/icon_button.gd")); b.setup(specs[id][1], specs[id][2], "" if touch else KEYS[id])
		var o: Vector4 = specs[id][0]
		b.anchor_left = 1.0; b.anchor_top = 1.0; b.anchor_right = 1.0; b.anchor_bottom = 1.0
		b.offset_left = o.x; b.offset_top = o.y; b.offset_right = o.z; b.offset_bottom = o.w
		hud.add_child(b); b.tapped.connect(press.bind(id)); btn[id] = b
	btn["breath"].pips = 0; btn["breath"].pip_max = int(Rules.data["combat2"]["maxPoints"])
	popup = _center_label(92, 40); popup.add_theme_font_override("font", EdinUi.title_font())
	toast = _center_label(142, 24)
	fps_lbl = EdinUi.label("", 16, Color(1, 1, 1, 0.7)); fps_lbl.anchor_top = 1.0; fps_lbl.anchor_bottom = 1.0; fps_lbl.offset_left = 16; fps_lbl.offset_top = -30; hud.add_child(fps_lbl)
	rehber = PanelContainer.new(); rehber.set_script(load("res://scripts/world/rehber.gd")); hud.add_child(rehber); rehber.setup(main, self)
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
	var c: Dictionary = main.save["creature"]; var t := now(); hud.visible = hud.visible and main.title == null and (main.explore == null or main.explore.menu == null)
	vit.max_hp = float(main.fr.max_hp(main.save)); vit.hp = float(field.player["hp"]) if field.player != null else float(c["hp"])
	if field.player != null: vit.max_hp = float(field.player["maxHp"])
	vit.level = int(c["level"]); vit.title = Rules.data["creatures"][c["id"]]["name"]; vit.oz = float(c["oz"]) + float(main.save["carriedOz"]); vit.oz_max = float(EdinFightResult.oz_to_next(int(c["level"])))
	var pts := int(field.player["points"]) if field.player != null else 0
	vit.pts = pts; vit.pts_max = int(Rules.data["combat2"]["maxPoints"])
	btn["heavy"].cd = clampf((heavy_cd_until - t) / float(P["heavyCooldown"]), 0.0, 1.0); btn["dodge"].cd = 0.0 if field.pw.extra_dodges() > 0 and t >= dodge2_until else clampf((dodge_cd_until - t) / field.pw.dodge_cooldown(), 0.0, 1.0)
	btn["breath"].tint = elem(); btn["breath"].dim = not field.can_breathe(); btn["breath"].pips = pts; btn["breath"].glow = (0.6 + 0.4 * sin(t * 7.0)) if pts >= vit.pts_max else 0.0
	var counter: bool = target != null and field.foes.has(target.key) and t <= float(field.foes[target.key]["counter_until"])
	var hint := field.chain_hint(); var pulse := 0.75 + 0.25 * sin(t * 9.0)
	btn["quick"].glow = 1.0 if counter else float(hint.get("quick", 0.0)) * pulse
	if target != null and field.kardes_ready(target.key): hint["heavy"] = 1.0   # arkadaşın açtı: Ağır ile Kardeş Zinciri'ni tamamla
	btn["heavy"].glow = float(hint.get("heavy", 0.0)) * pulse if btn["heavy"].cd <= 0.0 else 0.0
	if main.title == null and birlik == null: rehber.step()
	for id in btn: btn[id].sync()
	fps_lbl.visible = EdinSettings.g("fps"); fps_lbl.text = "FPS %d" % Engine.get_frames_per_second()
	var show_ring: bool = target != null and target.alive and target.state != "dying"
	ring.visible = show_ring; main.cam.focus_enemy = target if show_ring and in_fight() else null; player.can_run = not in_fight()
	vit.foe_name = ""; vit.boss = false
	for e in main.enemies: if e.engaged_hide != in_fight(): e.engaged_hide = in_fight()
	var line: Color = main.world.line_color(); var foe_line: Color = main.world.line_color(true); _model().outline(_buff_line(line))
	for e in main.enemies:
		if not e.model or not e.model.visible: continue
		var close: bool = e.alive and e.state != "dying" and _flat(e.global_position - player.global_position).length() < 26.0
		var hot: bool = show_ring and e == target and in_fight()
		e.model.outline(Color(0, 0, 0, 0) if not close else (Color(1.0, 0.16, 0.14) if not e.kan.is_empty() else (foe_line if hot else line)), hot); e.bar_on_top = hot
	if show_ring:
		_seat_ring(target.global_position); ring.scale = Vector3.ONE * (1.0 + target.body * 0.9 + sin(t * 5.0) * 0.04)
		if in_fight(): vit.boss = target.boss; vit.rage = target.boss and field.raged(target.key); vit.foe_name = target.label.text; vit.foe_col = target.label.modulate; vit.foe = target.hp_frac; vit.foe_warn = target.state == "windup" and target.pending.get("tele", false)
	if vit.foe_name != _foe_last: _foe_last = vit.foe_name; vit.foe_lag = vit.foe

## Halka zeminin eğimine yatar (derinlik testi açık olduğundan yokuşta gömülmesin)
func _seat_ring(p: Vector3) -> void:
	var w: EdinKiyiWorld = main.world; var r := 1.3
	var dx := w.height_at(p.x + r, p.z) - w.height_at(p.x - r, p.z); var dz := w.height_at(p.x, p.z + r) - w.height_at(p.x, p.z - r)
	var up := Vector3(-dx, 2.0 * r, -dz).normalized(); var x := up.cross(Vector3.BACK).normalized() if absf(up.z) < 0.9 else Vector3.RIGHT
	ring.global_transform = Transform3D(Basis(x, up, x.cross(up)), Vector3(p.x, w.height_at(p.x, p.z), p.z) + up * 0.14)

## Süreli güç çalışırken ejderhanın çizgisi gücün rengine döner
func _buff_line(line: Color) -> Color:
	var id := field.pw.running(); return line if id == "" else power_color(id)

func _build_ring() -> void:
	ring = MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(2.9, 2.9); ring.mesh = pm; ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m: StandardMaterial3D = EdinFx.mat("halka", true, false).duplicate(); m.albedo_color = Color(1.0, 0.42, 0.1, 0.9); m.no_depth_test = false   # yerde durur: gövdelerin üstüne çizilmez
	ring.material_override = m; ring.visible = false
	main.add_child(ring)

# ---------------------------------------------------------------- yardımcılar
func _model(): return player.get_node("Model")

static func _flat(v: Vector3) -> Vector3: return Vector3(v.x, 0, v.z)

func _sync_bar(e) -> void:
	if field.foes.has(e.key):
		var en: Dictionary = field.foes[e.key]["e"]
		e.set_hp_frac(en["hp"] / en["maxHp"])
