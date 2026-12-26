# Edin — Ekipman ve ganimet çekirdeği (Adım 4). Saf mantık: düğüm/sahne yok. Sayılar rules.json → gear.
# Eşya değeri = kesir × referans ejderhanın seviye-L özelliği × kalite çarpanı × (1 + güçlendirme × perPlus).
# Bonuslar v2 dövüşçüsünün "stats" alanına eklenir (apply); combat.gd değişmez.
# Kayıt: save["gear"] = {items: [eşya], equipped: {yuva: uid}, materials: {bronz, lacivert}, nextUid}
class_name EdinGear
extends RefCounted

const STATS := ["hp", "atk", "def", "cev", "krit", "blok"]
const QUALITY_ORDER := ["gri", "yesil", "mavi", "mor", "altin", "kizil"]

static func G(R: Dictionary) -> Dictionary: return R["gear"]

## Eski kayda ekipman alanını ekler (tekrar çağrılması zararsız).
static func ensure(save: Dictionary) -> Dictionary:
	if not save.has("gear") or typeof(save["gear"]) != TYPE_DICTIONARY:
		save["gear"] = {"items": [], "equipped": {}, "materials": {}, "nextUid": 1}
	var g: Dictionary = save["gear"]
	for k in [["items", []], ["equipped", {}], ["materials", {}], ["nextUid", 1]]:
		if not g.has(k[0]): g[k[0]] = k[1]
	return g

static func ref_stat(R: Dictionary, stat: String, level: int) -> float:
	var c: Dictionary = R["creatures"][G(R)["refCreature"]]
	return float(c["base"][stat]) + float(c["growth"][stat]) * (level - 1)

static func tier_label(R: Dictionary, level: int) -> String:
	var lab := "I"
	for t in G(R)["tiers"]: if level >= int(t["from"]): lab = t["label"]
	return lab

static func tier_num(level: int) -> int: return int(ceil(level / 2.0))

static func _r1(v: float) -> float: return round(v * 10.0) / 10.0

# ---------------------------------------------------------------- eşya üretimi
## Yeni eşya. set_id "" ise set parçası değil.
static func make_item(R: Dictionary, save: Dictionary, base_id: String, level: int, quality: String, rng: EdinRng, set_id := "", power := "") -> Dictionary:
	var gg := G(R)
	var base: Dictionary = gg["bases"][base_id]
	var slot: String = base["slot"]
	var q: Dictionary = gg["qualities"][quality]
	var main := {}
	for st in gg["slots"][slot]["main"]:
		main[st] = _r1(float(gg["slots"][slot]["main"][st]) * ref_stat(R, st, level) * float(q["mainMult"]))
	var affixes := []
	var roll: Array = gg["affixRoll"]
	for i in int(q["affixes"]):
		var st: String = STATS[rng.int_range(0, STATS.size() - 1)]
		affixes.append({"stat": st, "value": _r1(float(gg["affixStats"][st]) * ref_stat(R, st, level) * rng.range_f(float(roll[0]), float(roll[1])))})
	var g := ensure(save)
	var uid := "g%d" % int(g["nextUid"]); g["nextUid"] = int(g["nextUid"]) + 1
	var name: String = base["name"]
	if set_id != "": name = "%s %s" % [gg["sets"][set_id]["name"], gg["slots"][slot]["noun"]]
	var dur := int(gg["durability"]["max"])
	var it := {"uid": uid, "base": base_id, "name": name, "slot": slot, "level": level, "quality": quality,
		"set": set_id, "main": main, "affixes": affixes, "plus": 0, "dur": dur, "durMax": dur}
	if power != "":
		it["guc"] = power
		if gg["powers"][power].has("boss"): it["name"] = gg["powers"][power]["name"]
	elif quality in POWER_QUALITIES: it["guc"] = _pool_power(R, slot, rng.int_range(0, 9999))
	return it

# ---------------------------------------------------------------- güçler (Efsanevi, Mistik)
const POWER_QUALITIES := ["altin", "kizil"]

## Yuvaya uyan ortak güçlerden biri
static func _pool_power(R: Dictionary, slot: String, pick: int) -> String:
	var l := []; var P: Dictionary = G(R)["powers"]
	for id in P: if P[id] is Dictionary and slot in P[id].get("slots", []): l.append(id)
	return l[pick % l.size()]

static func has_power(it) -> bool: return it != null and String(it.get("guc", "")) != ""

## Çalışan güçler: takılı, sağlam eşyalardan yuva sırasıyla en çok maxPowers tane (aynı güç bir kez)
static func active_powers(R: Dictionary, save: Dictionary) -> Array:
	var out := []
	if not save.has("gear"): return out
	var eq: Dictionary = save["gear"]["equipped"]; var asleep := EdinDescent.asleep(save, "guc")   # inişte bırakılan güçler uyur
	for slot in G(R)["slots"]:
		if out.size() >= int(G(R)["maxPowers"]): break
		var it = find(save, eq[slot]) if eq.has(slot) else null
		if has_power(it) and int(it["dur"]) > 0 and G(R)["powers"].has(it["guc"]) and not it["guc"] in out and not it["guc"] in asleep: out.append(it["guc"])
	return out

## slot dışında takılı güçlü eşyalar
static func _powered_elsewhere(save: Dictionary, slot: String) -> Array:
	return equipped_items(save).filter(func(x): return has_power(x) and x["slot"] != slot)

## Eski kayıtlardaki Efsanevi/Mitik eşyalar da güç kazanır (kimliğinden belirlenir; tekrar çağrılması zararsız)
static func upgrade_saved(R: Dictionary, save: Dictionary) -> void:
	for it in ensure(save)["items"]:
		if it["quality"] in POWER_QUALITIES and not has_power(it): it["guc"] = _pool_power(R, it["slot"], int(String(it["uid"]).substr(1)))

## Kapıya dönüş: İnanna'nın hakkı yenilenir
static func rest(save: Dictionary) -> void:
	if save.get("gear") is Dictionary: save["gear"].erase("inannaUsed")

## Patronun Mistik eşyası (null: bu kez düşmedi). Her boş yenişte şans artar, guarantee. yenişte kesin düşer.
static func roll_mythic(R: Dictionary, save: Dictionary, monster: Dictionary, rng: EdinRng) -> Variant:
	var boss: String = monster.get("miniId", monster["typeId"]); var P: Dictionary = G(R)["powers"]; var id := ""
	for k in P: if P[k] is Dictionary and P[k].get("boss", "") == boss: id = k
	if id == "": return null
	var M: Dictionary = G(R)["mythic"]; var tries: Dictionary = ensure(save).get_or_add("mistik", {}); var n := int(tries.get(boss, 0))
	if n + 1 < int(M["guarantee"]) and not rng.chance(float(M["chance"]) + float(M["step"]) * n): tries[boss] = n + 1; return null
	tries[boss] = 0
	return make_item(R, save, P[id]["base"], int(monster["level"]), "kizil", rng, "", id)

## Güçlü eşyanın seviyesini bir artırmanın bedeli
static func raise_cost(R: Dictionary, it: Dictionary) -> Dictionary:
	return {"bronz": int(G(R)["raise"]["bronz"]), "sekel": int(G(R)["raise"]["sekelPerTier"]) * tier_num(int(it["level"]) + 1)}

static func can_raise(save: Dictionary, it: Dictionary) -> bool: return has_power(it) and int(it["level"]) < int(save["creature"]["level"])

## Seviye yükselt: ana ve ek özellikler yeni seviyenin referansına oranlanır; güçlendirme ve dayanıklılık korunur
static func raise(R: Dictionary, save: Dictionary, uid: String) -> Dictionary:
	var it = find(save, uid)
	if it == null: return {"ok": false, "error": "Eşya bulunamadı."}
	if not can_raise(save, it): return {"ok": false, "error": "Seviyesi yükseltilemez."}
	var c := raise_cost(R, it); var mats: Dictionary = ensure(save)["materials"]
	if int(save["sekel"]) < c["sekel"]: return {"ok": false, "error": "Şekel yetmiyor (%d gerekir)." % c["sekel"]}
	if int(mats.get("bronz", 0)) < c["bronz"]: return {"ok": false, "error": "Bronz yetmiyor (%d gerekir). Sıradan eşyaları parçala." % c["bronz"]}
	save["sekel"] = int(save["sekel"]) - c["sekel"]; mats["bronz"] = int(mats["bronz"]) - c["bronz"]
	var a := int(it["level"]); var b := a + 1; it["level"] = b; var gg := G(R)
	for st in it["main"]: it["main"][st] = _r1(float(gg["slots"][it["slot"]]["main"][st]) * ref_stat(R, st, b) * float(gg["qualities"][it["quality"]]["mainMult"]))
	for x in it["affixes"]: x["value"] = _r1(float(x["value"]) * ref_stat(R, x["stat"], b) / ref_stat(R, x["stat"], a))
	return {"ok": true, "cost": c, "level": b}

static func roll_quality(R: Dictionary, rng: EdinRng, guardian: bool) -> String:
	var key := "guardian" if guardian else "normal"
	var x := rng.next()
	var acc := 0.0
	for q in QUALITY_ORDER:
		acc += float(G(R)["qualities"][q][key])
		if x < acc: return q
	return "gri" if not guardian else "mavi"

## Canavar ölünce: eşya düşer mi, düşerse ne? null: düşmedi. monster: {typeId, level, isGuardian}
static func roll_drop(R: Dictionary, save: Dictionary, monster: Dictionary, rng: EdinRng) -> Variant:
	var gg := G(R)
	var list: Array = gg["monsterItems"].get(monster["typeId"], [])
	if list.is_empty(): return null
	var plv := int(save["creature"]["level"])
	var mlv := int(monster["level"])
	var guardian: bool = bool(monster.get("isGuardian", false))
	if guardian or monster.has("miniId"):
		var my = roll_mythic(R, save, monster, rng)
		if my != null: return my
	if plv - mlv >= int(gg["noDropLevelDiff"]) and not guardian and not monster.has("minQuality"): return null           # Dwar kuralı: çok düşük canavar eşya düşürmez
	var least: String = monster.get("minQuality", "")                 # ara patron: eşya kesin düşer, en az bu kalitede
	if not guardian and least == "" and not rng.chance(float(gg["dropChance"])): return null
	var quality := roll_quality(R, rng, guardian or least != "")
	if least != "" and QUALITY_ORDER.find(quality) < QUALITY_ORDER.find(least): quality = least
	if monster.has("cag"): quality = EdinAge.better(R, save, quality, rng)
	var base_id: String = list[rng.int_range(0, list.size() - 1)]
	var set_id := ""
	var slot: String = gg["bases"][base_id]["slot"]
	if not gg["slots"][slot].get("noSet", false) and QUALITY_ORDER.find(quality) >= QUALITY_ORDER.find(gg["setMinQuality"]) and rng.chance(float(gg["setChance"])):
		for sid in gg["sets"]:
			if monster["typeId"] in gg["sets"][sid]["affinity"]: set_id = sid
	return make_item(R, save, base_id, mlv, quality, rng, set_id)

# ---------------------------------------------------------------- çanta ve kuşanma
static func bag_items(save: Dictionary) -> Array:
	var g := ensure(save)
	var eq: Array = g["equipped"].values()
	return g["items"].filter(func(it): return not (it["uid"] in eq))

static func bag_full(R: Dictionary, save: Dictionary) -> bool:
	return bag_items(save).size() >= int(G(R)["bagSlots"])

static func add_item(R: Dictionary, save: Dictionary, item: Dictionary) -> bool:
	if bag_full(R, save) and not has_power(item): return false   # güçlü eşya çanta dolu olsa da kaybolmaz
	ensure(save)["items"].append(item)
	return true

static func find(save: Dictionary, uid: String) -> Variant:
	for it in ensure(save)["items"]: if it["uid"] == uid: return it
	return null

static func equipped_items(save: Dictionary) -> Array:
	var g := ensure(save); var out := []
	for slot in g["equipped"]:
		var it = find(save, g["equipped"][slot])
		if it != null: out.append(it)
	return out

## Kuşan: "" başarı, aksi hâlde Türkçe neden.
static func equip(R: Dictionary, save: Dictionary, uid: String) -> String:
	var it = find(save, uid)
	if it == null: return "Eşya bulunamadı."
	if int(it["level"]) > int(save["creature"]["level"]): return "Bu eşya için seviye %d gerekir." % int(it["level"])
	if has_power(it):
		var other := _powered_elsewhere(save, it["slot"])
		if other.size() >= int(G(R)["maxPowers"]): return "En çok %d güçlü eşya takılır. Önce birini çıkar: %s." % [int(G(R)["maxPowers"]), " ya da ".join(other.map(func(x): return x["name"]))]
	ensure(save)["equipped"][it["slot"]] = uid    # yuvadaki eski eşya çantaya döner (equipped'den çıkar)
	return ""

static func unequip(R: Dictionary, save: Dictionary, slot: String) -> String:
	var g := ensure(save)
	if not g["equipped"].has(slot): return "Yuva boş."
	if bag_full(R, save): return "Çanta dolu."
	g["equipped"].erase(slot)
	return ""

# ---------------------------------------------------------------- özellikler
## Eşyanın verdiği özellikler (kırık eşya: boş)
static func item_stats(R: Dictionary, it: Dictionary) -> Dictionary:
	var out := {}
	if int(it.get("dur", 1)) <= 0: return out
	var k := 1.0 + float(G(R)["enhance"]["perPlus"]) * int(it.get("plus", 0))
	for st in it["main"]: out[st] = out.get(st, 0.0) + float(it["main"][st]) * k
	for a in it["affixes"]: out[a["stat"]] = out.get(a["stat"], 0.0) + float(a["value"])
	return out

## Eşyanın bu seviyede ne kadar işe yaradığı: özellikler, ejderhanın o özellikteki temel değerine oranlanıp toplanır (kırık: 0)
static func score(R: Dictionary, save: Dictionary, it: Dictionary) -> float:
	var st := item_stats(R, it); var x := 0.0; var lv := int(save["creature"]["level"])
	for k in st: x += float(st[k]) / maxf(0.001, ref_stat(R, k, lv))
	return x

## Çantadaki eşya, yuvasındakinden daha iyi ve kuşanılabilir mi
static func is_upgrade(R: Dictionary, save: Dictionary, it: Dictionary) -> bool:
	if int(it["level"]) > int(save["creature"]["level"]) or int(it["dur"]) <= 0: return false
	var uid = ensure(save)["equipped"].get(it["slot"]); if uid == it["uid"]: return false
	var cur = find(save, uid) if uid else null
	if has_power(it) and _powered_elsewhere(save, it["slot"]).size() >= int(G(R)["maxPowers"]): return false
	if has_power(cur) and int(cur["dur"]) > 0 and not has_power(it): return false   # gücün yerine düz eşya önerilmez
	if has_power(it) and not has_power(cur): return true
	return score(R, save, it) > (score(R, save, cur) if cur != null else 0.0) + 0.005

## Her yuvaya en iyi parçayı kuşandırır; değişen yuva sayısını döndürür (set bonusu hesaba katılmaz)
static func equip_best(R: Dictionary, save: Dictionary) -> int:
	var n := {}
	for it in bag_items(save).duplicate(): if is_upgrade(R, save, it) and equip(R, save, it["uid"]) == "": n[it["slot"]] = true
	return n.size()

## Çantadaki (takılı olmayan, güçlendirilmemiş) verilen kalitelerdeki parçaları topluca parçalar
static func dismantle_all(R: Dictionary, save: Dictionary, qualities: Array) -> Dictionary:
	var got := {}; var n := 0
	for it in bag_items(save).duplicate():
		if not it["quality"] in qualities or int(it.get("plus", 0)) > 0 or is_upgrade(R, save, it): continue
		var r := dismantle(R, save, it["uid"])
		if r["ok"]: n += 1; for m in r["materials"]: got[m] = int(got.get(m, 0)) + int(r["materials"][m])
	return {"count": n, "materials": got}

## Set durumu: {set_id: {count, tier(0/2/4/6), mult}}
static func set_state(R: Dictionary, save: Dictionary) -> Dictionary:
	var counts := {}
	for it in equipped_items(save):
		if it.get("set", "") != "" and int(it.get("dur", 1)) > 0: counts[it["set"]] = counts.get(it["set"], 0) + 1
	var mixed := counts.size() > 1
	var out := {}
	for sid in counts:
		var tier := 0
		for th in [2, 4, 6]: if counts[sid] >= th: tier = th
		out[sid] = {"count": counts[sid], "tier": tier, "mult": float(G(R)["setMixPenalty"]) if mixed else 1.0}
	return out

## Kuşanılan her şeyin toplamı: {stats: {...}, critMultAdd}
static func totals(R: Dictionary, save: Dictionary) -> Dictionary:
	var stats := {}
	for st in STATS: stats[st] = 0.0
	for it in equipped_items(save):
		var s := item_stats(R, it)
		for st in s: stats[st] += s[st]
	var cma := 0.0
	var lv := int(save["creature"]["level"])
	var ss := set_state(R, save)
	for sid in ss:
		if ss[sid]["tier"] == 0: continue
		var bonus: Dictionary = G(R)["sets"][sid]["bonus"][str(ss[sid]["tier"])]
		for k in bonus:
			if k == "critMultAdd": cma += float(bonus[k]) * ss[sid]["mult"]
			else: stats[k] += float(bonus[k]) * ref_stat(R, k, lv) * ss[sid]["mult"]
	for st in STATS: stats[st] = _r1(stats[st])
	return {"stats": stats, "critMultAdd": cma}

## v2 dövüşçüsüne ekipmanı uygular (oluşturulduktan sonra). Kayıttaki can, eşyayla artan en yüksek cana kırpılır.
static func apply(R: Dictionary, combatant: Dictionary, save: Dictionary, hp_from_save := true) -> Dictionary:
	if not save.has("gear"): return combatant
	var t := totals(R, save)
	var s: Dictionary = combatant["stats"]
	for st in STATS: s[st] = s[st] + t["stats"][st]
	var old_max: float = combatant["maxHp"]
	combatant["maxHp"] = EdinCombat.jround(s["hp"])
	if hp_from_save and save["creature"].get("hp") != null: combatant["hp"] = min(float(save["creature"]["hp"]), float(combatant["maxHp"]))   # dövüşçü çıplak canla kurulur: eşyanın verdiği can da savaşa girsin
	elif combatant["hp"] >= old_max: combatant["hp"] = combatant["maxHp"]
	if t["critMultAdd"] > 0.0:   # Akrep seti: kritik hasarı (pasifin kopyası üzerinden; kural verisi değişmez)
		var p = combatant["skills"]["passive"]
		var np: Dictionary = (p.duplicate(true) if p else {"id": "set_akrep", "name": "Akrep seti", "effect": {}})
		if not np.has("effect") or np["effect"] == null: np["effect"] = {}
		var base_cm: float = float(np["effect"].get("critMult", R["constants"]["critMult"]))
		np["effect"]["critMult"] = base_cm + t["critMultAdd"]
		combatant["skills"]["passive"] = np
	return combatant

# ---------------------------------------------------------------- demirci
static func plus_cap(save: Dictionary) -> int: return int(save["creature"]["level"])

static func enhance_cost(R: Dictionary, it: Dictionary) -> Dictionary:
	var e: Dictionary = G(R)["enhance"]
	var n := int(it["plus"]) + 1
	return {"sekel": int(e["cost"]["sekelPerPlusPerTier"]) * n * tier_num(int(it["level"])),
		"bronz": int(e["cost"]["bronzPerPlus"]) * n, "lacivert": max(0, n - int(e["cost"]["lacivertFromPlus"]) + 1)}

static func enhance_chance(R: Dictionary, it: Dictionary) -> float:
	var t: Array = G(R)["enhance"]["successChance"]
	return float(t[min(int(it["plus"]), t.size() - 1)])

## Güçlendir: {ok, error, success, cost}. Başarısızlıkta malzeme ve şekel gider, eşya kırılmaz.
static func enhance(R: Dictionary, save: Dictionary, uid: String, rng: EdinRng) -> Dictionary:
	var it = find(save, uid)
	if it == null: return {"ok": false, "error": "Eşya bulunamadı."}
	if int(it["plus"]) >= plus_cap(save): return {"ok": false, "error": "En fazla +%d (ejderhanın seviyesi)." % plus_cap(save)}
	var cost := enhance_cost(R, it)
	var mats: Dictionary = ensure(save)["materials"]
	if int(save["sekel"]) < cost["sekel"]: return {"ok": false, "error": "Şekel yetmiyor (%d gerekir)." % cost["sekel"]}
	if int(mats.get("bronz", 0)) < cost["bronz"]: return {"ok": false, "error": "Bronz parçası yetmiyor (%d gerekir)." % cost["bronz"]}
	if int(mats.get("lacivert", 0)) < cost["lacivert"]: return {"ok": false, "error": "Lacivert taş yetmiyor (%d gerekir)." % cost["lacivert"]}
	save["sekel"] = int(save["sekel"]) - cost["sekel"]
	mats["bronz"] = int(mats.get("bronz", 0)) - cost["bronz"]
	mats["lacivert"] = int(mats.get("lacivert", 0)) - cost["lacivert"]
	var ok := rng.chance(enhance_chance(R, it))
	if ok: it["plus"] = int(it["plus"]) + 1
	return {"ok": true, "success": ok, "cost": cost, "plus": it["plus"]}

## Parçala: eşya gider, kalitesine göre malzeme gelir. Kuşanılı eşya parçalanmaz.
static func dismantle(R: Dictionary, save: Dictionary, uid: String) -> Dictionary:
	var g := ensure(save)
	var it = find(save, uid)
	if it == null: return {"ok": false, "error": "Eşya bulunamadı."}
	if uid in g["equipped"].values(): return {"ok": false, "error": "Önce çıkar."}
	var got: Dictionary = G(R)["dismantle"][it["quality"]]
	for m in got: g["materials"][m] = int(g["materials"].get(m, 0)) + int(got[m])
	g["items"].erase(it)
	return {"ok": true, "materials": got}

static func repair_cost(R: Dictionary, it: Dictionary) -> int:
	var miss := int(it["durMax"]) - int(it["dur"])
	return int(ceil(miss * float(G(R)["durability"]["repairSekelPerPointPerTier"]) * tier_num(int(it["level"]))))

static func repair(R: Dictionary, save: Dictionary, uid: String) -> Dictionary:
	var it = find(save, uid)
	if it == null: return {"ok": false, "error": "Eşya bulunamadı."}
	var c := repair_cost(R, it)
	if c <= 0: return {"ok": false, "error": "Tamire gerek yok."}
	if int(save["sekel"]) < c: return {"ok": false, "error": "Şekel yetmiyor (%d gerekir)." % c}
	save["sekel"] = int(save["sekel"]) - c
	it["dur"] = it["durMax"]
	return {"ok": true, "cost": c}

## Ölümde kuşanılı eşyaların dayanıklılığı azalır (0: kırık, özellik vermez; tamir edilir).
static func on_death(R: Dictionary, save: Dictionary) -> void:
	if not save.has("gear"): return
	var loss := int(G(R)["durability"]["lossOnDeath"])
	for it in equipped_items(save): it["dur"] = max(0, int(it["dur"]) - loss)

## Eşya açıklaması (arayüz için): satırlar
static func describe(R: Dictionary, it: Dictionary) -> Array:
	var gg := G(R); var names: Dictionary = gg["statNames"]
	var q: Dictionary = gg["qualities"][it["quality"]]
	var lines := ["%s · Sv %d · Kademe %s · %s" % [q["name"], int(it["level"]), tier_label(R, int(it["level"])), gg["slots"][it["slot"]]["name"]]]
	var k := 1.0 + float(gg["enhance"]["perPlus"]) * int(it["plus"])
	for st in it["main"]: lines.append("%s +%.1f" % [names[st], float(it["main"][st]) * k])
	for a in it["affixes"]: lines.append("  ek: %s +%.1f" % [names[a["stat"]], float(a["value"])])
	if it.get("set", "") != "": lines.append("Set: %s (%s)" % [gg["sets"][it["set"]]["name"], gg["sets"][it["set"]]["style"]])
	lines.append("Dayanıklılık %d / %d%s" % [int(it["dur"]), int(it["durMax"]), "  (KIRIK)" if int(it["dur"]) <= 0 else ""])
	return lines

static func display_name(it: Dictionary) -> String:
	return it["name"] + (" +%d" % int(it["plus"]) if int(it.get("plus", 0)) > 0 else "")
