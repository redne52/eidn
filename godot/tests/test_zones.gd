# Edin — Bozkır, Derin Edin, bekçiler, ara patronlar, saldırı kalıpları, görevler; kapı ekranları ve bölge geçişi sahnede.
extends RefCounted

static func _new() -> Dictionary: var s: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/new_game.json"))["ejder_ates"]; EdinGear.ensure(s); EdinCamp.ensure(s); return s

static func rules_test(R: Dictionary, check: Callable) -> void:
	var T: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/kesif.json")); var F: Dictionary = R["field"]; var W: Dictionary = F["world"]
	# her canavarın saldırı kalıbı, eşyası, defter yazısı ve modeli var
	var ids := []
	for z in R["zones"]: for m in z["monsters"] + [z["guardian"]]: ids.append(m["id"])
	for id in F["minibosses"]: if F["minibosses"][id] is Dictionary: ids.append(id)
	var models: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/models.json"))
	for id in ids:
		var base: String = F["minibosses"][id]["type"] if F["minibosses"].get(id) is Dictionary else id
		check.call(F["patterns"].has(id) and not F["patterns"][id].is_empty(), "saldırı kalıbı: " + id); check.call(not R["gear"]["monsterItems"].get(base, []).is_empty(), "ganimet listesi: " + id); check.call(T["defter"].has(id) and models.has(id), "defter yazısı ve model: " + id)
		for p in F["patterns"].get(id, []): check.call(p["sekil"] in ["cizgi", "koni", "daire", "halka", "hedef", "kollar"] and float(p["sure"]) >= 0.75 and float(p["agirlik"]) > 0, "kalıp geçerli, kaçmaya süre var: " + id)
	for b in R["gear"]["monsterItems"]: for k in R["gear"]["monsterItems"][b]: check.call(R["gear"]["bases"].has(k), "eşya tanımlı: " + k)
	# bekçi: v2 türü, saha canı, öfke, kalıp seçimi
	var s := _new(); s["creature"]["level"] = 5; var f := EdinField.new(R, s, "kiyi", EdinRng.new(5)); var bot := EdinFieldBot.new(R, s)
	f.engage("g", bot.boss("lahmu")); var e: Dictionary = f.foes["g"]["e"]; var plain := EdinCombat.new(R).make_combatant({"kind": "guardian", "id": "lahmu", "level": 5})
	check.call(e["kind"] == "guardian" and absf(e["maxHp"] / plain["maxHp"] - float(F["guardian"]["hpMult"])) < 0.03 and absf(e["stats"]["atk"] - plain["stats"]["atk"]) < 0.01, "bekçi: v2 saldırısı aynı, can saha çarpanı kadar")
	check.call(not f.raged("g"), "bekçi tam canda öfkeli değil"); for i in 60: check.call(not f.pick_pattern("g", "heavy").get("ofke", false), "öfke kalıbı erken çıkmaz") if i == 0 or f.pick_pattern("g", "heavy").get("ofke", false) else null
	check.call(f.pick_pattern("g", "finisher").get("bitirici", false), "bitiricinin kendi kalıbı var"); e["hp"] = e["maxHp"] * 0.4; check.call(f.raged("g") and f.attack_interval("g") < float(F["guardian"]["attackInterval"]), "yarı canın altında öfke: aralık kısalır")
	var f2 := EdinField.new(R, _new(), "kiyi", EdinRng.new(5)); f2.engage("m", bot.boss("basmu_ana")); check.call(f2.foes["m"]["e"]["name"] == "Bašmu Ana" and f2.foes["m"]["e"]["kind"] == "monster", "ara patron adı ve türü")
	f2.engage("n", {"typeId": "basmu", "level": 1, "isGuardian": false, "rare": false}); check.call(EdinField.tier(f2.foes["n"]["b"]["monster"]) == "monster", "sıradan canavar sınıfı")
	# denge: bekçi aynı seviyede yeşil takım + iksirle yenilebilir ama kolay lokma değil
	var tpl := _new(); var win := func(id: String, lv: int, q: String, sk: float) -> float:
		var b := EdinFieldBot.new(R, tpl); var w := 0
		for i in 24: w += int(b.fight_boss(lv, id, sk, 9000 + i, q)["win"])
		return w / 24.0
	for g in [["lahmu", 5], ["anzu", 9], ["usumgallu", 13]]: check.call(win.call(g[0], g[1], "yesil", 0.75) >= 0.6, "%s yeşil takımla yenilebilir" % g[0]); check.call(win.call(g[0], g[1] - 1, "", 0.35) <= 0.35, "%s hazırlıksız zor" % g[0])
	# ganimet: ara patron kesin ve en az minQuality
	for i in 12: var it = EdinGear.roll_drop(R, _new(), bot.boss("mushussu_kralice"), EdinRng.new(i)); check.call(it != null and EdinGear.QUALITY_ORDER.find(it["quality"]) >= EdinGear.QUALITY_ORDER.find(F["minibosses"]["mushussu_kralice"]["minQuality"]), "ara patron ganimeti")
	# zafer kaydı, dönüş süresi, yaralılık, bölge izni
	s = _new(); var sk0: int = s["sekel"]; var ex := EdinCamp.on_win(R, s, "kiyi", bot.boss("basmu_ana")); check.call(ex == int(F["minibosses"]["basmu_ana"]["sekel"]) and s["sekel"] == sk0 + ex and EdinCamp.mini_beaten(s, "basmu_ana") and EdinCamp.boss_left(s, "basmu_ana", true) > 0.0, "ara patron ödülü ve dönüş süresi")
	EdinCamp.pass_time(s, 1e6); check.call(EdinCamp.boss_left(s, "basmu_ana", true) == 0.0 and EdinCamp.mini_beaten(s, "basmu_ana"), "süre dolunca döner, yenildiği unutulmaz")
	check.call(EdinCamp.can_enter(R, s, "bozkir") != "", "kapalı bölgeye girilmez"); s["unlockedZones"].append("bozkir"); check.call(EdinCamp.can_enter(R, s, "bozkir") == "", "açık bölgeye girilir")
	s["creature"]["woundedLeft"] = 30.0; check.call(EdinCamp.can_enter(R, s, "bozkir") != "" and EdinCamp.can_enter(R, s, "kiyi") == "", "yaralıyken yalnız ilk bölge"); EdinCamp.pass_time(s, 31.0); check.call(EdinCamp.can_enter(R, s, "bozkir") == "", "yaralılık geçer")
	# sandık: bölgenin kendi anahtarı ve kendi eşyaları
	var rng := EdinRng.new(3); check.call(EdinCamp.open_chest(R, s, "bozkir_muhurlu", "bozkir_muhurlu", rng, "bozkir").has("why"), "Bozkır mühürlü sandığı anahtarsız açılmaz"); var c := EdinCamp.open_chest(R, s, "bozkir_kule", "bozkir_kule", rng, "bozkir")
	check.call(c.has("item") and c["key"] and not s["kesif"]["anahtar"] and not R["gear"]["monsterItems"]["basmu"].has(c["item"]["base"]), "Bozkır sandığı kendi anahtarını ve eşyasını verir"); check.call(EdinCamp.open_chest(R, s, "bozkir_muhurlu", "bozkir_muhurlu", rng, "bozkir").has("item"), "anahtarla açılır")
	# görevler: her görevin metni, ödülü; hepsi tamamlanabilir
	var all: Array = EdinCamp.QUESTS.duplicate(); for z in EdinCamp.ZONE_QUESTS: all.append_array(EdinCamp.ZONE_QUESTS[z])
	for q in all: check.call(T["gorevler"].has(q) and W["quests"].has(q) and int(W["quests"][q]["sekel"]) > 0, "görev metni ve ödülü: " + q)
	for z in W["tablets"]: for t in W["tablets"][z]: check.call(T["tabletler"].has(t), "tablet metni: " + t)
	s = _new(); check.call(EdinCamp.current_quest(s, "bozkir") == "boz_kamp" and EdinCamp.advance_quest(R, s, "bozkir") == -1, "Bozkır görev zinciri baştan başlar")
	var k: Dictionary = s["kesif"]; k["yatirdi"] = true; k["yer"] = ["kamp", "bozkir:kamp", "derin:kamp"]; k["sandik"] = ["muhurlu", "bozkir_muhurlu", "derin_muhurlu"]; k["zafer"] = {"bozkir": 99, "derin": 99}; k["bitti"] = true; s["stats"]["wins"] = 99
	for z in W["tablets"]: k["tablet"].append_array(W["tablets"][z])
	for id in F["minibosses"]: if F["minibosses"][id] is Dictionary: k["mini"][id] = {"yenildi": true, "kalan": 0.0}
	for z in R["zones"]: s["guardians"][z["guardian"]["id"]] = {"defeated": true, "respawnLeft": 0.0}
	EdinGear.add_item(R, s, EdinGear.make_item(R, s, R["gear"]["bases"].keys()[0], 1, "yesil", rng)); EdinGear.equip(R, s, EdinGear.bag_items(s)[0]["uid"])
	for z in ["kiyi", "bozkir", "derin"]:
		var n := 0; while EdinCamp.advance_quest(R, s, z) >= 0: n += 1
		check.call(EdinCamp.current_quest(s, z) == "" and n == (EdinCamp.QUESTS.size() if z == "kiyi" else EdinCamp.ZONE_QUESTS[z].size()), "bütün görevler tamamlanabilir: " + z)
	# eski kayıt (yalnız Kıyı alanları) bozulmaz
	var old := {"kesif": {"yer": ["kamp"], "tablet": ["sazlik_koyu"], "sandik": ["normal"], "anahtar": true, "yatirdi": true, "gorev": 7}}; EdinCamp.ensure(old); check.call(EdinCamp.current_quest(old) == "basmu_ana" and old["kesif"]["anahtar"] and old["kesif"]["tablet"].size() == 1, "eski Kıyı kaydı yeni görevlerle sürer")

static func _open(tree: SceneTree, zone: String, lv: int, sp: String) -> Node:
	var s := _new(); s["unlockedZones"] = ["kiyi", "bozkir", "derin"] if zone != "kiyi" else ["kiyi"]; s["location"] = {"zoneId": zone, "x": 40.0, "z": 74.0} if zone != "kiyi" else "gate"; s["creature"]["level"] = lv; s["creature"]["hp"] = 9999.0; s["roster"][0]["level"] = lv
	SaveStore.save(s, sp); var m: Node = load("res://scenes/main.tscn").instantiate(); m.fast = true; m.save_path = sp; tree.root.add_child(m); await tree.process_frame; return m

static func scene_test(tree: SceneTree, R: Dictionary, check: Callable) -> void:
	var sp := "user://zone_test_save.json"; var W: Dictionary = R["field"]["world"]
	for z in [["kiyi", 6, "lahmu", "basmu_ana"], ["bozkir", 10, "anzu", "uridimmu_reisi"], ["derin", 13, "usumgallu", "mushussu_kralice"]]:
		var zone: String = z[0]; var m: Node = await _open(tree, zone, z[1], sp); var ex = m.explore; var c = m.field_ctl
		check.call(m.ZONE == zone and m.world.zone == zone and ex != null, "sahne bölgeyi kayıttan açar: " + zone)
		var kinds := {}; for it in ex.items: kinds[it["kind"]] = int(kinds.get(it["kind"], 0)) + 1
		check.call(kinds.get("node", 0) == R["resources"]["nodes"][zone].size() and kinds.get("chest", 0) == 2 and kinds.get("tablet", 0) == W["tablets"][zone].size() and kinds.get("pass", 0) == 1 and kinds.has("camp") and kinds.has("shop") and kinds.has("smith"), "%s: kaynak, sandık, tablet, geçit, kamp yerinde" % zone)
		for it in ex.items: if it["kind"] == "tablet": check.call(it["id"] in W["tablets"][zone], "tablet bu bölgenin: %s" % it["id"])
		var bosses: Array = m.enemies.filter(func(e): return e.boss); check.call(bosses.size() == 2 and bosses.any(func(e): return e.guardian and e.type_id == z[2]) and bosses.any(func(e): return e.mini_id == z[3]), "%s: bekçi ve ara patron sahnede" % zone)
		for e in m.enemies: check.call(e.boss or e.type_id in R["zones"].filter(func(q): return q["id"] == zone)[0]["monsters"].map(func(x): return x["id"]), "canavar bu bölgenin: " + e.type_id)
		for e in m.enemies: if not e.boss: e.kill()
		# her görev hedefi bulunur
		var qs: Array = EdinCamp.QUESTS if zone == "kiyi" else EdinCamp.ZONE_QUESTS[zone]
		for i in qs.size():
			if zone == "kiyi": m.save["kesif"]["gorev"] = i
			else: m.save["kesif"]["gorevler"][zone] = i
			ex._quest_refresh(); check.call(ex.quest_pos != Vector3.INF or ex.T["gorevler"][qs[i]]["hedef"] is String and ex.T["gorevler"][qs[i]]["hedef"] == "canavar", "görev hedefi haritada: " + qs[i])
		m.save["kesif"]["gorev"] = 0; m.save["kesif"]["gorevler"] = {}
		# patronun her saldırı biçimi: uyarı çizilir, içeride değer, dışarıda değmez, atılırsa haritada kalır
		var g = bosses.filter(func(e): return e.guardian)[0]; m.player.global_position = m.world.resolve(g.global_position + Vector3(0, 0, 4), 0.7); c.engage(g); check.call(c.engaged(g) and c.field.foes[g.key]["e"]["kind"] == "guardian", "bekçiyle savaş başlar")
		for p in R["field"]["patterns"][z[2]]:
			var dir: Vector3 = (m.player.global_position - g.global_position).normalized(); var o: Vector3 = g.global_position; g.pending = {"intent": "heavy", "tele": true, "dir": dir, "start": 0.0, "at": 1.0, "origin": o, "p": p, "pts": [m.player.global_position] if p["sekil"] == "hedef" else [o]}
			g._place_decal(); g._show_decal(true); check.call(g.decal.visible and g.decal.mesh != null, "uyarı çizilir: " + p["sekil"]); g._show_decal(false)
			var reach := float(p.get("r", p.get("boy", 0))); var mid: Vector3 = o + dir * ((float(p.get("ic", 0.0)) + reach) * 0.5) if p["sekil"] != "hedef" else m.player.global_position
			check.call(g.in_telegraph(g.pending, mid) and not g.in_telegraph(g.pending, (o if p["sekil"] != "hedef" else m.player.global_position) + dir * (reach + 0.6)), "alan içi/dışı doğru: %s %s" % [z[2], p["sekil"]])
			if p["sekil"] == "halka": check.call(not g.in_telegraph(g.pending, o + dir * float(p["ic"]) * 0.6), "halkanın ortası güvenli")
			g.pending = {}
		# bekçiyi yen: bölge açılır, çekirdek düşer, tablet ve sayaç kayda girer
		var cores0: int = ex.gate_ui.cores.bag_total(m.save); c.field.foes[g.key]["e"]["hp"] = 1.0; var tries := 0
		while c.engaged(g) and tries < 40: c.on_events(c.field.player_attack(g.key, "heavy")); tries += 1; for r in c.field.results: c._on_result(r); c.field.results.clear()
		check.call(not g.alive and EdinCamp.guardian_beaten(m.save, z[2]) and EdinCamp.boss_left(m.save, z[2], false) > 0.0, "%s yenilir ve dönüş süresi başlar" % z[2]); check.call(ex.gate_ui.cores.bag_total(m.save) > cores0, "bekçi ruh çekirdeği verir"); check.call(int(m.save["kesif"]["defter"].get(z[2], 0)) == 1, "canavar defterine yazılır")
		for L in c.loots: check.call(L["item"]["base"] in R["gear"]["monsterItems"][z[2]] or z[2] == "lahmu", "bekçi kendi eşyasını düşürür")
		# geçit
		for it in ex.items: if it["kind"] == "pass": m.player.global_position = it["pos"]; ex._scan(false); check.call(ex.near != null and ex.near["kind"] == "pass", "geçitte düğme çıkar: " + zone)
		if zone != "derin":
			var nx: String = ex.next_zone(); check.call(nx in m.save["unlockedZones"], "sonraki bölge açıldı: " + nx); check.call(m.travel(nx) == "", "bölge geçişi"); var d = SaveStore.load_save(sp); check.call(d["location"]["zoneId"] == nx and d["location"]["x"] is float, "geçiş kayda yazılır")
		else:
			ex.interact(); check.call(m.save["kesif"]["bitti"] and ex.menu != null, "Son Kapı açılır, final görünür"); ex._open_summary(); ex.close_window()
		if zone == "kiyi": await _gate_ui(tree, m, R, check)
		m.queue_free(); await tree.process_frame
	# araya giren sütun solar, çekilince toplu çizime geri döner
	var wo = load("res://scripts/world/kiyi_world.gd").new(); var bm := BoxMesh.new(); var mt := MultiMesh.new(); mt.transform_format = MultiMesh.TRANSFORM_3D; mt.mesh = bm; mt.instance_count = 1; var xf := Transform3D(Basis(), Vector3(0, 0, 5)); mt.set_instance_transform(0, xf)
	wo.occ = [{"at": xf.origin, "r": 0.9, "top": 6.0, "mm": mt, "i": 0, "xf": xf, "node": null, "a": 0.0}]
	for i in 30: wo.fade_occluders(Vector3(0, 6, 10), [Vector3(0, 1, 0)], 0.05)
	check.call(wo.occ[0].node != null and is_equal_approx(wo.occ[0].a, wo.SOLUK), "kamerayı kapatan sütun saydamlaşır")
	for i in 30: wo.fade_occluders(Vector3(9, 6, 10), [Vector3(9, 1, 0)], 0.05)
	check.call(wo.occ[0].node == null, "sütun eski hâline döner"); wo.free()
	# seçilen ejderha dünyada da odur (model yalnız adı değil, dosyasıyla)
	var bitmis = SaveStore.load_save(sp)
	for id in R["start"]["creatureChoice"]:
		SaveStore.save(JSON.parse_string(FileAccess.get_file_as_string("res://data/new_game.json"))[id], sp); var md: Node = load("res://scenes/main.tscn").instantiate(); md.fast = true; md.save_path = sp; tree.root.add_child(md); await tree.process_frame
		var mm = md.player.get_node("Model"); check.call(mm.model.scene_file_path == mm.model_path(), "dünyadaki model seçilen ejderha: %s (%s)" % [id, mm.model.scene_file_path]); check.call(mm.creature_id == id, "model kimliği: " + id); md.queue_free(); await tree.process_frame
	SaveStore.save(bitmis, sp)
	# ölen bekçi kayıtla geri gelmez, süre dolunca döner
	var s = SaveStore.load_save(sp); s["location"] = {"zoneId": "derin", "x": 40.0, "z": 74.0}; s["guardians"]["usumgallu"] = {"defeated": true, "respawnLeft": 5.0}; SaveStore.save(s, sp); var m2: Node = load("res://scenes/main.tscn").instantiate(); m2.fast = true; m2.save_path = sp; tree.root.add_child(m2); await tree.process_frame
	var g2 = m2.enemies.filter(func(e): return e.guardian)[0]; check.call(not g2.alive, "yenilen bekçi hemen dönmez"); EdinCamp.pass_time(m2.save, 10.0); g2._process(0.1); check.call(g2.alive, "süre dolunca bekçi döner")
	m2.persist(); print("SAVE_OUT=" + ProjectSettings.globalize_path(sp)); m2.queue_free(); await tree.process_frame
	print("  ✓ üç bölge, bekçiler, saldırı biçimleri, geçitler ve final")

static func _gate_ui(tree: SceneTree, m: Node, R: Dictionary, check: Callable) -> void:
	var ex = m.explore; var g = ex.gate_ui; var s: Dictionary = m.save; m.player.global_position = m.spawn_point()
	for f in ["open_gate", "open_cores", "open_pending", "open_roster", "open_travel", "open_book"]: g.call(f); check.call(ex.menu != null and m.player.locked, f + " açılır"); ex.close_window()
	s["cores"]["bag"]["altin"] = 11; g._open_core("altin", 10); await tree.create_timer(1.2).timeout; check.call(g.cores.pending(s).size() == 10 and int(s["cores"]["bag"]["altin"]) == 1 and not g.opening, "10 çekirdek açılır, sonuçlar bekler"); var disk = SaveStore.load_save(m.save_path); check.call(disk["pulls"]["pending"].size() == 10, "sonuçlar gösterilmeden önce kayda yazılır")
	var p: Dictionary = g.cores.pending(s)[0]; g._keep(p); check.call(s["roster"].size() == 2, "sonuç kadroya girer"); g.open_roster(); var other: Dictionary = s["roster"][1]; g._activate(other["uid"]); await tree.process_frame
	check.call(s["activeUid"] == other["uid"] and s["creature"]["id"] == other["id"] and m.player.get_node("Model").creature_id == other["id"], "kadrodaki yaratıkla yürünür, model değişir")
	var before: float = s["creature"]["oz"] + 1000.0 * int(s["creature"]["level"]); g._feed(g.cores.pending(s)[0]); check.call(s["creature"]["oz"] + 1000.0 * int(s["creature"]["level"]) > before, "öze çevirme ejderhayı besler")
	g._keep(g.cores.pending(s)[0]); check.call(s["roster"].size() == 2 and ex.menu != null, "kadro doluyken önce sorar"); ex.close_window()
	g._activate(s["roster"][0]["uid"]); g.cores.feed_all(s, true); ex.close_window(); check.call(not m.player.locked, "pencereler kapanınca ejderha serbest")
	for id in R["creatures"]: m.swap_model(id); check.call(m.player.get_node("Model").model != null, "oynanabilir model: " + id)
	m.swap_model(s["creature"]["id"])
