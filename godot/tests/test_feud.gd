# Edin — Kan Davası ve Kâtibin Listesi testleri: saf kurallar (run) ve sahne (scene_test).
extends RefCounted

static func _save(R: Dictionary, lv: int, q := "mor") -> Dictionary:
	var s := EdinFieldBot.new(R, JSON.parse_string(FileAccess.get_file_as_string("res://data/new_game.json"))["ejder_ates"]).new_save(lv, q)
	s["flags"]["firstFightDone"] = true; s["unlockedZones"] = ["kiyi", "bozkir", "derin"]; s["runsCompleted"] = 9; EdinCamp.ensure(s); EdinDescent.ensure(s); return s

static func run(R: Dictionary, check: Callable) -> void:
	var K: Dictionary = R["kan"]; var fr := EdinFightResult.new(R); var mon := {"typeId": "mushussu", "level": 12, "isGuardian": false, "rare": false}
	check.call(K["unvanlar"].size() == K["enCokKademe"] and K["nitelik"].size() == K["enCokKademe"] and K["seviyeUstu"].size() == K["enCokKademe"], "kademe dizileri eşit boyda")
	# savaşta yenilgi: canavar ad alır, tam kaybedilen özü taşır
	var s := _save(R, 12); s["carriedOz"] = 1000.0; var res := _lose(R, s, "derin", mon); var f = EdinFeud.of(s, "derin")
	check.call(res["kan"]["tur"] == "dogdu" and f["typeId"] == "mushussu" and f["kademe"] == 1 and res["lost"] > 0 and f["oz"] == res["lost"] and f["oz"] == 400.0, "yenen canavar kan davalı olur, özü taşır")
	s["carriedOz"] = 500.0; res = _lose(R, s, "derin", {"typeId": "girtablullu_yabani", "level": 11, "isGuardian": false, "rare": false}); check.call(res["kan"]["tur"] == "topladi" and f["oz"] == 600.0 and f["kademe"] == 1 and s["kan"]["canli"].size() == 1, "bölgede tek dava; başka yenilginin özü de onda")
	var m := EdinFeud.monster(R, s, "derin"); check.call(EdinField.tier(m) == "kan" and m["level"] == 12 and m["name"].ends_with(K["unvanlar"][0]), "savaş kaydı")
	for i in 5: s["carriedOz"] = 0.0; _lose(R, s, "derin", EdinFeud.monster(R, s, "derin"))
	f = EdinFeud.of(s, "derin"); check.call(f["kademe"] == K["enCokKademe"] and f["level"] <= 13 and f["oz"] == 600.0, "en çok %d kademe" % K["enCokKademe"])
	# intikam: öz bir kez geri gelir, eşya kesin
	var o0: float = s["carriedOz"]; res = _win(R, s, "derin", EdinFeud.monster(R, s, "derin")); var w: Dictionary = res["kan"]
	check.call(w["geri"] == 600.0 and w["oz"] > 0 and absf(s["carriedOz"] - o0 - res["oz"] - 600.0 - w["oz"]) < 0.01 and EdinFeud.of(s, "derin") == null and s["kan"]["alinan"] == 1, "intikam: öz ve ödül"); check.call(res["gear"] != null and res["gear"]["quality"] in ["altin", "kizil"], "4. kademe Efsanevi düşürür")
	check.call(EdinFeud.on_win(R, s, "derin", m) == null and s["kan"]["alinan"] == 1, "ikinci kez ödül yok")
	# dava doğurmayanlar
	var low := _save(R, 2, "gri"); check.call(_lose(R, low, "kiyi", {"typeId": "basmu", "level": 2, "isGuardian": false, "rare": false})["kan"] == null, "3. seviyeden önce dava yok"); var bot := EdinFieldBot.new(R, {}); check.call(_lose(R, s, "derin", bot.boss("usumgallu"))["kan"] == null and _lose(R, s, "derin", bot.boss("mushussu_kralice"))["kan"] == null, "patron dava doğurmaz")
	# liste: belirlenimci, üç ayrı av, gün değişince yenilenir
	var a := _save(R, 2); check.call(not EdinScribe.refresh(R, a, 20000) and a["liste"]["avlar"].is_empty(), "liste 3. seviyede açılır"); a = _save(R, 13); a["unlockedZones"] = ["kiyi", "bozkir"]
	check.call(EdinScribe.refresh(R, a, 20000) and a["liste"]["avlar"].size() == 3 and a["liste"]["haftalik"] == null and not EdinScribe.refresh(R, a, 20000), "günde bir kez üç av; patronsuz haftalık yok"); var seen := {}
	a["guardians"]["lahmu"] = {"defeated": true, "respawnLeft": 100}
	for d in range(20001, 20043):
		check.call(EdinScribe.refresh(R, a, d), "yeni gün %d" % d); var t := []
		for x in a["liste"]["avlar"]: t.append(x["tur"]); seen[x["tur"]] = true; check.call(x["sayi"] > 0 and x["n"] == 0 and not "{" in EdinScribe.text(R, x) and (x["tur"] != "av" or x["yer"] in a["unlockedZones"]), "av: " + EdinScribe.text(R, x))
		check.call(t[0] != t[1] and t[1] != t[2] and a["liste"]["hafta"] == EdinScribe.week_of(d), "avlar farklı")
	check.call(seen.size() == R["liste"]["turler"].size(), "bütün av türleri çıkar: %s" % [seen.keys()]); check.call(EdinScribe.week_of(4) == 1 and EdinScribe.week_of(3) == 0, "hafta pazartesi başlar")
	# ilerleme ve ödül
	var l: Dictionary = a["liste"]; l["avlar"] = [{"tur": "av", "hedef": "basmu", "yer": "kiyi", "sayi": 2, "n": 0}, {"tur": "zincir", "hedef": "", "yer": "", "sayi": 1, "n": 0}, {"tur": "topla", "hedef": "", "yer": "", "sayi": 1, "n": 0}]; var oz: float = a["carriedOz"]; var r := EdinScribe.reward(R, a)
	check.call(EdinScribe.note(R, a, "av", "uridimmu").is_empty() and l["avlar"][0]["n"] == 0, "başka canavar sayılmaz"); EdinScribe.note(R, a, "av", "basmu"); var x1 := EdinScribe.note(R, a, "av", "basmu"); check.call(x1.size() == 1 and a["carriedOz"] == oz + r["oz"] and EdinScribe.note(R, a, "av", "basmu").is_empty() and a["carriedOz"] == oz + r["oz"], "ödül bir kez")
	EdinScribe.note(R, a, "zincir"); check.call(EdinScribe.note(R, a, "topla")[0]["sandik"] and l["sandik"] == 1, "üçü bitince sandık"); EdinScribe.refresh(R, a, 20100); check.call(l["sandik"] == 1 and EdinScribe.done_count(a) == 0, "açılmamış sandık ertesi gün durur")
	var n0: int = a["gear"]["items"].size(); var br := int(a["gear"]["materials"].get("bronz", 0)); var ch := EdinScribe.open_chest(R, a, EdinRng.new(4)); check.call(ch["item"]["quality"] in ["mor", "altin"] and a["gear"]["items"].size() == n0 + 1 and a["gear"]["materials"]["bronz"] == br + int(R["liste"]["sandik"]["bronz"]) and EdinScribe.open_chest(R, a, EdinRng.new(4)).has("why"), "sandık bir kez açılır")
	# haftalık patron
	var h = l["haftalik"]; check.call(h["id"] == "lahmu" and EdinScribe.weekly_for(a, "lahmu") != null and EdinScribe.weekly_for(a, "anzu") == null, "haftalık: yenilmiş patron")
	for k in R["liste"]["haftalik"]["kurallar"]:
		h["kural"] = k; var b := EdinScribe.apply_weekly(R, a, bot.boss("basmu_ana"), h); check.call(b["mods"]["hp"] >= R["field"]["minibosses"]["basmu_ana"]["mods"]["hp"] and R["field"]["minibosses"]["basmu_ana"]["mods"]["hp"] == 2.2, "haftalık çarpan kuralları değiştirmez " + k)
	h["kural"] = "ofke"; var fd := EdinField.new(R, a, "kiyi", EdinRng.new(2)); fd.engage("b", EdinScribe.apply_weekly(R, a, bot.boss("lahmu"), h)); check.call(fd.raged("b"), "Öfkeli patron baştan öfkeli"); fd.foes.clear(); fd.player = null
	oz = a["carriedOz"]; res = _win(R, a, "kiyi", EdinScribe.apply_weekly(R, a, bot.boss("lahmu"), h)); check.call(res["hafta"]["oz"] == r["oz"] * int(R["liste"]["haftalik"]["ozKat"]) and h["bitti"] and res["gear"]["quality"] in ["altin", "kizil"] and EdinScribe.weekly_for(a, "lahmu") == null, "haftalık ödül")
	check.call(_win(R, a, "kiyi", bot.boss("lahmu"))["hafta"] == null, "haftalık ödül bir kez"); EdinScribe.refresh(R, a, 20107); check.call(not a["liste"]["haftalik"]["bitti"], "ertesi hafta yenilenir")
	# zorluk: kademe büyüdükçe zorlaşır, 1. kademe yenilebilir (tools/kan_sim.gd'nin küçük örneği)
	var wins := []; bot = EdinFieldBot.new(R, JSON.parse_string(FileAccess.get_file_as_string("res://data/new_game.json"))["ejder_ates"])
	for k in [1, 4]:
		var w2 := 0
		for i in 12: var z := _save(R, 7, "mavi"); EdinFeud.ensure(z)["canli"]["bozkir"] = {"typeId": "ugallu_yabani", "ad": "x", "kademe": k, "level": 7, "oz": 0.0, "yer": 0}; w2 += int(bot.fight_list(z, [EdinFeud.monster(R, z, "bozkir")], 0.3, 50 + i, "bozkir")["win"])
		wins.append(w2)
	check.call(wins[0] >= 10 and wins[1] < wins[0], "kan davalı zorluğu: 1. kademe %d/12, 4. kademe %d/12" % wins)
	print("  ✓ Kan Davası ve Kâtibin Listesi: dava, intikam, günlük liste, sandık, haftalık patron")

static func _lose(R: Dictionary, s: Dictionary, zone: String, m: Dictionary) -> Dictionary:
	var f := EdinField.new(R, s, zone, EdinRng.new(5)); f.engage("a", m); f.player["hp"] = 0.0; f._check_player("a", []); return f.results[0]
static func _win(R: Dictionary, s: Dictionary, zone: String, m: Dictionary) -> Dictionary:
	var f := EdinField.new(R, s, zone, EdinRng.new(5)); f.engage("a", m); f.foes["a"]["e"]["hp"] = 0.0; f._after("a", []); return f.results[0]

# ---------------------------------------------------------------- sahne
static func scene_test(tree: SceneTree, R: Dictionary, check: Callable) -> void:
	var D = load("res://tests/test_descent.gd"); var path := "user://kan_test.json"; var s := _save(R, 13, "altin"); s["location"] = {"zoneId": "derin", "x": 30.0, "z": 30.0}; s["carriedOz"] = 1000.0
	s["guardians"]["usumgallu"] = {"defeated": true, "respawnLeft": 0.0}; SaveStore.save(s, path); var m = await D._open(tree, path); var ctl = m.field_ctl
	check.call(m.save["liste"]["avlar"].size() == 3 and m.save["liste"]["haftalik"]["id"] == "usumgallu", "liste sahnede kurulur"); var boss = m.enemies.filter(func(e): return e.guardian)[0]
	check.call(boss.alive and boss.haftalik != null, "haftanın patronu yerinde"); check.call(m.feud_enemy() == null, "başta dava yok")
	# sıradan canavara yenil
	var e = m.enemies.filter(func(x): return not x.boss)[0]; m.player.global_position = e.global_position + Vector3(2, 0, 0); ctl.engage(e); ctl.field.player["hp"] = 0.0; ctl.field._check_player(e.key, []); ctl._flush_results(); for i in 4: await tree.process_frame
	var k = m.feud_enemy(); check.call(k != null and k.type_id == e.type_id and not e.alive and int(m.save["kan"]["canli"]["derin"]["oz"]) == 400, "yenen canavar kan davalı olarak bölgede"); if k == null: await D._close(tree, m); return
	check.call(k.home.distance_to(m.gate_pos) > 30.0 and m.world.resolve(k.home, 0.6).distance_to(k.home) < 0.7, "kan davalının yeri açık ve kapıdan uzak"); var h0: Vector3 = k.home
	m.feud_wander(k); check.call(k.home != h0 or m.player.global_position.distance_to(h0) < 65.0, "gözden uzakken yer değiştirir")
	m.explore.gate_ui.open_gate(); m.explore.gate_ui.open_list(); await tree.process_frame; m.save["liste"]["sandik"] = 1; m.explore.gate_ui._open_list_chest(); check.call(m.save["liste"]["sandik"] == 0, "sandık listede açılır"); m.explore.close_window()
	# yenince
	m.player.global_position = k.global_position + Vector3(2, 0, 0); ctl.engage(k); check.call(ctl.field.foes[k.key]["b"]["monster"].get("kan", false) and ctl.field.engaged_keys().size() == 1, "yalnız dövüşür"); var c0: float = m.save["carriedOz"]
	ctl.field.foes[k.key]["e"]["hp"] = 1.0; ctl.field.time = 99.0; while ctl.engaged(k): ctl.on_events(ctl.field.player_attack(k.key, "quick")); ctl.field.time += 1.0
	ctl._flush_results(); for i in 3: await tree.process_frame
	check.call(m.feud_enemy() == null and m.save["carriedOz"] > c0 + 400 and EdinFeud.of(m.save, "derin") == null, "intikam sahnede: öz geri geldi")
	# haftalık patronun kuralları sahnede
	m.save["liste"]["haftalik"]["kural"] = "suru"; m.player.global_position = boss.global_position + Vector3(3, 0, 0); ctl.engage(boss); var n: int = m.enemies.size(); ctl.on_rage(boss); check.call(m.enemies.size() == n + 3 and ctl.field.engaged_keys().size() == 4, "sürü başı üç canavar çağırır")
	ctl.disengage(boss); boss.state = "return"; for x in m.enemies: x.field_update(0.02, ctl, ctl.now()); 
	check.call(m.enemies.filter(func(x): return x.cagrili != null and x.alive).is_empty() and not ctl.in_fight(), "patron bırakınca çağrılanlar dağılır")
	m.save["liste"]["haftalik"]["kural"] = "yanki"; boss.state = "idle"; ctl.engage(boss); var p: Dictionary = {}; for q in R["field"]["patterns"]["usumgallu"]: if q["sekil"] in ["koni", "cizgi"] and not q.has("cag"): p = q
	boss.pending = {"intent": "heavy", "tele": true, "dir": Vector3(1, 0, 0), "start": ctl.now(), "origin": boss.global_position, "at": ctl.now(), "p": p, "pts": [boss.global_position]}; ctl.iframe_until = 1e9; boss._resolve(ctl, ctl.now()); check.call(boss.state == "windup" and boss.pending["tele"], "yankılı saldırı bir kez daha"); boss._resolve(ctl, ctl.now()); check.call(boss.state == "recover", "yankı bir kez")
	m.persist(); print("SAVE_OUT=", ProjectSettings.globalize_path(path)); await D._close(tree, m); print("  ✓ Kan Davası ve haftanın patronu sahnede")
