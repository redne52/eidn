# Edin — Kan davalı ve haftalık patron zorluğu: bot, bölgenin seviyesinde ve tipik takımla dövüşür.
# Çalıştırma: godot --headless -s res://tools/kan_sim.gd -- [savaş sayısı=16] [kaçınma=0.6]
extends SceneTree
func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); var n := int(a[0]) if a.size() > 0 else 16; var skill := float(a[1]) if a.size() > 1 else 0.6
	var R: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/rules.json")); var bot := EdinFieldBot.new(R, JSON.parse_string(FileAccess.get_file_as_string("res://data/new_game.json"))["ejder_ates"])
	for x in [["kiyi", "basmu", 4, "yesil"], ["bozkir", "ugallu_yabani", 7, "mavi"], ["derin", "mushussu", 12, "mor"], ["derin", "mushussu", 13, "kizil:anzu_kanat+lahmu_kapi"]]:
		var line := "%s sv%d %s:" % [x[0], x[2], x[3].get_slice(":", 0)]; line += "  sıradan " + run(bot, n, skill, x, func(_s): return {"typeId": x[1], "level": x[2], "isGuardian": false, "rare": false})
		for k in 4: line += "  | %d: " % (k + 1) + run(bot, n, skill, x, func(s): EdinFeud.ensure(s)["canli"][x[0]] = {"typeId": x[1], "ad": "x", "kademe": k + 1, "level": 1, "oz": 0.0, "yer": 0}; return EdinFeud.monster(R, s, x[0]))
		print(line)
	for x in [["kiyi", "lahmu", 6, "mavi"], ["kiyi", "lahmu", 13, "altin"], ["bozkir", "uridimmu_reisi", 13, "altin"], ["kiyi", "basmu_ana", 6, "mavi"], ["bozkir", "anzu", 10, "mor"], ["bozkir", "anzu", 13, "altin"], ["derin", "usumgallu", 13, "altin"], ["derin", "usumgallu", 13, "kizil:anzu_kanat+lahmu_kapi"]]:
		var line := "%s sv%d %s:  olağan " % [x[1], x[2], x[3].get_slice(":", 0)] + run(bot, n, skill, x, func(_s): return bot.boss(x[1]))
		for k in ["ofke", "suru", "yanki"]: line += "  | %s " % k + run(bot, n, skill, x, func(s): return EdinScribe.apply_weekly(R, s, bot.boss(x[1]), {"kural": k}))
		print(line)
	quit()

func run(bot, n: int, skill: float, x: Array, f: Callable) -> String:
	var w := 0; var t := 0.0
	for i in n:
		var s: Dictionary = bot.new_save(x[2], x[3]); EdinCamp.ensure(s); s["belt"] = [{"itemId": "can_iksiri", "count": 2}, null, null]; var r: Dictionary = bot.fight_list(s, [f.call(s)], skill, 900 + i * 31, x[0]); w += int(r["win"]); t += r["t"]
	return "%%%d %.0fsn" % [w * 100 / n, t / n]
