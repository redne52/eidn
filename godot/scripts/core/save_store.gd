# Edin — Kayıt köprüsü. JS ile AYNI kayıt biçimi (game.toSave(), version alanı).
# Eski sürümler (v1, v2) migrate.gd ile yükseltilir (migrate.js portu).
class_name SaveStore
extends RefCounted

const SAVE_VERSION := 3
const PATH := "user://edin_save.json"

static func save(data: Dictionary, path := PATH) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null: return false
	f.store_string(JSON.stringify(data))
	return true

static func load_save(path := PATH):
	if not FileAccess.file_exists(path): return null
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(d) != TYPE_DICTIONARY: return null
	return EdinMigrate.run(JSON.parse_string(FileAccess.get_file_as_string("res://data/rules.json")), d) if int(d.get("version", 1)) != SAVE_VERSION else d
