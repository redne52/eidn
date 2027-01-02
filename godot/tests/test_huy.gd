# Edin — Canavar huyları: hücum ve sersemleme, çevrede dönüş, uzaktan atış ve geri çekilme, zehir gölü.
extends RefCounted

static func rules_test(R: Dictionary, check: Callable) -> void:
	var H: Dictionary = R["field"]["huy"]; var known := []
	for z in R["zones"]: for m in z["monsters"]: known.append(m["id"])
	for id in H:
		if not H[id] is Dictionary: continue
		check.call(id in known and H[id]["tur"] in ["hucum", "doner", "uzak", "zehir"], "huy sıradan bir canavarın ve türü tanımlı: " + id)
	var c: Dictionary = H["kusarikku_yabani"]; check.call(R["field"]["patterns"]["kusarikku_yabani"].any(func(p): return p["sekil"] == "cizgi" and float(p["atil"]) >= 5.0) and float(c["enAz"]) < float(c["rahat"]) and float(c["rahat"]) < float(c["enCok"]), "hücumun uzun kalıbı ve mesafeleri tutarlı")
	var u: Dictionary = H["kulullu_yabani"]; check.call(float(u["atis"]["sure"]) >= 0.75 and float(u["yakin"]) < float(u["rahat"]) and float(u["rahat"]) < float(u["menzil"]) and float(u["cekilAra"]) > float(u["cekilSn"]) * 2.0, "su atışından kaçmaya süre var; geri çekilme aralıklı")
	var g: Dictionary = H["girtablullu_yabani"]; check.call(float(g["pay"]) * float(g["sure"]) / float(g["her"]) <= 0.25, "gölde sonuna kadar duran bile canının dörtte birinden çok yitirmez")
	# sersemleme: süre boyunca donar, patron olmayan her düşmanda çalışır, kısalmaz
	var s: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/new_game.json"))["ejder_ates"]; EdinGear.ensure(s); EdinCamp.ensure(s); var f := EdinField.new(R, s, "kiyi", EdinRng.new(3))
	f.engage("k", {"typeId": "kusarikku_yabani", "level": 6, "isGuardian": false, "rare": false}); check.call(not f.frozen("k"), "başta sersem değil"); f.stun("k", 2.0); f.stun("k", 0.5); f.tick(1.9); check.call(f.frozen("k"), "sersemlik kısalmaz"); f.tick(0.3); check.call(not f.frozen("k"), "sersemlik biter"); f.stun("yok", 2.0)

static func _lone(m: Node, type: String, off: Vector3):
	var fc = m.field_ctl; var e = m.enemies.filter(func(x): return x.type_id == type and not x.boss)[0]
	for x in m.enemies: if fc.engaged(x): fc.disengage(x)
	for x in m.enemies: if x != e: x.alive = false; x.visible = false; x.respawn_left = 1e9
	e.alive = true; e.visible = true; e.state = "idle"; e.global_position = e.home; e.pending = {}; e.calm_until = -99.0; m.player.global_position = m.world.resolve(e.home + off, 0.7); m.save["creature"]["hp"] = 1e6
	fc.contact_t = fc.now(); fc.engage(e); e.next_attack = fc.now() + 99.0; fc.field.player["hp"] = fc.field.player["maxHp"]; return e

static func scene_test(tree: SceneTree, R: Dictionary, check: Callable) -> void:
	var Z = load("res://tests/test_zones.gd"); var sp := "user://huy_test_save.json"; var H: Dictionary = R["field"]["huy"]; seed(11)
	# Kusarikku: kayaya çarpınca sersemler, boşlukta sersemlemez
	var m: Node = await Z._open(tree, "bozkir", 7, sp); var fc = m.field_ctl; var e = _lone(m, "kusarikku_yabani", Vector3(0, 0, 5)); var hit := Vector3.ZERO; var free := Vector3.ZERO
	for i in 72:
		var v := Vector3(cos(TAU * i / 72), 0, sin(TAU * i / 72)); var l: Dictionary = e.huy.lunge(e.global_position, v, 7.0)
		if l["crash"]: hit = v
		elif e.global_position.distance_to(l["to"]) > 6.5: free = v
	check.call(hit != Vector3.ZERO and free != Vector3.ZERO, "boğanın çevresinde hem çarpacağı taş hem boşluk var")
	var line: Dictionary = R["field"]["patterns"]["kusarikku_yabani"].filter(func(p): return p["sekil"] == "cizgi")[0]
	for c in [[free, false], [hit, true]]:
		m.player.global_position = e.global_position + Vector3(0, 0, 30); e.begin_warned(fc, fc.now(), c[0], "heavy", line); e._resolve(fc, fc.now()); check.call(fc.field.frozen(e.key) == c[1], "hücum: taşa çarpınca sersemler, boşlukta sersemlemez (%s)" % c[1])
	check.call(float(fc.field.foes[e.key]["stunned_until"]) - fc.now() > float(H["kusarikku_yabani"]["sersemSn"]) - 0.1, "sersemlik süresi kurallardan")
	# uzaktayken koşarak saldırır
	e = _lone(m, "kusarikku_yabani", Vector3(0, 0, 6)); e.next_attack = fc.now(); var charged := false
	for i in 900:
		await tree.process_frame; fc.field.player["hp"] = fc.field.player["maxHp"]
		if e.state == "windup" and e.pending.get("tele", false) and e.pending["p"]["sekil"] == "cizgi" and e.global_position.distance_to(m.player.global_position) > 3.0: charged = true; break
	check.call(charged, "boğa uzaktan hücum eder")
	# Ugallu: döner, ağır vurulunca bırakır
	e = _lone(m, "ugallu_yabani", Vector3(0, 0, 4.4)); var ang := 0.0; var last: Vector3 = e.global_position - m.player.global_position
	for i in 400: 
		await tree.process_frame; var v2: Vector3 = e.global_position - m.player.global_position; ang += absf(Vector3(last.x, 0, last.z).signed_angle_to(Vector3(v2.x, 0, v2.z), Vector3.UP)); last = v2
		if ang > 1.2: break
	check.call(ang > 1.2 and fc.engaged(e), "Ugallu çevrede döner"); e.huy.hurt(fc.now()); check.call(not e.huy.chase(fc, fc.now(), 0.02, m.player.global_position - e.global_position, 4.4), "ağır vuruş dönmeyi keser")
	m.queue_free(); await tree.process_frame
	# Kulullu: uzaktan su atar, dibine girince açılır
	m = await Z._open(tree, "kiyi", 3, sp); fc = m.field_ctl; e = _lone(m, "kulullu_yabani", Vector3(0, 0, 6.5)); var at: Vector3 = e.global_position; e.next_attack = fc.now(); var shot := false
	for i in 200:
		await tree.process_frame; if e.state == "windup": shot = e.pending["p"]["sekil"] == "hedef"; break
	check.call(shot and e.global_position.distance_to(at) < 0.6, "Kulullu yaklaşmadan uzaktan atar")
	e = _lone(m, "kulullu_yabani", Vector3(0, 0, 2.0)); var d0: float = e.global_position.distance_to(m.player.global_position); var far := 0.0
	for i in 300: await tree.process_frame; far = maxf(far, e.global_position.distance_to(m.player.global_position))
	check.call(far > d0 + 1.0, "Kulullu dibine girilince geri çekilir")
	m.queue_free(); await tree.process_frame
	# Girtablullu: zehir gölü kalır, üstünde duran can yitirir, sayısı sınırlıdır, savaş bitince kurur
	m = await Z._open(tree, "derin", 12, sp); fc = m.field_ctl; e = _lone(m, "girtablullu_yabani", Vector3(0, 0, 5)); var P: Array = R["field"]["patterns"]["girtablullu_yabani"]; var pools := func() -> Array: return m.get_children().filter(func(n): return n is EdinHuyFx and not n.is_queued_for_deletion())
	e.begin_warned(fc, fc.now(), m.player.global_position - e.global_position, "heavy", P.filter(func(p): return p["sekil"] == "hedef")[0]); e._resolve(fc, fc.now()); check.call(pools.call().size() == 3, "zehirli saldırı göl bırakır")
	e.state = "chase"; e.begin_warned(fc, fc.now(), m.player.global_position - e.global_position, "heavy", P[0]); e._resolve(fc, fc.now()); check.call(pools.call().size() <= int(H["girtablullu_yabani"]["enCok"]), "göl sayısı sınırlı")
	e.state = "recover"; e.recover_until = fc.now() + 99.0; m.player.global_position = pools.call()[-1].global_position; fc.iframe_until = -1.0; fc.field.player["hp"] = fc.field.player["maxHp"]; var hp0: float = fc.field.player["hp"]
	for i in 60: await tree.process_frame; if fc.field.player["hp"] < hp0: break
	check.call(fc.field.player["hp"] < hp0 and fc.field.player["hp"] > hp0 * 0.8, "gölde duran yavaş yavaş can yitirir")
	fc.disengage(e); await tree.process_frame; await tree.process_frame; check.call(pools.call().is_empty(), "savaş bitince göller kurur")
	for b in m.enemies: if b.boss: check.call(b.huy == null, "patronda huy yok: " + b.type_id)
	m.queue_free(); await tree.process_frame; print("  ✓ canavar huyları: hücum, dönüş, atış, zehir gölü")
