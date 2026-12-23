# Edin — Toplama, yemek, kamp ateşi, dükkân, sandık ve görev kuralları. Saf mantık (düğüm/sahne yok).
# Toplama/yemek/pişirme/dükkân kuralları game/src/core/world.js ile aynıdır; sayılar rules.json'dadır.
# Keşif kaydı: save["kesif"] = {yer: [], tablet: [], sandik: [], anahtar: bool, yatirdi: bool, gorev: int}
class_name EdinCamp
extends RefCounted

static func _i(d: Dictionary, k: String) -> int: return int(d.get(k, 0))
static func _kinds(d: Dictionary) -> int:
	var n := 0
	for k in d: if d[k] > 0: n += 1
	return n

static func ensure(save: Dictionary) -> Dictionary:
	for k in ["food", "resources", "camps", "nodes", "bag"]: if not save.get(k) is Dictionary: save[k] = {}
	if not save.get("kesif") is Dictionary: save["kesif"] = {}
	var d: Dictionary = save["kesif"]
	for k in ["yer", "tablet", "sandik"]: if not d.get(k) is Array: d[k] = []
	for k in ["anahtar", "yatirdi"]: d[k] = bool(d.get(k, false))
	d["gorev"] = int(d.get("gorev", 0))
	return d

# ---------------------------------------------------------------- kaynak
static func resource_room(R: Dictionary, save: Dictionary, type: String) -> int:
	var inv: Dictionary = R["inventory"]; var have := _i(save["resources"], type)
	if have <= 0 and _kinds(save["resources"]) >= int(inv["resourceSlots"]): return 0
	return maxi(0, int(inv["resourceStack"]) - have)

static func food_room(R: Dictionary, save: Dictionary, id: String) -> int:
	var inv: Dictionary = R["inventory"]; var have := _i(save["food"], id)
	if have <= 0 and _kinds(save["food"]) >= int(inv["foodSlots"]): return 0
	return maxi(0, int(inv["foodStack"]) - have)

static func node_ready(save: Dictionary, id: String) -> bool:
	return not save["nodes"].has(id) or save["nodes"][id] == null or float(save.get("clock", 0)) >= float(save["nodes"][id])

## Toplar; toplanan adet (0: olmadı)
static func gather(R: Dictionary, save: Dictionary, id: String, type: String) -> int:
	if not node_ready(save, id): return 0
	var t: Dictionary = R["resources"]["types"][type]; var amt := mini(int(t.get("yield", 1)), resource_room(R, save, type))
	if amt <= 0: return 0
	save["resources"][type] = _i(save["resources"], type) + amt
	save["nodes"][id] = float(save.get("clock", 0)) + float(t.get("respawnSeconds", 240))
	return amt

# ---------------------------------------------------------------- yemek ve pişirme
static func edibles(R: Dictionary, save: Dictionary) -> Array:
	var out := []
	for id in save["food"]: if save["food"][id] > 0 and R["recipes"]["list"].has(id):
		var r: Dictionary = R["recipes"]["list"][id]; out.append({"id": id, "kind": "food", "name": r["name"], "count": int(save["food"][id]), "heal": float(r["heal"]), "buff": r.get("buff")})
	for id in save["resources"]: if save["resources"][id] > 0 and R["resources"]["types"].get(id, {}).has("edible"):
		var t: Dictionary = R["resources"]["types"][id]; out.append({"id": id, "kind": "resource", "name": t["name"], "count": int(save["resources"][id]), "heal": float(t["edible"]["heal"]), "buff": null})
	return out

## Eksik cana en uygun yemek: taşmadan en çok dolduran; hepsi taşıyorsa en küçüğü. Güç veren yemek kendiliğinden yenmez.
static func best_food(R: Dictionary, save: Dictionary, missing: float) -> Variant:
	var fit = null; var small = null
	for e in edibles(R, save):
		if e["buff"] != null: continue
		if e["heal"] <= missing + 0.05 and (fit == null or e["heal"] > fit["heal"]): fit = e
		if small == null or e["heal"] < small["heal"]: small = e
	return fit if fit != null else small

static func eat(R: Dictionary, save: Dictionary, id: String, max_hp: float) -> Dictionary:
	for e in edibles(R, save):
		if e["id"] != id: continue
		var c: Dictionary = save["creature"]; var before: float = c["hp"]
		if before >= max_hp and e["buff"] == null: return {"ok": false, "why": "Canın zaten dolu."}
		var box: Dictionary = save["food"] if e["kind"] == "food" else save["resources"]
		box[id] = int(box[id]) - 1
		c["hp"] = minf(max_hp, EdinCombat.jround(before + max_hp * e["heal"]))
		if e["buff"] != null: save["buffs"] = {"atk": e["buff"]["atk"], "fights": e["buff"]["fights"]}
		return {"ok": true, "healed": c["hp"] - before, "buff": e["buff"], "name": e["name"]}
	return {"ok": false, "why": "Yemek yok."}

static func cooks_left(R: Dictionary, save: Dictionary, zone: String) -> int:
	return maxi(0, int(R["camps"]["cooksPerRunPerCamp"]) - int((save["camps"].get(zone, {}) as Dictionary).get("cooks", 0)))

static func can_cook(R: Dictionary, save: Dictionary, zone: String, id: String) -> String:   # "" ise olur
	if cooks_left(R, save, zone) <= 0: return "Bu seferde bu kampta daha fazla pişiremezsin."
	for k in R["recipes"]["list"][id]["needs"]: if _i(save["resources"], k) < int(R["recipes"]["list"][id]["needs"][k]): return "Malzemen yetmiyor."
	return "" if food_room(R, save, id) >= 1 else "Yemek torban dolu."

static func cook(R: Dictionary, save: Dictionary, zone: String, id: String) -> bool:
	if can_cook(R, save, zone, id) != "": return false
	var needs: Dictionary = R["recipes"]["list"][id]["needs"]
	for k in needs: save["resources"][k] = _i(save["resources"], k) - int(needs[k])
	save["food"][id] = _i(save["food"], id) + 1
	save["camps"][zone] = {"cooks": int((save["camps"].get(zone, {}) as Dictionary).get("cooks", 0)) + 1}
	return true

# ---------------------------------------------------------------- dükkân ve kemer
static func buy(R: Dictionary, save: Dictionary, id: String) -> String:
	var it: Dictionary = R["items"][id]; var price := int(it["price"])
	if int(save["sekel"]) < price: return "Yeterli şekelin yok."
	if not EdinFightResult.new(R)._add_to_bag(save, id, 1): return "Çantan dolu."
	save["sekel"] = int(save["sekel"]) - price
	fill_belt(R, save)
	return ""

## Kemeri çantadan doldurur; kemerde yeri olmayan eşya boş göze takılır
static func fill_belt(R: Dictionary, save: Dictionary) -> void:
	var belt: Array = save["belt"]; var bag: Dictionary = save["bag"]
	for id in R["items"]:
		var it: Dictionary = R["items"][id]
		if it.get("beltAllowed", true) == false or _i(bag, id) <= 0: continue
		var stack := int(it.get("pocketStack", 1)); var at := -1
		for i in belt.size(): if belt[i] and belt[i]["itemId"] == id: at = i
		if at < 0:
			at = belt.find(null)
			if at < 0: continue
			belt[at] = {"itemId": id, "count": 0}
		var n := mini(stack - int(belt[at]["count"]), _i(bag, id))
		if n > 0: belt[at]["count"] = int(belt[at]["count"]) + n; bag[id] = _i(bag, id) - n
		if int(belt[at]["count"]) <= 0: belt[at] = null

static func belt_count(save: Dictionary, id: String) -> int:
	var n := 0
	for p in save["belt"]: if p and p["itemId"] == id: n += int(p["count"])
	return n

# ---------------------------------------------------------------- sandık
## Sandık bir kez açılır. Dönen: {why} ya da {item, sekel, key}
static func open_chest(R: Dictionary, save: Dictionary, id: String, kind: String, rng: EdinRng) -> Dictionary:
	var k := ensure(save); var def: Dictionary = R["field"]["world"]["chests"][kind]
	if id in k["sandik"]: return {"why": "Sandık boş."}
	if def.get("needsKey", false) and not k["anahtar"]: return {"why": "Sandık mühürlü. Anahtarı nehir mağarasında ara."}
	if EdinGear.bag_full(R, save): return {"why": "Çantan dolu."}
	var bases: Array = R["gear"]["bases"].keys(); var base: String = bases[rng.int_range(0, bases.size() - 1)]
	var it := EdinGear.make_item(R, save, base, int(save["creature"]["level"]), def["quality"], rng)
	EdinGear.add_item(R, save, it); save["sekel"] = int(save["sekel"]) + int(def["sekel"]); k["sandik"].append(id)
	var gives_key: bool = not def.get("needsKey", false)
	if gives_key: k["anahtar"] = true
	return {"item": it, "sekel": int(def["sekel"]), "key": gives_key}

# ---------------------------------------------------------------- görevler (sıralı; ödül bir kez)
const QUESTS := ["ilk_av", "ilk_yatirim", "kamp", "ilk_ekipman", "tabletler", "muhur", "suruler"]

static func quest_progress(R: Dictionary, save: Dictionary, id: String) -> Array:   # [şimdi, hedef]
	var k := ensure(save); var wins := int(save["stats"].get("wins", 0))
	match id:
		"ilk_av": return [mini(wins, 1), 1]
		"ilk_yatirim": return [int(k["yatirdi"]), 1]
		"kamp": return [int("kamp" in k["yer"]), 1]
		"ilk_ekipman": return [mini(1, EdinGear.equipped_items(save).size()), 1]
		"tabletler": return [k["tablet"].size(), int(R["field"]["world"]["quests"][id]["count"])]
		"muhur": return [int("muhurlu" in k["sandik"]), 1]
		"suruler": return [mini(wins, int(R["field"]["world"]["quests"][id]["count"])), int(R["field"]["world"]["quests"][id]["count"])]
	return [0, 1]

static func current_quest(save: Dictionary) -> String:
	var i := int(ensure(save)["gorev"]); return QUESTS[i] if i < QUESTS.size() else ""

## Tamamlanan görevi ilerletir; ödül şekelini döndürür (-1: tamamlanmadı)
static func advance_quest(R: Dictionary, save: Dictionary) -> int:
	var id := current_quest(save)
	if id == "": return -1
	var p := quest_progress(R, save, id)
	if p[0] < p[1]: return -1
	var s := int(R["field"]["world"]["quests"][id]["sekel"])
	save["sekel"] = int(save["sekel"]) + s; save["kesif"]["gorev"] = int(save["kesif"]["gorev"]) + 1
	return s
