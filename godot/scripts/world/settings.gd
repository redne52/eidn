# Edin — Oyuncu ayarları (kayıttan ayrı dosya): görüntü kalitesi, ses, müzik, titreşim, kamera hızı.
class_name EdinSettings
extends RefCounted

const PATH := "user://ayarlar.json"
const DEF := {"kalite": "oto", "ses": 0.9, "muzik": 0.6, "titresim": true, "kamera": 1.0, "sarsinti": true, "fps": false, "ad": ""}
static var v := {}

static func load_all() -> void:
	v = DEF.duplicate()
	if FileAccess.file_exists(PATH):
		var d = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if d is Dictionary: for k in DEF: if d.has(k) and typeof(d[k]) == typeof(DEF[k]): v[k] = d[k]

static func g(k: String): 
	if v.is_empty(): load_all()
	return v[k]

static func put(k: String, val) -> void:
	if v.is_empty(): load_all()
	v[k] = val
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(v))
