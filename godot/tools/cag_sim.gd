# Edin — Çağların zorluğu: bot, her çağda patronlarla ve üçlü sürüyle Sv 13 takımla dövüşür (levhasız, şehirsiz ve gelişmiş hâlde).
# Çalıştırma: godot --headless -s res://tools/cag_sim.gd -- [savaş=12] [kaçınma=0.3] [gelişmiş=0|1]
extends SceneTree
func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); var n := int(a[0]) if a.size() > 0 else 12; var skill := float(a[1]) if a.size() > 1 else 0.3; var dev: bool = a.size() > 2 and a[2] == "1"
	var R: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/rules.json")); var bot := EdinFieldBot.new(R, JSON.parse_string(FileAccess.get_file_as_string("res://data/new_game.json"))["ejder_ates"])
	for q in ["kizil:anzu_kanat+lahmu_kapi"] if dev else ["altin", "kizil:anzu_kanat+lahmu_kapi"]:
		for x in [["kiyi", "basmu_ana"], ["kiyi", "lahmu"], ["bozkir", "uridimmu_reisi"], ["bozkir", "anzu"], ["derin", "mushussu_kralice"], ["derin", "usumgallu"], ["kiyi", "suru:basmu"], ["derin", "suru:mushussu"]]:
			var line := "%s %s:" % [q.get_slice(":", 0), x[1]]
			for age in [0, 1, 2, 3, 4, 6, 9]:
				var w := 0; var t := 0.0; var hp := 0.0
				for i in n:
					var s: Dictionary = bot.new_save(13, q); EdinCamp.ensure(s); s["belt"] = [{"itemId": "can_iksiri", "count": 2}, null, null]; EdinAge.ensure(s)["n"] = age
					if dev: EdinCity.ensure(s)["yapi"] = {"ocak": 3, "avlu": 3}; s["roster"] = [{"uid": "a"}, {"uid": "b"}, {"uid": "c"}, {"uid": "d"}, {"uid": "e"}, {"uid": "f"}]; var M := EdinMe.ensure(s); for id in ["ruzgar", "alev", "kan"] if false else R["me"]["levhalar"].keys().slice(0, 5): M["sahip"][id] = 5; M["takili"].append(id)
					var l := []
					if x[1].begins_with("suru:"): for k in (4 if EdinAge.kind(R, s).has("kalabalik") else 3): l.append(EdinAge.apply(R, s, {"typeId": x[1].substr(5), "level": 13 if age > 0 or x[0] == "derin" else 3, "isGuardian": false, "rare": false}))
					else: l = [EdinAge.apply(R, s, bot.boss(x[1]))]
					var r: Dictionary = bot.fight_list(s, l, skill, 900 + i * 31, x[0]); w += int(r["win"]); t += r["t"]; hp += r["hp"]
				line += "  %d) %%%d %.0fs" % [age, w * 100 / n, t / n]
			print(line)
	quit()
