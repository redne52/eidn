# Edin — Kan Davası (saf mantık). Seni sahada yenen sıradan canavar ad alır, güçlenir ve kaybettiğin özü taşır. Sayılar rules.json → kan.
# Kayıt: save.kan = {canli: {bölge: {typeId, ad, kademe, level, oz, yer}}, alinan (alınan intikam sayısı), sayac (verilen ad sayısı)}
# Her bölgede en çok bir kan davalı yaşar: o yaşarken başka canavara yenilirsen kaybettiğin özü de o toplar.
class_name EdinFeud
extends RefCounted

static func ensure(save: Dictionary) -> Dictionary:
	if not save.get("kan") is Dictionary: save["kan"] = {}
	var k: Dictionary = save["kan"]
	if not k.get("canli") is Dictionary: k["canli"] = {}
	for x in ["alinan", "sayac"]: k[x] = int(k.get(x, 0))
	return k

## Bölgedeki kan davalı (yoksa null)
static func of(save: Dictionary, zone: String): return save["kan"]["canli"].get(zone) if save.get("kan") is Dictionary and save["kan"].get("canli") is Dictionary else null

static func title(R: Dictionary, f: Dictionary) -> String: return "%s, %s" % [f["ad"], R["kan"]["unvanlar"][int(f["kademe"]) - 1]]

## Yenilgiden sonra. lost: bu yenilgide kaybedilen öz. Dönen: null ya da {tur: "dogdu"|"buyudu"|"topladi", dava}
static func on_loss(R: Dictionary, save: Dictionary, zone: String, m: Dictionary, lost: float):
	var K: Dictionary = R["kan"]; var lv := int(save["creature"]["level"])
	var f = of(save, zone)
	if m.get("kan", false) and f != null:
		var up: bool = int(f["kademe"]) < int(K["enCokKademe"]); if up: f["kademe"] = int(f["kademe"]) + 1
		f["oz"] = float(f["oz"]) + lost; f["level"] = _level(K, f, lv); return {"tur": "buyudu", "dava": f, "kademe": up}
	if f != null:
		if lost <= 0.0: return null
		f["oz"] = float(f["oz"]) + lost; return {"tur": "topladi", "dava": f}
	if lv < int(K["minSeviye"]) or EdinField.tier(m) != "monster" or m.get("inis", false): return null
	var k := ensure(save); var n: int = k["sayac"]; k["sayac"] = n + 1
	f = {"typeId": m["typeId"], "ad": K["adlar"][(n * 5 + int(save.get("seed", 1))) % K["adlar"].size()], "kademe": 1, "level": int(m["level"]), "oz": lost, "yer": n}
	f["level"] = _level(K, f, lv); k["canli"][zone] = f; return {"tur": "dogdu", "dava": f}

static func _level(K: Dictionary, f: Dictionary, player_level: int) -> int: return maxi(int(f["level"]), player_level + int(K["seviyeUstu"][int(f["kademe"]) - 1]))

## Savaşa girecek canavar kaydı: seviyesi ejderhanınkinin altında kalmaz
static func monster(R: Dictionary, save: Dictionary, zone: String) -> Dictionary:
	var f = of(save, zone); if f == null: return {}
	var K: Dictionary = R["kan"]; var i := int(f["kademe"]) - 1; f["level"] = _level(K, f, int(save["creature"]["level"]))
	return {"typeId": f["typeId"], "level": int(f["level"]), "isGuardian": false, "rare": true, "kan": true, "name": title(R, f), "minQuality": K["nitelik"][i],
		"mods": {"hp": float(K["can"][0]) + float(K["can"][1]) * i, "atk": float(K["atk"][0]) + float(K["atk"][1]) * i}, "boy": float(K["boy"][0]) + float(K["boy"][1]) * i}

## İntikam alındı: taşıdığı öz ve ödül taşınan öze geçer, dava kapanır (ikinci çağrı etkisiz). Dönen: null ya da {ad, geri, oz, sekel}
static func on_win(R: Dictionary, save: Dictionary, zone: String, m: Dictionary):
	var f = of(save, zone); if f == null or not m.get("kan", false): return null
	var K: Dictionary = R["kan"]; var k := ensure(save); var oz := 0.0
	for z in R["zones"]: if z["id"] == zone: oz = EdinCombat.jround((10 + 5 * int(f["level"])) * float(z["ozMult"]) * float(K["ozOdul"]) * int(f["kademe"]))
	var sekel := int(K["sekelOdul"]) * int(f["kademe"]) + int(f["level"]) * 2; var back := float(f["oz"])
	save["carriedOz"] = float(save["carriedOz"]) + back + oz; save["sekel"] = int(save["sekel"]) + sekel; k["canli"].erase(zone); k["alinan"] += 1
	return {"ad": title(R, f), "geri": back, "oz": oz, "sekel": sekel}
