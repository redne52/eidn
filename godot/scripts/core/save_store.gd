# Edin — Kayıt köprüsü. JS ile AYNI kayıt biçimi (game.toSave(), version alanı).
# Sürüm geçişi game/src/core/migrate.js'tedir; Godot şimdilik yalnızca güncel sürümü (3) kabul eder,
# daha eski kayıtlar için migrate.js'in GDScript portu sonraki aşamadadır (bkz. godot/MIGRATION.md).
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
	if int(d.get("version", 1)) != SAVE_VERSION: return null
	return d
