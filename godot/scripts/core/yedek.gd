# Edin — Kayıt yedeği: bütün ilerleme tek satırlık bir yazıya sıkışır ve yazıdan geri açılır.
# Biçim: EDIN1.<base64(gzip(kayıt JSON'u))>.<sha256'nın ilk 8 harfi>. Kopyalarken araya giren boşluk ve satır sonu sorun olmaz.
class_name EdinYedek
extends RefCounted

const HEAD := "EDIN1"
const MAX := 4 * 1024 * 1024

static func encode(save: Dictionary) -> String:
	var raw := JSON.stringify(save).to_utf8_buffer(); var b := Marshalls.raw_to_base64(raw.compress(FileAccess.COMPRESSION_GZIP))
	return "%s.%s.%s" % [HEAD, b, b.sha256_text().left(8)]

## Dönen: {save} ya da {why}. Yazının başında ya da sonunda başka söz olabilir
static func decode(R: Dictionary, text: String) -> Dictionary:
	var re := RegEx.create_from_string("[\\s\\x{200B}\\x{FEFF}]+"); var t := re.sub(text, "", true); var at := t.find(HEAD + ".")
	if at < 0: return {"why": "Bu bir Edin yedeği değil."}
	var p := t.substr(at).split(".")
	if p.size() < 3 or p[1].sha256_text().left(8) != p[2].left(8): return {"why": "Yedek eksik ya da bozuk. Yazının tamamını kopyala."}
	var raw := Marshalls.base64_to_raw(p[1]).decompress_dynamic(MAX, FileAccess.COMPRESSION_GZIP)
	var js := JSON.new(); if raw.is_empty() or js.parse(raw.get_string_from_utf8()) != OK: return {"why": "Yedek okunamadı."}
	return check(R, js.data)

## Kaydın bu oyunda açılabileceğini doğrular; eski sürümü yükseltir
static func check(R: Dictionary, d) -> Dictionary:
	if not d is Dictionary or not d.get("creature") is Dictionary: return {"why": "Bu bir Edin yedeği değil."}
	var v := int(d.get("version", 1)) if d.get("version", 1) is float or d.get("version", 1) is int else 99
	if v > SaveStore.SAVE_VERSION: return {"why": "Bu yedek daha yeni bir sürümden. Önce oyunu güncelle."}
	if v != SaveStore.SAVE_VERSION: d = EdinMigrate.run(R, d)
	if not d is Dictionary or not R["creatures"].has(d["creature"].get("id", "")) or not d["creature"].get("level") is float and not d["creature"].get("level") is int: return {"why": "Yedek okunamadı."}
	for k in ["bag", "stats", "flags"]: if not d.get(k) is Dictionary: return {"why": "Yedek okunamadı."}
	return {"save": d}

static func summary(R: Dictionary, s: Dictionary) -> String:
	return "%s · Seviye %d · %d galibiyet" % [R["creatures"][s["creature"]["id"]]["name"], int(s["creature"]["level"]), int(s["stats"].get("wins", 0))]
