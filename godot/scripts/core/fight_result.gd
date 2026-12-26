# Edin — Savaş başlatma/bitirme → kayıt (v3 biçimi). game/src/core/world.js startFight/finishFight/applyDeath portu.
# Saf mantık; kayıt sözlüğünü (toSave biçimi) yerinde günceller. finish() idempotenttir (aynı savaş ikinci kez ödül vermez).
# Bekçi ödülü (bölge açma, tablet), çekirdek düşmesi/kaybı ve eski yumurta çatlaması dahildir (cores.gd).
class_name EdinFightResult
extends RefCounted

var R: Dictionary
var cb: EdinCombat
func cores() -> EdinCores: return EdinCores.new(R, self)   # durumsuz: tutulmaz, döngüsel başvuru olmasın

func _init(rules: Dictionary) -> void:
	R = rules
	cb = EdinCombat.new(rules)

func C() -> Dictionary: return R["constants"]

static func oz_to_next(level: int) -> int:
	return int(EdinCombat.jround(100.0 * pow(level, 1.6) / 10.0)) * 10

func level_diff_info(player_level: int, monster_level: int) -> Dictionary:
	var diff := monster_level - player_level
	for row in R["levelDiff"]:
		if diff >= row["minDiff"]: return {"mult": row["mult"], "color": row["color"], "diff": diff}
	var last = R["levelDiff"][-1]
	return {"mult": last["mult"], "color": last["color"], "diff": diff}

func zone(id: String) -> Dictionary:
	for z in R["zones"]: if z["id"] == id: return z
	return {}

# ---- aktif karakter (v3: roster + creature aynası) ----
func active(save: Dictionary) -> Dictionary: return save["creature"]
func _sync_roster(save: Dictionary) -> void:
	var c: Dictionary = save["creature"]
	for r in save.get("roster", []):
		if r.get("uid") == save.get("activeUid"):
			for k in ["level", "oz", "hp", "woundedLeft"]: r[k] = c.get(k)

func max_hp(save: Dictionary) -> float:
	var c := active(save)
	var cmb := cb.make_combatant({"kind": "creature", "id": c["id"], "level": int(c["level"]), "grade": c["grade"]})
	if save.has("gear"): EdinGear.apply(R, cmb, save)   # ekipmanın canı da sayılır (ekipmansız kayıtta değişmez)
	var hm := EdinEtki.hp_mult(R, save); return cmb["maxHp"] if hm == 1.0 else EdinCombat.jround(cmb["maxHp"] * hm)   # iniş kutları/bedelleri

func oz_multiplier(save: Dictionary) -> float:
	return (5.0 if save.get("settings", {}).get("testOz", false) else 1.0) * float(C().get("debugOzMult", 1))

func belt_map(save: Dictionary) -> Dictionary:
	var m := {}
	for p in save.get("belt", []):
		if p and p["count"] > 0: m[p["itemId"]] = int(m.get(p["itemId"], 0)) + int(p["count"])
	return m

## Savaşı başlatır. monster: {typeId, level, isGuardian, rare, name?}
func start(save: Dictionary, monster: Dictionary, rng: EdinRng) -> Dictionary:
	var tutorial: bool = not save["flags"].get("firstFightDone", false)
	var bf: Dictionary = save.get("buffs", {"atk": 0, "fights": 0})
	var mods = {"atk": 1.0 + bf["atk"]} if bf.get("fights", 0) > 0 and bf.get("atk", 0) else null
	var c := active(save)
	var popts := {"kind": "creature", "id": c["id"], "level": int(c["level"]), "grade": c["grade"], "hp": c["hp"]}
	if mods: popts["mods"] = mods
	var player := cb.make_combatant(popts)
	if save.has("gear"): EdinGear.apply(R, player, save)   # Adım 4: ekipman bonusları (combat.gd değişmez)
	var enemy := cb.make_combatant({"kind": "guardian" if monster.get("isGuardian", false) else "monster", "id": monster["typeId"], "level": int(monster["level"])})
	save["stats"]["fights"] = int(save["stats"].get("fights", 0)) + 1
	var b := cb.start_battle(player, enemy, {"rng": rng, "tutorial": tutorial, "belt": belt_map(save)})
	b["monster"] = monster
	return b

func _sync_belt_after(save: Dictionary, battle: Dictionary) -> void:
	var left: Dictionary = battle.get("belt", {}).duplicate()
	var belt: Array = save["belt"]
	for i in belt.size():
		var p = belt[i]
		if not p: continue
		var have := int(left.get(p["itemId"], 0))
		var keep: int = min(int(p["count"]), have)
		left[p["itemId"]] = have - keep
		belt[i] = {"itemId": p["itemId"], "count": keep} if keep > 0 else null

func _bag_count(save: Dictionary) -> int:
	var n := 0
	for k in save["bag"]: if save["bag"][k] > 0: n += 1
	for e in save.get("eggs", []): if not e.get("bonded", false): n += 1
	return n

func _add_to_bag(save: Dictionary, item_id: String, n: int) -> bool:
	var bag: Dictionary = save["bag"]
	var has: bool = int(bag.get(item_id, 0)) > 0
	if not has and _bag_count(save) >= int(C()["bagSlots"]): return false
	var room: int = int(C()["bagStack"]) - int(bag.get(item_id, 0))
	if room <= 0: return false
	bag[item_id] = int(bag.get(item_id, 0)) + min(n, room)
	return true

## Savaş bittiğinde. forced_drops: test için JS'in düşürdüğü eşyalar (null → rng ile atılır).
func finish(save: Dictionary, battle: Dictionary, zone_id: String, rng: EdinRng, forced_drops = null) -> Dictionary:
	if battle.get("_finished", false): return battle["_result"]
	battle["_finished"] = true
	var m: Dictionary = battle["monster"]
	var winner = battle["winner"]
	_sync_belt_after(save, battle)
	save["flags"]["firstFightDone"] = true
	var bf: Dictionary = save["buffs"]
	if bf.get("fights", 0) > 0:
		bf["fights"] -= 1
		if bf["fights"] <= 0: save["buffs"] = {"atk": 0, "fights": 0}
	var result := {"winner": winner, "oz": 0, "sekel": 0, "drops": [], "color": null, "absorb": null, "cores": [], "unlocked": null, "hatched": null, "unsupported": []}
	var c := active(save)
	var st: Dictionary = save["stats"]
	if winner == "player":
		c["hp"] = max(1.0, EdinCombat.jround(battle["player"]["hp"]))
		var z := zone(zone_id)
		var ld := level_diff_info(int(c["level"]), int(m["level"]))
		result["color"] = ld["color"]
		var oz: float = (10 + 5 * int(m["level"])) * ld["mult"] * z["ozMult"] * oz_multiplier(save)
		if m.get("isGuardian", false): oz *= C()["guardianOzMult"]
		oz = EdinCombat.jround(oz)
		save["carriedOz"] = save["carriedOz"] + oz
		st["ozGained"] = st.get("ozGained", 0) + oz
		result["oz"] = oz
		var kind := "guardian" if m.get("isGuardian", false) else ("rare" if m.get("rare", false) else "normal")
		result["absorb"] = {"kind": kind, "oz": oz, "dur": R["absorbFx"]["durations"].get(kind, 1)}
		var sekel: float = EdinCombat.jround((float(C().get("sekelPerKillBase", 2)) + int(m["level"])) * z["ozMult"])
		if m.get("isGuardian", false): sekel = C()["guardianSekel"].get(m["typeId"], sekel)
		save["sekel"] = save["sekel"] + sekel
		result["sekel"] = sekel
		st["wins"] = st.get("wins", 0) + 1
		if ld["color"] != "gri": _heat_egg(save, result)
		var gd: Dictionary = save.get("guardians", {}).get(m["typeId"], {}) if m.get("isGuardian", false) else {}
		if m.get("rare", false) or m.get("isGuardian", false): result["cores"] = cores().roll_drops(save, m, zone_id, m.get("isGuardian", false) and not gd.get("defeated", false), rng)
		if not m.get("isGuardian", false):
			if forced_drops != null:
				for it in forced_drops: _add_to_bag(save, it, 1); result["drops"].append(it)
			else:
				for it in R["drops"]["itemDropChance"]:
					if rng.chance(R["drops"]["itemDropChance"][it]) and _add_to_bag(save, it, 1): result["drops"].append(it)
		else: _guardian_reward(save, m, z, not gd.get("defeated", false), result)
		var lvl := int(c["level"])
		if lvl < int(R["meta"]["maxLevel"]) and c["oz"] + save["carriedOz"] >= oz_to_next(lvl) and save["flags"].get("lastHint") != "levelReady":
			save["flags"]["lastHint"] = "levelReady"
	elif winner == "fled":
		c["hp"] = max(1.0, EdinCombat.jround(battle["player"]["hp"]))
		st["flees"] = st.get("flees", 0) + 1
		# kaçış: oyuncu canavardan 4 birim uzağa itilir (world.js ile aynı), bölge sınırında kırpılır
		var loc = save.get("location")
		if loc is Dictionary and m.has("pos"):
			var dx: float = loc["x"] - m["pos"]["x"]; var dz: float = loc["z"] - m["pos"]["z"]
			var l: float = sqrt(dx * dx + dz * dz); if l == 0: l = 1.0
			var sz: Array = zone(zone_id)["size"]
			loc["x"] = clamp(loc["x"] + dx / l * 4.0, 0.5, sz[0] - 0.5)
			loc["z"] = clamp(loc["z"] + dz / l * 4.0, 0.5, sz[1] - 0.5)
	else:
		st["losses"] = st.get("losses", 0) + 1
		result["lost"] = _apply_death(save, zone_id, result)
	_sync_roster(save)
	battle["_result"] = result
	return result

func _heat_egg(save: Dictionary, result: Dictionary) -> void:
	for e in save.get("eggs", []):
		if e.get("uid") == save.get("incubatingEggId") and not e.get("hatched", false):
			e["heat"] = e.get("heat", 0) + 1
			if e["heat"] >= R["eggHatchWins"][e["grade"]]:   # eski yumurta: derecesi korunarak bekleyen açılış sonucu olur
				save["eggs"].erase(e); save["incubatingEggId"] = null
				for o in save["eggs"]: if not o.get("hatched", false): save["incubatingEggId"] = o["uid"]; break
				var p := cores().add_pending(save, {"species": e["species"], "grade": e["grade"], "mythic": false}, "egg"); p["eggUid"] = e["uid"]; result["hatched"] = p["id"]
			return

## Bekçi: ilk yenilişte sıradaki bölge açılır ve kader tableti kazanılır; bekçi respawnSeconds sonra döner (world.js guardianReward)
func _guardian_reward(save: Dictionary, m: Dictionary, z: Dictionary, first: bool, result: Dictionary) -> void:
	if first:
		var zs: Array = R["zones"]
		for i in zs.size():
			if zs[i]["guardian"]["id"] == m["typeId"] and i + 1 < zs.size() and not zs[i + 1]["id"] in save["unlockedZones"]: save["unlockedZones"].append(zs[i + 1]["id"]); result["unlocked"] = zs[i + 1]["id"]
		save["tablets"].append(m["typeId"])
	result["first"] = first
	if not save.get("guardians") is Dictionary: save["guardians"] = {}
	save["guardians"][m["typeId"]] = {"defeated": true, "respawnLeft": z["guardian"].get("respawnSeconds", 600)}

func _apply_death(save: Dictionary, zone_id: String, result: Dictionary) -> float:
	EdinGear.on_death(R, save)   # Adım 4: kuşanılı eşyaların dayanıklılığı azalır (ekipmansız kayıtta etkisiz)
	var z := zone(zone_id)
	var protected_run: bool = int(save.get("runsCompleted", 0)) < int(C().get("freeRunsWithoutLoss", 3))
	var rate: float = 0.0 if protected_run else float(z.get("lossOnDeath", 0))
	var lost := EdinCombat.jround(save["carriedOz"] * rate)
	save["carriedOz"] -= lost
	var st: Dictionary = save["stats"]
	st["ozLost"] = st.get("ozLost", 0) + lost
	st["deaths"] = st.get("deaths", 0) + 1
	var c := active(save)
	c["woundedLeft"] = C()["woundedSeconds"]
	if save.get("cores") is Dictionary: result["coresLost"] = cores().death_loss(save, zone_id, protected_run)["lost"]
	arrive_at_gate(save)
	return lost

func _catch_up_mult(c: Dictionary) -> float:
	var ns: Dictionary = R["soulCores"].get("newCharStart", {})
	if ns.get("mode") != "level1" or not c.get("catchUpTo") or c["level"] >= c["catchUpTo"]: return 1.0
	return 1.0 + float(ns.get("catchUpBonus", 0.5))

func level_up_loop(save: Dictionary) -> void:
	var c := active(save)
	while int(c["level"]) < int(R["meta"]["maxLevel"]) and c["oz"] >= oz_to_next(int(c["level"])):
		c["oz"] -= oz_to_next(int(c["level"]))
		c["level"] = int(c["level"]) + 1
		c["hp"] = max_hp(save)

## Kapıya varış: taşınan öz yatırılır, seviye atlanır, can dolar, sefer biter (world.js arriveAtGate).
func arrive_at_gate(save: Dictionary) -> void:
	var c := active(save)
	var amount: float = save["carriedOz"]
	if amount > 0:
		c["oz"] = c["oz"] + EdinCombat.jround(amount * _catch_up_mult(c))
		save["carriedOz"] = 0
	EdinGear.rest(save)
	level_up_loop(save)
	if save.get("cores") is Dictionary and save["cores"].get("autoDeposit", true): cores().deposit(save, true)
	if C().get("gateFullHeal", false): c["hp"] = max_hp(save)
	if save.get("inRun", false):
		save["inRun"] = false
		save["runsCompleted"] = int(save.get("runsCompleted", 0)) + 1
	save["location"] = "gate"
	_sync_roster(save)
