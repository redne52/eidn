# Edin — Yedi Kat simülasyonu: bot ölene kadar iner. Kat süresi, ulaşılan derinlik ve öz kazancı.
# Çalıştırma: godot --headless -s res://tools/inis_sim.gd -- [iniş=12] [kaçınma=0.6] [takım=kizil:firtina_adimi+avci] [levha seviyesi=0] [seviye=13] [başlangıç katı=1]
extends SceneTree
func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); var g := func(i: int, d: String) -> String: return a[i] if a.size() > i else d
	var n := int(g.call(0, "12")); var skill := float(g.call(1, "0.6")); var q: String = g.call(2, "kizil:firtina_adimi+avci"); var me := int(g.call(3, "0")); var lv := int(g.call(4, "13")); var start := int(g.call(5, "1"))
	var R: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/rules.json")); var tpl: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/new_game.json"))["ejder_ates"]
	var bot := EdinFieldBot.new(R, tpl); var depths := []; var tot := 0.0; var floors := 0; var ozs := []; var by := {}; var ft := {}
	for i in n:
		var s := bot.new_save(lv, "" if q == "yok" else q); s["unlockedZones"] = ["kiyi", "bozkir", "derin"] if lv > 9 else (["kiyi", "bozkir"] if lv > 4 else ["kiyi"]); EdinCamp.ensure(s); s["belt"] = [{"itemId": "can_iksiri", "count": 3}, null, null]
		var d := EdinDescent.ensure(s); d["basamak"] = [1, 8, 15, 22, 29]; d["rekor"] = 20 if me > 0 else 0; EdinMe.ensure(s)
		if me > 0: for id in ["dokuma", "ofke", "kan", "pusu", "golge"]: s["me"]["sahip"][id] = me; s["me"]["takili"].append(id)
		var mx := func() -> float: return bot.max_hp(s)
		var run := EdinDescent.begin(R, s, start, 1000 + i * 37, mx.call()); var rng := EdinRng.new(i + 9); var guard := 0
		while guard < 80:
			guard += 1
			if run["hal"] == "kapi": EdinDescent.choose(R, s, _pick(run["secim"]), mx); continue
			var p := EdinDescent.plan(R, s, int(run["kat"])); var r := bot.fight_floor(s, p, skill, 31 * i + 977 * int(run["kat"])); tot += r["t"]; floors += 1
			var k: String = p["tur"] + ("/" + p["kural"] if p["kural"] != "yok" else ""); by.get_or_add(k, [0, 0])[0] += 1; ft.get_or_add(p["tur"], []).append(r["t"])
			if not r["win"]: by[k][1] += 1; break
			EdinDescent.clear_floor(R, s, rng, mx.call(), p["kural"])
		depths.append(int(run["kat"])); ozs.append(int(run["oz"]))
		if EdinDescent.active(s): EdinDescent.fail(R, s)
	depths.sort(); ozs.sort()
	print("%s, levha %d, sv %d, kaçınma %%%d, başlangıç %d → ölünen kat: %s | ortanca %d | kat başına %.0f sn | ortanca öz %d" % [q, me, lv, skill * 100, start, depths, depths[n / 2], tot / floors, ozs[n / 2]])
	print("   süre: ", "  ".join(ft.keys().map(func(k): var x: Array = ft[k]; return "%s %.0f sn" % [k, x.reduce(func(p, c): return p + c, 0.0) / x.size()])), "\n   ölüm (kat/ölüm): ", "  ".join(by.keys().map(func(k): return "%s %d/%d" % [k, by[k][0], by[k][1]])))
	quit()
func _pick(cards: Array) -> int:   # bot: kabaca hasar ve can kutlarını yeğler
	var w := {"ofke": 5, "asma": 5, "pul": 5, "orgu": 4, "yara": 4, "avci": 4, "soluk": 3, "boga": 3, "pence": 3, "sis": 3, "kor": 2, "pusu": 2, "sofra": 2}; var b := {"kan": 3, "deri": 3, "guc": 4, "iksir": 3, "boynuz": 1, "nefes": 1, "ayak": 1, "dinlenme": 2, "adak": 0, "levha": 3}; var best := 0; var bv := -99
	for i in cards.size(): var v: int = w[cards[i]["kut"]] - b.get(cards[i]["bedel"], 0); if v > bv: bv = v; best = i
	return best
