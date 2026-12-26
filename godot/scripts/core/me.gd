# Edin — Me Levhaları (saf mantık). 13. seviyeden sonra kapıya yatırılan öz burada birikir; levha açar ve yükseltir.
# Kayıt: save.me = {oz, sahip: {levha: seviye}, takili: [levha]}. Takma yuvaları Yedi Kat rekoruyla açılır.
class_name EdinMe
extends RefCounted

static func ensure(save: Dictionary) -> Dictionary:
	if not save.get("me") is Dictionary: save["me"] = {}
	var m: Dictionary = save["me"]
	m["oz"] = float(m.get("oz", 0)); if not m.get("sahip") is Dictionary: m["sahip"] = {}
	if not m.get("takili") is Array: m["takili"] = []
	return m

static func level(save: Dictionary, id: String) -> int: return int(save["me"]["sahip"].get(id, 0)) if save.get("me") is Dictionary and save["me"].get("sahip") is Dictionary else 0

static func value(R: Dictionary, id: String, key: String, lv: int) -> float:
	var a: Array = R["me"]["levhalar"][id]["etki"][key]; return float(a[0]) + float(a[1]) * (lv - 1)

static func text(R: Dictionary, id: String, lv: int) -> String:
	var v := {}; for k in R["me"]["levhalar"][id]["etki"]: v[k] = value(R, id, k, maxi(1, lv))
	return EdinEtki.fill(R["me"]["levhalar"][id]["text"], v)

## Son seviyedeki yaratığın fazla özü levhalara akar (tekrar çağrılması zararsız). Dönen: akan öz
static func collect(R: Dictionary, save: Dictionary) -> float:
	var c: Dictionary = save["creature"]; var m := ensure(save); var n := float(c.get("oz", 0))
	if int(c["level"]) < int(R["meta"]["maxLevel"]) or n <= 0.0: return 0.0
	m["oz"] += n; c["oz"] = 0
	for r in save.get("roster", []): if r.get("uid") == save.get("activeUid"): r["oz"] = 0
	return n

static func slots(R: Dictionary, save: Dictionary) -> int:
	var rec := EdinDescent.record(save); return R["me"]["yuvalar"].filter(func(x): return rec >= int(x)).size()
## Sıradaki yuvanın istediği kat (0: hepsi açık)
static func next_slot(R: Dictionary, save: Dictionary) -> int:
	for x in R["me"]["yuvalar"]: if EdinDescent.record(save) < int(x): return int(x)
	return 0

static func cost(R: Dictionary, save: Dictionary, id: String) -> int:
	return int(round(float(R["me"]["baseCost"]) * pow(float(R["me"]["costMult"]), level(save, id)) / 100.0)) * 100

## "" ya da neden alınamadığı
static func why_not(R: Dictionary, save: Dictionary, id: String) -> String:
	if not R["me"]["levhalar"].has(id): return "Böyle bir levha yok."
	if level(save, id) >= int(R["me"]["maxLevel"]): return "En yüksek seviyede."
	return "" if ensure(save)["oz"] >= cost(R, save, id) else "Öz yetmiyor."

static func buy(R: Dictionary, save: Dictionary, id: String) -> bool:
	if why_not(R, save, id) != "": return false
	var m := ensure(save); m["oz"] -= cost(R, save, id); m["sahip"][id] = level(save, id) + 1
	if int(m["sahip"][id]) == 1: equip(R, save, id)   # yeni levha boş yuva varsa takılır
	return true

static func equip(R: Dictionary, save: Dictionary, id: String) -> bool:
	var m := ensure(save)
	if level(save, id) < 1 or id in m["takili"] or m["takili"].size() >= slots(R, save): return false
	m["takili"].append(id); return true

static func unequip(save: Dictionary, id: String) -> void: ensure(save)["takili"].erase(id)
