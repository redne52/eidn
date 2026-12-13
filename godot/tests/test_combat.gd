# combat.js ↔ combat.gd olay-olay parite testi (fixture_battles.json, tools/gen_battles.mjs ile üretilir).
extends RefCounted

static func same(a, b, path := "") -> String:
	var na := typeof(a) in [TYPE_INT, TYPE_FLOAT]; var nb := typeof(b) in [TYPE_INT, TYPE_FLOAT]
	if na and nb: return "" if abs(float(a) - float(b)) < 1e-9 else "%s: %s != %s" % [path, a, b]
	if a is Dictionary and b is Dictionary:
		for k in a.keys() + b.keys():
			var r := same(a.get(k), b.get(k), path + "." + str(k))
			if r != "": return r
		return ""
	if a is Array and b is Array:
		if a.size() != b.size(): return "%s: uzunluk %d != %d" % [path, a.size(), b.size()]
		for i in a.size():
			var r := same(a[i], b[i], "%s[%d]" % [path, i])
			if r != "": return r
		return ""
	return "" if a == b else "%s: %s != %s" % [path, a, b]

static func run(rules: Dictionary, check: Callable) -> int:
	var fx = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixture_battles.json"))
	var cb := EdinCombat.new(rules)
	var ok_battles := 0
	for i in fx.size():
		var f: Dictionary = fx[i]
		var p := cb.make_combatant(f.playerOpts); var e := cb.make_combatant(f.enemyOpts)
		var r := same(p, f.player0, "player0") + same(e, f.enemy0, "enemy0")
		if r != "": check.call(false, "savaş %d kurulum %s" % [i, r]); continue
		var b := cb.start_battle(p, e, {"rng": EdinRng.new(int(f.seed)), "tutorial": f.tutorial, "belt": f.belt})
		var bad := ""
		for t in f.turns.size():
			var T: Dictionary = f.turns[t]
			var ev := cb.play_turn(b, T.choice)
			var snap := {"events": ev, "php": b.player.hp, "ehp": b.enemy.hp, "pp": b.player.points, "ep": b.enemy.points,
				"intent": b.enemy.intent, "telegraph": b.enemy.telegraph, "hints": cb.combo_hints(b)}
			var exp := T.duplicate(); exp.erase("choice")
			bad = same(snap, exp, "tur %d" % (t + 1))
			if bad != "": break
		if bad == "": bad = same([b.winner, b.belt], [f.winner, f.beltAfter], "sonuç")
		check.call(bad == "", "savaş %d (tohum %d): %s" % [i, f.seed, bad])
		if bad == "": ok_battles += 1
	return ok_battles
