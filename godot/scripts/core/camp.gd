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
	for k in ["gorevler", "zafer", "mini", "defter"]: if not d.get(k) is Dictionary: d[k] = {}   # bölge görev sırası, bölge zaferi, ara patron {yenildi, kalan}, canavar defteri
	if not d.get("anahtarlar") is Array: d["anahtarlar"] = []
	for k in ["bitti", "final"]: d[k] = bool(d.get(k, false))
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

## Ceplerin seçimi: save["cep"][i] = eşya kimliği; "" ise cep kendiliğinden dolar. Eski kayıtta boş kurulur.
static func pockets(R: Dictionary, save: Dictionary) -> Array:
	var n := int(R["constants"]["beltPockets"])
	if not save.get("belt") is Array: save["belt"] = []
	while save["belt"].size() < n: save["belt"].append(null)
	if not save.get("cep") is Array: save["cep"] = []
	while save["cep"].size() < n: save["cep"].append("")
	for i in n: if not pocket_items(R).has(save["cep"][i]): save["cep"][i] = ""
	return save["cep"]

static func pocket_items(R: Dictionary) -> Array:
	return R["items"].keys().filter(func(id): return R["items"][id].get("beltAllowed", true) != false)

static func _empty_pocket(save: Dictionary, i: int) -> void:
	var p = save["belt"][i]; save["belt"][i] = null
	if p: save["bag"][p["itemId"]] = _i(save["bag"], p["itemId"]) + int(p["count"])

static func _top_up(R: Dictionary, save: Dictionary, i: int, id: String) -> void:
	var have := int(save["belt"][i]["count"]) if save["belt"][i] else 0
	var n := clampi(int(R["items"][id].get("pocketStack", 1)) - have, 0, _i(save["bag"], id))
	if n > 0: save["bag"][id] = _i(save["bag"], id) - n
	save["belt"][i] = {"itemId": id, "count": have + n} if have + n > 0 else null

## Cepleri çantadan doldurur. Önce oyuncunun seçtiği cepler (first varsa o en önce), sonra kalanlar: henüz cebi olmayan
## türler, en son artan iksirler. pocketStack sınırı world.js setPocket ile aynıdır.
static func fill_belt(R: Dictionary, save: Dictionary, first := -1) -> void:
	var cep := pockets(R, save); var belt: Array = save["belt"]; var order := range(cep.size())
	if first >= 0: order.erase(first); order.push_front(first)
	for i in order: if cep[i] != "" and belt[i] and belt[i]["itemId"] != cep[i]: _empty_pocket(save, i)
	for i in order: if cep[i] != "": _top_up(R, save, i, cep[i])
	for i in order: if cep[i] == "" and belt[i]: _top_up(R, save, i, belt[i]["itemId"])
	for pass_no in 2:
		for id in pocket_items(R):
			if pass_no == 0 and (cep.has(id) or belt.any(func(p): return p != null and p["itemId"] == id)): continue
			for i in order:
				if cep[i] != "" or belt[i] or _i(save["bag"], id) <= 0: continue
				_top_up(R, save, i, id)
				if pass_no == 0: break

## Oyuncu i. cebe id koyar (yalnız kapıda çağrılır, world.js setPocket). Diğer cepler o anki hâliyle sabitlenir; çantada
## yoksa cep seçili kalır, eşya gelince dolar.
static func set_pocket(R: Dictionary, save: Dictionary, i: int, id: String) -> bool:
	var cep := pockets(R, save)
	if i < 0 or i >= cep.size() or not pocket_items(R).has(id): return false
	for j in cep.size():
		if cep[j] == "" and save["belt"][j]: cep[j] = save["belt"][j]["itemId"]
		_empty_pocket(save, j)
	cep[i] = id; fill_belt(R, save, i); return true

static func belt_count(save: Dictionary, id: String) -> int:
	var n := 0
	for p in save["belt"]: if p and p["itemId"] == id: n += int(p["count"])
	return n

# ---------------------------------------------------------------- sandık
## Sandık bir kez açılır. Dönen: {why} ya da {item, sekel, key}
static func open_chest(R: Dictionary, save: Dictionary, id: String, kind: String, rng: EdinRng, zone := "kiyi") -> Dictionary:
	var k := ensure(save); var def: Dictionary = R["field"]["world"]["chests"][kind]
	if id in k["sandik"]: return {"why": "Sandık boş."}
	var kz: String = def.get("key", "")     # boş: Kıyı anahtarı
	if def.get("needsKey", false) and not (k["anahtar"] if kz == "" else kz in k["anahtarlar"]): return {"why": "Sandık mühürlü. Anahtarı nehir mağarasında ara." if kz == "" else "Sandık mühürlü. Anahtarı bu bölgedeki diğer sandıkta ara."}
	if EdinGear.bag_full(R, save): return {"why": "Çantan dolu."}
	var bases := []                         # bölgenin canavar ve bekçi eşyaları
	for z in R["zones"]: if z["id"] == zone: for m in z["monsters"] + [z["guardian"]]: bases.append_array(R["gear"]["monsterItems"].get(m["id"], []))
	var base: String = bases[rng.int_range(0, bases.size() - 1)]
	var it := EdinGear.make_item(R, save, base, int(save["creature"]["level"]), def["quality"], rng)
	EdinGear.add_item(R, save, it); save["sekel"] = int(save["sekel"]) + int(def["sekel"]); k["sandik"].append(id)
	var gives_key: bool = not def.get("needsKey", false) and not def.get("noKey", false)
	if gives_key:
		if kz == "": k["anahtar"] = true
		else: k["anahtarlar"].append(kz)
	return {"item": it, "sekel": int(def["sekel"]), "key": gives_key}

# ---------------------------------------------------------------- yer ve zafer kaydı
## Yer adı: Kıyı'nınkiler eski kayıtlarla aynı kalır; diğer bölgelerde başına bölge eklenir
static func place_key(zone: String, id: String) -> String: return id if zone == "kiyi" else zone + ":" + id

## Sahada zafer: bölge sayacı, canavar defteri; ara patronda ek şekel ve yeniden doğma süresi. Dönen: ek şekel
static func on_win(R: Dictionary, save: Dictionary, zone: String, m: Dictionary) -> int:
	var k := ensure(save); var id: String = m.get("miniId", m["typeId"])
	k["zafer"][zone] = _i(k["zafer"], zone) + 1; k["defter"][id] = _i(k["defter"], id) + 1
	if not m.has("miniId"): return 0
	var d: Dictionary = R["field"]["minibosses"][id]; k["mini"][id] = {"yenildi": true, "kalan": float(d["respawnSeconds"])}
	save["sekel"] = int(save["sekel"]) + int(d["sekel"]); return int(d["sekel"])

static func mini_beaten(save: Dictionary, id: String) -> bool: return bool((ensure(save)["mini"].get(id, {}) as Dictionary).get("yenildi", false))
static func guardian_beaten(save: Dictionary, id: String) -> bool: return bool(((save["guardians"] if save.get("guardians") is Dictionary else {}).get(id, {}) as Dictionary).get("defeated", false))
static func boss_left(save: Dictionary, id: String, mini: bool) -> float:
	var d: Dictionary = (ensure(save)["mini"] if mini else (save["guardians"] if save.get("guardians") is Dictionary else {})).get(id, {})
	return float(d.get("kalan" if mini else "respawnLeft", 0.0))

## Zaman geçer: bekçi ve ara patronların dönüş süresi, yaralılık
static func pass_time(save: Dictionary, dt: float) -> void:
	for d in ensure(save)["mini"].values(): d["kalan"] = maxf(0.0, float(d.get("kalan", 0)) - dt)
	if save.get("guardians") is Dictionary: for d in save["guardians"].values(): if d is Dictionary: d["respawnLeft"] = maxf(0.0, float(d.get("respawnLeft", 0)) - dt)
	for c in save.get("roster", []) + [save["creature"]]: if c.get("woundedLeft") is float or c.get("woundedLeft") is int: c["woundedLeft"] = maxf(0.0, float(c["woundedLeft"]) - dt)

static func wounded(save: Dictionary) -> bool: return float(save["creature"].get("woundedLeft", 0) if save["creature"].get("woundedLeft") != null else 0) > 0.0

## Bölgeye girilebilir mi ("" ise evet). world.js canEnterZone ile aynı: açık olmalı; yaralıyken yalnız ilk bölge
static func can_enter(R: Dictionary, save: Dictionary, zone: String) -> String:
	if not zone in save["unlockedZones"]: return "Bu bölge henüz kapalı. Önceki bölgenin bekçisini yen."
	return "Yaralısın. İyileşince gidebilirsin (%d sn)." % int(ceil(float(save["creature"]["woundedLeft"]))) if zone != R["zones"][0]["id"] and wounded(save) else ""

# ---------------------------------------------------------------- görevler (her bölgede sıralı; ödül bir kez)
const QUESTS := ["ilk_av", "ilk_yatirim", "kamp", "ilk_ekipman", "tabletler", "muhur", "suruler", "basmu_ana", "lahmu"]
const ZONE_QUESTS := {"bozkir": ["boz_kamp", "boz_av", "boz_tablet", "boz_muhur", "boz_reis", "anzu"], "derin": ["der_kamp", "der_av", "der_tablet", "der_muhur", "der_kralice", "usumgallu", "son_kapi"]}

static func quest_progress(R: Dictionary, save: Dictionary, id: String) -> Array:   # [şimdi, hedef]
	var k := ensure(save); var wins := int(save["stats"].get("wins", 0)); var W: Dictionary = R["field"]["world"]; var cnt := int((W["quests"].get(id, {}) as Dictionary).get("count", 1))
	var tabs := func(z: String) -> int: return k["tablet"].filter(func(t): return t in W["tablets"][z]).size()
	match id:
		"ilk_av": return [mini(wins, 1), 1]
		"ilk_yatirim": return [int(k["yatirdi"]), 1]
		"kamp": return [int("kamp" in k["yer"]), 1]
		"ilk_ekipman": return [mini(1, EdinGear.equipped_items(save).size()), 1]
		"tabletler": return [tabs.call("kiyi"), cnt]
		"muhur": return [int("muhurlu" in k["sandik"]), 1]
		"suruler": return [mini(wins, cnt), cnt]
		"boz_kamp": return [int("bozkir:kamp" in k["yer"]), 1]
		"der_kamp": return [int("derin:kamp" in k["yer"]), 1]
		"boz_av": return [mini(_i(k["zafer"], "bozkir"), cnt), cnt]
		"der_av": return [mini(_i(k["zafer"], "derin"), cnt), cnt]
		"boz_tablet": return [tabs.call("bozkir"), cnt]
		"der_tablet": return [tabs.call("derin"), cnt]
		"boz_muhur": return [int("bozkir_muhurlu" in k["sandik"]), 1]
		"der_muhur": return [int("derin_muhurlu" in k["sandik"]), 1]
		"basmu_ana": return [int(mini_beaten(save, "basmu_ana")), 1]
		"boz_reis": return [int(mini_beaten(save, "uridimmu_reisi")), 1]
		"der_kralice": return [int(mini_beaten(save, "mushussu_kralice")), 1]
		"lahmu", "anzu", "usumgallu": return [int(guardian_beaten(save, id)), 1]
		"son_kapi": return [int(k["bitti"]), 1]
	return [0, 1]

static func current_quest(save: Dictionary, zone := "kiyi") -> String:
	var k := ensure(save); var l: Array = QUESTS if zone == "kiyi" else ZONE_QUESTS.get(zone, []); var i: int = int(k["gorev"]) if zone == "kiyi" else _i(k["gorevler"], zone)
	return l[i] if i < l.size() else ""

## Tamamlanan görevi ilerletir; ödül şekelini döndürür (-1: tamamlanmadı)
static func advance_quest(R: Dictionary, save: Dictionary, zone := "kiyi") -> int:
	var id := current_quest(save, zone)
	if id == "": return -1
	var p := quest_progress(R, save, id)
	if p[0] < p[1]: return -1
	var s := int(R["field"]["world"]["quests"][id]["sekel"])
	save["sekel"] = int(save["sekel"]) + s
	if zone == "kiyi": save["kesif"]["gorev"] = int(save["kesif"]["gorev"]) + 1
	else: save["kesif"]["gorevler"][zone] = _i(save["kesif"]["gorevler"], zone) + 1
	return s
