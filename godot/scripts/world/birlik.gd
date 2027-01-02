# Edin — Kan Kardeşi: iki kişilik Yedi Kat'ın sahnesi. inis.gd, arkadaş bağlıyken kurar; ayrılırsa (alone) iniş tek kişiyle sürer.
# Kim neye karar verir:
#   odayı kuran  : canavarların doğuşu, yürüyüşü, kime saldırdığı, kalan canı; katın bitişi, kart seçimi, taç
#   herkes       : kendi ejderhası, vuruşunun hasarı, bir saldırının KENDİSİNE değip değmediği, kendi ödülü
# Canavarın canı pay (0..1) olarak gider gelir: iki telefon aynı canavarı kendi ejderhasının seviyesinde kurar.
# Saniyede rules.birlik.ag.hz kez "o" iletisi (yer, can, hareketler, verilen hasar) gider; saldırı, ölüm, düşme gibi olaylar hemen gider.
extends Node

var main
var inis
var ctl
var ag: EdinAg
var B: Dictionary
var konuk := false          # odaya katılan taraf
var ally: Node3D
var panel: Control
var es_kat := 0             # arkadaşın bulunduğu kat ve durumu
var es_hal := ""
var oy := -1                # benim kart oyum; es_oy arkadaşınki
var es_oy := -1
var skor := [0, 0]          # alınan taçlar: [ben, arkadaş]
var lift := 0.0             # kaldırma ilerlemesi (0..1); es_lift: arkadaşın beni kaldırışı
var es_lift := 0.0
var _oy_t := 0.0
var _acc := 0.0
var _acts := []
var _moves := []
var _dmg := {}              # gönderilmeyi bekleyen hasar payları
var _sent := []             # konuk: kurucunun henüz işlemediği paylar [[sıra, anahtar, pay]]
var _seq := 0
var _ack := 0
var _seen := {}             # anahtar -> son görülen can (kendi hasarımı ölçmek için)
var _net_dead := {}
var _stun := {}
var _aim_t := {}
var _pay := [0.0, 0.0]      # bu katta katkı (kurucu ölçer): [ben, arkadaş]
var _my_crown: Node3D

func setup(i) -> void:
	inis = i; main = i.main; ctl = main.field_ctl; ag = EdinAg.it; B = Rules.data["birlik"]; konuk = not ag.kurucu
	ctl.birlik = self; ctl.field.ortak = true; ag.geldi.connect(_got); ag.koptu.connect(alone)
	ally = Node3D.new(); ally.set_script(load("res://scripts/world/arkadas.gd")); ally.set_meta("ad", friend()); main.add_child(ally); ally.setup(ag.es)
	main.player.get_node("Model").acted.connect(func(a: String): if not a in ["die", "victory"]: _acts.append(a))
	panel = Control.new(); panel.set_script(load("res://scripts/world/birlik_panel.gd")); panel.birlik = self; ctl.hud.add_child(panel)

func friend() -> String: return str(ag.es.get("ad", "Arkadaşın"))
func tell(m: Dictionary) -> void: ag.yolla(m)
func together() -> bool: return es_kat == int(inis.run["kat"]) and es_hal == inis.run["hal"]

# ---------------------------------------------------------------- kare döngüsü
func _process(dt: float) -> void:
	if main.save.is_empty() or inis.moving or inis.ended: return
	_measure(); _step_lift(dt)
	if ctl.field.down: main.player.locked = true
	if konuk: _report_stuns()
	else: _choose_targets(dt); _count_votes(dt)
	_acc += dt / maxf(0.01, Engine.time_scale)
	if _acc >= 1.0 / float(B["ag"]["hz"]): _acc = 0.0; _send_state()

func _send_state() -> void:
	var p: CharacterBody3D = main.player; var f: EdinField = ctl.field; var v: Vector3 = p.velocity if p.dash_left <= 0.0 else p.dash_vel
	var hp: float = f.player["hp"] / f.player["maxHp"] if f.player != null else float(main.save["creature"]["hp"]) / maxf(1.0, main.fr.max_hp(main.save)); _seq += 1
	var m := {"t": "o", "q": _seq, "p": p.global_position, "r": p.rotation.y, "w": v.length() / maxf(p.speed, 0.01), "h": hp, "kat": int(inis.run["kat"]), "hal": inis.run["hal"], "kl": int(inis.run["kalan"]), "oy": oy}
	if lift > 0.0: m["l"] = lift
	if not _acts.is_empty(): m["a"] = _acts.slice(-4); _acts = []
	if not _moves.is_empty(): m["m"] = _moves; _moves = []
	if konuk and not _dmg.is_empty():
		m["d"] = []; for k in _dmg: m["d"].append([k, _dmg[k]]); _sent.append([_seq, k, _dmg[k]])
		_dmg = {}
	if not konuk:
		m["k"] = _ack; m["z"] = inis.left; m["g"] = inis.wave; m["c"] = []
		for e in inis.mine:
			if not e.alive or e.state == "dying": continue
			var fo = f.foes.get(e.key); m["c"].append([e.key, e.global_position.x, e.global_position.z, e.rotation.y, 1.0 if e.state == "chase" and e.global_position.distance_to(_seen.get("@" + e.key, e.global_position)) > 0.08 else 0.0, fo["e"]["hp"] / fo["e"]["maxHp"] if fo != null and not fo["done"] else 1.0]); _seen["@" + e.key] = e.global_position
	tell(m)

# ---------------------------------------------------------------- gelen iletiler
func _got(m: Dictionary) -> void:
	if main.save.is_empty() or inis.ended or main.battle != null: return
	match m["t"]:
		"o": _state(m)
		"dog":
			if konuk and int(m["kat"]) == int(inis.run["kat"]) and inis.run["hal"] == "kat": inis.wave = int(m["g"]); for x in m["l"]: inis.spawn_net(x[0], x[1], x[2])
		"s":
			var a = main.enemy_by_key(m["k"]); if konuk and a != null: a.net_attack(ctl, ctl.now(), m)
		"son": _kill(m["k"])
		"x": if not konuk: ctl.field.stun(m["k"], clampf(float(m["sn"]), 0.0, 5.0))
		"carp": var e = main.enemy_by_key(m["k"]); if e != null: ctl.on_crash(e)
		"gol": EdinHuyFx.pool(ctl, m["p"], Rules.data["field"]["huy"]["girtablullu_yabani"])
		"kz":
			if ctl.field.player != null and not ctl.field.down: ctl.field.player["points"] = mini(int(Rules.data["combat2"]["maxPoints"]), int(ctl.field.player["points"]) + int(B["zincir"]["puan"]))
			_bond_fx(main.enemy_by_key(m["k"]))
		"dustu":
			ally.fall(); main.sfx("yenilgi", 1.3)
			if ctl.field.down: ctl.field.fall()
			else: main.news("%s düştü" % friend(), "Yanında %d saniye dur, ayağa kalksın" % int(B["kaldir"]["sn"]), Color(1.0, 0.6, 0.45)); main.buzz(60)
		"kaldir": _get_up(float(B["kaldir"]["can"])); ctl._toast("%s seni kaldırdı!" % friend(), ally.RENK)
		"temiz": if konuk and inis.run["hal"] == "kat" and not inis.open: _crown_to(m["tac"] == "sen", float(m["pay"])); inis._clear()
		"sec": if konuk and inis.run["hal"] == "kapi": _voted(int(m["i"]))

func _state(m: Dictionary) -> void:
	es_kat = int(m["kat"]); es_hal = m["hal"]; es_lift = float(m.get("l", 0.0)); var ev: int = int(m["oy"])
	if es_kat != int(inis.run["kat"]): ally.visible = false; return
	ally.net(m["p"], float(m["r"]), clampf(float(m["w"]), 0.0, 2.0), clampf(float(m["h"]), 0.0, 1.0), float(B["ag"]["hz"]))
	for a in m.get("a", []): ally.model.act(a)
	for x in m.get("m", []): _ally_move(x[0], x[1])
	if konuk:
		_ack = int(m["k"]); _sent = _sent.filter(func(s): return s[0] > _ack); inis.left = float(m["z"]); inis.wave = maxi(inis.wave, int(m["g"])); for c in m["c"]: _sync(c)
	else:
		for d in m.get("d", []): _ally_damage(d[0], clampf(float(d[1]), 0.0, 1.0))
		_ack = int(m["q"])
	if ev != es_oy and es_hal == "kapi" and inis.run["hal"] == "kapi" and int(m["kl"]) == int(inis.run["kalan"]):
		es_oy = ev; _oy_t = 0.0; _differ(); if es_oy >= 0 and main.explore.menu == null: inis.open_cards()   # arkadaş seçti: kartlar bende de açılsın
		inis.mark_votes()

func _sync(c: Array) -> void:
	var e = main.enemy_by_key(c[0]); if e == null or not e.kukla: return
	var p := Vector3(c[1], 0, c[2]); var old: Vector3 = e.ag.get("p", p); var v: Vector3 = (p - Vector3(old.x, 0, old.z)) * float(B["ag"]["hz"]); e.ag = {"p": p, "v": v if v.length() < 12.0 else Vector3.ZERO, "r": c[3], "w": c[4], "t": 0.0}
	var fo = ctl.field.foes.get(e.key); if fo == null or fo["done"]: return
	_measure(); var f: float = float(c[5]) - float(_dmg.get(e.key, 0.0)); for s in _sent: if s[1] == e.key: f -= s[2]
	fo["e"]["hp"] = clampf(f * fo["e"]["maxHp"], 1.0, fo["e"]["maxHp"]); _seen[e.key] = fo["e"]["hp"]; ctl._sync_bar(e)

# ---------------------------------------------------------------- hasar
## Kendi verdiğim hasar: vuruş, zehir, güç… hangi yoldan olursa olsun canavarın canındaki düşüştür
func _measure() -> void:
	var foes: Dictionary = ctl.field.foes
	for k in foes:
		if foes[k]["done"]: continue
		var hp: float = foes[k]["e"]["hp"]; var d: float = float(_seen.get(k, hp)) - hp
		if d > 0.01: _mine(k, d / float(foes[k]["e"]["maxHp"]))
		_seen[k] = hp

func _mine(k: String, f: float) -> void:
	_pay[0] += f; if konuk: _dmg[k] = float(_dmg.get(k, 0.0)) + f

func my_hit(key: String, move: String) -> void: _moves.append([key, move])

func _ally_move(key: String, move: String) -> void:
	var e = main.enemy_by_key(key); if e == null or not e.alive or e.state == "dying": return
	if ctl.field.ally_move(key, move): EdinFx.ring(main, e.global_position, Color(1.0, 0.78, 0.25, 0.95), 0.8, 3.4 + e.body * 2.0, 0.5)
	if e.model: e.model.flash(Color(0.6, 0.9, 1.0), 0.45)
	EdinFx.impact(main, e.global_position + Vector3(0, 1.0, 0) + (ally.global_position - e.global_position).normalized() * (0.5 + e.body), "normal")
	if e.huy and move != "quick" and not konuk: e.huy.hurt(ctl.now())

func _ally_damage(k: String, f: float) -> void:
	var e = main.enemy_by_key(k); if e == null or not e.alive or e.state == "dying": return
	if not ctl.engaged(e): ctl.engage(e)
	_measure(); _pay[1] += f; var evs: Array = ctl.field.ally_hit(k, f); var fo = ctl.field.foes.get(k)
	if fo == null or fo["done"]: _net_dead[k] = true
	else: _seen[k] = fo["e"]["hp"]; ctl._sync_bar(e)
	ctl.on_events(evs.filter(func(x): return x["type"] != "hit"))

## Arkadaşım bu canavarı öldürdü (ya da kurucu öldüğünü bildirdi): bende de ölür, özü bana da akar
func _kill(k: String) -> void:
	var e = main.enemy_by_key(k); if e == null or not e.alive or e.state == "dying": return
	if not ctl.engaged(e): e.state = "chase"; ctl.engage(e)
	if not ctl.engaged(e): return
	_measure(); _net_dead[k] = true; var en: Dictionary = ctl.field.foes[k]["e"]; if not konuk: _pay[1] += en["hp"] / en["maxHp"]
	ctl.on_events(ctl.field.ally_hit(k, 1.0))

## field_controller: bir canavar bende öldü
func killed(k: String) -> void:
	if not _net_dead.has(k): _mine(k, float(_seen.get(k, 0.0)) / maxf(1.0, _max_hp(k)))
	if not konuk or not _net_dead.has(k): tell({"t": "son", "k": k})
	_dmg.erase(k); _seen.erase(k); _sent = _sent.filter(func(s): return s[1] != k)
func _max_hp(k: String) -> float: var f = ctl.field.foes.get(k); return float(f["e"]["maxHp"]) if f != null else maxf(1.0, float(_seen.get(k, 1.0)))

func _report_stuns() -> void:
	for k in ctl.field.foes:
		var f: Dictionary = ctl.field.foes[k]; if f["done"]: continue
		if ctl.field.cb._status(f["e"], "sersem"): ctl.field.cb._remove_status(f["e"], "sersem"); ctl.field.stun(k, float(Rules.data["field"]["secondsPerTurn"]))
		var u := float(f["stunned_until"]); if u > ctl.now() and u > float(_stun.get(k, 0.0)) + 0.05: _stun[k] = u; tell({"t": "x", "k": k, "sn": u - ctl.now()})

# ---------------------------------------------------------------- canavarlar kime saldırır (kurucu)
func _choose_targets(dt: float) -> void:
	for e in inis.living():
		_aim_t[e.key] = float(_aim_t.get(e.key, 0.0)) - dt; var bad: bool = (e.hedef == ally and ally.down) or (e.hedef == null and ctl.field.down)
		if (_aim_t[e.key] > 0.0 and not bad) or e.state == "windup": continue
		_aim_t[e.key] = float(B["hedef"]["sn"]); if not ally.visible: e.hedef = null; continue
		if ally.down or ctl.field.down: e.hedef = null if ally.down else ally; continue
		var n := [0, 0]; for o in inis.living(): if o != e: n[1 if o.hedef == ally else 0] += 1
		var a: float = e.global_position.distance_to(main.player.global_position) + n[0] * float(B["hedef"]["paylas"]) - (float(B["hedef"]["yapisma"]) if e.hedef == null else 0.0)
		var b: float = e.global_position.distance_to(ally.global_position) + n[1] * float(B["hedef"]["paylas"]) - (float(B["hedef"]["yapisma"]) if e.hedef == ally else 0.0); e.hedef = ally if b < a else null

## enemy.gd: saldırı başladı, arkadaşın telefonunda da başlasın
func attack(e) -> void:
	if konuk: return
	var p: Dictionary = e.pending; var fo = ctl.field.foes.get(e.key)
	tell({"t": "s", "k": e.key, "i": p["intent"], "u": p["tele"], "d": p["dir"], "o": p["origin"], "sn": p["at"] - p["start"], "p": p.get("p", {}), "pts": p.get("pts", []), "h": e.hedef == ally, "puan": fo["e"]["points"] if fo != null else 0})

func born(l: Array) -> void: tell({"t": "dog", "kat": int(inis.run["kat"]), "g": inis.wave, "l": l})

# ---------------------------------------------------------------- Kardeş Zinciri
func bond(e) -> void:
	if e != null: tell({"t": "kz", "k": e.key})
	_bond_fx(e)
func _bond_fx(e) -> void:
	ctl._popup(B["zincir"]["ad"].to_upper().replace("I", "İ").replace("ZİNCİRİ", "ZİNCİRİ") + "!", Color(1.0, 0.82, 0.3)); main.sfx("karsi"); main.sfx("zincir"); main.buzz(40); main.cam.shake(float(ctl.FEEL["shakeCrit"]))
	if e != null: EdinFx.ring(main, e.global_position, Color(1.0, 0.82, 0.3, 0.95), 0.6, 6.5, 0.5); EdinFx.flash(main, e.global_position + Vector3(0, 1.0, 0), "parlama", Color(1.0, 0.8, 0.3), 4.5, 0.3)

# ---------------------------------------------------------------- düşme ve kaldırma
func fell() -> void:
	ctl.sched = {}; ctl.approach = {}; ctl.buffered = ""; ctl.held_quick = false; var p = main.player; p.auto_dir = Vector3.ZERO; p.face_dir = Vector3.ZERO; p.move_scale = 1.0; p.locked = true; lift = 0.0
	p.get_node("Model").act("die"); main.sfx("yenilgi", 1.2); main.buzz(120); tell({"t": "dustu"})
	if ally.down: ctl.field.fall(); return
	ctl._popup("Yere düştün!", Color(1.0, 0.45, 0.35)); ctl._toast("%s yanına gelip seni kaldırabilir." % friend(), EdinUi.KREM)

func _get_up(frac: float) -> void:
	if not ctl.field.down: return
	ctl.field.rise(frac); main.player.locked = main.explore.menu != null; main.player.get_node("Model").revive(); ctl.iframe_until = ctl.now() + float(B["kaldir"]["dokunulmazSn"]); es_lift = 0.0
	main.sfx("seviye"); EdinFx.ring(main, main.player.global_position, Color(0.42, 0.86, 1.0, 0.95), 0.5, 7.0, 0.8)

func _step_lift(dt: float) -> void:
	if not ally.down: lift = 0.0; return
	var near: bool = not ctl.field.down and ctl._flat(ally.global_position - main.player.global_position).length() <= float(B["kaldir"]["r"])
	lift = clampf(lift + dt / float(B["kaldir"]["sn"]) * (1.0 if near else -0.5), 0.0, 1.0); ally.say("Kaldırıyorsun  %%%d" % int(lift * 100.0) if near else "Yanında dur")
	if lift < 1.0: return
	lift = 0.0; ally.rise(); ally.say(""); tell({"t": "kaldir"}); main.sfx("seviye"); if konuk: return
	_pay[0] += float(B["tac"]["kaldirma"])

# ---------------------------------------------------------------- kapı: birlikte seçim
func vote(i: int) -> void:
	oy = i; _oy_t = 0.0; _acc = 9.0; main.sfx("tik"); inis.mark_votes(); _differ()

func _differ() -> void: if oy >= 0 and es_oy >= 0 and oy != es_oy: main.explore.say("Farklı seçtiniz. Anlaşamazsanız %d saniyede kura çekilir." % int(B["kapi"]["kuraSn"]), EdinUi.ALTIN, 4.0)

func _count_votes(dt: float) -> void:
	if inis.run["hal"] != "kapi" or (oy < 0 and es_oy < 0) or es_kat != int(inis.run["kat"]) or es_hal != "kapi": _oy_t = 0.0; return
	_oy_t += dt; if oy != es_oy and _oy_t < float(B["kapi"]["kuraSn" if oy >= 0 and es_oy >= 0 else "oySn"]): return
	var l := [oy, es_oy].filter(func(x): return x >= 0); var i: int = l[randi() % l.size()]; tell({"t": "sec", "i": i}); _voted(i)

func _voted(i: int) -> void: oy = -1; es_oy = -1; _oy_t = 0.0; es_hal = ""; inis.commit(i)

# ---------------------------------------------------------------- kat başı, kat sonu, taç
func new_floor() -> void: _pay = [0.0, 0.0]; oy = -1; es_oy = -1; _seen = {}; _dmg = {}; _sent = []; _net_dead = {}; _stun = {}; _aim_t = {}; _moves = []

## Kurucu: kat bitti. Katkısı çok olan tacı alır
func cleared() -> void:
	var sum: float = maxf(0.001, _pay[0] + _pay[1]); var mine: bool = _pay[0] >= _pay[1]
	tell({"t": "temiz", "tac": "ben" if mine else "sen", "pay": _pay[1] / sum}); _crown_to(mine, _pay[0] / sum)

func stand() -> void:   # kat bitince herkes ayağa kalkar
	_get_up(float(B["kaldir"]["can"])); ally.rise(); ally.say("")

func _crown_to(me: bool, share: float) -> void:
	skor[0 if me else 1] += 1; ally.crown(not me); if _my_crown: _my_crown.queue_free(); _my_crown = null
	if me: _my_crown = ally.make_crown(); main.player.add_child(_my_crown); _my_crown.position.y = float(main.player.get_node("Model").target_height) + 0.12
	main.news("Taç sende" if me else "Taç %s ile" % friend(), "Katkı: sen %%%d, %s %%%d   ·   Taçlar %d - %d" % [roundi(share * 100.0), friend(), 100 - roundi(share * 100.0), skor[0], skor[1]], EdinUi.ALTIN)

# ---------------------------------------------------------------- bitiş
## Arkadaş ayrıldı ya da bağlantı koptu: canavarlar küçülür, yönetim bana geçer, iniş sürer
func alone(why: String) -> void:
	if inis == null or inis.birlik != self: return
	if inis.run.has("es"): inis.run["hafta_bitti"] = true   # iki kişilik sıralama buraya kadar
	stand(); inis.birlik = null; ctl.birlik = null; ctl.field.alone(); var t: float = ctl.now()
	for e in inis.mine:
		e.hedef = null; if e.kukla: e.kukla = false; e.next_attack = t + 1.0; e.home = e.global_position; if e.state == "windup": e.state = "chase"; e.pending = {}; e._show_decal(false)
	main.news(why, "İnişin tek başına sürüyor. Canavarlar sana göre zayıfladı", Color(1.0, 0.8, 0.5)); inis.mark_votes(); _clean()

func bye() -> void: inis.birlik = null; ctl.birlik = null; ag.kapat(); _clean()
func _clean() -> void:
	if _my_crown: _my_crown.queue_free(); _my_crown = null
	ally.queue_free(); panel.queue_free(); queue_free()

func _exit_tree() -> void:
	if ag.geldi.is_connected(_got): ag.geldi.disconnect(_got); ag.koptu.disconnect(alone)
