# Edin — Etkiler: takılı Me levhalarının, inişte alınan kutların ve bırakılanların toplamı. Saf mantık.
# Kaynak: rules.json → me.levhalar, inis.kutlar, inis.bedeller. Her etki bir anahtar ve sayıdır; EdinPowers ve EdinField okur:
#   hasar, agir, nefes: vuruş çarpanına eklenir · uc_vurus: her 3. hızlı vuruş · ilk_vurus: canı dolu düşman · yara: eksik canla artar
#   zincir: zinciri tamamlayan vuruş · krit_hasar · krit_agir: kritik, Ağır'ın beklemesini siler · yanki: nefesin ikinci püskürmesi
#   can: en yüksek can · alinan: aldığın hasar · agir_zirh: Ağır hazırlanırken az hasar · olum_can, olum_puan: düşman ölünce
#   dondur: tam zamanında kaçınca (sn) · kacin_hak, kacin_hiz · iksir, iksir_hiz · kapi_can, oz, sans: iniş
class_name EdinEtki
extends RefCounted

static func total(R: Dictionary, save: Dictionary) -> Dictionary:
	var t := {}
	if save.get("me") is Dictionary:
		var asleep := EdinDescent.asleep(save, "levha")
		for id in save["me"].get("takili", []):
			var lv := EdinMe.level(save, id)
			if lv > 0 and R["me"]["levhalar"].has(id) and not id in asleep: for k in R["me"]["levhalar"][id]["etki"]: _add(t, k, EdinMe.value(R, id, k, lv))
	var city := EdinCity.effects(R, save); for k in city: _add(t, k, float(city[k]))
	var run = EdinDescent.run_of(save)
	if run == null: var age: Dictionary = EdinAge.kind(R, save).get("etki", {}); for k in age: _add(t, k, float(age[k]))
	else:
		for x in [["kut", "kutlar"], ["bedel", "bedeller"]]:
			for id in run[x[0]]:
				var d: Dictionary = R["inis"][x[1]].get(id, {})
				for k in d.get("etki", {}): _add(t, k, float(d["etki"][k]) * int(run[x[0]][id]))
		if run["bedel"].has("iksir"): t["iksir_yok"] = 1.0
		for k in R["inis"]["alt"]: if t.has(k) and R["inis"]["alt"][k] is float: t[k] = maxf(t[k], float(R["inis"]["alt"][k]))
	return t

static func _add(t: Dictionary, k: String, v: float) -> void: t[k] = float(t.get(k, 0.0)) + v

static func hp_mult(R: Dictionary, save: Dictionary) -> float:
	if not save.get("me") is Dictionary and not save.get("sehir") is Dictionary and EdinDescent.run_of(save) == null: return 1.0
	return 1.0 + float(total(R, save).get("can", 0.0))

## Metindeki {anahtar%}, {-anahtar%} ve {anahtar} yerlerini doldurur
static func fill(text: String, v: Dictionary) -> String:
	for k in v:
		if v[k] is String: text = text.replace("{%s}" % k, v[k]); continue
		var p := str(roundi(absf(float(v[k])) * 100.0))
		text = text.replace("{%s%%}" % k, p).replace("{-%s%%}" % k, p).replace("{%s}" % k, String.num(float(v[k]), 1).trim_suffix(".0").replace(".", ","))
	return text
