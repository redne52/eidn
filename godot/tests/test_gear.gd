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
	check.call(qc.get("kizil", 0) == 0, "sıradan canavardan Mitik düşmez")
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
	print("  ✓ ekipman: düşme %%%.1f, kalite tablosu, seviye kuralı, kuşanma, setler, güçlendirme, parçalama, dayanıklılık" % (rate * 100))
