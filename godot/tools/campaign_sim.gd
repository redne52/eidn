# Edin — Bütün oyunun hızı: bot baştan sona oynar (avlan → öz yatır → ganimet kuşan → ara patron → bekçi → sonraki bölge).
# Çalıştırma: godot --headless -s res://tools/campaign_sim.gd -- [oyun sayısı=6] [kaçınma=0.6]
extends SceneTree
const WALK := 14.0   # iki av arası yürüme ve toplama (sn)
func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); var n := int(a[0]) if a.size() > 0 else 6; var skill := float(a[1]) if a.size() > 1 else 0.6
	var R: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/rules.json")); var tpl: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/new_game.json"))["ejder_ates"]
	print("Kampanya simülasyonu — %d oyun, kaçınma %%%d" % [n, skill * 100]); var tot := 0.0
	for g in n:
		var s: Dictionary = tpl.duplicate(true); EdinGear.ensure(s); EdinCamp.ensure(s); var bot := EdinFieldBot.new(R, tpl); var fr := EdinFightResult.new(R); var rng := EdinRng.new(77 + g); var t := 0.0; var line := ""
		for z in R["zones"]:
			var t0 := t; var fights := 0; var deaths := 0; var boss_try := 0; var mini := ""
			for id in R["field"]["minibosses"]: if R["field"]["minibosses"][id] is Dictionary and R["field"]["minibosses"][id]["zone"] == z["id"]: mini = id
			var queue := [mini, z["guardian"]["id"]]; var guard := 0
			while not queue.is_empty() and guard < 900:
				guard += 1; var lv := int(s["creature"]["level"]); var b := bot.boss(queue[0]); var list := []; var boss := false
				if lv >= int(b["level"]) and s["carriedOz"] == 0.0: list = [b]; boss = true; boss_try += 1; s["belt"] = [{"itemId": "can_iksiri", "count": 3}, null, null]
				else:
					var ok: Array = z["monsters"].filter(func(m): return int(m["levels"][0]) <= lv + 1); if ok.is_empty(): ok = [z["monsters"][0]]
					var m: Dictionary = rng.pick(ok) if rng.has_method("pick") else ok[int(rng.next() * ok.size())]; var ml := clampi(lv, int(m["levels"][0]), int(m["levels"][1]))
					for i in (2 if rng.chance(0.35) else 1): list.append({"typeId": m["id"], "level": ml, "isGuardian": false, "rare": m.get("rare", false)})
				var r := bot.fight_list(s, list, skill, 5000 * g + guard, z["id"]); t += r["t"] + WALK; fights += 1
				if r["win"]:
					if boss: t += 40.0; queue.pop_front(); EdinCamp.on_win(R, s, z["id"], b)
					for m2 in list:
						var it = EdinGear.roll_drop(R, s, m2, rng)
						if it != null: EdinGear.add_item(R, s, it); _wear(R, s)
				else: deaths += 1; t += 25.0
				if boss or not r["win"] or fights % 4 == 0 or float(s["creature"]["hp"]) < fr.max_hp(s) * 0.45: fr.arrive_at_gate(s); t += 20.0
				if not r["win"]:   # yenilgiden sonra parası yettikçe takımını onartır
					for it in EdinGear.equipped_items(s): EdinGear.repair(R, s, it["uid"])
				_wear(R, s)
			line += "%s: %4.0f dk, %3d av, %d yenilgi, bekçi denemesi %d, sv %d | " % [z["id"], (t - t0) / 60.0, fights, deaths, boss_try, int(s["creature"]["level"])]
			if not queue.is_empty(): line += "BİTMEDİ " + str(queue); break
		tot += t; print("  %d) %s toplam %.0f dk" % [g + 1, line, t / 60.0])
	print("Ortalama: %.0f dakika" % (tot / n / 60.0)); quit()

func _wear(R: Dictionary, s: Dictionary) -> void:   # her yuvaya en yüksek (kalite, seviye) parça
	for it in EdinGear.bag_items(s).duplicate():
		if int(it["level"]) > int(s["creature"]["level"]): continue
		var old = null
		for e in EdinGear.equipped_items(s): if R["gear"]["bases"][e["base"]]["slot"] == R["gear"]["bases"][it["base"]]["slot"]: old = e
		if old == null or _val(it) > _val(old): EdinGear.equip(R, s, it["uid"])
		if EdinGear.bag_full(R, s) and EdinGear.find(s, it["uid"]) != null and not EdinGear.equipped_items(s).any(func(x): return x["uid"] == it["uid"]): EdinGear.dismantle(R, s, it["uid"])
func _val(it: Dictionary) -> float: return float(it["level"]) + 1.6 * EdinGear.QUALITY_ORDER.find(it["quality"])
