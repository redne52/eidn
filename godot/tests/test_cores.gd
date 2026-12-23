# cores.js / migrate.js / world.js (bekçi, nadir, ölüm, yumurta) ↔ GDScript eşitliği (fixture_cores.json, tools/gen_cores.mjs)
extends RefCounted

static func run(R: Dictionary, check: Callable) -> void:
	var fx = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixture_cores.json")); var T = load("res://tests/test_combat.gd"); var fr := EdinFightResult.new(R); var C := EdinCores.new(R)
	for f in fx["ops"]:
		var s: Dictionary = f["start"].duplicate(true); var bad := ""
		for i in f["steps"].size():
			var st: Dictionary = f["steps"][i]; var a: Array = st["a"]; var r: Dictionary
			match a[0]:
				"open": r = C.open(s, a[1], int(a[2]), true, st["op"])
				"resolve": r = C.resolve(s, a[1], a[2], true, a[3], st["op"])
				"active": r = C.set_active(s, a[1], true, st["op"])
				"deposit": r = C.deposit(s, true, st["op"])
				"upgrade": r = C.upgrade_bag(s, true, st["op"])
				"seal": r = C.use_seal(s, st["op"])
				"feedAll": r = C.feed_all(s, true, st["op"])
			var res: Dictionary = st["res"]
			for k in res: if k != "char" and bad == "": bad = T.same(r.get(k), res[k], "adım %d %s.%s" % [i, a[0], k])
			if bad != "": break
		if bad == "": bad = _cmp(T, s, f["end"])
		check.call(bad == "", "çekirdek işlemleri (tohum %d): %s" % [int(f["seed"]), bad])
	for f in fx["fights"]:
		var s: Dictionary = f["before"].duplicate(true); var b := fr.start(s, f["monster"], EdinRng.new(1)); b["over"] = true; b["winner"] = f["battle"]["winner"]; b["player"]["hp"] = f["battle"]["playerHp"]; b["belt"] = f["battle"]["belt"]
		var r := fr.finish(s, b, f["zoneId"], EdinRng.new(int(f["rngSeed"])))
		var bad := ""
		for k in f["res"]: if bad == "": bad = T.same(r[k], f["res"][k], k)
		if bad == "": bad = _cmp(T, s, f["after"])
		check.call(bad == "" and r["unsupported"].is_empty(), "bekçi/nadir/ölüm %d: %s" % [int(f["n"]), bad])
	for i in fx["migrate"].size():
		var f: Dictionary = fx["migrate"][i]; var o = EdinMigrate.run(R, f["in"]); var bad: String = T.same(o, f["out"])
		check.call(bad == "", "kayıt geçişi %d: %s" % [i, bad])
		if o != null: check.call(T.same(EdinMigrate.run(R, o), o) == "", "kayıt geçişi idempotent %d" % i)
	print("  ✓ ruh çekirdeği %d dizi, bekçi/ölüm %d savaş, kayıt geçişi %d kayıt" % [fx["ops"].size(), fx["fights"].size(), fx["migrate"].size()])

static func _cmp(T, s: Dictionary, js: Dictionary) -> String:
	for o in s["opLog"] + js["opLog"]: if o["res"].get("char") is Dictionary: o["res"]["char"].erase("woundedLeft"); o["res"]["char"].erase("woundedUntil")
	for k in js:
		if k in ["clock", "gear"]: continue
		for d in ([js[k], s.get(k)] if k == "creature" else (js[k] + s.get(k, []) if k == "roster" else [])): if d is Dictionary: d.erase("woundedUntil")   # saat farkı; kayıtta geçerli olan woundedLeft
		var bad: String = T.same(s.get(k), js[k], k)
		if bad != "": return bad
	return ""
