# Edin — Kurallar (saf mantık, sahne/düğüm kullanmaz).
# Tek doğruluk kaynağı game/src/data/rules.json; buradaki kopya tools/sync_rules.sh ile eşitlenir.
# combat.js'teki stat formüllerinin birebir karşılığı; eşleşme tests/test_rules.gd ile kanıtlanır.
extends Node

const STAT_KEYS := ["hp", "atk", "def", "cev", "krit", "blok"]
const GRADE_ORDER := ["C", "B", "A", "S"]
var data: Dictionary = {}

func _init() -> void:
	load_rules("res://data/rules.json")

func load_rules(path: String) -> void:
	var f := FileAccess.open(path, FileAccess.READ)
	assert(f != null, "rules.json açılamadı: " + path)
	data = JSON.parse_string(f.get_as_text())

func c() -> Dictionary: return data["constants"]

func playable_ids() -> Array:
	return data["creatures"].keys().filter(func(k): return not data["creatures"][k].get("legacy", false))

func _round1(v: float) -> float:
	# JS Math.round(x*10)/10 ile aynı (yarımda yukarı yuvarlar)
	return floor(v * 10.0 + 0.5) / 10.0

func _grade_at_least(g, min_g) -> bool:
	return GRADE_ORDER.find(g if g else "C") >= GRADE_ORDER.find(min_g if min_g else "C")

func unlocked_chains(id: String, level: int, grade: String) -> Array:
	var def: Dictionary = data["creatures"].get(id, {})
	var lv: Array = c().get("chainUnlockLevels", [1, 5, 10])
	var out := []
	var chains: Array = def.get("chains", [])
	for i in chains.size():
		var need = lv[i] if i < lv.size() else 99
		if level >= need and _grade_at_least(grade, chains[i].get("minGrade")):
			out.append(chains[i])
	return out

## combat.js makeCombatant({kind:'creature'}) stat bölümü
func creature_stats(id: String, level: int, grade := "C") -> Dictionary:
	var def: Dictionary = data["creatures"][id]
	var g: Dictionary = data["grades"][grade]
	var s := {}
	for k in STAT_KEYS:
		s[k] = float(def["base"][k]) + float(def["growth"][k]) * (level - 1)
	s["hp"] *= g["statMult"]
	s["atk"] *= g["statMult"]
	var p = def.get("passive")
	if p and p.get("effect", {}).has("flatBlok"):
		s["blok"] += p["effect"]["flatBlok"]
	for k in STAT_KEYS: s[k] = _round1(s[k])
	s["maxHp"] = floor(s["hp"] + 0.5)
	return s

func crit_chance(krit: float) -> float: return min(c()["chanceCap"], krit / (krit + 100.0))
func block_chance(blok: float) -> float: return min(c()["chanceCap"], blok / (blok + 100.0))
func dodge_chance(def_cev: float, att_cev: float) -> float:
	return min(c()["dodgeCap"], def_cev / (def_cev + att_cev + 100.0))
func base_damage(atk: float, def: float) -> float: return atk * 100.0 / (100.0 + def)
