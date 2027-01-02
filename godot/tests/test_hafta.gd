# Edin — Haftanın İnişi: hafta sınırı, herkeste aynı katlar, en iyi skor, yarıda kalan iniş, ekran. Sunucuyla birlikte: tools/birlik.sh (hafta)
extends RefCounted

static func run(R: Dictionary, check: Callable) -> void:
	var mon := 1767571200.0   # 5 Ocak 2026 pazartesi 00:00 UTC
	check.call(EdinHafta.no(mon) == EdinHafta.no(mon - 1.0) + 1 and EdinHafta.no(mon) == EdinHafta.no(mon + 604799.0), "hafta pazartesi başlar"); check.call(EdinHafta.left_sec(mon) == 604800 and EdinHafta.left_sec(mon + 604700.0) == 100, "kalan süre")
	check.call(EdinHafta.left_text(mon) == "7 gün 0 saat" and EdinHafta.left_text(mon + 604700.0) == "1 dakika" and EdinHafta.time_text(185.4) == "3:05", "süre yazıları")
	var w := EdinHafta.no(mon); var D = load("res://tests/test_descent.gd"); var a: Dictionary = D._save(R, 13); var b: Dictionary = D._save(R, 4, "gri"); b["unlockedZones"] = ["kiyi"]
	check.call(EdinHafta.tohum(w) != EdinHafta.tohum(w + 1) and EdinHafta.public_id("x").length() == 32, "her haftanın tohumu ayrı")
	EdinDescent.begin(R, a, 1, EdinHafta.tohum(w), 500.0, EdinHafta.extras(R, w)); EdinDescent.begin(R, b, 1, EdinHafta.tohum(w), 90.0, EdinHafta.extras(R, w)); var same := true; var ra: Dictionary = EdinDescent.run_of(a); var rb: Dictionary = EdinDescent.run_of(b)
	check.call(not EdinHafta.mark(a, ra), "kat bitmeden skor olmaz")
	for i in 10:
		var pa := EdinDescent.plan(R, a, i + 1); var pb := EdinDescent.plan(R, b, i + 1); var ids := func(p): return JSON.stringify(p["dalgalar"].map(func(x): return x.map(func(m): return m["typeId"] if m is Dictionary else m)))
		ra["sn"] += 40.0; EdinDescent.clear_floor(R, a, EdinRng.new(1), 500.0); EdinDescent.clear_floor(R, b, EdinRng.new(2), 90.0)
		if pa["tur"] != pb["tur"] or pa["kural"] != pb["kural"] or ids.call(pa) != ids.call(pb) or JSON.stringify(ra["secim"]) != JSON.stringify(rb["secim"]): same = false
		if not EdinHafta.mark(a, ra): same = false
		EdinDescent.choose(R, a, 0, func(): return 500.0); EdinDescent.choose(R, b, 0, func(): return 90.0)
	check.call(same, "iki farklı oyuncuda 10 kat ve kartlar aynı, her kat skoru yükseltir")
	check.call(a["hafta"]["tek"]["kat"] == 10 and a["hafta"]["tek"]["sn"] == 400.0 and EdinHafta.waiting(a) == ["tek"], "en iyi skor yazılır ve bekler")
	var p := EdinHafta.payload(a, "tek", "Ali"); check.call(p["kat"] == 10 and p["tur"] == "tek" and not p.has("es") and not JSON.stringify(p).contains("kimlik"), "giden skor"); EdinHafta.sent(a, w, "tek", 9); check.call(not EdinHafta.waiting(a).is_empty(), "başka skorun onayı sayılmaz"); EdinHafta.sent(a, w, "tek", 10); check.call(EdinHafta.waiting(a).is_empty(), "onaylanan bir daha gitmez")
	var low := {"hafta": w, "hal": "kapi", "kat": 10, "sn": 450.0}; check.call(not EdinHafta.mark(a, low), "yavaş olan iyiyi ezmez"); low["sn"] = 300.0; check.call(EdinHafta.mark(a, low) and EdinHafta.waiting(a) == ["tek"], "hızlı olan ezer, yeniden gider")
	var pair := {"hafta": w, "hal": "kapi", "kat": 3, "sn": 99.0, "es": {"ad": "Can", "kimlik": "ab"}}; check.call(EdinHafta.mark(a, pair) and a["hafta"]["cift"]["es"]["ad"] == "Can" and EdinHafta.payload(a, "cift", "Ali")["es"] == "ab", "iki kişilik skor ayrı durur")
	EdinHafta.resumed(R, pair); pair["kat"] = 4; check.call(not EdinHafta.mark(a, pair), "arkadaşsız süren iniş sayılmaz"); var half := {"hafta": w, "hal": "kat", "kat": 4, "sn": 10.0}; EdinHafta.resumed(R, half); check.call(half["sn"] == 10.0 + float(R["hafta"]["yenidenSn"]), "oyunu kapatıp açmak süreye eklenir")
	check.call(EdinHafta.ensure(a, w + 1)["tek"] == null, "yeni hafta temiz başlar"); var s: Dictionary = D._save(R, 13); EdinDescent.begin(R, s, 1, 5, 500.0); EdinDescent.clear_floor(R, s, EdinRng.new(1), 500.0); check.call(not EdinHafta.mark(s, EdinDescent.run_of(s)) and not s.has("hafta"), "sıradan iniş etkilenmez")
	print("  ✓ Haftanın İnişi kuralları")

static func scene_test(tree: SceneTree, R: Dictionary, check: Callable) -> void:
	var Z = load("res://tests/test_zones.gd"); var sp := "user://hafta_test_save.json"; var m: Node = await Z._open(tree, "kiyi", 8, sp); var x = m.explore; var u = x.hafta_ui; var s = x.sira
	var text := func() -> String: return " | ".join(x.menu.find_children("*", "Label", true, false).map(func(l): return l.text) + x.menu.find_children("*", "Button", true, false).map(func(l): return l.text))
	s.sunucu = ""; u.open(); check.call(u.showing() and text.call().contains("henüz yok") and text.call().contains("yakında") and text.call().contains("1. kattan in"), "sunucusuz ekran"); check.call(s.secret().length() == 64 and s.secret() == s.secret(), "anahtar bir kez üretilir")
	var row := func(i, n, k): return {"sira": i, "ad": [n], "ejder": ["ejder_su"], "kat": k, "sn": 300.0}
	s.sunucu = "ws://127.0.0.1:9"; s._busy = {"oku_tek": true}; s.liste = {"tek": {"ilk": [row.call(1, "Can", 12), row.call(2, "Ece", 9)], "ben": row.call(61, "Ali", 2), "sayi": 80, "gecen": [row.call(1, "Efe", 20)], "gecen_ben": 2}}; u.open(false)
	check.call(text.call().contains("Efe, 20. kat") and text.call().contains("61.") and text.call().contains("Ali  (sen)"), "liste ve kendi sıram"); s._wear(); check.call(s.crown_rank() == 2 and s._crown != null, "geçen haftanın ikincisi taç taşır"); s.liste["tek"]["gecen_ben"] = 4; s._wear(); check.call(s._crown == null, "dördüncü taşımaz")
	s.sunucu = ""; m.save["guardians"]["lahmu"] = {"defeated": true, "respawnLeft": 0}; u.go(); var run = EdinDescent.run_of(m.save); check.call(run != null and int(run["tohum"]) == EdinHafta.tohum(s.week()) and run["hafta"] == s.week() and run["bolgeler"].size() == R["zones"].size(), "haftanın katlarına inilir"); m.queue_free(); await tree.process_frame
	m = load("res://scenes/main.tscn").instantiate(); m.fast = true; m.save_path = sp; tree.root.add_child(m); for i in 3: await tree.process_frame
	var d = m.descent; check.call(d != null and float(d.run["sn"]) < 1.0 and d.status().contains("Haftanın İnişi"), "yeni inişte ceza yok, süre görünür"); d._clear(); check.call(m.save["hafta"]["tek"]["kat"] == 1, "kat bitince skor yazılır"); m.persist(); print("SAVE_OUT=" + ProjectSettings.globalize_path(sp)); print("  ✓ Haftanın İnişi ekranı ve inişi"); m.queue_free(); await tree.process_frame
