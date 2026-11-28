# world.js finishFight ↔ fight_result.gd: savaş sonucu kayda doğru işleniyor mu (fixture_results.json, tools/gen_results.mjs).
extends RefCounted

const FIELDS := ["carriedOz", "sekel", "bag", "belt", "buffs", "stats", "inRun", "runsCompleted", "location", "eggs"]

static func run(rules: Dictionary, check: Callable) -> int:
	var fx = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixture_results.json"))
	var fr := EdinFightResult.new(rules)
	var T = load("res://tests/test_combat.gd")
	var okn := 0
	for i in fx.size():
		var f: Dictionary = fx[i]
		var save: Dictionary = f.before.duplicate(true)
		var b := fr.start(save, f.monster, EdinRng.new(1))
		var bad := ""
		bad += T.same(b.tutorial, f.battle.tutorial, "tutorial")
		bad += T.same(b.player.maxHp, f.battle.playerMaxHp, "maxHp") + T.same(b.player.stats.atk, f.battle.playerAtk, "atk")
		b.over = true; b.winner = f.battle.winner; b.player.hp = f.battle.playerHp; b.belt = f.battle.belt
		var r := fr.finish(save, b, f.zoneId, EdinRng.new(1), f.result.drops)
		var r2 := fr.finish(save, b, f.zoneId, EdinRng.new(1), f.result.drops)
		bad += T.same(r2, r, "idempotent")
		bad += T.same(r.unsupported, [], "unsupported")
		for k in ["winner", "oz", "sekel", "drops", "color", "absorb"]: bad += T.same(r[k], f.result[k], "sonuç." + k)
		if f.result.lost != null: bad += T.same(r.lost, f.result.lost, "lost")
		for k in FIELDS: bad += T.same(save[k], f.after[k], k)
		for k in ["level", "oz", "hp", "woundedLeft"]:
			bad += T.same(save.creature[k], f.after.creature[k], "creature." + k)
			bad += T.same(save.roster[0][k], f.after.roster[0][k], "roster." + k)
		bad += T.same(save.flags.firstFightDone, f.after.flags.firstFightDone, "flags.firstFightDone")
		bad += T.same(save.flags.lastHint, f.after.flags.lastHint, "flags.lastHint")
		check.call(bad == "", "sonuç %d (tohum %d, %s): %s" % [i, f.seed, f.result.winner, bad])
		if bad == "": okn += 1
	return okn
