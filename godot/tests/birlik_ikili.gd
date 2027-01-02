# Edin — Kan Kardeşi uçtan uca sınaması: iki ayrı oyun süreci birbirine gerçek bağlantıyla bağlanır ve birlikte iner.
#   godot --headless -s res://tests/birlik_ikili.gd -- <kur|katil> <çıktı.json> [kat=3] [hiz=3] [ayril=kur|katil|] [sunucu=ws://...] [kod dosyası]
#   oldur=kur|katil: o taraf üçüncü galibiyette kendini öldürür · sv=, esya=: ejderhanın gücü · gecikme=0.1: ağ gecikmesi (sn) · hafta=1: Haftanın İnişi, skor sunucuya · port=
# tools/birlik.sh iki süreci başlatır ve sonuçlarını karşılaştırır. Ejderhaları basit bir bot oynar.
extends SceneTree

var EdinHaftaT = load("res://scripts/core/hafta.gd")

var A := {}
var out := {"hata": [], "katlar": [], "taclar": [], "alinan": 0.0, "dustu": 0, "kalkti": 0, "kardes": 0}
var m
var ag
var rng := RandomNumberGenerator.new()
var _seen_pend := {}

func _initialize() -> void: _go.call_deferred()
func bad(t: String) -> void: out["hata"].append(t); printerr("  ✗ ", A["rol"], ": ", t)
func wait(f: Callable, sec: float, what: String) -> bool:
	var t0 := Time.get_ticks_msec()
	while not f.call():
		if Time.get_ticks_msec() - t0 > sec * 1000.0: bad("zaman aşımı: " + what); return false
		await process_frame
	return true

func _open(path: String) -> void:
	m = load("res://scenes/main.tscn").instantiate(); m.fast = true; m.save_path = path; root.add_child(m); for i in 3: await process_frame

func _save(kur: bool) -> Dictionary:
	var R: Dictionary = root.get_node("Rules").data; var tpl: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/new_game.json"))["ejder_ates" if kur else "ejder_su"]
	var s: Dictionary = load("res://scripts/core/field_bot.gd").new(R, tpl).new_save(int(A.get("sv", 13 if kur else 7)), A.get("esya", "altin" if kur else "mor")); s["flags"]["firstFightDone"] = true
	load("res://scripts/core/camp.gd").ensure(s); load("res://scripts/core/descent.gd").ensure(s)["basamak"] = [1, 8, 15, 22]
	if kur: s["guardians"]["lahmu"] = {"defeated": true, "respawnLeft": 0}; s["unlockedZones"] = ["kiyi", "bozkir", "derin"]
	return s

func _go() -> void:
	await process_frame
	var l := OS.get_cmdline_user_args(); A = {"rol": l[0], "cikti": l[1], "kat": 3, "hiz": 3.0, "ayril": "", "sunucu": "", "kacin": 0.6, "bas": 1}
	for x in l.slice(2): var p := x.split("=", true, 1); A[p[0]] = p[1]
	if A.has("port"): root.get_node("Rules").data["birlik"]["ag"]["port"] = int(A["port"])   # yan yana sınamalar çakışmasın
	var kur: bool = A["rol"] != "katil"; rng.seed = 11 if kur else 23; ag = root.get_node("Ag"); ag.gecikme = float(A.get("gecikme", 0.0)); var path: String = A["cikti"].replace(".json", "_kayit.json"); var kod: String = A["cikti"].get_base_dir() + "/kod.txt"
	load("res://scripts/core/save_store.gd").save(_save(kur), path); await _open(path)
	var ui = m.explore.birlik_ui; load("res://scripts/world/settings.gd").v = {"ad": "Kurucu" if kur else "Konuk", "kalite": "dusuk", "ses": 0.0, "muzik": 0.0, "titresim": false, "kamera": 1.0, "sarsinti": false, "fps": false}
	if A["rol"] == "tek": m.start_descent(int(A["bas"]))
	elif kur:
		if A["sunucu"] != "": ag.kur_internet(ui.card(), A["sunucu"])
		else: var w: String = ag.kur_wifi(ui.card(), "127.0.0.1"); if w != "": bad(w)
		if not await wait(func(): return ag.durum == "bekliyor" and ag.kod.length() == 4, 20, "oda kodu"): _end(); return
		var f := FileAccess.open(kod, FileAccess.WRITE); f.store_string(ag.kod); f.close()
	else:
		if not await wait(func(): return FileAccess.file_exists(kod) and FileAccess.get_file_as_string(kod).length() == 4, 40, "kod dosyası"): _end(); return
		var k := FileAccess.get_file_as_string(kod)
		if A["sunucu"] != "": ag.katil_internet(ui.card(), A["sunucu"], k)
		else: var w: String = ag.katil_wifi(ui.card(), k, "127.0.0.1"); if w != "": bad(w)
	if A["rol"] != "tek" and not await wait(func(): return ag.bagli(), 30, "bağlantı"): _end(); return
	if A["rol"] != "tek" and ag.es["ad"] != ("Konuk" if kur else "Kurucu"): bad("arkadaşın adı yanlış: %s" % ag.es["ad"])
	ui.open(); if A["rol"] == "kur": if await wait(func(): return ui.es_acik, 15, "arkadaşın ekranı"): (ui.begin_week() if A.has("hafta") else ui.begin(int(A["bas"])))
	if not await wait(func(): return m.save["inis"].get("run") != null, 15, "iniş başladı"): _end(); return
	ag.yolla({"t": "yukle"}); out["tohum"] = m.save["inis"]["run"]["tohum"]; m.queue_free(); for i in 2: await process_frame
	await _open(path); if m.descent == null or (m.descent.birlik == null and A["rol"] != "tek"): bad("birlikte iniş kurulmadı"); _end(); return
	if A.has("hafta"): m.explore.sira.sunucu = A["sunucu"]
	Engine.time_scale = float(A["hiz"]); Engine.max_fps = 60
	m.player.get_node("Model").acted.connect(func(a: String): if a == "die": out["dustu"] += 1)
	var t0 := Time.get_ticks_msec(); var d = m.descent; var last := 0; var start: float = m.field_ctl.now(); var left := false
	while Time.get_ticks_msec() - t0 < float(A.get("sure", 75)) * 1000.0:
		await process_frame
		if d.ended: out["bitti"] = "yenildi"; out["hala_bagli"] = ag.bagli(); break
		if A.get("oldur", "") == A["rol"] and m.save["stats"]["wins"] >= 3: OS.kill(OS.get_process_id())   # telefon kapandı: haber veremeden
		if A.has("oldur") and d.birlik == null: out["bitti"] = "tek_surdu"; out["kalan"] = d.living().filter(func(e): return e.kukla or e.hedef != null).size(); if m.field_ctl.field.ortak: bad("alan hâlâ ortak")
		if out.has("bitti") and m.save["stats"]["wins"] >= 6: break
		var k := int(d.run["kat"])
		if d.open and last < k: last = k; out["katlar"].append({"kat": k, "sn": snappedf(m.field_ctl.now() - start, 0.1), "skor": d.birlik.skor.duplicate() if d.birlik else [], "can": snappedf(m.save["creature"]["hp"] / m.fr.max_hp(m.save), 0.01), "kut": d.run["kut"].keys()}); start = m.field_ctl.now()
		if last >= int(A["kat"]) and A["ayril"] == "" and d.open: out["bitti"] = "tamam"; break
		if A["ayril"] != "" and last == int(A["kat"]) and not left:   # biri gider, öbürü bir kat daha iner
			left = true
			if A["ayril"] == A["rol"]: out["bitti"] = "ayrildi"; out["kutlar"] = d.run["kut"]; m.descent.leave(); for i in 20: await process_frame
			if A["ayril"] == A["rol"]: break
			await wait(func(): return d.birlik == null, 20, "arkadaş ayrılınca tek başına"); if m.field_ctl.field.ortak: bad("alan hâlâ ortak")
		if left and last > int(A["kat"]): out["bitti"] = "tek_surdu"; break
		var pl = m.field_ctl.field.player; if pl != null: var f: float = pl["hp"] / pl["maxHp"]; out["alinan"] += maxf(0.0, _hp - f); _hp = f
		if m.field_ctl.field.down: _was_down = true
		elif _was_down: _was_down = false; out["kalkti"] += 1
		_play(d)
	if not out.has("bitti"): bad("süre doldu, kat %d %s canavar %d dalga %d" % [d.run["kat"], d.run["hal"], d.living().size(), d.wave])
	out["ag"] = ag.sayac.duplicate(); out["gercek_sn"] = (Time.get_ticks_msec() - t0) / 1000.0
	if d.run: out["kutlar"] = d.run["kut"]
	if A.has("hafta"):   # skor sunucuya gider; ikisi de yollayınca sıralamada görünür
		var si = m.explore.sira; Engine.time_scale = 1.0; await wait(func(): return EdinHaftaT.waiting(m.save).is_empty(), 15, "skor gitti")
		for i in 12:
			si.liste = {}; si.fetch("cift"); await wait(func(): return si.liste.has("cift"), 15, "sıralama")
			if si.liste.get("cift", {}).get("ben") != null: break
			await create_timer(1.0).timeout
		out["sira"] = si.liste.get("cift", {})
	out["kazanilan"] = int(m.save["stats"]["wins"]); out["tohum2"] = d.run["tohum"] if d.run else 0
	await create_timer(0.6 * Engine.time_scale).timeout; _end()

## Bot: düşeni kaldırır, yaklaşır, iki hızlı bir ağır vurur, uyarılı saldırılardan bir kısmında kaçar
var _n := 0
var _hp := 1.0
var _was_down := false
func _play(d) -> void:
	var c = m.field_ctl; var p = m.player; if d.moving or c.field.down: return
	if d.open:
		if d.run["hal"] != "kapi": return
		if p.global_position.distance_to(d.portal) > 1.0: p.global_position = p.global_position.move_toward(d.portal, 0.2)
		elif m.explore.menu != null and (d.birlik == null or d.birlik.oy < 0) and rng.randf() < 0.05: d.pick(rng.randi() % 3 if A["rol"] == "katil" or d.birlik == null or d.birlik.es_oy < 0 else d.birlik.es_oy)
		return
	if d.birlik and d.birlik.ally.down:
		var a: Vector3 = d.birlik.ally.global_position; if p.global_position.distance_to(a) > 1.5: p.global_position = p.global_position.move_toward(a, 0.09 * Engine.time_scale); return
	for e in d.living():
		if e.state == "windup" and e.pending.get("tele", false) and not _seen_pend.has(e.pending["start"]) and e.pending["at"] - c.now() < 0.3 and e.in_telegraph(e.pending, p.global_position):
			_seen_pend[e.pending["start"]] = true; if rng.randf() < float(A["kacin"]): c.press("dodge"); return
	var tg = null; var bd := 99.0
	for e in d.living(): var x: float = e.global_position.distance_to(p.global_position); if x < bd and e.state != "dogus": bd = x; tg = e
	if tg == null: return
	if bd > 5.0: p.global_position = m.world.resolve(p.global_position.move_toward(tg.global_position, 0.08 * Engine.time_scale), 0.6); return
	if c.now() < c.busy_until or not c.sched.is_empty() or not c.approach.is_empty(): return
	if c.field.can_breathe() and c.field.player["points"] >= 4: c.press("breath"); return
	if c.target != null and c.field.kardes_ready(c.target.key) and c.now() >= c.heavy_cd_until: out["kardes"] += 1; c.press("heavy"); return
	_n += 1; c.press("heavy" if _n % 3 == 0 and c.now() >= c.heavy_cd_until else "quick")

func _end() -> void:
	var f := FileAccess.open(A["cikti"], FileAccess.WRITE); f.store_string(JSON.stringify(out, " ")); f.close(); ag.kapat(); Engine.time_scale = 1.0
	if m: m.queue_free()
	for i in 3: await process_frame
	quit(0 if out["hata"].is_empty() else 1)
