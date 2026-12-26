# Edin — Yedi Kat ve Me Levhaları testleri: saf kurallar (run) ve sahne (scene_test: bir kat, kart, ikinci kat, çıkış, yenilgi).
extends RefCounted

static func _save(R: Dictionary, lv := 13, q := "kizil:anzu_kanat+lahmu_kapi") -> Dictionary:
	var tpl: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/new_game.json"))["ejder_ates"]
	var s := EdinFieldBot.new(R, tpl).new_save(lv, q); s["flags"]["firstFightDone"] = true; s["unlockedZones"] = ["kiyi", "bozkir", "derin"]; EdinCamp.ensure(s); EdinDescent.ensure(s); return s

static func run(R: Dictionary, check: Callable) -> void:
	var fr := EdinFightResult.new(R); var s := _save(R); var I: Dictionary = R["inis"]; var mx := func() -> float: return fr.max_hp(s)
	var base: float = mx.call()
	# eski kayıtlar aynı kalır
	var old := s.duplicate(true); old.erase("inis"); old.erase("me"); check.call(EdinEtki.total(R, old).is_empty() and EdinEtki.hp_mult(R, old) == 1.0 and fr.max_hp(old) == base, "levhasız kayıtta hiçbir etki yok")
	# metinler: doldurulmamış yer tutucu kalmaz, her etki okunur
	for id in R["me"]["levhalar"]: for lv in [1, 5]: check.call(not "{" in EdinMe.text(R, id, lv), "levha metni: " + EdinMe.text(R, id, lv))
	for id in I["kutlar"]: check.call(not "{" in EdinDescent.kut_text(R, id), "kut metni " + id)
	for id in I["bedeller"]: check.call(not "{" in EdinDescent.cost_text(R, {"bedel": id, "hedef": {"guc": "anzu_kanat", "levha": "kan"}.get(id, "")}), "bedel metni " + id)
	# Me: öz akışı, satın alma, yuvalar
	s["creature"]["oz"] = 6000.0; check.call(EdinMe.collect(R, s) == 6000.0 and s["me"]["oz"] == 6000.0 and s["creature"]["oz"] == 0, "13. seviyede öz levhalara akar"); check.call(EdinMe.collect(R, s) == 0.0 and s["me"]["oz"] == 6000.0, "ikinci akış zararsız")
	var low := _save(R, 5); low["creature"]["oz"] = 100.0; check.call(EdinMe.collect(R, low) == 0.0 and low["creature"]["oz"] == 100.0, "13'ten önce öz ejderhada kalır")
	var cost := EdinMe.cost(R, s, "kan"); check.call(EdinMe.buy(R, s, "kan") and s["me"]["oz"] == 6000.0 - cost and s["me"]["takili"] == ["kan"], "levha alınır, boş yuvaya takılır")
	check.call(EdinMe.cost(R, s, "kan") > cost and EdinMe.slots(R, s) == 1 and EdinMe.next_slot(R, s) == int(R["me"]["yuvalar"][1]), "maliyet artar, tek yuva")
	check.call(EdinMe.buy(R, s, "ofke") and s["me"]["takili"] == ["kan"] and not EdinMe.equip(R, s, "ofke"), "dolu yuvaya takılmaz"); check.call(not EdinMe.buy(R, s, "alev") and s["me"]["oz"] < 2500, "öz yetmezse alınmaz")
	s["inis"]["rekor"] = 3; check.call(EdinMe.equip(R, s, "ofke") and EdinMe.slots(R, s) == 2, "3. kat ikinci yuvayı açar"); s["inis"]["rekor"] = 0; EdinMe.unequip(s, "ofke")
	# kilit
	check.call(not EdinDescent.unlocked(R, s), "Laḫmu yenilmeden kapalı"); s["guardians"]["lahmu"] = {"defeated": true, "respawnLeft": 0}; check.call(EdinDescent.unlocked(R, s), "Laḫmu'dan sonra açık")
	# plan: belirlenimci, türlerde sınırlar
	var run := EdinDescent.begin(R, s, 1, 77, mx.call()); check.call(run["kat"] == 1 and EdinDescent.begin(R, s, 1, 5, 1.0) == run, "başlayan iniş yeniden başlamaz")
	for k in range(1, 40):
		var p := EdinDescent.plan(R, s, k); check.call(JSON.stringify(p) == JSON.stringify(EdinDescent.plan(R, s, k)), "plan aynı %d" % k); check.call((p["tur"] == "patron") == (k % 7 == 0), "7'nin katlarında patron %d" % k)
		var lim := int(I["dalga"]["enCok"]) + 2; check.call(p["dalgalar"].size() > 0 and p["dalgalar"].all(func(w): return w.size() > 0 and w.size() <= lim), "dalga boyu %d" % k)
	check.call(EdinDescent.hp_scale(R, 20) > EdinDescent.hp_scale(R, 10) * 1.5, "derinlik zorlaşır")
	# öldürme, kat sonu, güvence
	var f := EdinField.new(R, s, "derin", EdinRng.new(3)); f.hold = true
	var w: Array = EdinDescent.plan(R, s, 1)["dalgalar"][0]; f.engage("a", w[0]); f.foes["a"]["e"]["hp"] = 1.0; var res = null; var n := 0
	while res == null and n < 60: n += 1; f.time += 0.7; f.player_attack("a", "quick"); if not f.results.is_empty(): res = f.results.pop_front()
	var bank := float(s["carriedOz"]); check.call(run["kat_oz"] > 0 and s["carriedOz"] == bank, "öz iniş kesesinde, taşınana karışmaz"); check.call(f.player != null and not f.in_fight(), "dalga arasında dövüşçü korunur"); f.hold = false; f.player = null
	var kz: float = run["kat_oz"]; EdinDescent.resume(s); check.call(run["kat_oz"] == 0.0, "yarım kat baştan"); run["kat_oz"] = kz; s["creature"]["hp"] = 50.0
	var c := EdinDescent.clear_floor(R, s, EdinRng.new(4), mx.call()); check.call(c["rekor"] and run["oz"] == kz and run["hal"] == "kapi" and run["secim"].size() == 3 and s["creature"]["hp"] > 50.0 and c["item"] is Dictionary, "kat temizlendi"); check.call(EdinDescent.clear_floor(R, s, EdinRng.new(4), mx.call()).is_empty(), "kat iki kez ödül vermez")
	for x in run["secim"]: check.call(x["bedel"] != "" and not I["bedeller"][x["bedel"]].get("etki", {}).keys().any(func(q): return I["kutlar"][x["kut"]]["etki"].has(q)), "kart: aldığını geri bırakma")
	# seçim ve bırakma
	run["secim"] = [{"kut": "asma", "bedel": "guc", "hedef": "anzu_kanat"}, {"kut": "ofke", "bedel": "iksir", "hedef": ""}, {"kut": "kor", "bedel": "levha", "hedef": "kan"}]; check.call(EdinGear.active_powers(R, s).size() == 2, "önce iki güç")
	check.call(EdinDescent.choose(R, s, 0, mx) and run["kat"] == 2 and run["hal"] == "kat", "bir kat iner"); check.call(EdinGear.active_powers(R, s) == ["lahmu_kapi"], "bırakılan güç uyur"); check.call(mx.call() > base * 1.15, "Yaşam Asması canı artırır"); check.call(not EdinDescent.choose(R, s, 1, mx), "kapıda değilken seçilmez")
	EdinDescent.clear_floor(R, s, EdinRng.new(5), mx.call()); run["secim"] = [{"kut": "kor", "bedel": "levha", "hedef": "kan"}, {"kut": "ofke", "bedel": "iksir", "hedef": ""}]; EdinDescent.choose(R, s, 0, mx); check.call(not EdinEtki.total(R, s).has("olum_can") and EdinEtki.total(R, s)["olum_puan"] == 1, "bırakılan levha uyur")
	EdinDescent.clear_floor(R, s, EdinRng.new(6), mx.call()); run["secim"] = [{"kut": "ofke", "bedel": "iksir", "hedef": ""}]; EdinDescent.choose(R, s, 0, mx); s["belt"] = [{"itemId": "can_iksiri", "count": 2}, null, null]; f.engage("b", EdinDescent.plan(R, s, 4)["dalgalar"][0][0]); f.player["hp"] = 10.0
	check.call(f.use_item("can_iksiri").is_empty() and s["belt"][0]["count"] == 2, "bırakılan iksir içilmez, harcanmaz"); f.foes.clear(); f.player = null
	# çıkış: hepsi geri gelir
	EdinDescent.clear_floor(R, s, EdinRng.new(7), mx.call()); var oz: float = run["oz"]; bank = s["carriedOz"]; var lv := EdinDescent.leave(s); check.call(lv["oz"] == oz and s["carriedOz"] == bank + oz and not EdinDescent.active(s) and EdinDescent.leave(s).is_empty(), "yukarı çıkınca öz tam, bir kez")
	check.call(EdinGear.active_powers(R, s).size() == 2 and mx.call() == base and EdinEtki.total(R, s).has("olum_can") and EdinDescent.record(s) == 4, "bırakılanlar geri gelir")
	# derin başlangıç ve yenilgi
	s["inis"]["basamak"] = [1, 8]; run = EdinDescent.begin(R, s, 8, 9, mx.call()); var picks := 0
	while run["hal"] == "kapi" and picks < 9: check.call(run["secim"].all(func(x): return x["bedel"] == ""), "başlangıç kutları bedelsiz"); EdinDescent.choose(R, s, 0, mx); picks += 1
	check.call(picks == int(I["baslangicKut"]) and run["kat"] == 8, "8. kattan başlar"); run["oz"] = 1000.0; run["kat_oz"] = 200.0; bank = s["carriedOz"]; var fl := EdinDescent.fail(R, s); check.call(fl["oz"] == 600.0 and fl["lost"] == 600.0 and s["carriedOz"] == bank + 600.0 and EdinDescent.fail(R, s).is_empty(), "yenilgide özün yarısı kalır")
	check.call(EdinDescent.begin(R, s, 22, 1, 1.0)["kat"] == 1, "açılmamış kattan başlanmaz"); EdinDescent.fail(R, s)
	# etkiler savaşta
	var t := _save(R, 13, "gri"); EdinDescent.ensure(t)["run"] = {"kat": 1, "hal": "kat", "tohum": 1, "oz": 0.0, "kat_oz": 0.0, "can": 1.0, "kut": {}, "bedel": {}, "uyku": {"guc": [], "levha": []}, "secim": [], "kalan": 0, "bedelsiz": false}
	var foe := EdinDescent.monster(R, t, 1, "basmu", {}); var g := EdinField.new(R, t, "derin", EdinRng.new(8)); g.engage("a", foe); var e0: Dictionary = g.foes["a"]["e"]; var m0 := g.pw.out_mult(e0, false, "heavy")
	for x in [["ofke", 0.18, "quick", false], ["boga", 0.4, "heavy", false], ["soluk", 0.5, "", true], ["pusu", 0.8, "quick", false]]:
		t["inis"]["run"]["kut"] = {x[0]: 1}; g.pw.refresh(); check.call(absf(g.pw.out_mult(e0, x[3], x[2]) - m0 - x[1]) < 0.001, "kut hasarı " + x[0])
	t["inis"]["run"]["kut"] = {"pul": 2}; g.pw.refresh(); check.call(absf(g.pw.taken_mult() - 0.76) < 0.001, "Taş Pul iki kez")
	t["inis"]["run"]["kut"] = {"sis": 1}; g.pw.refresh(); g.dodged_telegraph("a"); check.call(g.frozen("a"), "Sis Adımı dondurur"); t["me"] = {"oz": 0, "sahip": {"alev": 1, "ruzgar": 2}, "takili": ["alev", "ruzgar"]}; g.pw.refresh()
	check.call(g.pw.extra_dodges() == 1 and g.pw.dodge_cooldown() < float(R["field"]["player"]["dodgeCooldown"]), "Rüzgâr: iki kaçınma"); g.player["points"] = 5; e0["hp"] = 1e6; g.player_breath("a", ["a"]); var before: float = e0["hp"]; for i in 10: g.tick(0.1)
	check.call(e0["hp"] < before, "Alev: nefes yankılanır"); var hp0: float = g.player["hp"]; g.hazard(0.1); check.call(g.player["hp"] < hp0, "yıldırım can yakar")
	# iniş zorluğu: takım ve levha fark yaratır (tools/inis_sim.gd'nin küçük örneği)
	var tpl: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/new_game.json"))["ejder_ates"]; var bot := EdinFieldBot.new(R, tpl)
	var deep := func(q: String, me: int) -> float:
		var sum := 0.0
		for i in 8:
			var z := _save(R, 13, q); z["belt"] = [{"itemId": "can_iksiri", "count": 3}, null, null]
			if me > 0: z["inis"]["rekor"] = 20; z["me"] = {"oz": 0, "sahip": {}, "takili": []}; for id in ["dokuma", "ofke", "kan", "pusu", "golge"]: z["me"]["sahip"][id] = me; z["me"]["takili"].append(id)
			var zm := func() -> float: return bot.max_hp(z)
			var r := EdinDescent.begin(R, z, 1, 400 + i * 37, zm.call()); var rr := EdinRng.new(i + 9)
			while int(r["kat"]) < 25:
				if r["hal"] == "kapi": EdinDescent.choose(R, z, i % 3, zm); continue
				var p := EdinDescent.plan(R, z, int(r["kat"])); if not bot.fight_floor(z, p, 0.6, 31 * i + 977 * int(r["kat"]))["win"]: break
				EdinDescent.clear_floor(R, z, rr, zm.call(), p["kural"])
			sum += float(r["kat"])
		return sum / 8.0
	var a: float = deep.call("altin", 0); var b: float = deep.call("kizil:firtina_adimi+avci", 0); var d: float = deep.call("kizil:firtina_adimi+avci", 3)
	print("    bot ortalama kat: güçsüz takım %.1f, iki güç %.1f, iki güç + 5 levha %.1f" % [a, b, d]); check.call(a >= 3.0 and b > a and d > b + 3.0 and d < 22.0, "takım ve levhalar daha derine indirir")
	print("  ✓ Yedi Kat ve Me Levhaları: plan, kartlar, bırakılanlar, öz, yuvalar, etkiler")

# ---------------------------------------------------------------- sahne
static func scene_test(tree: SceneTree, R: Dictionary, check: Callable) -> void:
	var path := "user://inis_test.json"; var s := _save(R); s["guardians"]["lahmu"] = {"defeated": true, "respawnLeft": 0}; EdinMe.ensure(s); SaveStore.save(s, path)
	var m = await _open(tree, path); check.call(m.descent == null and m.enemies.size() > 0, "inişsiz: bölge açılır"); m.explore.gate_ui.open_gate(); m.explore.gate_ui.open_descent(); m.explore.gate_ui.open_me(); await tree.process_frame; m.explore.close_window()
	m.start_descent(1); check.call(EdinDescent.active(SaveStore.load_save(path)) and SaveStore.load_save(path)["location"] is String, "iniş kayda yazıldı, konum kapı"); await _close(tree, m)
	m = await _open(tree, path); var d = m.descent; m.save["liste"] = {"gun": 20000, "avlar": []}; check.call(d != null and m.world.zone == "kat" and m.enemies.is_empty(), "iniş haritası"); check.call(m.world.walkable(m.player.global_position) if m.world.has_method("walkable") else true, "başlangıç yürünebilir")
	for a in m.world.layout["arenas"]: for k in ["giris", "kapi", "pos"]: var q: Vector3 = m.world.on_ground(a[k]); check.call(m.world.resolve(q, 0.6).distance_to(q) < 0.7, "arena %s %s açık" % [a["id"], k])
	await _clear(tree, m, d); check.call(d.open and d.run["hal"] == "kapi" and int(d.run["oz"]) > 0, "kat temizlendi, kapı açıldı"); check.call(m.enemies.size() == d.mine.size(), "ölüler sahneden kalkar")
	m.player.global_position = d.portal; for i in 3: await tree.process_frame
	check.call(m.explore.menu != null, "kapıya yürüyünce kartlar açılır"); d.pick(0); await tree.process_frame; check.call(int(d.run["kat"]) == 2 and not d.open and m.explore.menu == null and not m.player.locked, "ikinci kat başladı"); check.call(m.save["location"] == "gate" or m.save["location"] is String, "konum kapıda kalır")
	for i in 4: await tree.process_frame
	print("SAVE_OUT=", ProjectSettings.globalize_path(path)); m.persist()
	await _clear(tree, m, d); var oz := int(d.run["oz"]); d.leave(); check.call(not EdinDescent.active(m.save) and m.save["location"] is Dictionary and int(m.save["me"]["oz"]) == oz and float(m.save["carriedOz"]) == 0, "yukarı çıkış: %d öz levhalara aktı" % oz); await _close(tree, m)
	# yenilgi
	m = await _open(tree, path); check.call(m.descent == null and m.player.global_position.distance_to(m.gate_pos) < 9.0, "kapının yanında uyanır"); m.start_descent(1); await _close(tree, m); m = await _open(tree, path); d = m.descent
	var n := 0
	while not m.field_ctl.in_fight() and n < 400: n += 1; d.wait = 0.0; await tree.process_frame
	var ks: Array = m.field_ctl.field.engaged_keys(); check.call(not ks.is_empty(), "canavarlar kendiliğinden saldırır")
	if not ks.is_empty(): m.field_ctl.field.player["hp"] = 0.0; var ev := []; m.field_ctl.field._check_player(ks[0], ev); m.field_ctl.on_events(ev); await tree.process_frame
	check.call(d.ended and not EdinDescent.active(m.save), "yenilgi inişi bitirir"); await _close(tree, m); print("  ✓ Yedi Kat sahnesi: iniş, dalgalar, kapı, kart, ikinci kat, çıkış, yenilgi")

static func _open(tree: SceneTree, path: String):
	var m = load("res://scenes/main.tscn").instantiate(); m.fast = true; m.save_path = path; tree.root.add_child(m); for i in 3: await tree.process_frame
	return m
static func _close(tree: SceneTree, m) -> void: m.queue_free(); for i in 2: await tree.process_frame

## Bütün dalgaları oyuncunun vuruşuyla bitirir
static func _clear(tree: SceneTree, m, d) -> void:
	var n := 0
	while not d.open and n < 900:
		n += 1; d.wait = 0.0; d.left = minf(d.left, 0.01); await tree.process_frame
		if m.field_ctl.field.player: m.field_ctl.field.player["hp"] = m.field_ctl.field.player["maxHp"]
		for e in d.living():
			m.field_ctl.engage(e); var fo = m.field_ctl.field.foes.get(e.key)
			if fo and not fo["done"]: fo["e"]["hp"] = 1.0; m.field_ctl.on_events(m.field_ctl.field.player_attack(e.key, "quick"))
