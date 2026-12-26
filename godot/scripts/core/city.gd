# Edin — Kapı Şehri (saf mantık). Kıyı'daki kapı avlusunun dört harabesi Laḫmu yenilince kurulur; her yapı üç seviyedir.
# Kayıt: save.sehir = {yapi: {kimlik: seviye}, hasat: bahçenin son toplandığı oyun saati, takas: son av değiştirilen gün}
# Kalıcı etkiler (hasar, can) EdinEtki üzerinden, Yedi Kat dahil her savaşta geçerlidir. Sayılar rules.json → sehir.
class_name EdinCity
extends RefCounted

static func C(R: Dictionary) -> Dictionary: return R["sehir"]
static func ensure(save: Dictionary) -> Dictionary:
	if not save.get("sehir") is Dictionary: save["sehir"] = {}
	var s: Dictionary = save["sehir"]; if not s.get("yapi") is Dictionary: s["yapi"] = {}
	s["hasat"] = float(s.get("hasat", 0.0)); s["takas"] = int(s.get("takas", -1)); return s

static func unlocked(R: Dictionary, save: Dictionary) -> bool: return EdinCamp.guardian_beaten(save, C(R)["acan"])
static func level(save: Dictionary, id: String) -> int: return int((save["sehir"].get("yapi", {}) as Dictionary).get(id, 0)) if save.get("sehir") is Dictionary else 0
static func total(save: Dictionary) -> int:
	var n := 0
	if save.get("sehir") is Dictionary: for k in save["sehir"].get("yapi", {}): n += int(save["sehir"]["yapi"][k])
	return n
static func rank(R: Dictionary, save: Dictionary) -> String:
	var t := ""; for u in C(R)["unvan"]: if total(save) >= int(u[0]): t = u[1]
	return t

static func cost(R: Dictionary, save: Dictionary, id: String) -> Dictionary: var l := level(save, id); return {} if l >= C(R)["bedel"].size() else C(R)["bedel"][l]
## Neden kurulamaz ("" ise olur)
static func why_not(R: Dictionary, save: Dictionary, id: String) -> String:
	if not unlocked(R, save): return "Önce Laḫmu'yu yen."
	var l := level(save, id); if l >= C(R)["bedel"].size(): return "En üst seviyede."
	if EdinAge.n(save) < int(C(R)["cag"][l]): return "%d. çağda açılır." % int(C(R)["cag"][l])
	var c := cost(R, save, id); if int(save["sekel"]) < int(c["sekel"]): return "Şekelin yetmiyor."
	return "" if int(EdinGear.ensure(save)["materials"].get("bronz", 0)) >= int(c["bronz"]) else "Bronzun yetmiyor. Sıradan eşyaları parçala."

static func build(R: Dictionary, save: Dictionary, id: String) -> bool:
	if why_not(R, save, id) != "": return false
	var c := cost(R, save, id); var m: Dictionary = EdinGear.ensure(save)["materials"]; var s := ensure(save)
	save["sekel"] = int(save["sekel"]) - int(c["sekel"]); m["bronz"] = int(m["bronz"]) - int(c["bronz"]); s["yapi"][id] = level(save, id) + 1
	if id == "bahce" and s["yapi"][id] == 1: s["hasat"] = float(save.get("clock", 0.0))
	return true

## Yapının l. seviyedeki etkisinin metni
static func text(R: Dictionary, id: String, l: int) -> String:
	var d: Dictionary = C(R)["yapilar"][id]; var t: String = d["text"][l - 1] if d["text"] is Array else d["text"]; var v := {}
	if id == "ocak": v = {"hasar": d["hasar"][l - 1]}
	elif id == "bahce": v = {"dk": float(d["sure"]) / 60.0}
	elif id == "avlu": v = {"can": d["can"], "kisi": d["kisi"][l - 1]}
	return EdinEtki.fill(t, v)

## Kalıcı savaş etkileri (EdinEtki.total ekler)
static func effects(R: Dictionary, save: Dictionary) -> Dictionary:
	var o := {}; var Y: Dictionary = C(R)["yapilar"]; var a := level(save, "ocak"); var b := level(save, "avlu")
	if a > 0: o["hasar"] = float(Y["ocak"]["hasar"][a - 1])
	if b > 0 and residents(R, save).size() > 0: o["can"] = float(Y["avlu"]["can"]) * residents(R, save).size()
	return o
## Avluda yaşayan yaratıklar: birlikte yürünen dışındakiler, avlunun aldığı kadar
static func residents(R: Dictionary, save: Dictionary) -> Array:
	var l := level(save, "avlu"); if l < 1: return []
	return save.get("roster", []).filter(func(c): return c.get("uid") != save.get("activeUid")).slice(0, int(C(R)["yapilar"]["avlu"]["kisi"][l - 1]))

# ---------------------------------------------------------------- bahçe
static func batches(R: Dictionary, save: Dictionary) -> int:
	if level(save, "bahce") < 1: return 0
	var d: Dictionary = C(R)["yapilar"]["bahce"]; return clampi(int((float(save.get("clock", 0.0)) - ensure(save)["hasat"]) / float(d["sure"])), 0, int(d["birikim"]))
## Biriken ürünü toplar; torbaya sığmayan alınmaz. Dönen: {kimlik: adet}
static func harvest(R: Dictionary, save: Dictionary) -> Dictionary:
	var n := batches(R, save); var out := {}; if n < 1: return out
	var l := level(save, "bahce"); var d: Dictionary = C(R)["yapilar"]["bahce"]; var want := {"sifali_ot": int(d["urun"][l - 1]) * n, "sifali_meyve": int(d["urun"][l - 1]) * n}
	if l >= 3: want["ruh_mantari"] = n
	for k in want: var a := mini(want[k], EdinCamp.resource_room(R, save, k)); if a > 0: save["resources"][k] = int(save["resources"].get(k, 0)) + a; out[k] = a
	var fr := EdinFightResult.new(R); for i in int(d["iksir"][l - 1]) * n: if fr._add_to_bag(save, "can_iksiri", 1): out["can_iksiri"] = int(out.get("can_iksiri", 0)) + 1
	EdinCamp.fill_belt(R, save); save["sehir"]["hasat"] = float(save.get("clock", 0.0)); return out

# ---------------------------------------------------------------- ocak: Efsanevi eşyanın gücünü değiştirme
## Eşyanın yuvasına uyan sıradaki ortak güç ("" değiştirilemez)
static func next_power(R: Dictionary, it: Dictionary) -> String:
	if it.get("quality", "") != "altin" or not EdinGear.has_power(it): return ""
	var P: Dictionary = R["gear"]["powers"]; var l := []
	for id in P: if P[id] is Dictionary and it["slot"] in P[id].get("slots", []): l.append(id)
	return "" if l.size() < 2 else l[(l.find(it["guc"]) + 1) % l.size()]
static func swap_power(R: Dictionary, save: Dictionary, uid: String) -> String:   # "" ise oldu
	var it = EdinGear.find(save, uid); if level(save, "ocak") < 1 or it == null: return "Önce Demirci Ocağı'nı kur."
	var p := next_power(R, it); if p == "": return "Bu eşyanın gücü değiştirilemez."
	var c: Dictionary = C(R)["yapilar"]["ocak"]["degistir"]; var m: Dictionary = EdinGear.ensure(save)["materials"]
	if int(save["sekel"]) < int(c["sekel"]): return "Şekelin yetmiyor."
	if int(m.get("bronz", 0)) < int(c["bronz"]): return "Bronzun yetmiyor."
	save["sekel"] = int(save["sekel"]) - int(c["sekel"]); m["bronz"] = int(m["bronz"]) - int(c["bronz"]); it["guc"] = p; return ""

# ---------------------------------------------------------------- kâtip evi
static func reward_mult(R: Dictionary, save: Dictionary) -> float: var l := level(save, "katip"); return 1.0 if l < 1 else float(C(R)["yapilar"]["katip"]["odul"][l - 1])
static func chest_quality(R: Dictionary, save: Dictionary) -> String: var l := level(save, "katip"); return "mor" if l < 1 else C(R)["yapilar"]["katip"]["nitelik"][l - 1]
static func can_swap_hunt(save: Dictionary, i: int) -> bool:
	if level(save, "katip") < 1: return false
	var l := EdinScribe.ensure(save); return ensure(save)["takas"] != l["gun"] and i >= 0 and i < l["avlar"].size() and not EdinScribe.done(l["avlar"][i])
static func swap_hunt(R: Dictionary, save: Dictionary, i: int) -> bool:
	if not can_swap_hunt(save, i): return false
	var l := EdinScribe.ensure(save); var used: Array = l["avlar"].map(func(a): return a["tur"]); var pool := []
	for t in R["liste"]["beceri"] + R["liste"]["kesif"]: if not t in used and EdinScribe.possible(R, save, t): pool.append(t)
	if pool.is_empty(): return false
	l["avlar"][i] = EdinScribe._simple(R, pool[(l["gun"] + i) % pool.size()]); ensure(save)["takas"] = l["gun"]; return true
