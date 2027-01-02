# Edin — Haftanın İnişi (saf mantık): her hafta herkes aynı katlara iner; en derine inen, eşitlikte en hızlı olan öndedir.
# Kayıt: save.hafta = {no, tek: null | skor, cift: null | skor}   skor = {kat, sn, gitti (sunucu aldı), es: {ad, kimlik} (iki kişilikte)}
#        save.kimlik = gizli anahtar (64 onaltılık harf). Sunucuya yalnız o bilinir; sıralamada özeti (acik) görünür.
#   İnişin run sözlüğünde: hafta (hafta numarası), sn (katlarda geçen süre), hafta_bitti (arkadaş ayrıldı ya da oyun kapandı: artık sayılmaz)
# Hafta UTC'ye göre pazartesi başlar: bütün telefonlar ve sunucu aynı haftadadır. Sayılar rules.json → hafta.
class_name EdinHafta
extends RefCounted

static func no(unix: float) -> int: return EdinScribe.week_of(int(floor(unix / 86400.0)))
static func left_sec(unix: float) -> int: return int(((no(unix) + 1) * 7 - 3) * 86400 - unix)
static func left_text(unix: float) -> String:
	var s := left_sec(unix); return "%d gün %d saat" % [s / 86400, s % 86400 / 3600] if s >= 86400 else ("%d saat" % (s / 3600) if s >= 3600 else "%d dakika" % maxi(1, s / 60))
static func time_text(sn: float) -> String: return "%d:%02d" % [int(sn) / 60, int(sn) % 60]
static func tohum(w: int) -> int: return (w * 7368787 + 15485863) % 1000000007

## Başka haftanın skoru kalmaz. Dönen: bu haftanın kaydı
static func ensure(save: Dictionary, w: int) -> Dictionary:
	var h = save.get("hafta")
	if not h is Dictionary or int(h.get("no", -1)) != w: h = {"no": w, "tek": null, "cift": null}; save["hafta"] = h
	return h

## İnişin eki (EdinDescent.begin): bütün bölgeler açık ki katlar herkeste aynı olsun. es: {ad, kimlik} ya da boş
static func extras(R: Dictionary, w: int, es := {}) -> Dictionary:
	var d := {"hafta": w, "sn": 0.0, "tohum": tohum(w), "bolgeler": R["zones"].map(func(z): return z["id"])}
	if not es.is_empty(): d["ortak"] = true; d["es"] = es
	return d

static func kind(run: Dictionary) -> String: return "cift" if run.has("es") else "tek"
static func better(a, b) -> bool: return b == null or int(a["kat"]) > int(b["kat"]) or (int(a["kat"]) == int(b["kat"]) and float(a["sn"]) < float(b["sn"]))

## Kat temizlendi: skor bu haftanın en iyisiyse yazılır. Dönen: yeni en iyi mi
static func mark(save: Dictionary, run: Dictionary) -> bool:
	if not run.has("hafta") or run.get("hafta_bitti", false) or run["hal"] != "kapi": return false
	var h := ensure(save, int(run["hafta"])); var s := {"kat": int(run["kat"]), "sn": snappedf(float(run["sn"]), 0.1), "gitti": false}; var k := kind(run)
	if run.has("es"): s["es"] = run["es"]
	if not better(s, h[k]): return false
	h[k] = s; return true

## Oyun iniş ortasında kapanıp açıldı: tek kişilik inişte süreye ceza eklenir, iki kişilik iniş artık sayılmaz
static func resumed(R: Dictionary, run: Dictionary) -> void:
	if not run.has("hafta"): return
	if run.has("es"): run["hafta_bitti"] = true
	elif run["hal"] == "kat": run["sn"] = float(run["sn"]) + float(R["hafta"]["yenidenSn"])

## Sunucuya gidecek skorlar
static func waiting(save: Dictionary) -> Array:
	var h = save.get("hafta"); if not h is Dictionary: return []
	return ["tek", "cift"].filter(func(k): return h.get(k) is Dictionary and not h[k]["gitti"])

static func payload(save: Dictionary, k: String, ad: String) -> Dictionary:
	var h: Dictionary = save["hafta"]; var s: Dictionary = h[k]; var d := {"tur": k, "ad": ad, "ejder": save["creature"]["id"], "sv": int(save["creature"]["level"]), "kat": int(s["kat"]), "sn": float(s["sn"])}
	if k == "cift": d["es"] = s["es"]["kimlik"]
	return d

static func sent(save: Dictionary, w: int, k: String, kat: int) -> void:
	var h = save.get("hafta"); if h is Dictionary and int(h["no"]) == w and h.get(k) is Dictionary and int(h[k]["kat"]) == kat: h[k]["gitti"] = true

static func public_id(secret: String) -> String: return secret.sha256_text().left(32)
