# Edin — Tufan ve Çağlar (saf mantık). Ušumgallu yenilince Son Kapı dünyayı tufanla yeniler ve yeni bir çağ başlar.
# Kayıt: save.cag = {n: kaçıncı çağ (0: ilk dünya), muhur: [bu çağda yenilen bekçiler]}. Ejderha, eşya, levhalar, çekirdekler ve
# Kapı Şehri çağdan çağa geçer. Her çağda üç bekçi yeniden yenilir; üç mühür Son Kapı'yı bir sonraki çağa açar.
# Sayılar rules.json → cag. Yedi Kat çağın dışındadır.
class_name EdinAge
extends RefCounted

static func ensure(save: Dictionary) -> Dictionary:
	if not save.get("cag") is Dictionary: save["cag"] = {}
	var c: Dictionary = save["cag"]; c["n"] = int(c.get("n", 0))
	if not c.get("muhur") is Array: c["muhur"] = []
	return c

static func n(save: Dictionary) -> int: return int(save["cag"].get("n", 0)) if save.get("cag") is Dictionary else 0
static func kind_id(R: Dictionary, save: Dictionary) -> String:
	var k := n(save); var l: Array = R["cag"]["sira"]; return "" if k < 1 else l[(k - 1) % l.size()]
## Bu çağın kuralı ({}: ilk dünya)
static func kind(R: Dictionary, save: Dictionary) -> Dictionary: var id := kind_id(R, save); return {} if id == "" else R["cag"]["turler"][id]
static func title(R: Dictionary, save: Dictionary) -> String: return "" if n(save) < 1 else "%d. Çağ: %s" % [n(save), kind(R, save)["ad"]]

static func next_kind(R: Dictionary, save: Dictionary) -> Dictionary: var l: Array = R["cag"]["sira"]; return R["cag"]["turler"][l[n(save) % l.size()]]

## Canavarın bu çağdaki seviyesi: hiçbiri ejderhadan geri kalmaz
static func level(save: Dictionary, own: int) -> int: return own if n(save) < 1 else maxi(own, int(save["creature"]["level"]))

## Savaş kaydına çağın gücünü ekler (n = 0 ise değişmez)
static func apply(R: Dictionary, save: Dictionary, m: Dictionary) -> Dictionary:
	var k := n(save); if k < 1 or m.get("inis", false): return m
	var G: Dictionary = R["cag"]["guc"]; var mods: Dictionary = (m.get("mods", {}) as Dictionary).duplicate(); var own: Dictionary = {} if m.has("haftalik") else R["cag"]["patron"].get(m.get("miniId", m["typeId"] if m.get("isGuardian", false) else ""), {})   # haftanın patronu kendi kuralıyla güçlenir
	for s in ["hp", "atk"]: mods[s] = float(mods.get(s, 1.0)) * float(own.get(s, 1.0)) * (1.0 + float(G["can" if s == "hp" else "atk"]) * (mini(k, int(G["enCokCag"])) - 1))
	m["level"] = level(save, int(m["level"])); m["mods"] = mods; m["cag"] = k; m["aralik"] = float(m.get("aralik", 1.0)) * float(kind(R, save).get("aralik", 1.0)); return m

## Zafer: çağın ek özü yazılır (res'e de eklenir), bekçi yenildiyse mührü alınır. Dönen: bu zaferle gelen mühür sayısı (0: yeni mühür yok)
static func on_win(R: Dictionary, save: Dictionary, m: Dictionary, res: Dictionary) -> int:
	if not m.has("cag"): return 0
	var x := EdinCombat.jround(float(res["oz"]) * (float(R["cag"]["guc"]["oz"]) * mini(int(m["cag"]), int(R["cag"]["guc"]["enCokCag"])) + float(kind(R, save).get("oz", 0.0))))
	save["carriedOz"] = float(save["carriedOz"]) + x; save["stats"]["ozGained"] = float(save["stats"].get("ozGained", 0)) + x; res["oz"] = float(res["oz"]) + x
	if res.get("absorb") is Dictionary: res["absorb"]["oz"] = res["oz"]
	var c := ensure(save); if not m.get("isGuardian", false) or m["typeId"] in c["muhur"]: return 0
	c["muhur"].append(m["typeId"]); return c["muhur"].size()

## Düşen sıradan eşyanın kalitesi bir basamak artar mı (Efsanevi'ye kadar)
static func better(R: Dictionary, save: Dictionary, quality: String, rng: EdinRng) -> String:
	if n(save) < 1: return quality
	var o := ["gri", "yesil", "mavi", "mor", "altin"]; var i := o.find(quality); var G: Dictionary = R["cag"]["guc"]
	return o[i + 1] if i >= 0 and i < 4 and rng.chance(minf(float(G["sansEnCok"]), float(G["sans"]) * n(save))) else quality

## Mührü alınmamış bekçiler: [[kimlik, ad, bölge]]
static func remaining(R: Dictionary, save: Dictionary) -> Array:
	var out := []; if n(save) < 1: return out
	for z in R["zones"]: if not z["guardian"]["id"] in ensure(save)["muhur"]: out.append([z["guardian"]["id"], z["guardian"]["name"], z["id"]])
	return out

static func can_advance(R: Dictionary, save: Dictionary) -> bool: return EdinCamp.guardian_beaten(save, R["cag"]["kapi"]) and remaining(R, save).is_empty()

## Tufan: yeni çağ başlar. Patronlar uyanır, sandıklar dolar, kaynaklar yenilenir. Dönen: {} ya da {n, item, sekel, bronz}
static func advance(R: Dictionary, save: Dictionary, rng: EdinRng) -> Dictionary:
	if not can_advance(R, save): return {}
	var c := ensure(save); c["n"] += 1; c["muhur"] = []; var k := EdinCamp.ensure(save)
	for d in save["guardians"].values(): if d is Dictionary: d["respawnLeft"] = 0.0
	for d in k["mini"].values(): d["kalan"] = 0.0
	k["sandik"] = []; k["anahtar"] = false; k["anahtarlar"] = []; save["nodes"] = {}
	var O: Dictionary = R["cag"]["odul"]; var g := EdinGear.ensure(save); var sekel: int = int(O["sekel"][0]) + int(O["sekel"][1]) * int(c["n"])
	save["sekel"] = int(save["sekel"]) + sekel; g["materials"]["bronz"] = int(g["materials"].get("bronz", 0)) + int(O["bronz"])
	var have := {}; for it in g["items"]: have[it.get("guc", "")] = true
	var P: Dictionary = R["gear"]["powers"]; var all := []; var fresh := []
	for id in P: if P[id] is Dictionary and P[id].has("boss"): all.append(id); if not have.has(id): fresh.append(id)
	if not fresh.is_empty(): all = fresh
	var id: String = all[rng.int_range(0, all.size() - 1)]; var it := EdinGear.make_item(R, save, P[id]["base"], int(save["creature"]["level"]), "kizil", rng, "", id)
	g["items"].append(it)   # çanta dolu olsa da kaybolmaz
	return {"n": c["n"], "item": it, "sekel": sekel, "bronz": int(O["bronz"])}
