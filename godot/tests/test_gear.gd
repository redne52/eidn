# Edin — Ekipman testleri (Adım 4): düşme oranları, seviye farkı, kuşanma ve dövüşçüye etkisi, setler ve karışım
# cezası, güçlendirme sınırı ve bedeli, parçalama, dayanıklılık ve tamir, kayıt uyumu (ekipmansız kayıt değişmez).
extends RefCounted

static func _save(R: Dictionary, lv := 3) -> Dictionary:
	var s: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/new_game.json"))["ejder_ates"]
	s["flags"]["firstFightDone"] = true
	s["creature"]["level"] = lv
	s["sekel"] = 5000
	EdinGear.ensure(s)
	s["creature"]["hp"] = EdinFightResult.new(R).max_hp(s)
	return s

static func run(R: Dictionary, check: Callable) -> void:
	var GR: Dictionary = R["gear"]
	var rng := EdinRng.new(42)
	# 1) düşme: sıradan canavarda %25 eşya, kalite dağılımı tabloya uygun (20000 atış)
	var s := _save(R, 2)
	var n := 20000; var drops := 0; var qc := {}
	for i in n:
		var it = EdinGear.roll_drop(R, s, {"typeId": "basmu", "level": 2, "isGuardian": false}, rng)
		if it != null:
			drops += 1; qc[it["quality"]] = qc.get(it["quality"], 0) + 1
	var rate := float(drops) / n
	check.call(absf(rate - float(GR["dropChance"])) < 0.015, "eşya düşme şansı ≈ %%%d (%.3f)" % [int(GR["dropChance"] * 100), rate])
	for q in ["gri", "yesil", "mavi"]:
		var exp := float(GR["qualities"][q]["normal"])
		var got: float = float(qc.get(q, 0)) / max(1, drops)
		check.call(absf(got - exp) < 0.03, "kalite %s ≈ %.1f%% (gelen %.1f%%)" % [q, exp * 100, got * 100])
	check.call(qc.get("kizil", 0) == 0, "sıradan canavardan Mistik düşmez")
	# bekçi: her zaman düşer, Gri yok
	var gq := {}
	for i in 4000:
		var it2 = EdinGear.roll_drop(R, s, {"typeId": "lahmu", "level": 4, "isGuardian": true}, rng)
		check.call(it2 != null, "bekçi her zaman eşya düşürür") if i == 0 else null
		if it2 != null: gq[it2["quality"]] = gq.get(it2["quality"], 0) + 1
	check.call(gq.get("gri", 0) == 0 and gq.get("mavi", 0) > gq.get("yesil", 0), "bekçi: Gri yok, en çok Nadir (Mavi)")
	# 2) seviye farkı: 5+ seviye düşük canavar düşürmez
	var s9 := _save(R, 7)
	var any := false
	for i in 400: if EdinGear.roll_drop(R, s9, {"typeId": "basmu", "level": 2, "isGuardian": false}, rng) != null: any = true
	check.call(not any, "ejderhadan 5 seviye düşük canavar eşya düşürmez")
	# 3) eşya üretimi: değer = kesir × referans × kalite çarpanı
	var it3 := EdinGear.make_item(R, s, "basmu_zehir_pence", 3, "mavi", rng)
	var ref_atk := EdinGear.ref_stat(R, "atk", 3)
	check.call(is_equal_approx(float(it3["main"]["atk"]), round(0.14 * ref_atk * 1.25 * 10) / 10.0) and it3["affixes"].size() == 2, "Nadir pençe: ana değer ve 2 ek özellik")
	check.call(EdinGear.tier_label(R, 3) == "III" and EdinGear.tier_label(R, 2) == "I" and EdinGear.tier_label(R, 13) == "VIII", "kademe etiketleri (III sv3, VIII sv13)")
	# 4) kuşanma → dövüşçü (fight_result.start ve saha aynı bonusları alır)
	var fr := EdinFightResult.new(R)
	var cb := EdinCombat.new(R)
	var naked := cb.make_combatant({"kind": "creature", "id": "ejder_ates", "level": 3, "grade": s["creature"]["grade"]})
	var se := _save(R, 3)
	for b in ["basmu_boynuz_migfer", "basmu_pul_gogus", "basmu_zehir_pence", "basmu_deri_bacak", "kulullu_yuzgec_kanat", "kulullu_pul_boyun", "kulullu_kilcik_kuyruk", "kulullu_inci_tilsim"]:
		var it4 := EdinGear.make_item(R, se, b, 3, "gri", rng)
		EdinGear.add_item(R, se, it4)
		check.call(EdinGear.equip(R, se, it4["uid"]) == "", "kuşanıldı: " + it4["name"]) if b == "basmu_zehir_pence" else EdinGear.equip(R, se, it4["uid"])
	se["creature"]["hp"] = fr.max_hp(se)
	var b5 := fr.start(se, {"typeId": "basmu", "level": 3, "isGuardian": false}, EdinRng.new(1))
	var pa: Dictionary = b5["player"]["stats"]
	var gain_atk: float = pa["atk"] / naked["stats"]["atk"] - 1.0
	var gain_hp: float = b5["player"]["maxHp"] / naked["maxHp"] - 1.0
	check.call(gain_atk > 0.17 and gain_atk < 0.23 and gain_hp > 0.20 and gain_hp < 0.28, "tam Gri takım: saldırı +%.0f%%, can +%.0f%% (hedef ≈ %%20)" % [gain_atk * 100, gain_hp * 100])
	var fd := EdinField.new(R, se, "kiyi", EdinRng.new(1))
	fd.engage("m", {"typeId": "basmu", "level": 3})
	check.call(fd.player["stats"]["atk"] == pa["atk"] and fd.player["maxHp"] == b5["player"]["maxHp"], "saha savaşı da aynı ekipman bonuslarını alır")
	# seviye kuralı
	var hi := EdinGear.make_item(R, se, "basmu_pul_gogus", 5, "gri", rng); EdinGear.add_item(R, se, hi)
	check.call(EdinGear.equip(R, se, hi["uid"]) != "", "ejderhadan yüksek seviyeli eşya kuşanılamaz")
	# 5) setler: 2/4/6 eşiği, karışım cezası, Akrep kritik hasarı (kural verisi değişmez)
	var ss := _save(R, 3)
	var akrep_bases := ["basmu_boynuz_migfer", "basmu_pul_gogus", "basmu_zehir_pence", "basmu_deri_bacak"]
	for b in akrep_bases:
		var it6 := EdinGear.make_item(R, ss, b, 3, "mavi", rng, "akrep"); EdinGear.add_item(R, ss, it6); EdinGear.equip(R, ss, it6["uid"])
	var st6 := EdinGear.set_state(R, ss)
	check.call(st6["akrep"]["count"] == 4 and st6["akrep"]["tier"] == 4 and st6["akrep"]["mult"] == 1.0, "Akrep 4 parça: 4'lü bonus tam")
	var cm_before: float = R["creatures"]["ejder_ates"]["passive"]["effect"]["critMult"]
	var pl := cb.make_combatant({"kind": "creature", "id": "ejder_ates", "level": 3, "grade": "C"})
	EdinGear.apply(R, pl, ss)
	check.call(is_equal_approx(pl["skills"]["passive"]["effect"]["critMult"], cm_before + 0.1) and R["creatures"]["ejder_ates"]["passive"]["effect"]["critMult"] == cm_before, "Akrep 4'lü: kritik hasarı +0.1, kural verisi değişmedi")
	var k1 := EdinGear.make_item(R, ss, "kulullu_yuzgec_kanat", 3, "mavi", rng, "kartal"); EdinGear.add_item(R, ss, k1); EdinGear.equip(R, ss, k1["uid"])
	check.call(EdinGear.set_state(R, ss)["akrep"]["mult"] == float(R["gear"]["setMixPenalty"]), "farklı set karışınca bonus zayıflar")
	# 6) güçlendirme: sınır ejderhanın seviyesi, bedel düşer, başarısızlıkta eşya kalır
	var sg := _save(R, 2)
	sg["gear"]["materials"] = {"bronz": 50, "lacivert": 10}
	var ie := EdinGear.make_item(R, sg, "basmu_zehir_pence", 2, "gri", rng); EdinGear.add_item(R, sg, ie)
	var tries := 0
	while int(ie["plus"]) < 2 and tries < 40:
		EdinGear.enhance(R, sg, ie["uid"], rng); tries += 1
	check.call(int(ie["plus"]) == 2, "güçlendirme +2'ye ulaştı")
	var r7 := EdinGear.enhance(R, sg, ie["uid"], rng)
	check.call(not r7["ok"] and int(ie["plus"]) == 2, "seviye 2 ejderha: en fazla +2")
	var plus_stats := EdinGear.item_stats(R, ie)
	check.call(is_equal_approx(plus_stats["atk"], float(ie["main"]["atk"]) * (1.0 + 2 * float(R["gear"]["enhance"]["perPlus"]))), "+2: ana değer %%%d artar" % int(2 * 100 * float(R["gear"]["enhance"]["perPlus"])))
	var sx := _save(R, 3); sx["sekel"] = 0
	var ix := EdinGear.make_item(R, sx, "basmu_zehir_pence", 2, "gri", rng); EdinGear.add_item(R, sx, ix)
	check.call(not EdinGear.enhance(R, sx, ix["uid"], rng)["ok"], "şekel yoksa güçlendirme yapılmaz")
	# 7) parçalama: malzeme gelir, kuşanılı eşya parçalanmaz
	var sd := _save(R, 3)
	var im := EdinGear.make_item(R, sd, "basmu_pul_gogus", 3, "mor", rng); EdinGear.add_item(R, sd, im)
	var dr := EdinGear.dismantle(R, sd, im["uid"])
	check.call(dr["ok"] and sd["gear"]["materials"]["bronz"] == 4 and sd["gear"]["materials"]["lacivert"] == 2 and EdinGear.find(sd, im["uid"]) == null, "Destansı parçalandı: 4 bronz + 2 lacivert")
	var iq := EdinGear.make_item(R, sd, "basmu_pul_gogus", 3, "gri", rng); EdinGear.add_item(R, sd, iq); EdinGear.equip(R, sd, iq["uid"])
	check.call(not EdinGear.dismantle(R, sd, iq["uid"])["ok"], "kuşanılı eşya parçalanmaz")
	# 8) dayanıklılık: ölümde azalır, 0'da özellik vermez, tamirle döner (fight_result yenilgisi üzerinden)
	var sdur := _save(R, 3)
	var idur := EdinGear.make_item(R, sdur, "basmu_pul_gogus", 3, "gri", rng); EdinGear.add_item(R, sdur, idur); EdinGear.equip(R, sdur, idur["uid"])
	var bl := fr.start(sdur, {"typeId": "basmu", "level": 3, "isGuardian": false}, EdinRng.new(2))
	bl["over"] = true; bl["winner"] = "enemy"; bl["player"]["hp"] = 0
	fr.finish(sdur, bl, "kiyi", EdinRng.new(2))
	check.call(int(idur["dur"]) == int(idur["durMax"]) - int(R["gear"]["durability"]["lossOnDeath"]), "ölümde kuşanılı eşya %d dayanıklılık kaybeder" % int(R["gear"]["durability"]["lossOnDeath"]))
	idur["dur"] = 0
	check.call(EdinGear.item_stats(R, idur).is_empty() and EdinGear.totals(R, sdur)["stats"]["hp"] == 0.0, "kırık eşya özellik vermez")
	var rp := EdinGear.repair(R, sdur, idur["uid"])
	check.call(rp["ok"] and int(idur["dur"]) == int(idur["durMax"]) and rp["cost"] > 0, "tamir: dayanıklılık dolar, şekel gider (%d)" % rp["cost"])
	# 9) çanta sınırı ve kayıt uyumu
	var sb := _save(R, 3)
	for i in int(R["gear"]["bagSlots"]): EdinGear.add_item(R, sb, EdinGear.make_item(R, sb, "basmu_pul_gogus", 3, "gri", rng))
	check.call(EdinGear.bag_full(R, sb) and not EdinGear.add_item(R, sb, EdinGear.make_item(R, sb, "basmu_pul_gogus", 3, "gri", rng)), "çanta %d eşyada dolar" % int(R["gear"]["bagSlots"]))
	var old: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/new_game.json"))["ejder_ates"]
	var before := fr.max_hp(old)
	EdinGear.ensure(old); EdinGear.ensure(old)
	check.call(old["gear"]["items"].is_empty() and fr.max_hp(old) == before, "eski kayda ekipman alanı eklenir (iki kez zararsız, can değişmez)")
	powers(R, check)
	print("  ✓ ekipman: düşme %%%.1f, kalite tablosu, seviye kuralı, kuşanma, setler, güçlendirme, parçalama, dayanıklılık" % (rate * 100))

## Takılı tek güçle saha (Sv8 ejderha, iki canavar); canavarın canı uzun dövüşe yeter
static func _pf(R: Dictionary, ids: Array, seed := 5) -> EdinField:
	var bot := EdinFieldBot.new(R, JSON.parse_string(FileAccess.get_file_as_string("res://data/new_game.json"))["ejder_ates"])
	var fd := EdinField.new(R, bot.new_save(8, "kizil:" + "+".join(ids)), "kiyi", EdinRng.new(seed))
	for k in ["a", "b"]: fd.engage(k, {"typeId": "basmu", "level": 8, "isGuardian": false, "rare": false}); fd.foes[k]["e"]["maxHp"] = 5000.0; fd.foes[k]["e"]["hp"] = 5000.0
	return fd

static func _ev(evs: Array, id: String) -> Array: return evs.filter(func(x): return x["type"] == "power" and x["id"] == id)

static func powers(R: Dictionary, check: Callable) -> void:
	var GR: Dictionary = R["gear"]; var P: Dictionary = GR["powers"]; var ids: Array = P.keys().filter(func(k): return P[k] is Dictionary)
	check.call(ids.size() == 12 and GR["qualities"]["kizil"]["name"] == "Mistik", "12 güç var, en üst kalitenin adı Mistik")
	for id in ids: check.call(not "{" in EdinPowers.text(R, id) and P[id].has("name") and (P[id].has("boss") or P[id].has("slots")), "güç açıklaması tam: %s" % EdinPowers.text(R, id))
	for sl in GR["slots"]: check.call(EdinGear._pool_power(R, sl, 0) != "", "her yuvanın ortak gücü var: " + sl)
	for b in ["basmu_ana", "lahmu", "uridimmu_reisi", "anzu", "mushussu_kralice", "usumgallu"]: check.call(ids.filter(func(k): return P[k].get("boss", "") == b).size() == 1, "her patronun tek Mistik eşyası var: " + b)
	# eşyanın canı savaşa girer
	var bot := EdinFieldBot.new(R, JSON.parse_string(FileAccess.get_file_as_string("res://data/new_game.json"))["ejder_ates"]); var sv := bot.new_save(8, "mor"); var fh := EdinField.new(R, sv, "kiyi", EdinRng.new(1)); fh.engage("a", {"typeId": "basmu", "level": 8, "isGuardian": false})
	check.call(fh.player["hp"] == sv["creature"]["hp"] and fh.player["hp"] == fh.player["maxHp"], "eşyanın verdiği can savaşın başında dolu")
	# en çok iki güç
	var s := _save(R, 8); var rng := EdinRng.new(9); var its := []
	for b in ["anzu_kanat", "anzu_pence", "anzu_gogus"]: var it := EdinGear.make_item(R, s, b, 8, "altin", rng); check.call(EdinGear.has_power(it), "Efsanevi eşya güç taşır"); EdinGear.add_item(R, s, it); its.append(it)
	check.call(EdinGear.equip(R, s, its[0]["uid"]) == "" and EdinGear.equip(R, s, its[1]["uid"]) == "" and EdinGear.equip(R, s, its[2]["uid"]) != "" and EdinGear.active_powers(R, s).size() == 2, "üçüncü güçlü eşya takılmaz")
	check.call(not EdinGear.is_upgrade(R, s, its[2]), "sınır doluyken üçüncüsü önerilmez")
	var plain := EdinGear.make_item(R, s, "anzu_kanat", 8, "mor", rng); plain["main"] = {"hp": 9999.0}; EdinGear.add_item(R, s, plain); check.call(EdinGear.equip_best(R, s) == 0, "en iyileri kuşan: gücün yerine düz eşya takmaz")
	its[0]["dur"] = 0; check.call(EdinGear.active_powers(R, s).size() == 1, "kırık eşyanın gücü çalışmaz")
	# eski kayıt: güçsüz Efsanevi güç kazanır, tekrarı değiştirmez
	its[2].erase("guc"); EdinGear.upgrade_saved(R, s); var g1: String = its[2]["guc"]; EdinGear.upgrade_saved(R, s); check.call(g1 != "" and its[2]["guc"] == g1 and EdinGear.find(s, plain["uid"]).get("guc", "") == "", "eski Efsanevi eşya güç kazanır, diğerleri değişmez")
	# seviye yükseltme: değerler o seviyede üretilmiş eşyayla aynı, bedeli alınır, ejderhanın seviyesini aşmaz
	var r0 := EdinGear.make_item(R, s, "lahmu_kapi_pence", 5, "kizil", rng, "", "lahmu_kapi"); EdinGear.add_item(R, s, r0); s["gear"]["materials"]["bronz"] = 7
	check.call(r0["name"] == P["lahmu_kapi"]["name"] and EdinGear.raise(R, s, r0["uid"])["ok"] and EdinGear.raise(R, s, r0["uid"])["ok"] and not EdinGear.raise(R, s, r0["uid"])["ok"] and int(s["gear"]["materials"]["bronz"]) == 7 - 2 * int(GR["raise"]["bronz"]), "seviye yükseltme bronz harcar, bronz bitince durur")
	check.call(int(r0["level"]) == 7 and r0["main"] == EdinGear.make_item(R, s, "lahmu_kapi_pence", 7, "kizil", rng, "", "lahmu_kapi")["main"], "yükseltilen eşya o seviyenin eşyasıyla aynı güçte")
	s["gear"]["materials"]["bronz"] = 99; while EdinGear.raise(R, s, r0["uid"])["ok"]: pass
	check.call(int(r0["level"]) == 8, "ejderhanın seviyesini aşmaz")
	# Mistik garanti
	var worst := 0; var firsts := 0
	for i in 200:
		var sm := _save(R, 8); var gr := EdinRng.new(300 + i); var k := 0
		while true:
			k += 1; var d = EdinGear.roll_drop(R, sm, bot.boss("basmu_ana"), gr)
			if d["quality"] == "kizil": check.call(d["guc"] == "basmu_dis", "Mistik patrona özgü") if i == 0 else null; break
			if k > 20: break
		worst = maxi(worst, k); firsts += int(k == 1)
	check.call(worst == int(GR["mythic"]["guarantee"]) and firsts > 15 and firsts < 50, "Mistik en geç %d. yenişte kesin düşer (ilk yenişte %d/200)" % [worst, firsts])
	# çanta dolu olsa da güçlü eşya kaybolmaz
	var sb := _save(R, 8); while EdinGear.add_item(R, sb, EdinGear.make_item(R, sb, "basmu_pul_gogus", 1, "gri", rng)): pass
	check.call(EdinGear.bag_full(R, sb) and EdinGear.add_item(R, sb, r0.duplicate(true)), "çanta dolu olsa da güçlü eşya girer")
	# --- güçler tek tek
	var f := _pf(R, []); var e0 := f.player_attack("a", "heavy"); var e1 := _pf(R, []).player_attack("a", "heavy"); check.call(e0 == e1 and e0.all(func(x): return x["type"] != "power"), "güçsüz takımda güç olayı yok")
	f = _pf(R, ["anzu_kanat"]); var h: float = f.foes["a"]["e"]["hp"]; var ev := _ev(f.dodged_telegraph("a"), "anzu_kanat"); check.call(ev.size() == 1 and f.foes["a"]["e"]["hp"] == h - ev[0]["dmg"] and f.foes["b"]["e"]["hp"] == 5000.0, "Anzû'nun Kanadı: tam zamanında kaçınca yıldırım")
	f = _pf(R, ["lahmu_kapi"]); var n := 0; var both := false
	for i in 12: ev = _ev(f.player_attack("a", "heavy"), "lahmu_kapi"); n += int(ev.size() > 0); both = both or ev.size() == 2
	check.call(n >= 4 and n <= 6 and both, "Kapı Pençesi: her %d. ağır vuruş çevreyi de vurur (%d/12)" % [int(P["lahmu_kapi"]["every"]), n])
	f.near = func(_a, _b, _r): return false
	both = false
	for i in 12: both = both or _ev(f.player_attack("a", "heavy"), "lahmu_kapi").size() > 1
	check.call(not both, "Kapı Pençesi uzaktakine ulaşmaz")
	f = _pf(R, ["basmu_dis"]); while f.cb._status(f.foes["a"]["e"], "zehir") == null: f.player_attack("a", "heavy")
	f.foes["b"]["e"]["statuses"] = []; f.foes["a"]["e"]["hp"] = 1.0; while not f.foes.get("a", {"done": true})["done"]: f.player_attack("a", "quick")
	check.call(f.cb._status(f.foes["b"]["e"], "zehir") != null, "Zehir Dişi: zehirli düşman ölünce zehir sıçrar")
	f = _pf(R, ["uridimmu_hilal"]); f.player["stats"]["blok"] = 9999.0; f.player["stats"]["cev"] = 0.0; ev = []; for i in 40: if ev.is_empty(): f.player["hp"] = f.player["maxHp"]; ev = _ev(f.enemy_strike("a", "quick", true), "uridimmu_hilal")
	check.call(ev.size() == 1 and f.pw.out_mult(f.foes["a"]["e"]) > 1.5, "Hilal: bloktan sonra hasar artar"); f.time += 60.0; check.call(f.pw.out_mult(f.foes["a"]["e"]) == 1.0, "Hilal süresi biter")
	f = _pf(R, ["kralice_pul"]); f.player["hp"] = f.player["maxHp"] * 0.3; ev = []; for i in 20: if ev.is_empty(): f.player["hp"] = f.player["maxHp"] * 0.3; ev = _ev(f.enemy_strike("a", "quick", true), "kralice_pul")
	check.call(ev.size() == 1 and f.pw.taken_mult() < 0.5 and f.pw.out_mult(f.foes["a"]["e"]) > 1.5, "Kraliçe'nin Pulları: az canda korur ve güçlendirir")
	f = _pf(R, ["usumgallu_tac"]); f.player["points"] = 5; var g := _pf(R, ["inanna"]); g.player["points"] = 5; var ph: float = f.player["hp"]
	var db: float = f.player_breath("a", ["a"]).filter(func(x): return x["type"] == "hit")[0]["dmg"]; var dn: float = g.player_breath("a", ["a"]).filter(func(x): return x["type"] == "hit")[0]["dmg"]
	check.call(absf(db / dn - 1.0 - float(P["usumgallu_tac"]["bonus"])) < 0.02 and f.player["hp"] < ph and f.breath_range() == 2.0 * g.breath_range(), "Ušumgallu'nun Tacı: nefes daha sert ve uzun, can yakar")
	f.player["hp"] = 1.0; f.player["points"] = 5; f.player_breath("a", ["a"]); check.call(f.player["hp"] >= 1.0, "Taç öldürmez")
	f = g; f.player["hp"] = 1.0; f.player["stats"]["cev"] = 0.0; ev = []; for i in 10: if ev.is_empty(): ev = _ev(f.enemy_strike("a", "heavy", true), "inanna")
	check.call(ev.size() == 1 and not f.dead and f.player["hp"] >= f.player["maxHp"] * 0.4, "İnanna yenilgi anında kaldırır"); f.player["hp"] = 1.0
	for i in 20: if not f.dead: f.enemy_strike("a", "heavy", true)
	check.call(f.dead, "İnanna yalnız bir kez kaldırır"); EdinFightResult.new(R).arrive_at_gate(f.save); check.call(not f.save["gear"].has("inannaUsed"), "kapıda hak yenilenir")
	f = _pf(R, ["avci"]); check.call(f.pw.out_mult(f.foes["a"]["e"]) == 1.0, "Avcı: dolu canda etkisiz"); f.foes["a"]["e"]["hp"] = 1000.0; check.call(f.pw.out_mult(f.foes["a"]["e"]) > 1.5, "Avcı: az canlı düşmana daha sert")
	f = _pf(R, ["kan_tasi"]); f.player["stats"]["krit"] = 99999.0; f.player["hp"] = 50.0; f.player_attack("a", "quick"); f.player_attack("a", "quick"); check.call(f.player["hp"] > 50.0, "Kan Taşı: kritik can verir")
	f = _pf(R, ["firtina_adimi"]); f.dodged_telegraph("a"); check.call(f.pw.out_mult(f.foes["a"]["e"]) > 1.5, "Fırtına Adımı: kaçınca hasar artar")
	f = _pf(R, ["diken"]); f.player["stats"]["cev"] = 0.0; ev = []; for i in 10: if ev.is_empty(): f.player["hp"] = f.player["maxHp"]; ev = _ev(f.enemy_strike("a", "quick", true), "diken")
	check.call(ev.size() == 1 and f.foes["a"]["e"]["hp"] < 5000.0, "Dikenli Zırh: hasar geri döner")
	f = _pf(R, ["kor_zinciri"]); f.player_attack("a", "heavy"); check.call(f.pw.out_mult(f.foes["a"]["e"], false, "quick") > 1.5 and f.pw.out_mult(f.foes["a"]["e"], false, "heavy") == 1.0, "Kor Zinciri: yalnız zinciri tamamlayan vuruş")
	# yıldırım son canavarı öldürürse savaş düzgün kapanır ve ödül bir kez gelir
	f = _pf(R, ["anzu_kanat"]); f.disengage("b"); f.foes["a"]["e"]["hp"] = 1.0; f.dodged_telegraph("a"); check.call(f.results.size() == 1 and not f.in_fight(), "yıldırımla ölen canavar ödül verir, savaş kapanır")
	# ölçülen fark: iyi bir güç çifti patron savaşını Sıradan takıma göre en az %35 kısaltır
	for b in ["lahmu", "usumgallu"]:
		var t := {}
		for q in ["gri", "kizil:anzu_kanat+lahmu_kapi", "kizil:firtina_adimi+avci", "kizil:usumgallu_tac+basmu_dis"]:
			t[q] = 0.0; for i in 24: t[q] += bot.fight_boss(int(bot.boss(b)["level"]), b, 0.6, 500 + i, q, 3)["t"] / 24.0
			if q != "gri": check.call(t[q] <= t["gri"] * 0.65, "%s: %s savaşı en az %%35 kısaltır (%.1f → %.1f sn)" % [b, q, t["gri"], t[q]]); print("    %s %s: %.1f → %.1f sn (%%%d kısa)" % [b, q, t["gri"], t[q], roundi(100 - 100 * t[q] / t["gri"])])
