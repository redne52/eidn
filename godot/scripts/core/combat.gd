# Edin — sıra tabanlı savaş motoru v2, game/src/core/combat.js'in BİREBİR GDScript portu.
# Saf mantık: düğüm/sahne yok. Bütün sayılar rules.json'dan. Aynı tohum + aynı seçimler → JS ile aynı olaylar
# (tests/fixture_battles.json ile olay olay doğrulanır). Formül değiştirmek YASAK; önce combat.js değişir.
class_name EdinCombat
extends RefCounted

const STAT_KEYS := ["hp", "atk", "def", "cev", "krit", "blok"]
const DOT_IDS := ["zehir", "kanama", "yanik"]
const GRADE_ORDER := ["C", "B", "A", "S"]
const MOVES := ["quick", "heavy"]
const STATUS_NAMES := {"zehir": "Zehir", "kanama": "Kanama", "yanik": "Yanık", "sersem": "Sersem", "yavas": "Yavaş",
	"zayif": "Zayıf", "kalkan": "Siper", "yansitma": "Yansıtma", "bandaj": "Bandaj", "ofke": "Öfke"}
const MOVE_NAMES := {"quick": "Hızlı vuruş", "heavy": "Ağır vuruş", "guard": "Savunma", "finisher": "Bitirici", "counter": "Karşı saldırı"}

var R: Dictionary

func _init(rules: Dictionary) -> void:
	R = rules

func C() -> Dictionary: return R["constants"]
func K() -> Dictionary: return R["combat2"]

static func jround(x: float) -> float: return floor(x + 0.5)  # JS Math.round

static func _g(d, key, def = null):
	if d is Dictionary and d.has(key) and d[key] != null: return d[key]
	return def

# ---------------------------------------------------------------- yardımcılar
func find_monster_def(id: String) -> Variant:
	for z in R["zones"]:
		if z.get("guardian") and z["guardian"]["id"] == id: return {"def": z["guardian"], "guardian": true, "zone": z}
		for m in z["monsters"]:
			if m["id"] == id: return {"def": m, "guardian": false, "zone": z}
	return null

func _level_stats(base: Dictionary, growth: Dictionary, level: int) -> Dictionary:
	var s := {}
	for k in STAT_KEYS: s[k] = float(base[k]) + float(growth[k]) * (level - 1)
	return s

func _grade_at_least(g, min_g) -> bool:
	return GRADE_ORDER.find(g if g else "C") >= GRADE_ORDER.find(min_g if min_g else "C")

func playable_ids() -> Array:
	return R["creatures"].keys().filter(func(k): return not R["creatures"][k].get("legacy", false))

func unlocked_chains(id: String, level: int, grade) -> Array:
	var def = R["creatures"].get(id)
	if def == null: return []
	var lv: Array = _g(C(), "chainUnlockLevels", [1, 5, 10])
	var out := []
	var chains: Array = def.get("chains", [])
	for i in chains.size():
		var need = lv[i] if i < lv.size() and lv[i] != null else 99
		if level >= need and _grade_at_least(grade, chains[i].get("minGrade")): out.append(chains[i])
	return out

# ---------------------------------------------------------------- dövüşçü
## make_combatant({kind, id, level, grade?, mods?, hp?, name?, status?})
func make_combatant(opts: Dictionary) -> Dictionary:
	var id: String = opts["id"]
	var level: int = int(opts.get("level", 1))
	var kind: String = opts.get("kind", "monster")
	var stats := {}
	var name = null; var role = null; var status = null
	var grade = opts.get("grade")
	var skills := {"passive": null, "chains": [], "finisher": null}
	if kind == "creature":
		var def = R["creatures"].get(id)
		assert(def != null, "Bilinmeyen yaratık: " + id)
		if not grade: grade = "C"
		var g: Dictionary = R["grades"][grade]
		stats = _level_stats(def["base"], def["growth"], level)
		stats["hp"] *= g["statMult"]
		stats["atk"] *= g["statMult"]
		name = def["name"]; role = def.get("role")
		skills["passive"] = def.get("passive")
		var fb = _g(_g(skills["passive"], "effect"), "flatBlok")
		if fb: stats["blok"] += fb
		skills["chains"] = unlocked_chains(id, level, grade)
		skills["finisher"] = def.get("finisher")
		var mods = opts.get("mods")
		if mods: for k in mods: if stats.has(k): stats[k] *= mods[k]
	else:
		var found = find_monster_def(id)
		var t: Dictionary = R["monsterTemplate"]
		stats = _level_stats(t["base"], t["growth"], level)
		var mods := {}
		if found and found["def"].get("mods"): mods.merge(found["def"]["mods"], true)
		if opts.get("mods"): mods.merge(opts["mods"], true)
		for k in mods: if stats.has(k): stats[k] *= mods[k]
		if found:
			name = found["def"]["name"]; status = found["def"].get("status")
			skills["finisher"] = found["def"].get("finisher")
			if found["guardian"]: kind = "guardian"
		else:
			name = opts.get("name", "Canavar"); status = opts.get("status")
			skills["finisher"] = {"id": "canavar_imza", "name": "Vahşi Darbe"}
	for k in STAT_KEYS: stats[k] = jround(stats[k] * 10.0) / 10.0
	var max_hp := jround(stats["hp"])
	var hp = opts.get("hp")
	return {
		"id": id, "name": name, "kind": kind, "level": level, "grade": grade, "role": role, "monsterStatus": status,
		"stats": stats, "maxHp": max_hp, "hp": min(float(hp), max_hp) if hp != null else max_hp,
		"statuses": [], "cooldowns": {}, "skills": skills,
		"points": 0, "history": [], "guarding": false, "raged": false,
		"telegraph": null, "intent": null,
	}

# ---------------------------------------------------------------- durumlar
func _status(f: Dictionary, sid: String) -> Variant:
	for s in f["statuses"]: if s["id"] == sid: return s
	return null
func _add_status(f: Dictionary, sid: String, turns, value = null) -> void:
	var ex = _status(f, sid)
	if ex: ex["turns"] = turns; ex["value"] = value
	else: f["statuses"].append({"id": sid, "turns": turns, "value": value})
func _remove_status(f: Dictionary, sid: String) -> void:
	f["statuses"] = f["statuses"].filter(func(s): return s["id"] != sid)

func eff_cev(f: Dictionary) -> float:
	var s = _status(f, "yavas")
	return f["stats"]["cev"] * (s["value"] if s else 1.0)
func eff_atk(f: Dictionary, b: Dictionary) -> float:
	var a: float = f["stats"]["atk"]
	var w = _status(f, "zayif"); if w: a *= w["value"]
	if f["kind"] == "guardian" and f["hp"] < f["maxHp"] * R["ai"]["guardianRageBelowHp"]: a *= R["ai"]["guardianRageAtkMult"]
	if b["tutorial"] and is_same(f, b["enemy"]): a *= R["ai"]["tutorialFirstFightMonsterAtkMult"]
	return a
func crit_chance(f: Dictionary) -> float: var k: float = f["stats"]["krit"]; return min(C()["chanceCap"], k / (k + 100.0))
func block_chance(f: Dictionary) -> float: var v: float = f["stats"]["blok"]; return min(C()["chanceCap"], v / (v + 100.0))
func dodge_chance(dfn: Dictionary, att: Dictionary) -> float:
	var d := eff_cev(dfn); var a := eff_cev(att)
	return min(C()["dodgeCap"], d / (d + a + 100.0))
static func base_damage(atk: float, def: float) -> float: return atk * 100.0 / (100.0 + def)

func _heal_mult(b) -> float: return C()["fatigueHealMult"] if b["turn"] >= C()["fatigueTurn"] else 1.0
func _fatigue_mult(b) -> float:
	var c := C()
	return 1.0 + c["fatigueDamagePerTurn"] * (b["turn"] - c["fatigueTurn"] + 1) if b["turn"] >= c["fatigueTurn"] else 1.0

func _side(b: Dictionary, f: Dictionary) -> String: return "player" if is_same(f, b["player"]) else "enemy"
func _other(b: Dictionary, f: Dictionary) -> Dictionary: return b["enemy"] if is_same(f, b["player"]) else b["player"]

# ---------------------------------------------------------------- zincirler
func _chain_progress(f: Dictionary) -> Array:
	var h: Array = f["history"]
	var out := []
	for ch in f["skills"]["chains"]:
		var seq: Array = ch["seq"]
		var step := 0
		var k: int = min(seq.size() - 1, h.size())
		while k > 0:
			var ok := true
			for i in k:
				if h[h.size() - k + i] != seq[i]: ok = false; break
			if ok: step = k; break
			k -= 1
		out.append({"chain": ch, "step": step})
	return out

func combo_hints(b: Dictionary, who := "player") -> Array:
	var out := []
	for p in _chain_progress(b[who]):
		var seq: Array = p["chain"]["seq"]
		out.append({"chainId": p["chain"]["id"], "name": p["chain"]["name"], "step": p["step"], "len": seq.size(),
			"next": seq[p["step"]] if p["step"] < seq.size() else null, "seq": seq.duplicate()})
	return out

func _completing_chain(f: Dictionary, move: String) -> Variant:
	var h: Array = f["history"].duplicate(); h.append(move)
	for ch in f["skills"]["chains"]:
		var seq: Array = ch["seq"]; var n := seq.size()
		if h.size() < n: continue
		var ok := true
		for i in n:
			if h[h.size() - n + i] != seq[i]: ok = false; break
		if ok: return ch
	return null

# ---------------------------------------------------------------- savaş
func start_battle(player: Dictionary, enemy: Dictionary, opts := {}) -> Dictionary:
	var b := {
		"turn": 0, "player": player, "enemy": enemy,
		"belt": (opts.get("belt", {}) as Dictionary).duplicate(),
		"tutorial": bool(opts.get("tutorial", false)),
		"rng": opts["rng"] if opts.get("rng") else EdinRng.new(),
		"over": false, "winner": null, "log": [],
		"lastPlayerChoice": null, "fatigueAnnounced": false,
	}
	_plan_enemy(b)
	return b

func can_use(b: Dictionary, action: String, item_id = null) -> bool:
	var p: Dictionary = b["player"]
	if b["over"]: return false
	match action:
		"quick", "heavy", "guard": return true
		"finisher": return p["points"] >= K()["moves"]["finisher"]["minPoints"]
		"flee": return p["kind"] == "creature"
		"item":
			var it = R["items"].get(item_id) if item_id != null else null
			return it != null and it.get("beltAllowed", true) != false and int(b["belt"].get(item_id, 0)) > 0
	return false

func auto_choice(b: Dictionary) -> Dictionary: return _decide(b, b["player"], b["enemy"])

func _decide(b: Dictionary, f: Dictionary, foe: Dictionary) -> Dictionary:
	var mx: int = K()["maxPoints"]
	if foe["telegraph"] and is_same(f, b["player"]): return {"action": "guard"}
	var prog := _chain_progress(f)
	for p in prog:
		if p["step"] == p["chain"]["seq"].size() - 1: return {"action": p["chain"]["seq"][p["step"]]}
	if f["points"] >= mx: return {"action": "finisher"}
	if f["points"] >= 3:
		var mult: float = K()["finisherBase"] + K()["finisherPerPoint"] * f["points"]
		if base_damage(f["stats"]["atk"], foe["stats"]["def"]) * mult * 0.9 >= foe["hp"]: return {"action": "finisher"}
	if prog.is_empty(): return {"action": "quick" if b["rng"].chance(0.5) else "heavy"}
	var best = prog[0]
	for p in prog: if p["step"] > best["step"]: best = p
	if best["step"] == 0:
		for p in prog:
			if _g(p["chain"].get("effect"), "healMaxHp"):
				if f["hp"] < f["maxHp"] * 0.6: best = p
				break
	return {"action": best["chain"]["seq"][best["step"]]}

func _plan_enemy(b: Dictionary) -> void:
	var e: Dictionary = b["enemy"]; var k := K()
	e["telegraph"] = null; e["intent"] = null
	if b["over"]: return
	if _status(e, "sersem"): e["intent"] = "stunned"; return
	if e["kind"] == "creature":
		var ch := _decide(b, e, b["player"])
		e["intent"] = "quick" if ch["action"] == "guard" else ch["action"]
		return
	var at = _g(k["enemy"]["finisherAt"], e["kind"], k["enemy"]["finisherAt"]["monster"])
	if e["points"] >= at: e["intent"] = "finisher"; e["telegraph"] = "heavy"; return
	var tc: float
	if b["tutorial"]: tc = k["telegraphChanceTutorial"]
	elif e["kind"] == "guardian": tc = _g(k, "telegraphChanceGuardian", k["telegraphChance"])
	else: tc = k["telegraphChance"]
	if b["rng"].chance(tc): e["intent"] = "heavy"; e["telegraph"] = "heavy"; return
	e["intent"] = "quick"

func enemy_choose(b: Dictionary) -> Dictionary:
	return {"action": b["enemy"]["intent"] if b["enemy"]["intent"] else "quick"}

func _flee_chance(b: Dictionary) -> float:
	if b["enemy"]["kind"] == "guardian": return 0.25
	var p := eff_cev(b["player"]); var e := eff_cev(b["enemy"])
	return clamp(p / (p + e), 0.25, 0.75)

func _add_points(b, f, n, events: Array) -> void:
	if not n: return
	var before = f["points"]
	f["points"] = min(K()["maxPoints"], f["points"] + n)
	if f["points"] != before: events.append({"type": "points", "on": _side(b, f), "value": f["points"]})

func _strike(b: Dictionary, att: Dictionary, dfn: Dictionary, o: Dictionary, events: Array) -> Dictionary:
	var c := C(); var k := K(); var rng: EdinRng = b["rng"]
	var ev := {"type": "hit", "by": _side(b, att), "move": o["move"], "result": "normal", "dmg": 0}
	if o.get("name"): ev["name"] = o["name"]
	if o.get("chainId"): ev["chainId"] = o["chainId"]
	if not o.get("undodgeable", false):
		var dc: float = min(k["dodgeHardCap"], dodge_chance(dfn, att) * _g(o, "dodgeMult", 1.0) + _g(o, "dodgeAdd", 0.0))
		if rng.chance(dc): ev["result"] = "dodge"; events.append(ev); return ev
	var dmg: float = base_damage(eff_atk(att, b), dfn["stats"]["def"]) * rng.range_f(c["randMin"], c["randMax"]) * _g(o, "mult", 1.0)
	var blocked := false
	var cc: float = min(0.95, crit_chance(att) + (o.get("critBonus", 0) if o.get("critBonus") else 0))
	if o.get("forceCrit", false) or rng.chance(cc):
		dmg *= _g(_g(att["skills"]["passive"], "effect"), "critMult", c["critMult"]); ev["result"] = "crit"
	elif rng.chance(block_chance(dfn)):
		dmg *= c["blockMult"]; ev["result"] = "block"; blocked = true
	if dfn["guarding"]: dmg *= _g(o, "counterTaken", k["moves"]["guard"]["takenMult"])
	var sh = _status(dfn, "kalkan"); if sh: dmg *= sh["value"]
	dmg *= _fatigue_mult(b)
	dmg = max(c["minDamage"], jround(dmg))
	ev["dmg"] = dmg
	dfn["hp"] = max(0.0, dfn["hp"] - dmg)
	events.append(ev)
	var cnt = _g(_g(dfn["skills"]["passive"], "effect"), "counterOnBlockAtkMult")
	if blocked and cnt and dfn["hp"] > 0:
		var cd: float = max(c["minDamage"], jround(eff_atk(dfn, b) * cnt * _fatigue_mult(b)))
		att["hp"] = max(0.0, att["hp"] - cd)
		events.append({"type": "hit", "by": _side(b, dfn), "move": "counter", "result": "normal", "dmg": cd, "name": dfn["skills"]["passive"]["name"], "passive": true})
	var rf = _status(dfn, "yansitma")
	if rf and dmg > 0 and att["hp"] > 0:
		var rd: float = max(c["minDamage"], jround(dmg * rf["value"]))
		att["hp"] = max(0.0, att["hp"] - rd)
		events.append({"type": "hit", "by": _side(b, dfn), "move": "counter", "result": "normal", "dmg": rd, "name": STATUS_NAMES["yansitma"], "passive": true})
	if att["kind"] != "creature" and att["monsterStatus"] and dfn["hp"] > 0:
		var ce: Dictionary = R["statusEffects"]["canavar_etkisi"]
		if rng.chance(ce["chance"]):
			var val: float = max(1.0, jround(eff_atk(att, b) * 0.3))
			_add_status(dfn, att["monsterStatus"], ce["turns"], val)
			events.append({"type": "status", "on": _side(b, dfn), "status": att["monsterStatus"], "turns": ce["turns"]})
	return ev

func _heal(b, f, amount: float, source, events: Array) -> void:
	var amt := jround(amount * _heal_mult(b))
	var before: float = f["hp"]
	f["hp"] = min(f["maxHp"], f["hp"] + amt)
	events.append({"type": "heal", "on": _side(b, f), "amount": f["hp"] - before, "source": source})

func _apply_effect(b, att, dfn, e: Dictionary, landed: bool, events: Array, scale := 1.0) -> void:
	if e.get("healMaxHp"): _heal(b, att, att["maxHp"] * e["healMaxHp"] * scale, "zincir", events)
	if e.get("shield"): _add_status(att, "kalkan", e["shield"]["turns"], e["shield"]["takenMult"]); events.append({"type": "status", "on": _side(b, att), "status": "kalkan", "turns": e["shield"]["turns"]})
	if e.get("reflect"): _add_status(att, "yansitma", e["reflect"]["turns"], e["reflect"]["value"]); events.append({"type": "status", "on": _side(b, att), "status": "yansitma", "turns": e["reflect"]["turns"]})
	if not landed or dfn["hp"] <= 0: return
	if e.get("poison"):
		var val: float = max(1.0, jround(eff_atk(att, b) * e["poison"]["perTurnAtkMult"] * scale))
		_add_status(dfn, "zehir", e["poison"]["turns"], val)
		events.append({"type": "status", "on": _side(b, dfn), "status": "zehir", "turns": e["poison"]["turns"]})
	if e.get("weaken"): _add_status(dfn, "zayif", e["weaken"]["turns"], e["weaken"]["atkMult"]); events.append({"type": "status", "on": _side(b, dfn), "status": "zayif", "turns": e["weaken"]["turns"]})
	if e.get("slow"): _add_status(dfn, "yavas", e["slow"]["turns"], e["slow"]["cevMult"]); events.append({"type": "status", "on": _side(b, dfn), "status": "yavas", "turns": e["slow"]["turns"]})
	if e.get("stunChance") and b["rng"].chance(e["stunChance"]):
		var st = R["statusEffects"]["sersem"]["turns"]
		_add_status(dfn, "sersem", st)
		events.append({"type": "status", "on": _side(b, dfn), "status": "sersem", "turns": st})

func _do_move(b, f, move: String, events: Array) -> void:
	var k := K(); var foe := _other(b, f)
	var mv: Dictionary = k["moves"][move]
	var ch = _completing_chain(f, move)
	var opt := {"move": move, "mult": mv["mult"], "dodgeMult": mv.get("dodgeMult"), "dodgeAdd": mv.get("dodgeAdd")}
	if ch:
		var e: Dictionary = ch.get("effect", {}) if ch.get("effect") else {}
		opt["mult"] *= k["chainBonusMult"] * _g(e, "damageMult", 1.0)
		opt["undodgeable"] = bool(e.get("undodgeable", false))
		opt["critBonus"] = e.get("critBonus", 0) if e.get("critBonus") else 0
		opt["name"] = ch["name"]; opt["chainId"] = ch["id"]
	var ev := _strike(b, f, foe, opt, events)
	_add_points(b, f, mv["points"], events)
	if ch:
		events.append({"type": "combo", "by": _side(b, f), "chainId": ch["id"], "name": ch["name"]})
		_apply_effect(b, f, foe, ch.get("effect", {}) if ch.get("effect") else {}, ev["result"] != "dodge", events)
		_add_points(b, f, k["chainExtraPoints"], events)
		f["history"] = []
	else:
		f["history"].append(move)
		if f["history"].size() > 6: f["history"].pop_front()

func _do_finisher(b, f, events: Array) -> void:
	var k := K(); var foe := _other(b, f); var pts = f["points"]
	var fin = f["skills"]["finisher"] if f["skills"]["finisher"] else {"id": "bitirici", "name": "Bitirici", "effect": {}}
	var e: Dictionary = fin.get("effect", {}) if fin.get("effect") else {}
	var mult: float
	if f["kind"] == "creature": mult = k["finisherBase"] + (k["finisherPerPoint"] + (e.get("perPointBonus", 0) if e.get("perPointBonus") else 0)) * pts
	else: mult = k["enemy"]["finisherBase"] + k["enemy"]["finisherPerPoint"] * pts
	f["points"] = 0
	events.append({"type": "points", "on": _side(b, f), "value": 0})
	events.append({"type": "finisher", "by": _side(b, f), "points": pts, "name": fin["name"], "id": fin.get("id")})
	var ev := _strike(b, f, foe, {"move": "finisher", "mult": mult, "undodgeable": k["moves"]["finisher"]["undodgeable"],
		"forceCrit": bool(e.get("critAtMax", false) and pts >= k["maxPoints"]), "name": fin["name"]}, events)
	var landed: bool = ev["result"] != "dodge"
	if e.get("poisonPerPoint") and landed and foe["hp"] > 0:
		var val: float = max(1.0, jround(eff_atk(f, b) * e["poisonPerPoint"] * pts))
		_add_status(foe, "zehir", e["poisonTurns"], val)
		events.append({"type": "status", "on": _side(b, foe), "status": "zehir", "turns": e["poisonTurns"]})
	if e.get("healPerPoint"): _heal(b, f, f["maxHp"] * e["healPerPoint"] * pts, fin.get("id"), events)
	if e.get("shieldPerPoint"):
		var v: float = max(0.4, 1.0 - e["shieldPerPoint"] * pts)
		_add_status(f, "kalkan", e["shieldTurns"], v)
		events.append({"type": "status", "on": _side(b, f), "status": "kalkan", "turns": e["shieldTurns"]})
	if f["kind"] != "creature" and f["monsterStatus"] and landed and foe["hp"] > 0:
		var ce: Dictionary = R["statusEffects"]["canavar_etkisi"]
		_add_status(foe, f["monsterStatus"], ce["turns"], max(1.0, jround(eff_atk(f, b) * 0.3)))
		events.append({"type": "status", "on": _side(b, foe), "status": f["monsterStatus"], "turns": ce["turns"]})
	f["history"] = []

func _use_item(b, f, item_id: String, events: Array) -> void:
	b["belt"][item_id] = int(b["belt"].get(item_id, 0)) - 1
	events.append({"type": "item", "itemId": item_id})
	var m: float = f["maxHp"]
	if item_id == "can_iksiri": _heal(b, f, m * 0.35, item_id, events)
	elif item_id == "bandaj":
		_remove_status(f, "kanama")
		_heal(b, f, m * 0.10, item_id, events)
		_add_status(f, "bandaj", 2, jround(m * 0.10))
		events.append({"type": "status", "on": _side(b, f), "status": "bandaj", "turns": 2})
	elif item_id == "panzehir":
		_remove_status(f, "zehir"); _remove_status(f, "yanik")
		_heal(b, f, m * 0.10, item_id, events)

func _act(b, f, action: String, events: Array) -> void:
	var foe := _other(b, f); var k := K()
	if action == "quick" or action == "heavy":
		if is_same(f, b["enemy"]) and foe["guarding"] and f["telegraph"]: _counter_attack(b, f, action, events); return
		_do_move(b, f, action, events); return
	if action == "finisher":
		if is_same(f, b["enemy"]) and foe["guarding"] and f["telegraph"]: _counter_attack(b, f, "finisher", events); return
		var mp = k["moves"]["finisher"].get("minPoints", 1); if not mp: mp = 1
		if f["points"] < mp: _do_move(b, f, "quick", events); return
		_do_finisher(b, f, events)

func _counter_attack(b, e, action: String, events: Array) -> void:
	var k := K(); var p: Dictionary = b["player"]; var cn: Dictionary = k["counter"]
	events.append({"type": "counter", "by": "player", "against": action})
	if action == "finisher":
		var pts = e["points"]; e["points"] = 0; e["history"] = []
		events.append({"type": "points", "on": "enemy", "value": 0})
		var fin = e["skills"]["finisher"]
		events.append({"type": "finisher", "by": "enemy", "points": pts, "name": fin["name"] if fin and fin.get("name") else "Bitirici", "id": fin.get("id") if fin else null, "countered": true})
		_strike(b, e, p, {"move": "finisher", "mult": k["enemy"]["finisherBase"] + k["enemy"]["finisherPerPoint"] * pts, "undodgeable": true, "counterTaken": cn["takenMult"]}, events)
	else:
		_strike(b, e, p, {"move": action, "mult": k["moves"][action]["mult"], "undodgeable": true, "counterTaken": cn["takenMult"]}, events)
		_add_points(b, e, k["moves"][action]["points"], events)
	if p["hp"] <= 0: return
	var ev := _strike(b, p, e, {"move": "counter", "mult": cn["strikeMult"], "undodgeable": true, "name": MOVE_NAMES["counter"]}, events)
	_add_points(b, p, cn["points"], events)
	if ev["result"] != "dodge" and e["hp"] > 0 and b["rng"].chance(cn["stunChance"]):
		var st = R["statusEffects"]["sersem"]["turns"]
		_add_status(e, "sersem", st)
		events.append({"type": "status", "on": "enemy", "status": "sersem", "turns": st})

func _end_of_turn(b, events: Array) -> void:
	for f in [b["player"], b["enemy"]]:
		if f["hp"] <= 0: continue
		for s in f["statuses"]:
			if DOT_IDS.has(s["id"]) and s["value"]:
				var d: float = max(1.0, jround(s["value"] * _fatigue_mult(b)))
				f["hp"] = max(0.0, f["hp"] - d)
				events.append({"type": "dot", "on": _side(b, f), "status": s["id"], "dmg": d})
			elif s["id"] == "bandaj" and s["value"]:
				_heal(b, f, s["value"], "bandaj", events)
		var regen = _g(_g(f["skills"]["passive"], "effect"), "regenMaxHpPerTurn")
		if regen and f["hp"] > 0 and f["hp"] < f["maxHp"]: _heal(b, f, f["maxHp"] * regen, f["skills"]["passive"]["id"], events)
	for f in [b["player"], b["enemy"]]:
		for s in f["statuses"]: if s["id"] != "sersem": s["turns"] -= 1
		f["statuses"] = f["statuses"].filter(func(s): return s["turns"] > 0)
		f["guarding"] = false

func _check_end(b, events: Array) -> bool:
	var p_dead: bool = b["player"]["hp"] <= 0; var e_dead: bool = b["enemy"]["hp"] <= 0
	if not p_dead and not e_dead: return false
	b["over"] = true
	b["winner"] = "enemy" if p_dead else "player"
	b["enemy"]["telegraph"] = null
	events.append({"type": "end", "winner": b["winner"]})
	return true

## play_turn(battle, {action, itemId?}) -> Array[olay]
func play_turn(b: Dictionary, choice = null) -> Array:
	if b["over"]: return []
	var events := []
	var c := C()
	b["turn"] += 1
	choice = (choice as Dictionary).duplicate() if choice else {}
	if not choice.get("action"): choice = auto_choice(b)
	if not can_use(b, choice["action"], choice.get("itemId")): choice = {"action": "quick"}
	var p: Dictionary = b["player"]; var e: Dictionary = b["enemy"]
	var ec := enemy_choose(b)
	b["lastPlayerChoice"] = choice.duplicate()
	if e["telegraph"]: events.append({"type": "telegraph", "on": "enemy", "move": e["telegraph"], "intent": e["intent"]})
	if b["turn"] == c["fatigueTurn"] and not b["fatigueAnnounced"]: b["fatigueAnnounced"] = true; events.append({"type": "fatigue"})
	if choice["action"] in ["finisher", "item", "flee"]: p["history"] = []
	p["guarding"] = choice["action"] == "guard"
	if p["guarding"]: events.append({"type": "defend", "by": "player"})
	if e["kind"] == "guardian" and not e["raged"] and e["hp"] < e["maxHp"] * R["ai"]["guardianRageBelowHp"]:
		e["raged"] = true; events.append({"type": "status", "on": "enemy", "status": "ofke", "turns": 99})
	if choice["action"] == "flee":
		var ok: bool = b["rng"].chance(_flee_chance(b))
		events.append({"type": "flee", "ok": ok})
		if ok:
			b["over"] = true; b["winner"] = "fled"; e["telegraph"] = null
			events.append({"type": "end", "winner": "fled"}); b["log"].append_array(events); return events
	if choice["action"] == "item": _use_item(b, p, choice["itemId"], events)
	var pc := eff_cev(p); var ecv := eff_cev(e)
	var first: String
	if choice["action"] == "item": first = "player"
	elif pc > ecv: first = "player"
	elif pc < ecv: first = "enemy"
	else: first = "player" if b["rng"].chance(0.5) else "enemy"
	events.append({"type": "order", "first": first})
	var seq := [[p, choice["action"]], [e, ec["action"]]] if first == "player" else [[e, ec["action"]], [p, choice["action"]]]
	for pair in seq:
		var f: Dictionary = pair[0]
		if f["hp"] <= 0 or _other(b, f)["hp"] <= 0: continue
		if _status(f, "sersem"): _remove_status(f, "sersem"); events.append({"type": "stun", "on": _side(b, f)}); continue
		_act(b, f, pair[1], events)
	if not _check_end(b, events):
		_end_of_turn(b, events)
		_check_end(b, events)
	if not b["over"]: _plan_enemy(b)
	else: e["telegraph"] = null
	b["log"].append_array(events)
	return events

func smart_policy(b: Dictionary) -> Dictionary: return auto_choice(b)
