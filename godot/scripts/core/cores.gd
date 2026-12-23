# Edin — Ruh Çekirdeği ve kadro (Kan Bağları). game/src/core/cores.js'in birebir portu; saf mantık, kaydı yerinde günceller.
# Sayılar rules.json > soulCores. Güvenlik ilkeleri JS ile aynıdır: her işlem opId alabilir (aynı kimlik ikinci kez gelirse
# ilk sonuç döner), açılışlar tohumludur (tohum, sayaç), bekleyen sonuçlar ölümde kaybolmaz.
# at_gate: Ruh Kapısı'nda mı (JS'te inRun=false); sahne söyler, çünkü Godot'da kapı haritanın içindedir.
class_name EdinCores
extends RefCounted

const M := 0xFFFFFFFF
const RANK := {"C": 0, "B": 1, "A": 2, "S": 3}
var R: Dictionary
var SC: Dictionary
var fr: EdinFightResult

func _init(rules: Dictionary, f: EdinFightResult = null) -> void:
	R = rules; SC = rules["soulCores"]; fr = f if f != null else EdinFightResult.new(rules)

static func _s(p) -> String: return str(int(p)) if p is float and p == floor(p) else str(p)

static func mix_seed(parts: Array) -> int:
	var h := 2166136261
	for p in parts:
		for c in _s(p).to_utf32_buffer().to_int32_array(): h = ((h ^ c) * 16777619) & M
		h ^= h >> 13; h = (h * 0x5bd1e995) & M; h ^= h >> 15
	return h & M

static func roll_table(rng: EdinRng, table: Dictionary) -> String:
	var keys := []; var total := 0.0
	for k in table: if table[k] > 0: keys.append(k); total += table[k]
	var r := rng.next() * total
	for k in keys:
		r -= table[k]
		if r < 0: return k
	return keys[-1]

func empty_counts() -> Dictionary:
	var o := {}
	for t in SC["order"]: o[t] = 0
	return o

func default_state() -> Dictionary:
	return {"cores": {"bag": empty_counts(), "depot": empty_counts(), "bagCap": SC["bag"]["start"], "capLevel": 0, "autoDeposit": SC.get("autoDepositDefault", true) != false},
		"pulls": {"counter": 0, "seq": 1, "pity": 0, "pending": [], "history": {"opened": 0, "mythics": 0, "byType": empty_counts()}}, "kaderMuhru": 0, "opLog": []}

func _sum(o: Dictionary) -> int:
	var n := 0
	for t in SC["order"]: n += int(o.get(t, 0))
	return n

# ---------------------------------------------------------------- işlem kaydı
func _op(save: Dictionary, op, f: Callable) -> Dictionary:
	if op != null:
		for e in save["opLog"]: if e["id"] == op: return (e["res"] as Dictionary).duplicate(true)
	var res: Dictionary = f.call()
	if op != null:
		save["opLog"].append({"id": op, "res": res.duplicate(true)})
		while save["opLog"].size() > int(SC.get("opLogSize", 50)): save["opLog"].pop_front()
	return res

# ---------------------------------------------------------------- kadro
func active(save: Dictionary): return char_by(save, save.get("activeUid"))
func char_by(save: Dictionary, uid):
	for c in save["roster"]: if c["uid"] == uid: return c
	return null
func max_level(save: Dictionary) -> int:
	var m := 1
	for c in save["roster"]: m = maxi(m, int(c["level"]))
	return m
func base_max_hp(c: Dictionary) -> float: return fr.cb.make_combatant({"kind": "creature", "id": c["id"], "level": int(c["level"]), "grade": c["grade"]})["maxHp"]

func _new_char(save: Dictionary, id: String, grade: String, level: int, extra := {}) -> Dictionary:
	var c := {"uid": "c%d" % int(save["charSeq"]), "id": id, "grade": grade, "level": level, "oz": 0, "hp": 0, "woundedLeft": 0, "mythic": id in SC["mythicPool"]}
	save["charSeq"] = int(save["charSeq"]) + 1; c.merge(extra, true); c["hp"] = base_max_hp(c); return c

func set_active(save: Dictionary, uid, at_gate: bool, op = null) -> Dictionary:
	return _op(save, op, func():
		var c = char_by(save, uid)
		if c == null: return {"ok": false, "reason": "yok"}
		if not at_gate: return {"ok": false, "reason": "kapi"}
		if save["activeUid"] == uid: return {"ok": true, "unchanged": true}
		fr._sync_roster(save)
		save["activeUid"] = uid; save["creature"] = (c as Dictionary).duplicate(true)
		if R["constants"].get("gateFullHeal", false): save["creature"]["hp"] = fr.max_hp(save)
		fr._sync_roster(save)
		return {"ok": true, "uid": uid})

func start_level(save: Dictionary) -> int:
	var ns: Dictionary = SC.get("newCharStart", {})
	return maxi(1, int(floor(max_level(save) * float(ns.get("percent", 0.7))))) if ns.get("mode") == "percentOfMax" else 1

# ---------------------------------------------------------------- çanta, depo
func bag_total(save: Dictionary) -> int: return _sum(save["cores"]["bag"])
func depot_total(save: Dictionary) -> int: return _sum(save["cores"]["depot"])
func room(save: Dictionary) -> int: return maxi(0, int(save["cores"]["bagCap"]) - bag_total(save))
func add_to_bag(save: Dictionary, type: String, n := 1) -> int:
	if not SC["types"].has(type): return 0
	var put := mini(n, room(save)); save["cores"]["bag"][type] = int(save["cores"]["bag"][type]) + put; return put

## Savaş ödülü (finish içinden bir kez). m: {typeId, isGuardian, rare}; first: bekçinin ilk yenilişi
func roll_drops(save: Dictionary, m: Dictionary, zone_id: String, first: bool, rng: EdinRng) -> Array:
	var out := []
	var give := func(type: String, n: int) -> void:
		for i in n:
			var bagged := add_to_bag(save, type) > 0
			if not bagged: rng.next(); rng.next()   # JS yere düşen çekirdeğin yerini burada çeker
			out.append({"type": type, "toBag": bagged})
	if m.get("isGuardian", false):
		var t = SC["drops"]["guardians"].get(m["typeId"])
		if t != null:
			for p in t["first" if first else "always"]: give.call(p[0], int(p[1]))
			for p in t["chance"]: if rng.chance(p[1]): give.call(p[0], 1)
	elif m.get("rare", false):
		var type = SC["drops"]["rareType"].get(zone_id)
		if type != null and rng.chance(float(SC["drops"]["rareChance"].get(zone_id, 0))): give.call(type, 1)
	return out

func deposit(save: Dictionary, at_gate: bool, op = null) -> Dictionary:
	return _op(save, op, func():
		if not at_gate: return {"ok": false, "reason": "kapi"}
		var c: Dictionary = save["cores"]; var moved := empty_counts()
		for t in SC["order"]:
			var n := mini(int(c["bag"][t]), int(SC["depotCap"]) - _sum(c["depot"]))
			if n > 0: c["bag"][t] = int(c["bag"][t]) - n; c["depot"][t] = int(c["depot"][t]) + n; moved[t] = n
		return {"ok": true, "moved": moved, "total": _sum(moved)})

func next_upgrade(save: Dictionary):
	var i := int(save["cores"]["capLevel"]); var u: Array = SC["bag"]["upgrades"]; return u[i] if i < u.size() else null

func upgrade_bag(save: Dictionary, at_gate: bool, op = null) -> Dictionary:
	return _op(save, op, func():
		if not at_gate: return {"ok": false, "reason": "kapi"}
		var up = next_upgrade(save)
		if up == null: return {"ok": false, "reason": "max"}
		if save["sekel"] < up["price"]: return {"ok": false, "reason": "sekel"}
		save["sekel"] -= up["price"]; save["cores"]["capLevel"] = int(save["cores"]["capLevel"]) + 1; save["cores"]["bagCap"] = up["cap"]
		return {"ok": true, "cap": up["cap"]})

# ---------------------------------------------------------------- açılış
func mythic_info(save: Dictionary, type: String) -> Dictionary:
	var cfg: Dictionary = SC["mythicCandidates"].get(SC["mythicActive"], SC["mythicCandidates"]["A"]); var base: float = cfg["rates"].get(type, 0)
	var a = active(save); var ok: bool = base > 0 and a != null and int(a["level"]) >= int(SC["mythicMinLevel"]); var pity := int(save["pulls"]["pity"])
	var soft := maxi(0, pity - int(cfg["pitySoftStart"]) + 1)
	return {"base": base, "eligible": ok, "pity": pity, "pityHard": int(cfg["pityHard"]), "chance": 0.0 if not ok else (1.0 if pity + 1 >= int(cfg["pityHard"]) else minf(1.0, base + soft * float(cfg["pityStep"])))}

func _result(save: Dictionary, rng: EdinRng, type: String) -> Dictionary:
	var info := mythic_info(save, type); var myth := false
	if info["eligible"]: myth = rng.next() < info["chance"]; save["pulls"]["pity"] = 0 if myth else int(save["pulls"]["pity"]) + 1
	var sp = rng.pick(SC["mythicPool"] if myth else SC["dragonPool"])
	return {"species": sp, "grade": roll_table(rng, SC["mythicGrades"] if myth else SC["types"][type]["grades"]), "mythic": myth}

func add_pending(save: Dictionary, r: Dictionary, source: String, core_type = null) -> Dictionary:
	var pl: Dictionary = save["pulls"]
	var p := {"id": "p%d" % int(pl["seq"]), "coreType": core_type, "species": r["species"], "grade": r["grade"], "mythic": bool(r.get("mythic", false)), "source": source, "state": "pending"}
	pl["seq"] = int(pl["seq"]) + 1; pl["pending"].append(p); return p

func pending(save: Dictionary) -> Array: return save["pulls"]["pending"].filter(func(p): return p["state"] == "pending")

## count: 1 ya da 10. Sahada yalnız çanta, kapıda önce çanta sonra depo.
func open(save: Dictionary, type: String, count: int, at_gate: bool, op = null) -> Dictionary:
	return _op(save, op, func():
		if not SC["types"].has(type): return {"ok": false, "reason": "tur"}
		if count != 1 and count != int(SC["tenPull"]["count"]): return {"ok": false, "reason": "adet"}
		var c: Dictionary = save["cores"]; var have := int(c["bag"][type]) + (int(c["depot"][type]) if at_gate else 0)
		if have < count: return {"ok": false, "reason": "yetersiz", "have": have}
		var from_bag := mini(count, int(c["bag"][type]))
		c["bag"][type] = int(c["bag"][type]) - from_bag; c["depot"][type] = int(c["depot"][type]) - (count - from_bag)
		var pl: Dictionary = save["pulls"]; pl["counter"] = int(pl["counter"]) + 1
		var rng := EdinRng.new(mix_seed([save["seed"], "pull", pl["counter"]])); var raw := []
		for i in count: raw.append(_result(save, rng, type))
		if count > 1:
			var mn: int = RANK[SC["tenPull"]["minGrade"]]
			if not raw.any(func(r): return RANK[r["grade"]] >= mn):
				var tbl := {}
				for k in SC["types"][type]["grades"]: if RANK[k] >= mn: tbl[k] = SC["types"][type]["grades"][k]
				raw[-1]["grade"] = roll_table(rng, tbl)
		var res := []
		for r in raw: res.append(add_pending(save, r, "core", type).duplicate())
		var h: Dictionary = pl["history"]; h["opened"] = int(h["opened"]) + count; h["byType"][type] = int(h["byType"].get(type, 0)) + count
		h["mythics"] = int(h["mythics"]) + raw.filter(func(r): return r["mythic"]).size()
		return {"ok": true, "results": res})

func use_seal(save: Dictionary, op = null) -> Dictionary:
	return _op(save, op, func():
		if int(save["kaderMuhru"]) <= 0: return {"ok": false, "reason": "yok"}
		save["kaderMuhru"] = int(save["kaderMuhru"]) - 1; save["pulls"]["counter"] = int(save["pulls"]["counter"]) + 1
		var rng := EdinRng.new(mix_seed([save["seed"], "muhur", save["pulls"]["counter"]]))
		var sp = rng.pick(SC["dragonPool"])
		return {"ok": true, "results": [add_pending(save, {"species": sp, "grade": roll_table(rng, SC["kaderMuhru"]["grades"]), "mythic": false}, "muhur").duplicate()]})

func feed_value(p: Dictionary) -> int: return int(SC["feedOz"]["mythic"] if p["mythic"] else SC["feedOz"][p["grade"]])

## action: "feed" (aktif karaktere öz) ya da "keep" (kadroya; doluysa replace_uid gerekir, aktif karakter değiştirilemez)
func resolve(save: Dictionary, pull_id: String, action: String, at_gate: bool, replace_uid = null, op = null) -> Dictionary:
	return _op(save, op, func():
		var p = null
		for x in save["pulls"]["pending"]: if x["id"] == pull_id: p = x
		if p == null: return {"ok": false, "reason": "yok"}
		if p["state"] != "pending": return {"ok": false, "reason": "cozuldu", "state": p["state"]}
		if action == "feed":
			var base := feed_value(p); var to := "carried"
			if at_gate:
				to = "banked"; save["creature"]["oz"] += int(EdinCombat.jround(base * fr._catch_up_mult(save["creature"])))
			else: save["carriedOz"] += base
			p["state"] = "fed"; save["stats"]["ozGained"] = save["stats"].get("ozGained", 0) + base
			if at_gate: fr.level_up_loop(save); fr._sync_roster(save)
			_prune(save)
			return {"ok": true, "action": "feed", "oz": base, "to": to}
		if action != "keep": return {"ok": false, "reason": "eylem"}
		var rep = null
		if save["roster"].size() >= int(SC["rosterMax"]):
			if replace_uid == null: return {"ok": false, "reason": "degistir"}
			if replace_uid == save["activeUid"]: return {"ok": false, "reason": "aktif"}
			rep = char_by(save, replace_uid)
			if rep == null: return {"ok": false, "reason": "degistirYok"}
		var mx := max_level(save); var ex := {"catchUpTo": mx} if SC["newCharStart"].get("mode") == "level1" and mx > 1 else {}
		var ch := _new_char(save, p["species"], p["grade"], start_level(save), ex)
		if rep != null: save["roster"].erase(rep)
		save["roster"].append(ch); p["state"] = "kept"; p["keptUid"] = ch["uid"]
		if p["mythic"]: save["collection"][p["species"]] = int(save["collection"].get(p["species"], 0)) + 1
		_prune(save)
		return {"ok": true, "action": "keep", "char": ch.duplicate(), "replaced": rep["uid"] if rep != null else null})

func feed_all(save: Dictionary, at_gate: bool, op = null) -> Dictionary:
	return _op(save, op, func():
		var l := pending(save); var oz := 0
		for p in l: var r := resolve(save, p["id"], "feed", at_gate); if r["ok"]: oz += int(r["oz"])
		return {"ok": true, "count": l.size(), "oz": oz})

func _prune(save: Dictionary) -> void:
	var l: Array = save["pulls"]["pending"]; var done := l.filter(func(p): return p["state"] != "pending")
	for i in maxi(0, done.size() - 30): l.erase(done[i])

# ---------------------------------------------------------------- ölüm
func death_loss(save: Dictionary, zone_id: String, protected_run: bool) -> Dictionary:
	var lost := empty_counts(); var bag: Dictionary = save["cores"]["bag"]; var n := _sum(bag); var p: float = 0.0 if protected_run else float(SC["deathLoss"].get(zone_id, 0))
	if n == 0 or p <= 0: return {"lost": lost, "k": 0}
	save["pulls"]["deaths"] = int(save["pulls"].get("deaths", 0)) + 1
	var rng := EdinRng.new(mix_seed([save["seed"], "death", save["pulls"]["deaths"]])); var x := n * p; var base := int(floor(x)); var k := mini(n, base + (1 if rng.next() < x - base else 0)); var pool := []
	for t in SC["order"]: for i in int(bag[t]): pool.append(t)
	for i in k: var t: String = pool.pop_at(rng.int_range(0, pool.size() - 1)); bag[t] = int(bag[t]) - 1; lost[t] = int(lost[t]) + 1
	return {"lost": lost, "k": k}
