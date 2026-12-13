# Edin — Haritadaki canavar. Tip ve seviye rules.json zones[].monsters'tan.
extends Node3D

@export var type_id := "basmu"
@export var zone_id := "kiyi"
var level := 1
var def: Dictionary
var alive := true
var respawn_left := 0.0
var home := Vector3.ZERO
var model: Node3D
var label: Label3D
var t := 0.0

func setup(rng: EdinRng) -> void:
	for z in Rules.data["zones"]:
		if z["id"] == zone_id:
			for m in z["monsters"]:
				if m["id"] == type_id: def = m
	level = rng.int_range(int(def["levels"][0]), int(def["levels"][1]))
	home = position

func _ready() -> void:
	model = Node3D.new(); model.set_script(load("res://scripts/world/dragon_model.gd"))
	model.creature_id = type_id; model.target_height = 1.2; model.fallback_color = Color(0.35, 0.55, 0.3)
	add_child(model)
	label = Label3D.new(); label.position.y = 1.8; label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 48; label.outline_size = 8; add_child(label)

func info() -> Dictionary:
	return {"typeId": type_id, "level": level, "rare": def.get("rare", false), "isGuardian": false,
		"pos": {"x": position.x + 30.0, "z": position.z + 30.0}}

func refresh_label(player_level: int) -> void:
	var colors := {"kirmizi": Color.RED, "turuncu": Color.ORANGE, "sari": Color.YELLOW, "yesil": Color.GREEN, "gri": Color.GRAY}
	var diff := level - player_level
	var col := "gri"
	for row in Rules.data["levelDiff"]:
		if diff >= row["minDiff"]: col = row["color"]; break
	label.text = "%s  Sv %d" % [def.get("name", type_id), level]
	label.modulate = colors.get(col, Color.WHITE)

func kill() -> void:
	alive = false
	respawn_left = float(Rules.c()["monsterRespawnSeconds"])
	visible = false

func _process(delta: float) -> void:
	t += delta
	if alive and model: model.position.y = sin(t * 2.0) * 0.05
	if not alive:
		respawn_left -= delta
		if respawn_left <= 0.0:
			alive = true; visible = true; scale = Vector3.ONE; position = home
