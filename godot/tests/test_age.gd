# Edin — Tufan ve Çağlar + Kapı Şehri testleri: saf kurallar (run) ve sahne (scene_test).
extends RefCounted

static func _save(R: Dictionary) -> Dictionary:
	var s: Dictionary = load("res://tests/test_feud.gd")._save(R, 13, "altin"); s["kesif"]["bitti"] = true; for z in R["zones"]: s["guardians"][z["guardian"]["id"]] = {"defeated": true}
	return s

static func run(R: Dictionary, check: Callable) -> void:
	var K: Dictionary = R["cag"]; var F: Dictionary = R["field"]; var rng := EdinRng.new(5)
	check.call(K["sira"].all(func(k): return K["turler"].has(k) and K["turler"][k]["text"] != ""), "her çağın kuralı ve metni var")
	# her bekçinin her çağ basamağında yeni bir saldırısı var; çağdan önce seçilmez
	for id in ["lahmu", "anzu", "usumgallu"]:
		for n in [1, 2, 3]: check.call(F["patterns"][id].any(func(p): return int(p.get("cag", 0)) == n), "%s: %d. çağ saldırısı" % [id, n])
		for p in F["patterns"][id]: if p.has("devam"): check.call(float(p["devam"]["sure"]) >= 0.6 and not p["devam"].has("devam"), "devam saldırısına kaçmaya süre var: " + id)
	# eski kayıt: çağ 0, hiçbir sayı değişmez
	var s := _save(R); var m := {"typeId": "mushussu", "level": 11, "isGuardian": false, "rare": false}; var m0 := m.duplicate(true)
	check.call(EdinAge.n(s) == 0 and EdinAge.apply(R, s, m.duplicate(true)) == m0, "çağ başlamadan canavar değişmez")
	# mühürler: üçü kırılmadan tufan yok, tufan bir kez uygulanır
	check.call(EdinAge.can_advance(R, s), "Ušumgallu yenilince tufan hazır"); s["guardians"].erase("usumgallu"); check.call(not EdinAge.can_advance(R, s), "Ušumgallu yenilmeden tufan yok"); s["guardians"]["usumgallu"] = {"defeated": true, "respawnLeft": 300.0}
	s["kesif"]["sandik"] = ["x"]; var keep := [s["roster"].duplicate(true), s["me"].duplicate(true) if s.has("me") else null, s["unlockedZones"].duplicate()]; var items: int = s["gear"]["items"].size(); var sek := float(s["sekel"])
	var r := EdinAge.advance(R, s, rng); check.call(r["n"] == 1 and EdinAge.n(s) == 1 and s["guardians"]["usumgallu"]["respawnLeft"] == 0.0 and EdinAge.remaining(R, s).size() == 3 and s["kesif"]["sandik"].is_empty(), "yeni çağ: bekçiler ve sandıklar yenilenir")
	check.call(s["roster"] == keep[0] and (keep[1] == null or s["me"] == keep[1]) and s["unlockedZones"] == keep[2], "kadro, levhalar ve bölgeler kalır"); check.call(s["gear"]["items"].size() == items + 1 and r["item"]["quality"] == "kizil" and s["sekel"] > sek, "tufan ödülü"); check.call(not EdinAge.can_advance(R, s), "mühürler kırılmadan ikinci tufan yok")
	# güç: çağ büyüdükçe artar, enCokCag'dan sonra durur; dört çağ sırayla döner
	var last := 0.0; var seen := []
	for n in range(1, 13):
		s["cag"]["n"] = n; var a := EdinAge.apply(R, s, m.duplicate(true)); var v := float(a["mods"]["hp"]); check.call(v > last if n <= int(K["guc"]["enCokCag"]) else is_equal_approx(v, last), "çağ %d gücü" % n); last = v; if not EdinAge.kind_id(R, s) in seen: seen.append(EdinAge.kind_id(R, s))
	check.call(seen == K["sira"] and EdinAge.next_kind(R, s) == K["turler"][K["sira"][0]], "çağlar sırayla döner")
	s["cag"]["n"] = 1; check.call(EdinAge.apply(R, s, {"typeId": "x", "level": 9, "inis": true}).get("mods") == null, "Yedi Kat çağdan etkilenmez")
	# mühür sayacı savaş sonucundan
	for q in [["lahmu", 1], ["anzu", 2], ["usumgallu", 3]]:
		var g := {"typeId": q[0], "level": 13, "isGuardian": true, "cag": 1}; var o0 := float(s["carriedOz"]); var res := {"oz": 100.0}; check.call(EdinAge.on_win(R, s, g, res) == q[1] and s["carriedOz"] > o0 and res["oz"] > 100.0, "mühür %d ve çağın özü" % q[1]); check.call(EdinAge.on_win(R, s, g, {"oz": 100.0}) == 0, "aynı mühür iki kez alınmaz")
	check.call(EdinAge.can_advance(R, s), "üç mühür: tufan hazır"); var js = JSON.parse_string(JSON.stringify(s)); EdinCamp.ensure(js); check.call(EdinAge.n(js) == 1 and EdinAge.can_advance(R, js), "çağ kayıttan geri gelir")
	# şehir: Laḫmu'dan sonra açılır, bedel bir kez alınır, üst seviyeler çağ ister
	var c := _save(R); c["guardians"].clear(); c["zafer"] = {}; c["kesif"]["zafer"] = {}; c["unlockedZones"] = ["kiyi"]; check.call(not EdinCity.unlocked(R, c) and not EdinCity.build(R, c, "ocak"), "Laḫmu'dan önce şehir kapalı"); c["guardians"]["lahmu"] = {"defeated": true}
	c["sekel"] = 260; c["gear"]["materials"]["bronz"] = 9; check.call(EdinCity.unlocked(R, c) and EdinCity.build(R, c, "ocak") and c["sekel"] == 10 and c["gear"]["materials"]["bronz"] == 1, "yapı bedeli bir kez"); check.call(not EdinCity.build(R, c, "bahce") and EdinCity.total(c) == 1, "para yoksa kurulmaz")
	c["sekel"] = 99999; c["gear"]["materials"]["bronz"] = 999; check.call(not EdinCity.build(R, c, "ocak"), "2. seviye çağ ister"); EdinAge.ensure(c)["n"] = 2
	for id in EdinCity.C(R)["yapilar"]: while EdinCity.level(c, id) < 3: if not EdinCity.build(R, c, id): break
	check.call(EdinCity.total(c) == 12 and EdinCity.rank(R, c) == "Edin" and not EdinCity.build(R, c, "ocak"), "şehir tamamlanır, fazlası kurulmaz")
	for id in EdinCity.C(R)["yapilar"]: for l in [1, 2, 3]: check.call(EdinCity.text(R, id, l) != "" and not "{" in EdinCity.text(R, id, l), "yapı metni: %s %d" % [id, l])
	c["clock"] = float(c.get("clock", 0.0)) + 5000.0; var got := EdinCity.harvest(R, c); check.call(not got.is_empty() and EdinCity.harvest(R, c).is_empty(), "bahçe ürünü birikir, iki kez toplanmaz")
	var alt := EdinGear.make_item(R, c, R["gear"]["bases"].keys()[0], 13, "altin", rng) if R["gear"].has("bases") else {}; if not alt.is_empty(): c["gear"]["items"].append(alt)
	var it := {}; for x in c["gear"]["items"]: if EdinCity.next_power(R, x) != "": it = x
	check.call(not it.is_empty(), "gücü değişebilen Efsanevi var")
	var g0: String = it.get("guc", ""); check.call(it.is_empty() or (EdinCity.swap_power(R, c, it["uid"]) == "" and it["guc"] != g0 and EdinPowers.text(R, it["guc"]) != ""), "Efsanevi gücü değişir")
	EdinScribe.refresh(R, c, 20100); var av0: Dictionary = c["liste"]["avlar"][0].duplicate(true); check.call(EdinCity.swap_hunt(R, c, 0) and c["liste"]["avlar"][0] != av0 and not EdinCity.swap_hunt(R, c, 1), "günde bir av değişir")
	check.call(EdinEtki.total(R, c).get("hasar", 0.0) >= 0.1, "ocak hasarı etkiye girer")
	print("  ✓ çağ ve şehir kuralları")

static func scene_test(tree: SceneTree, R: Dictionary, check: Callable) -> void:
	var D = load("res://tests/test_descent.gd"); var mz: Dictionary = EdinCagView.data()["mezar"]; var path := "user://test_cag.json"
	for q in [["kiyi", 1], ["bozkir", 1], ["derin", 1], ["kiyi", 2], ["bozkir", 3], ["derin", 4]]:
		var s := _save(R); EdinAge.ensure(s)["n"] = q[1]; s["guardians"].clear(); s["location"] = {"zoneId": q[0], "x": 30.0, "z": 52.0}; var kind: String = EdinAge.kind_id(R, s); SaveStore.save(s, path)
		var m = load("res://scenes/main.tscn").instantiate(); m.save_path = path; m.title_screen = false; m.fast = true; tree.root.add_child(m); for i in 3: await tree.process_frame
		var tag := "%s %s: " % [q[0], kind]; check.call(m.world.dry == (kind == "kurak") and m.enemies.all(func(e): return e.level == 13), tag + "seviye ve nehir")
		var norm := 0; for sp in m.world.layout["minor"]: if sp["kind"] == "canavar": norm += int(sp.get("count", 1)) + (1 if kind == "kan_ayi" else 0)
		check.call(m.enemies.filter(func(e): return not e.boss).size() == norm + (2 if kind == "kurak" else 0), tag + "sürü sayısı")
		if kind == "kurak":
			var it = m.explore.items.filter(func(x): return x["id"] == "mezar:" + q[0])[0]; var p: Vector3 = m.world.on_ground(mz[q[0]]); check.call(m.world.resolve(it["pos"] + Vector3(0, 0, 1.5), 0.6).distance_to(it["pos"] + Vector3(0, 0, 1.5)) < 0.6 and p.distance_to(it["pos"]) < 3.0, tag + "mezara yürünür")
			var n0: int = m.save["gear"]["items"].size(); m.player.global_position = it["pos"] + Vector3(0, 0, 1); m.explore._open_chest(it); check.call(it["id"] in m.save["kesif"]["sandik"] and m.save["gear"]["items"].size() == n0 + 1, tag + "mezar sandığı")
		if kind == "firtina":
			var c = m.get_children().filter(func(x): return x.get("bolt") != null)[0]; var e = m.enemies.filter(func(x): return not x.boss)[0]; m.player.global_position = e.global_position + Vector3(1, 0, 0); m.field_ctl.engage(e); var h0: float = m.field_ctl.field.foes[e.key]["e"]["hp"]; c.bolt.wait = 0.0; c.bolt.step(0.01); check.call(not c.bolt.on.is_empty(), tag + "uyarı belirir")
			m.player.global_position += Vector3(6, 0, 0); var hp0: float = m.field_ctl.field.player["hp"]; c.bolt.step(5.0); check.call(not m.field_ctl.field.foes.has(e.key) or m.field_ctl.field.foes[e.key]["e"]["hp"] < h0, tag + "yıldırım canavarı vurur"); check.call(m.field_ctl.field.player["hp"] == hp0, tag + "kaçan vurulmaz")
		if q[0] == "kiyi" and q[1] == 2:   # şehir sahnede: kur, pencereyi aç, tufanla yeni çağa geç
			m.save["guardians"]["lahmu"] = {"defeated": true}; m.save["sekel"] = 5000; m.save["gear"]["materials"]["bronz"] = 200
			for id in m.city.lots:
				check.call(m.city.label(id) != "" and m.world.resolve(m.city.lots[id]["item"]["pos"], 0.6).distance_to(m.city.lots[id]["item"]["pos"]) < 0.5, "yapının önüne yürünür: " + id); m.city.open(id); m.city.build(id); m.city.open(id); m.explore.close_window()
			check.call(EdinCity.total(m.save) == 4 and SaveStore.load_save(path)["sehir"]["yapi"]["ocak"] == 1.0, "şehir kayda yazılır"); m.city.open_powers(); m.explore.close_window()
			m.start_age(); check.call(EdinAge.n(m.save) == 2, "mühürsüz tufan yok"); for z in R["zones"]: m.save["guardians"][z["guardian"]["id"]] = {"defeated": true}; m.save["cag"]["muhur"].append(z["guardian"]["id"])
			m.explore.open_age(); m.explore.close_window(); m.save["carriedOz"] = 77.0; var me0 := float(EdinMe.ensure(m.save)["oz"]); m.start_age(); var d = SaveStore.load_save(path); check.call(EdinAge.n(d) == 3 and EdinAge.remaining(R, d).size() == 3 and EdinCity.total(d) == 4 and d["carriedOz"] == 0.0 and float(d["me"]["oz"]) > me0 and d["location"]["zoneId"] == "kiyi", "tufan kayda yazılır, şehir kalır, öz levhalara yatar")
			# oyunun tufanda yazdığı kayıt (çağ 3, şehir 4) Three.js'te de açılmalı: tools/test.sh denetler
			var out := "user://test_cag_tufan.json"; DirAccess.copy_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(out)); print("SAVE_OUT=", ProjectSettings.globalize_path(out)); m.arrival = []
		await D._close(tree, m)
	print("  ✓ çağlar ve şehir sahnede")
