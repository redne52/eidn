# Edin — Yedi Kat (saf mantık): Ruh Kapısı'nın altındaki sonsuz iniş. Sayılar rules.json → inis.
# Kayıt: save.inis = {rekor, giris, basamak: [başlanabilen katlar], run: null | {...}}
#   run = {kat, hal: "kat"|"kapi", tohum, oz (kapılarda güvenceye alınan), kat_oz (bu katta toplanan), can (kat başındaki can),
#          kut: {kimlik: adet}, bedel: {kimlik: adet}, uyku: {guc: [], levha: []}, secim: [kartlar], kalan (kalan seçim), bedelsiz}
#   İki kişilik inişte (Kan Kardeşi) run.ortak = true ve run.bolgeler = kurucunun açık bölgeleri: aynı tohum iki telefonda da aynı
#   katları ve kartları verir. Kişiye özel bedeller (güç, levha) bu kartlarda çıkmaz.
# Oyun kat ortasında kapanırsa o kat baştan başlar (kat_oz silinir, can kat başına döner). Bırakılan şeyler kayıttan
# silinmez, yalnız iniş boyunca uyur; iniş bitince (leave/fail) run silinir ve hepsi geri gelir.
# save.location iniş boyunca "gate" kalır: aynı kayıt Three.js sürümünde de açılır.
class_name EdinDescent
extends RefCounted

static func ensure(save: Dictionary) -> Dictionary:
	if not save.get("inis") is Dictionary: save["inis"] = {}
	var d: Dictionary = save["inis"]
	for k in ["rekor", "giris"]: d[k] = int(d.get(k, 0))
	if not d.get("basamak") is Array or d["basamak"].is_empty(): d["basamak"] = [1]
	if not d.get("run") is Dictionary: d["run"] = null
	return d

static func run_of(save: Dictionary): return save["inis"].get("run") if save.get("inis") is Dictionary else null
static func active(save: Dictionary) -> bool: return run_of(save) != null
static func record(save: Dictionary) -> int: return int(save["inis"].get("rekor", 0)) if save.get("inis") is Dictionary else 0
static func unlocked(R: Dictionary, save: Dictionary) -> bool: return EdinCamp.guardian_beaten(save, R["inis"]["acan"])
static func asleep(save: Dictionary, kind: String) -> Array:
	var r = run_of(save); return r["uyku"].get(kind, []) if r != null else []
static func gate_name(R: Dictionary, kat: int) -> String: return R["inis"]["kapilar"][(kat - 1) % R["inis"]["kapilar"].size()]
static func is_boss(R: Dictionary, kat: int) -> bool: return kat % int(R["inis"]["dongu"]) == 0

# ---------------------------------------------------------------- iniş
## Birlikte iniş: ikisinin de başlayabildiği katlar
static func common(a: Array, b: Array) -> Array:
	var ib := b.map(func(x): return int(x)); var o := a.map(func(x): return int(x)).filter(func(x): return x in ib); o.sort(); return o if not o.is_empty() else [1]

static func begin(R: Dictionary, save: Dictionary, start: int, seed: int, max_hp: float, ek := {}) -> Dictionary:
	var d := ensure(save); if d["run"] != null: return d["run"]
	if not start in d["basamak"].map(func(x): return int(x)): start = 1
	d["giris"] += 1; save["creature"]["hp"] = max_hp
	d["run"] = {"kat": start, "hal": "kat", "tohum": seed % 1000000007, "oz": 0.0, "kat_oz": 0.0, "can": max_hp, "kut": {}, "bedel": {}, "uyku": {"guc": [], "levha": []}, "secim": [], "kalan": 0, "bedelsiz": false}; d["run"].merge(ek)
	if start > 1:   # derinden başlayan, atladığı kapıların yerine birkaç kut seçer
		d["run"].merge({"kat": start - 1, "hal": "kapi", "kalan": int(R["inis"]["baslangicKut"]), "bedelsiz": true}, true); _offer(R, save)
	return d["run"]

## Oyun yeniden açıldı: yarım kalan kat baştan
static func resume(save: Dictionary) -> void:
	var r = run_of(save); if r == null or r["hal"] != "kat": return
	r["kat_oz"] = 0.0; save["creature"]["hp"] = float(r["can"])

static func _zones(save: Dictionary) -> Array: var run = run_of(save); return run["bolgeler"] if run != null and run.has("bolgeler") else save["unlockedZones"]
static func _pool(R: Dictionary, save: Dictionary) -> Array:
	var out := []; var open := _zones(save)
	for z in R["zones"]: if z["id"] in open: for m in z["monsters"]: out.append(m["id"])
	return out
static func _bosses(R: Dictionary, save: Dictionary, minis: bool) -> Array:
	var out := []; var open := _zones(save)
	if minis: for id in R["field"]["minibosses"]: var d = R["field"]["minibosses"][id]; if d is Dictionary and d["zone"] in open: out.append(id)
	if not minis: for z in R["zones"]: if z["id"] in open: out.append(z["guardian"]["id"])
	return out

static func _weighted(d: Dictionary, x: float) -> String:
	var sum := 0.0; for k in d: sum += float(d[k])
	x *= sum
	for k in d: x -= float(d[k]); if x < 0.0: return k
	return d.keys()[-1]

## Katın planı: aynı iniş ve kat için hep aynı. {kat, tur, kural, dalgalar: [[canavar]], arena, sure}
static func plan(R: Dictionary, save: Dictionary, kat: int) -> Dictionary:
	var I: Dictionary = R["inis"]; var run: Dictionary = run_of(save); var rng := EdinRng.new(int(run["tohum"]) + kat * 7919); for i in 3: rng.next()
	var boss := is_boss(R, kat); var p := {"kat": kat, "tur": "patron" if boss else ("dalga" if kat == 1 else _weighted(I["turler"], rng.next())), "kural": "yok", "dalgalar": [], "arena": 4 if boss else rng.int_range(0, 3), "sure": 0.0}
	var w := {}; for k in I["kurallar"]: w[k] = I["kurallar"][k]["agirlik"]
	if kat > 1 and not boss: p["kural"] = _weighted(w, rng.next())
	var K: Dictionary = I["kurallar"][p["kural"]]; var pool := _pool(R, save); var kinds := []   # bir katta en çok iki tür: okunaklı kalsın
	for i in 2: kinds.append(pool[rng.int_range(0, pool.size() - 1)])
	var D: Dictionary = I["dalga"]
	var wave := func(lo: int, hi: int) -> Array:
		var n := clampi(rng.int_range(lo, hi) + (kat - 1) / int(D["artisKat"]) + int(K.get("canavar", 0)), 1, int(D["enCok"]) + maxi(0, int(K.get("canavar", 0)))); var out := []
		for i in n: out.append(monster(R, save, kat, kinds[rng.int_range(0, 1)], K))
		return out
	match p["tur"]:
		"patron":
			var bs := _bosses(R, save, false); var one := [monster(R, save, kat, bs[(kat / int(I["dongu"]) - 1) % bs.size()], K, "patron")]
			if kat > int(I["dongu"]): one.append_array([monster(R, save, kat, kinds[0], K), monster(R, save, kat, kinds[1], K)])
			p["dalgalar"] = [wave.call(int(D["canavar"][0]), int(D["canavar"][1])), one]
		"elit": var ms := _bosses(R, save, true); p["dalgalar"] = [wave.call(int(D["canavar"][0]), int(D["canavar"][1])), wave.call(int(D["canavar"][0]), int(D["canavar"][1])), [monster(R, save, kat, ms[rng.int_range(0, ms.size() - 1)], K, "elit")]]
		"dayan": p["sure"] = float(I["dayan"]["sure"]); p["dalgalar"] = [wave.call(int(I["dayan"]["canavar"]), int(I["dayan"]["canavar"])), kinds]   # ikinci: yenilenen türler
		_: for i in int(D["sayi"]): p["dalgalar"].append(wave.call(int(D["canavar"][0]), int(D["canavar"][1])))
	return p

static func hp_scale(R: Dictionary, kat: int) -> float: return _scale(R, kat, "canCarpani", "can")
static func atk_scale(R: Dictionary, kat: int) -> float: return _scale(R, kat, "atkCarpani", "atk")
static func _scale(R: Dictionary, kat: int, a: String, b: String) -> float:
	var I: Dictionary = R["inis"]; var U: Dictionary = I["derinUs"]; return (float(I[a][0]) + float(I[a][1]) * (kat - 1)) * pow(float(U[b]), maxi(0, kat - int(U["kat"])))

## Kattaki canavar: ejderhanın seviyesinde, derinlik çarpanıyla. sinif: "" | "elit" | "patron"
static func monster(R: Dictionary, save: Dictionary, kat: int, id: String, K: Dictionary, sinif := "") -> Dictionary:
	var I: Dictionary = R["inis"]; var hp := hp_scale(R, kat); var atk := atk_scale(R, kat) * float(K.get("atk", 1.0))
	var m := {"typeId": id, "level": int(save["creature"]["level"]), "isGuardian": sinif == "patron", "rare": sinif != "", "inis": true, "sinif": sinif, "aralik": float(K.get("aralikCarpani", 1.0)), "boy": 1.0}
	if sinif == "": hp *= float(K.get("hp", 1.0)); m["boy"] = float(K.get("boy", 1.0)); m["mods"] = {"hp": hp, "atk": atk}
	elif sinif == "patron": m["mods"] = {"hp": hp * float(I["patron"]["hp"]), "atk": atk * float(I["patron"]["atk"])}; m["minQuality"] = "mor"
	else:
		var d: Dictionary = R["field"]["minibosses"][id]; m.merge({"typeId": d["type"], "miniId": id, "name": d["name"], "minQuality": "mavi"}, true)
		m["mods"] = {"hp": hp * float(I["elit"]["hp"]) * float(d["mods"]["hp"]), "atk": atk * float(I["elit"]["atk"]) * float(d["mods"]["atk"])}
	return m

# ---------------------------------------------------------------- savaş sonucu (EdinField çağırır; fight_result.finish yerine)
static func kill(R: Dictionary, save: Dictionary, b: Dictionary, kural := "") -> Dictionary:
	var run = run_of(save); var m: Dictionary = b["monster"]; var O: Dictionary = R["inis"]["oz"]; var kat := int(run["kat"]) if run != null else 1
	var K: Dictionary = R["inis"]["kurallar"].get(kural, {})
	var oz := (10.0 + 5.0 * int(m["level"])) * float(O["carpan"]) * (1.0 + float(O["kat"]) * (kat - 1)) * float({"elit": O["elit"], "patron": O["patron"]}.get(m["sinif"], 1.0))
	oz = EdinCombat.jround(oz * (1.0 + float(K.get("oz", 0.0))) * maxf(0.1, 1.0 + float(EdinEtki.total(R, save).get("oz", 0.0))))
	if run != null: run["kat_oz"] = float(run["kat_oz"]) + oz
	save["creature"]["hp"] = maxf(1.0, EdinCombat.jround(b["player"]["hp"])); save["stats"]["wins"] = int(save["stats"].get("wins", 0)) + 1
	var bf: Dictionary = save.get("buffs", {}); if bf.get("fights", 0) > 0: bf["fights"] -= 1; if bf["fights"] <= 0: save["buffs"] = {"atk": 0, "fights": 0}
	var defter: Dictionary = EdinCamp.ensure(save)["defter"]; var id: String = m.get("miniId", m["typeId"]); defter[id] = int(defter.get(id, 0)) + 1
	var kind := "guardian" if m["sinif"] == "patron" else ("rare" if m["sinif"] == "elit" else "normal")
	return {"winner": "player", "inis": true, "oz": oz, "sekel": 0, "drops": [], "color": "beyaz", "cores": [], "unlocked": null, "hatched": null, "absorb": {"kind": kind, "oz": oz, "dur": R["absorbFx"]["durations"].get(kind, 1)}}

## Katın bütün düşmanları bitti: öz güvenceye alınır, can biraz dolar, ganimet düşer, üç kart açılır
static func clear_floor(R: Dictionary, save: Dictionary, rng: EdinRng, max_hp: float, kural := "") -> Dictionary:
	var d := ensure(save); var run = d["run"]
	if run == null or run["hal"] != "kat": return {}
	var I: Dictionary = R["inis"]; var kat := int(run["kat"]); var et := EdinEtki.total(R, save); var c: Dictionary = save["creature"]
	var out := {"kat": kat, "oz": run["kat_oz"], "rekor": kat > int(d["rekor"]), "yuva": EdinMe.slots(R, save), "sekel": int(I["sekel"]["kat"]) + int(I["sekel"]["artis"]) * (kat - 1)}
	run["oz"] = float(run["oz"]) + float(run["kat_oz"]); run["kat_oz"] = 0.0; run["hal"] = "kapi"; run["kalan"] = 1; run["bedelsiz"] = false
	d["rekor"] = maxi(int(d["rekor"]), kat); out["yuva"] = EdinMe.slots(R, save) - int(out["yuva"]); save["sekel"] = int(save["sekel"]) + out["sekel"]
	if is_boss(R, kat) and not (kat + 1) in d["basamak"].map(func(x): return int(x)): d["basamak"].append(kat + 1); out["basamak"] = kat + 1
	var h := maxf(0.0, float(I["kapiCani"]) + float(et.get("kapi_can", 0.0))); out["can"] = EdinCombat.jround(max_hp * h); c["hp"] = minf(max_hp, float(c["hp"]) + out["can"])
	out["item"] = loot(R, save, kat, rng, float(et.get("sans", 0.0)) + float(I["kurallar"].get(kural, {}).get("sans", 0.0)))
	_offer(R, save); return out

static func loot(R: Dictionary, save: Dictionary, kat: int, rng: EdinRng, luck: float) -> Dictionary:
	var G: Dictionary = R["inis"]["ganimet"]; var q := "yesil"; for x in G["enAz"]: if kat >= int(x[0]): q = x[1]
	var Q: Array = EdinGear.QUALITY_ORDER; var i := Q.find(q); var up := float(G["ust"][0]) + float(G["ust"][1]) * (kat - 1) + luck
	if i < Q.size() - 2 and rng.chance(minf(0.9, up)): i += 1
	var lv := int(save["creature"]["level"])
	if rng.chance(float(G["mistik"][0]) + float(G["mistik"][1]) * kat + luck * 0.1):   # rastgele bir patronun Mistik eşyası
		var P: Dictionary = R["gear"]["powers"]; var ids := P.keys().filter(func(k): return P[k] is Dictionary and P[k].has("boss")); var id: String = ids[rng.int_range(0, ids.size() - 1)]
		return EdinGear.make_item(R, save, P[id]["base"], lv, "kizil", rng, "", id)
	var bases := []; for t in _pool(R, save): for b in R["gear"]["monsterItems"].get(t, []): if not b in bases: bases.append(b)
	return EdinGear.make_item(R, save, bases[rng.int_range(0, bases.size() - 1)], lv, Q[i], rng)

# ---------------------------------------------------------------- kapı: kut al, bir şey bırak
static func _offer(R: Dictionary, save: Dictionary) -> void:
	var run: Dictionary = run_of(save); var I: Dictionary = R["inis"]; var rng := EdinRng.new(int(run["tohum"]) + int(run["kat"]) * 104729 + int(run["kalan"]) * 31); for i in 3: rng.next()
	var kuts: Array = I["kutlar"].keys(); var costs := []
	for id in I["bedeller"]:
		if (run.get("ortak", false) or run.has("hafta")) and id in ["guc", "levha"]: continue
		if I["bedeller"][id].get("bir", false):
			if id == "iksir" and not run["bedel"].has("iksir"): costs.append([id, ""])
			elif id == "guc": for g in EdinGear.active_powers(R, save): costs.append([id, g])
			elif id == "levha" and save.get("me") is Dictionary: for l in save["me"].get("takili", []): if not l in run["uyku"]["levha"]: costs.append([id, l])
		else: costs.append([id, ""])
	run["secim"] = []
	for i in 3:
		var k: String = kuts.pop_at(rng.int_range(0, kuts.size() - 1)); var card := {"kut": k, "bedel": "", "hedef": ""}
		if not run["bedelsiz"]:
			var keys: Array = I["kutlar"][k]["etki"].keys()
			var ok := costs.filter(func(c): return not I["bedeller"][c[0]].get("etki", {}).keys().any(func(x): return x in keys))   # aldığını aynı anda bırakma
			var c: Array = ok[rng.int_range(0, ok.size() - 1)]; costs = costs.filter(func(x): return x[0] != c[0]); card["bedel"] = c[0]; card["hedef"] = c[1]
		run["secim"].append(card)

static func kut_text(R: Dictionary, id: String) -> String: return EdinEtki.fill(R["inis"]["kutlar"][id]["text"], R["inis"]["kutlar"][id]["etki"])
static func cost_text(R: Dictionary, card: Dictionary) -> String:
	if card["bedel"] == "": return ""
	var d: Dictionary = R["inis"]["bedeller"][card["bedel"]]; var v: Dictionary = d.get("etki", {}).duplicate()
	if card["hedef"] != "": v["ad"] = R["gear"]["powers"][card["hedef"]]["name"] if card["bedel"] == "guc" else R["me"]["levhalar"][card["hedef"]]["name"]
	return EdinEtki.fill(d["text"], v)

## Kartı seçer; son seçimse bir kat iner. max_hp: yeni en yüksek canı hesaplayan işlev
static func choose(R: Dictionary, save: Dictionary, i: int, max_hp: Callable) -> bool:
	var run = run_of(save)
	if run == null or run["hal"] != "kapi" or i < 0 or i >= run["secim"].size(): return false
	var card: Dictionary = run["secim"][i]; var c: Dictionary = save["creature"]; var before: float = max_hp.call()
	run["kut"][card["kut"]] = int(run["kut"].get(card["kut"], 0)) + 1
	if card["bedel"] != "": run["bedel"][card["bedel"]] = int(run["bedel"].get(card["bedel"], 0)) + 1
	if card["bedel"] in ["guc", "levha"]: run["uyku"][card["bedel"]].append(card["hedef"])
	var after: float = max_hp.call(); c["hp"] = clampf(float(c["hp"]) + maxf(0.0, after - before), 1.0, after)
	run["kalan"] = int(run["kalan"]) - 1
	if run["kalan"] > 0: _offer(R, save); return true
	run["kat"] = int(run["kat"]) + 1; run["hal"] = "kat"; run["secim"] = []; run["bedelsiz"] = false; run["can"] = c["hp"]; return true

# ---------------------------------------------------------------- bitiş
## Yukarı çık: bütün öz taşınan öze geçer (kapıda yatırılır). Dönen: {oz, kat}; iniş yoksa boş
static func leave(save: Dictionary) -> Dictionary:
	var run = run_of(save); if run == null or run["hal"] != "kapi": return {}
	return _end(save, float(run["oz"]))

## Yenildin (ya da inişi bıraktın): özün bir kısmı kalır, takım zarar görmez
static func fail(R: Dictionary, save: Dictionary) -> Dictionary:
	var run = run_of(save); if run == null: return {}
	var all := float(run["oz"]) + float(run["kat_oz"]); var r := _end(save, EdinCombat.jround(all * float(R["inis"]["oz"]["yenilgi"])))
	r["winner"] = "enemy"; r["inis"] = true; r["lost"] = all - float(r["oz"]); return r

static func _end(save: Dictionary, oz: float) -> Dictionary:
	var kat := int(run_of(save)["kat"]); save["inis"]["run"] = null; save["carriedOz"] = float(save["carriedOz"]) + oz; save["stats"]["ozGained"] = float(save["stats"].get("ozGained", 0)) + oz
	return {"oz": oz, "kat": kat}
