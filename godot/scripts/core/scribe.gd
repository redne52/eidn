# Edin — Kâtibin Listesi (saf mantık). Her gün üç av, her hafta bir güçlenmiş patron. Sayılar rules.json → liste.
# Kayıt: save.liste = {gun, hafta, avlar: [{tur, hedef, yer, sayi, n}], sandik (açılmamış ödül sandığı), haftalik: null | {id, mini, yer, kural, bitti}}
# Gün numarasını sahne verir (yerel takvim). Liste gün ve kayıt tohumundan üretilir. Kaçırılan günün cezası, bozulan serisi yoktur.
class_name EdinScribe
extends RefCounted

static func L(R: Dictionary) -> Dictionary: return R["liste"]
static func unlocked(R: Dictionary, save: Dictionary) -> bool: return int(save["creature"]["level"]) >= int(L(R)["minSeviye"])
static func week_of(day: int) -> int: return (day + 3) / 7   # 1 Ocak 1970 perşembe: hafta pazartesi başlar

static func ensure(save: Dictionary) -> Dictionary:
	if not save.get("liste") is Dictionary: save["liste"] = {}
	var l: Dictionary = save["liste"]
	for k in ["gun", "hafta"]: l[k] = int(l.get(k, -1))
	l["sandik"] = int(l.get("sandik", 0))
	if not l.get("avlar") is Array: l["avlar"] = []
	if not l.get("haftalik") is Dictionary: l["haftalik"] = null
	return l

## Gün ya da hafta değiştiyse yeni liste yazar. Dönen: günlük liste yenilendi mi
static func refresh(R: Dictionary, save: Dictionary, day: int) -> bool:
	var l := ensure(save); if not unlocked(R, save): return false
	var w := week_of(day); var seed := int(save.get("seed", 1)) % 100003
	if l["hafta"] != w or l["haftalik"] == null:   # ilk patronunu hafta ortasında yenen de listesini hemen alır
		var h = _weekly(R, save, w + seed); if h != null: l["haftalik"] = h; l["hafta"] = w
	if l["gun"] == day and not l["avlar"].is_empty(): return false
	l["gun"] = day; l["avlar"] = [_hunt(R, save, day + seed), _simple(R, L(R)["beceri"][(day + seed) % L(R)["beceri"].size()])]
	var pool: Array = L(R)["kesif"].filter(func(x): return possible(R, save, x))
	l["avlar"].append(_simple(R, pool[(day + seed) % pool.size()])); return true

static func possible(R: Dictionary, save: Dictionary, t: String) -> bool: return (t != "kat" or EdinDescent.unlocked(R, save)) and (t != "patron" or not beaten(R, save).is_empty())
static func _simple(R: Dictionary, t: String) -> Dictionary: return {"tur": t, "hedef": "", "yer": "", "sayi": int(L(R)["turler"][t]["sayi"]), "n": 0}

## Açık son iki bölgeden, ejderhanın seviyesine en uygun canavarlardan biri
static func _hunt(R: Dictionary, save: Dictionary, x: int) -> Dictionary:
	var zs: Array = R["zones"].filter(func(z): return z["id"] in save["unlockedZones"]); var z: Dictionary = zs[-1 - (x / 3 % 2 if zs.size() > 1 else 0)]; var lv := int(save["creature"]["level"])
	var ms: Array = z["monsters"].filter(func(m): return int(m["levels"][0]) <= lv + 1); if ms.is_empty(): ms = [z["monsters"][0]]
	return {"tur": "av", "hedef": ms[x % ms.size()]["id"], "yer": z["id"], "sayi": int(L(R)["turler"]["av"]["sayi"][z["id"]]), "n": 0}

## Yenilmiş patronlar: [[kimlik, ara patron mu, bölge]]
static func beaten(R: Dictionary, save: Dictionary) -> Array:
	var out := []; var B: Dictionary = R["field"]["minibosses"]
	for z in R["zones"]:
		for id in B: if B[id] is Dictionary and B[id]["zone"] == z["id"] and EdinCamp.mini_beaten(save, id): out.append([id, true, z["id"]])
		if EdinCamp.guardian_beaten(save, z["guardian"]["id"]): out.append([z["guardian"]["id"], false, z["id"]])
	return out

static func _weekly(R: Dictionary, save: Dictionary, x: int):
	var b := beaten(R, save); if b.is_empty(): return null
	b = b.slice(maxi(0, b.size() - 4)); var ks: Array = L(R)["haftalik"]["kurallar"].keys(); var p: Array = b[x % b.size()]   # son dört patron: hafta hep yenilir ama kolay kalmaz
	return {"id": p[0], "mini": p[1], "yer": p[2], "kural": ks[x % ks.size()], "bitti": false}

## Bu haftanın yenilmemiş patronu bu mu
static func weekly_for(save: Dictionary, id: String):
	var l = save.get("liste"); if not l is Dictionary or not l.get("haftalik") is Dictionary: return null
	return l["haftalik"] if l["haftalik"]["id"] == id and not l["haftalik"]["bitti"] else null

## Haftalık patronun savaş kaydına eklenenler (tür çarpanlarının üstüne çarpılır); seviyesi ejderhanınkinden aşağı kalmaz
static func apply_weekly(R: Dictionary, save: Dictionary, m: Dictionary, h: Dictionary) -> Dictionary:
	var K: Dictionary = L(R)["haftalik"]["kurallar"][h["kural"]]; var mods: Dictionary = (m.get("mods", {}) as Dictionary).duplicate()
	for k in K["mods"]: mods[k] = float(mods.get(k, 1.0)) * float(K["mods"][k])
	m["level"] = maxi(int(m["level"]), int(save["creature"]["level"])); m["mods"] = mods; m["haftalik"] = h["kural"]; m["minQuality"] = L(R)["haftalik"]["nitelik"]; return m

static func done(a: Dictionary) -> bool: return int(a["n"]) >= int(a["sayi"])
static func done_count(save: Dictionary) -> int: return ensure(save)["avlar"].filter(done).size()
static func next_hunt(save: Dictionary):   # listedeki ilk bitmemiş av
	for a in ensure(save)["avlar"]: if not done(a): return a
	return null

static func text(R: Dictionary, a: Dictionary) -> String:
	var v := {"n": int(a["sayi"]), "ad": "", "yer": ""}
	for z in R["zones"]:
		if z["id"] != a["yer"]: continue
		v["yer"] = z["name"]
		for m in z["monsters"]: if m["id"] == a["hedef"]: v["ad"] = m["name"]
	return (L(R)["turler"][a["tur"]]["text"] as String).format(v)

## Bir avın ödülü: {sekel, oz}. Son seviyede öz levhalara gider, bu yüzden sabittir.
static func reward(R: Dictionary, save: Dictionary) -> Dictionary:
	var lv := int(save["creature"]["level"]); var top := lv >= int(R["meta"]["maxLevel"])
	var k := EdinCity.reward_mult(R, save); return {"sekel": int((int(L(R)["sekel"][0]) + int(L(R)["sekel"][1]) * lv) * k), "oz": int((int(L(R)["ozSon"]) if top else int(EdinCombat.jround(EdinFightResult.oz_to_next(lv) * float(L(R)["ozPay"])))) * k)}

static func _pay(save: Dictionary, r: Dictionary, k := 1) -> Dictionary:
	save["sekel"] = int(save["sekel"]) + r["sekel"] * k; save["carriedOz"] = float(save["carriedOz"]) + r["oz"] * k; return {"sekel": r["sekel"] * k, "oz": r["oz"] * k}

## Sahnede olan bir şey (tur, hedef). Dönen: bu çağrıyla biten avlar [{av, sekel, oz, sandik}]. Ödül o anda bir kez yazılır.
static func note(R: Dictionary, save: Dictionary, tur: String, hedef := "", n := 1) -> Array:
	var out := []; if not save.get("liste") is Dictionary: return out
	var l: Dictionary = save["liste"]
	for a in l.get("avlar", []):
		if a["tur"] != tur or done(a) or (a["hedef"] != "" and a["hedef"] != hedef): continue
		a["n"] = mini(int(a["sayi"]), int(a["n"]) + n); if not done(a): continue
		var r := _pay(save, reward(R, save)); r["av"] = a; r["sandik"] = l["avlar"].all(done); if r["sandik"]: l["sandik"] = int(l["sandik"]) + 1
		out.append(r)
	return out

## Haftalık patron yenildi. Dönen: null ya da {sekel, oz}
static func weekly_win(R: Dictionary, save: Dictionary, m: Dictionary):
	var h = weekly_for(save, m.get("miniId", m["typeId"])); if h == null or not m.has("haftalik"): return null
	h["bitti"] = true; var H: Dictionary = L(R)["haftalik"]; var r := reward(R, save)
	return _pay(save, {"sekel": r["sekel"] * int(H["sekelKat"]), "oz": r["oz"] * int(H["ozKat"])})

## Günün üç avı bitince kazanılan sandık (Ruh Kapısı'nda açılır). Dönen: {why} ya da {item, bronz}
static func open_chest(R: Dictionary, save: Dictionary, rng: EdinRng) -> Dictionary:
	var l := ensure(save); if l["sandik"] <= 0: return {"why": "Açılacak sandık yok."}
	if EdinGear.bag_full(R, save): return {"why": "Çantan dolu."}
	var bases := []; for z in R["zones"]: if z["id"] in save["unlockedZones"]: for m in z["monsters"]: bases.append_array(R["gear"]["monsterItems"].get(m["id"], []))
	var C: Dictionary = L(R)["sandik"]; var it := EdinGear.make_item(R, save, bases[rng.int_range(0, bases.size() - 1)], int(save["creature"]["level"]), "altin" if rng.chance(float(C["efsanevi"])) else EdinCity.chest_quality(R, save), rng)
	EdinGear.add_item(R, save, it); var mt: Dictionary = EdinGear.ensure(save)["materials"]; mt["bronz"] = int(mt.get("bronz", 0)) + int(C["bronz"]); l["sandik"] -= 1
	return {"item": it, "bronz": int(C["bronz"])}
