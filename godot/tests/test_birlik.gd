# Edin — Kan Kardeşi: oda kodu, ortak kat planı, düşme/kalkma, ortak hasar, Kardeş Zinciri. İki süreçli sınama: tools/birlik.sh
extends RefCounted

static func run(R: Dictionary, check: Callable) -> void:
	var B: Dictionary = R["birlik"]; var L: String = B["ag"]["harfler"]
	# oda kodu: adres gider gelir, her kod okunur harflerden
	var miss := 0; var wrong := 0
	for ip in ["192.168.1.7", "192.168.43.1", "192.168.255.255", "10.0.0.2", "10.12.200.31", "172.16.0.9", "192.168.0.0"]:
		var k := EdinKod.wifi(ip, L); var b: String = ip.get_slice(".", 0) + "." + ip.get_slice(".", 1); if k.length() != 4 or EdinKod.adres(k, b + ".9.9", L) != ip: miss += 1
		for c in L: if c != k[3] and EdinKod.adres(k.left(3) + c, b + ".9.9", L) != "": wrong += 1
	check.call(miss == 0, "oda kodu adrese geri çevrilir"); check.call(wrong < 7 * 20 * 0.7, "yanlış yazılan kodların bir bölümü baştan yakalanır (%d/140)" % wrong)
	check.call(EdinKod.adres("KAP", "10.0.0.1", L) == "" and EdinKod.adres("K1PA", "10.0.0.1", L) == "" and EdinKod.wifi("yok", L) == "", "bozuk kod reddedilir")
	check.call(EdinKod.temiz(" ka-pu ", L) == "KAPU", "kod temizlenir: " + EdinKod.temiz(" ka-pu ", L))
	check.call(EdinKod.adresler([{"name": "rmnet0", "addresses": ["10.5.5.5"]}, {"name": "lo", "addresses": ["127.0.0.1"]}, {"name": "wlan0", "addresses": ["fe80::1", "192.168.1.4"]}]) == ["192.168.1.4", "10.5.5.5"], "Wi-Fi adresi önce gelir")
	# aynı tohum, farklı oyuncular: aynı katlar ve aynı kartlar
	var D = load("res://tests/test_descent.gd"); var a: Dictionary = D._save(R, 13); var b: Dictionary = D._save(R, 7, "mor"); b["unlockedZones"] = ["kiyi"]; b["belt"] = []; var ek := {"ortak": true, "bolgeler": ["kiyi", "bozkir", "derin"]}
	check.call(EdinDescent.common([1, 8, 15], [1.0, 8.0]) == [1, 8] and EdinDescent.common([1, 8], []) == [1], "ortak başlangıç katları")
	EdinDescent.begin(R, a, 1, 4242, 500.0, ek); EdinDescent.begin(R, b, 1, 4242, 200.0, ek.duplicate(true)); var same := true; var cards := true; var own := false
	for i in 15:
		var pa := EdinDescent.plan(R, a, int(EdinDescent.run_of(a)["kat"])); var pb := EdinDescent.plan(R, b, int(EdinDescent.run_of(b)["kat"])); var ids := func(p): return JSON.stringify(p["dalgalar"].map(func(w): return w.map(func(m): return m["typeId"] if m is Dictionary else m)))
		if pa["tur"] != pb["tur"] or pa["kural"] != pb["kural"] or ids.call(pa) != ids.call(pb): same = false
		EdinDescent.clear_floor(R, a, EdinRng.new(1), 500.0); EdinDescent.clear_floor(R, b, EdinRng.new(2), 200.0)
		while EdinDescent.run_of(a)["hal"] == "kapi":
			var sa: Array = EdinDescent.run_of(a)["secim"]; if JSON.stringify(sa) != JSON.stringify(EdinDescent.run_of(b)["secim"]): cards = false; break
			if sa.any(func(x): return x["bedel"] in ["guc", "levha"]): own = true
			EdinDescent.choose(R, a, i % sa.size(), func(): return 500.0); EdinDescent.choose(R, b, i % sa.size(), func(): return 200.0)
		if not cards: break
	check.call(same, "iki telefonda 15 kat aynı"); check.call(cards, "iki telefonda kartlar aynı"); check.call(not own, "birlikte inişte kişiye özel bedel çıkmaz")
	# saha: ortak canavarın canı, düşme, kalkma
	var s: Dictionary = D._save(R, 13); EdinDescent.begin(R, s, 1, 7, 500.0, ek.duplicate(true)); var mon := {"typeId": "basmu", "level": 13, "rare": false, "inis": true, "sinif": ""}
	var f := EdinField.new(R, s, "derin", EdinRng.new(3)); f.engage("t", mon); var solo: float = f.foes["t"]["e"]["maxHp"]
	f = EdinField.new(R, s, "derin", EdinRng.new(3)); f.ortak = true; f.engage("x", mon); f.engage("y", mon); var e: Dictionary = f.foes["x"]["e"]
	check.call(absf(e["maxHp"] / solo - float(B["can"])) < 0.02, "birlikte inişte can ×%.1f" % float(B["can"])); var h0: float = e["hp"]; f.ally_hit("x", 0.25); check.call(absf(e["hp"] - (h0 - 0.25 * e["maxHp"])) < 1.0, "arkadaşın hasarı pay olarak düşer")
	check.call(not f.ally_move("x", "quick") and not f.kardes_ready("x") and f.ally_move("x", "quick") and f.kardes_ready("x"), "iki hızlı vuruş Kardeş Zinciri'ni açar"); f.ally_move("x", "heavy"); check.call(not f.kardes_ready("x"), "arkadaşın ağırı kapatır")
	var got := false; var pts := false
	for i in 12: f.ally_move("x", "quick"); f.ally_move("x", "quick"); e["hp"] = e["maxHp"]; f.player["points"] = 0; var ev := f.player_attack("x", "heavy"); if ev.any(func(v): return v["type"] == "kardes"): got = true; pts = f.player["points"] > int(R["combat2"]["moves"]["heavy"]["points"]); break
	check.call(got and pts, "Ağır ile tamamlanır ve fazladan puan verir")
	f.player["hp"] = 1.0; for i in 60: f.enemy_strike("x", "heavy", true); if f.down: break
	check.call(f.down and f.results.is_empty() and EdinDescent.active(s), "canı biten düşer, iniş bitmez"); check.call(f.use_item("can_iksiri").is_empty() and not f.can_breathe(), "yerdeyken hamle yok")
	f.rise(0.35); check.call(not f.down and absf(f.player["hp"] / f.player["maxHp"] - 0.35) < 0.02, "arkadaşı kaldırınca canının payıyla kalkar"); f.ally_hit("y", 1.0); check.call(f.results.size() == 1 and f.results[0]["winner"] == "player", "arkadaşın öldürdüğünün ödülü bana da gelir")
	var mx: float = e["maxHp"]; f.alone(); check.call(not f.ortak and absf(e["maxHp"] - mx / float(B["can"])) < 1.0, "arkadaş ayrılınca canavar küçülür")
	f.ortak = true; f.player["hp"] = 1.0; for i in 60: f.enemy_strike("x", "heavy", true); if f.down: break
	f.fall(); check.call(not f.down and not EdinDescent.active(s) and f.results.size() == 2 and f.results[1]["winner"] != "player", "ikisi de düşünce iniş biter")
	print("  ✓ Kan Kardeşi: oda kodu, ortak katlar, düşme ve kaldırma, Kardeş Zinciri")

## Ekran: her hâl açılır, kod yazılır, aynı anda yalnız tek kişi kurucu olur
static func scene_test(tree: SceneTree, _R: Dictionary, check: Callable) -> void:
	var Z = load("res://tests/test_zones.gd"); var m: Node = await Z._open(tree, "kiyi", 5, "user://birlik_test_save.json"); var u = m.explore.birlik_ui; var ag = tree.root.get_node("Ag")
	var has := func(t: String) -> bool: return m.explore.menu.find_children("*", "Button", true, false).any(func(b): return b.text == t and not b.is_queued_for_deletion())
	u.open(); check.call(u.showing() and has.call("Oda kur") and has.call("Koda gir"), "Kan Kardeşi ekranı açılır"); check.call(ag.kur_wifi(u.card(), "192.168.1.9") == "" and u.showing(), "oda kurulur"); u.open(); check.call(has.call("Vazgeç") and not has.call("Oda kur"), "kod ekranı"); u.leave()
	u._mode = "kod"; for c in "KAPUR": u.key(c)
	check.call(has.call("Katıl"), "harf düğmeleri")
	check.call(u.typed == "KAPU", "kod dört harfle sınırlı"); u.join(); check.call(u._note != "" or ag.durum == "baglaniyor", "ulaşılamayan kod ekranda açıklanır: " + u._note); u.leave(); check.call(ag.durum == "" and m.descent == null, "vazgeçince bağlantı kapanır")
	m.explore.close_window(); await tree.process_frame; check.call(not u.showing() and m.field_ctl.birlik == null and not m.field_ctl.field.ortak, "tek kişilik oyun etkilenmez"); print("  ✓ Kan Kardeşi ekranı"); m.queue_free(); await tree.process_frame
