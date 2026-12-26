# Edin — Saha savaşı testleri: v2 ile eşitlik (aynı zar → aynı hasar, aynı ödül), ölüm, karşı saldırı,
# durum etkisi zamanlaması, botla denge sınırları.
extends RefCounted

static func _save(R: Dictionary, lv := 1) -> Dictionary:
	var s: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/new_game.json"))["ejder_ates"]
	s["flags"]["firstFightDone"] = true
	s["creature"]["level"] = lv
	s["creature"]["hp"] = EdinCombat.new(R).make_combatant({"kind": "creature", "id": "ejder_ates", "level": lv, "grade": s["creature"]["grade"]})["maxHp"]
	return s

static func run(R: Dictionary, check: Callable) -> int:
	var n := 0
	var cb := EdinCombat.new(R)
	var hp_mult: float = R["field"]["monster"]["hpMult"]
	var mon := {"typeId": "basmu", "level": 2, "isGuardian": false, "rare": false}
	# 1) hızlı / ağır vuruş: saha = v2 _do_move (aynı tohum, aynı kurulum)
	for move in ["quick", "heavy"]:
		for seed in range(1, 41):
			var fd := EdinField.new(R, _save(R, 2), "kiyi", EdinRng.new(seed))
			fd.engage("m", mon)
			var a := fd.player_attack("m", move)
			var rng := EdinRng.new(seed)
			var s2 := _save(R, 2)
			var p := cb.make_combatant({"kind": "creature", "id": "ejder_ates", "level": 2, "grade": s2["creature"]["grade"], "hp": s2["creature"]["hp"]})
			var e := cb.make_combatant({"kind": "monster", "id": "basmu", "level": 2, "mods": {"hp": hp_mult}})
			var b := cb.start_battle(p, e, {"rng": rng, "tutorial": false, "belt": {}})
			b["turn"] = 1
			var ev := []
			cb._do_move(b, p, move, ev)
			var ha: Array = a.filter(func(x): return x["type"] == "hit")
			var hb: Array = ev.filter(func(x): return x["type"] == "hit")
			check.call(ha.size() == hb.size() and ha[0]["dmg"] == hb[0]["dmg"] and ha[0]["result"] == hb[0]["result"],
				"saha %s vuruşu = v2 (tohum %d)" % [move, seed])
			check.call(fd.foes["m"]["e"]["hp"] == e["hp"] and fd.player["points"] == p["points"], "saha %s: can ve Kan Ateşi = v2 (tohum %d)" % [move, seed])
			n += 1
	# 2) zincir: Kor Pençe (Ağır → Hızlı) sahada tamamlanır, zincir penceresi geçince sıfırlanır
	var fz := EdinField.new(R, _save(R, 1), "kiyi", EdinRng.new(7))
	fz.engage("m", {"typeId": "basmu", "level": 1})
	fz.player_attack("m", "heavy"); fz.tick(0.4)
	var combo := fz.player_attack("m", "quick").filter(func(x): return x["type"] == "combo")
	check.call(combo.size() == 1 and combo[0]["name"] == "Kor Pençe", "sahada Kor Pençe zinciri tamamlanır")
	fz.player_attack("m", "heavy"); fz.tick(float(R["field"]["player"]["chainWindowSec"]) + 0.1)
	check.call(fz.player_attack("m", "quick").filter(func(x): return x["type"] == "combo").is_empty(), "zincir penceresi geçince zincir sıfırlanır")
	# 3) ödül: sahada öldürülen canavar v2 zaferiyle aynı öz/şekel/galibiyet verir
	for seed in range(1, 11):
		var s1 := _save(R, 2); var fd2 := EdinField.new(R, s1, "kiyi", EdinRng.new(seed))
		fd2.engage("m", mon); fd2.foes["m"]["e"]["hp"] = 1.0
		fd2.player_attack("m", "heavy")
		while fd2.results.is_empty():
			fd2.player_attack("m", "quick")
		var r1: Dictionary = fd2.results[0]
		var s3 := _save(R, 2); var fr := EdinFightResult.new(R)
		var b3 := fr.start(s3, mon, EdinRng.new(seed)); b3["over"] = true; b3["winner"] = "player"
		var r3 := fr.finish(s3, b3, "kiyi", EdinRng.new(seed))
		check.call(r1["winner"] == "player" and r1["oz"] == r3["oz"] and r1["sekel"] == r3["sekel"], "saha ödülü = v2 ödülü (öz %d, şekel %d)" % [r1["oz"], r1["sekel"]])
		check.call(s1["carriedOz"] == s3["carriedOz"] and s1["stats"]["wins"] == s3["stats"]["wins"] and s1["stats"]["fights"] == s3["stats"]["fights"], "saha kaydı = v2 kaydı (taşınan öz, galibiyet, savaş sayısı)")
		check.call(fd2.player == null and s1["creature"]["hp"] >= 1, "son canavar ölünce saha savaşı kapanır, can kayda yazılır")
	# 4) ölüm: v2 yenilgisiyle aynı (kapı, yenilgi sayısı, can dolar), sürü ikinci kez ölüm işlemez
	var sd := _save(R, 1); sd["carriedOz"] = 40; sd["runsCompleted"] = 5
	var fdd := EdinField.new(R, sd, "kiyi", EdinRng.new(3))
	fdd.engage("a", {"typeId": "basmu", "level": 3}); fdd.engage("b", {"typeId": "basmu", "level": 3})
	fdd.player["hp"] = 1.0
	var guard := 0
	while fdd.results.is_empty() and guard < 200:
		fdd.enemy_strike("a", "quick", true); guard += 1
	check.call(fdd.results.size() == 1 and fdd.results[0]["winner"] == "enemy", "sahada ölüm: tek yenilgi sonucu")
	check.call(sd["stats"]["losses"] == 1 and sd["location"] == "gate" and fdd.player == null, "sahada ölüm: kapıya dönüş, yenilgi 1")
	check.call(fdd.enemy_strike("b", "quick", true).is_empty(), "ölümden sonra canavar vuramaz")
	# 5) telgraftan kaçınma → karşı saldırı (v2 karşı saldırı çarpanı), kaçınılan vuruş hasar vermez
	var fc := EdinField.new(R, _save(R, 1), "kiyi", EdinRng.new(11))
	fc.engage("m", {"typeId": "basmu", "level": 1})
	var hp0: float = fc.player["hp"]
	fc.enemy_strike("m", "heavy", false)
	check.call(fc.player["hp"] == hp0, "kaçınılan telgraflı saldırı hasar vermez")
	fc.dodged_telegraph("m")
	var ce := fc.player_attack("m", "quick")
	check.call(ce.size() > 0 and ce[0]["type"] == "counter" and ce.filter(func(x): return x["type"] == "hit" and x["move"] == "counter").size() == 1, "kaçınmadan sonra vuruş karşı saldırı olur")
	fc.tick(float(R["field"]["player"]["counterWindowSec"]) + 0.1)
	fc.dodged_telegraph("m"); fc.tick(float(R["field"]["player"]["counterWindowSec"]) + 0.1)
	check.call(fc.player_attack("m", "quick").filter(func(x): return x["type"] == "counter").is_empty(), "karşı saldırı penceresi süre dolunca kapanır")
	# 6) durum etkisi: zehir v2 tur değerini secondsPerTurn saniyede bir uygular
	var fp := EdinField.new(R, _save(R, 1), "kiyi", EdinRng.new(5))
	fp.engage("m", {"typeId": "basmu", "level": 1})
	cb._add_status(fp.player, "zehir", 2, 4.0)
	var hp1: float = fp.player["hp"]
	var spt: float = R["field"]["secondsPerTurn"]
	fp.tick(spt * 0.9)
	check.call(fp.player["hp"] == hp1, "zehir tur dolmadan işlemez")
	fp.tick(spt * 0.2)
	check.call(fp.player["hp"] == hp1 - 4.0, "zehir bir turda bir kez işler (−4)")
	fp.tick(spt * 3)
	check.call(cb._status(fp.player, "zehir") == null, "zehir 2 tur sonra biter")
	# 7) nefes: ana hedefe v2 bitiricisi (puan sıfırlanır), yandakine sıçrama çarpanıyla
	var fb := EdinField.new(R, _save(R, 2), "kiyi", EdinRng.new(9))
	fb.engage("a", mon); fb.engage("b", mon)
	fb.player["points"] = int(R["combat2"]["maxPoints"])
	var bev := fb.player_breath("a", ["a", "b"])
	var hits: Array = bev.filter(func(x): return x["type"] == "hit" and x["move"] == "finisher")
	check.call(fb.player["points"] == 0 and hits.size() == 2 and hits[1]["dmg"] < hits[0]["dmg"], "nefes: puan harcanır, ana hedef + yandaki (daha az hasar)")
	# 8) bot dengesi (gerileme koruması): tek Başmu ≥ %95, 3'lü sürü %60–92 (200 savaş)
	var bot := EdinFieldBot.new(R, JSON.parse_string(FileAccess.get_file_as_string("res://data/new_game.json"))["ejder_ates"])
	var w1 := 0; var w3 := 0; var dmax := 0.0
	for i in 200:
		var r := bot.fight(2, "basmu", 2, 1, 0.75, 100 + i); if r["win"]: w1 += 1
		var r3b := bot.fight(2, "basmu", 2, 3, 0.75, 900 + i); if r3b["win"]: w3 += 1
		dmax = max(dmax, r3b["t"])
	check.call(w1 >= 190, "denge: tek Başmu zaferi %d/200 (≥ %%95)" % w1)
	check.call(w3 >= 120 and w3 <= 184, "denge: 3'lü sürü zaferi %d/200 (%%60–92)" % w3)
	check.call(dmax < 40.0, "denge: hiçbir savaş takılmaz (en uzun %.1f sn)" % dmax)
	# 9) patronda kaçınma sonucu belirler (yeşil takım, 3 iksir): hiç kaçınmayan en az yarısında yenilir, %60 kaçınan çoğunu kazanır
	for id in ["basmu_ana", "lahmu", "uridimmu_reisi", "anzu", "mushussu_kralice", "usumgallu"]:
		var lv := int(bot.boss(id)["level"]); var w0 := 0; var w6 := 0; var top := 0.0
		for i in 40:
			w0 += int(bot.fight_boss(lv, id, 0.0, 6000 + i, "yesil", 3)["win"]); w6 += int(bot.fight_boss(lv, id, 0.6, 7000 + i, "yesil", 3)["win"])
			for it in ["heavy", "finisher"]:   # dolu candan tek vuruşta ölünmez (kritik ve tam puanlı bitirici dahil)
				var fx := EdinField.new(R, bot.new_save(lv, "yesil"), "kiyi", EdinRng.new(8000 + i)); fx.engage("b", bot.boss(id)); fx.foes["b"]["e"]["points"] = int(R["combat2"]["enemy"]["finisherAt"]["guardian"])
				var full: float = fx.player["hp"]; for ev in fx.enemy_strike("b", it, true): if ev["type"] == "hit" and ev["by"] == "enemy": top = maxf(top, float(ev["dmg"]) / full)
		check.call(w0 <= (20 if bot.boss(id)["isGuardian"] else 26) and w6 >= 26 and w6 - w0 >= 12, "%s: kaçınma sonucu değiştirir (%%0: %d/40, %%60: %d/40)" % [id, w0, w6])
		check.call(top < 0.8, "%s: dolu candan tek vuruşta öldürmez (en sert %%%d)" % [id, roundi(top * 100)])
		print("    %s: kaçınma yok %d/40, %%60 %d/40, en sert vuruş canın %%%d'i" % [id, w0, w6, roundi(top * 100)])
	var fq := EdinField.new(R, bot.new_save(5), "kiyi", EdinRng.new(3)); fq.engage("b", bot.boss("lahmu")); var a0: float = fq.foes["b"]["e"]["stats"]["atk"]
	fq.enemy_strike("b", "heavy", true); check.call(fq.foes["b"]["e"]["stats"]["atk"] == a0, "uyarılı vuruştan sonra patronun saldırısı eski değerine döner")
	# merhamet: art arda yenilgide uyarılı vuruş hafifler, patron yenilince sıfırlanır; kayıt JSON'dan dönünce de sayılır
	var ms := bot.new_save(5); var mb := bot.boss("lahmu"); var fm := EdinField.new(R, ms, "kiyi", EdinRng.new(3)); var g0 := fm._warned_mult(mb, "heavy")
	for i in 2: fm._count_loss(mb, true)
	check.call(fm._warned_mult(mb, "heavy") == g0, "ilk iki yenilgide patron değişmez")
	fm._count_loss(mb, true); check.call(fm._warned_mult(mb, "heavy") < g0, "üçüncü yenilgiden sonra uyarılı vuruş hafifler")
	fm.save = JSON.parse_string(JSON.stringify(ms)); for i in 30: fm._count_loss(mb, true)
	check.call(fm._warned_mult(mb, "heavy") == 1.0, "hafifleme eski düzeyin altına inmez"); fm._count_loss(mb, false); check.call(fm._warned_mult(mb, "heavy") == g0, "patron yenilince sayaç sıfırlanır")
	# 10) zincir ipucu: tamamlayacak hamle tam, ara hamle yarım parlar; pencere kapanınca söner
	var fh := EdinField.new(R, _save(R, 10), "kiyi", EdinRng.new(4)); check.call(fh.chain_hint().is_empty(), "savaş dışında zincir ipucu yok")
	fh.engage("m", {"typeId": "basmu", "level": 4, "isGuardian": false, "rare": false}); fh.foes["m"]["e"]["hp"] = 9999.0; fh.player_attack("m", "heavy")
	check.call(float(fh.chain_hint().get("quick", 0.0)) == 1.0, "ağırdan sonra hızlı parlar (Kor Pençe)")
	fh.player["history"] = ["quick", "quick"]; check.call(float(fh.chain_hint().get("heavy", 0.0)) == 1.0, "iki hızlıdan sonra ağır parlar (Alev Sağanağı)")
	fh.player["history"] = ["quick"]; check.call(fh.chain_hint().values().all(func(v): return v < 1.0) and not fh.chain_hint().is_empty(), "zincir ortasında yarım parlar")
	fh.time += float(R["field"]["player"]["chainWindowSec"]) + 0.1; check.call(fh.chain_hint().is_empty(), "zincir penceresi kapanınca ipucu söner")
	print("  ✓ saha savaşı: v2 eşitliği (%d vuruş), ödül, ölüm, karşı saldırı, zehir, nefes; bot: tek %d/200, sürü %d/200" % [n, w1, w3])
	return n
