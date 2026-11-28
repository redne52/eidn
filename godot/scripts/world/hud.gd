# Edin — Basit gösterge: aktif ejderhanın adı, seviyesi ve statları (rules.json'dan).
extends Label

@export var creature_id := "ejder_ates"
@export var level := 1

func _ready() -> void:
	var s := Rules.creature_stats(creature_id, level)
	text = "%s — Sv %d\nCan %d · Saldırı %.1f · Savunma %.1f\nWASD: hareket · Tekerlek: yakınlaştır" % [
		Rules.data["creatures"][creature_id]["name"], level, s["maxHp"], s["atk"], s["def"]]
