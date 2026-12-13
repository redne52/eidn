# Edin — Üçüncü şahıs takip kamerası (yumuşak takip, fare tekerleği yakınlaştırma).
extends Camera3D

@export var target_path: NodePath
@export var offset := Vector3(0, 6, 8)
@export var smooth := 6.0
var target: Node3D
var shake_amt := 0.0   # vuruş hissi: kısa titreşim (field.feel)

func shake(a: float) -> void: shake_amt = maxf(shake_amt, a)

func _ready() -> void:
	target = get_node_or_null(target_path)
	if target: global_position = target.global_position + offset

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP: offset *= 0.9
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN: offset *= 1.1
		offset = offset.limit_length(20.0)

func _process(delta: float) -> void:
	if not target: return
	global_position = global_position.lerp(target.global_position + offset, clamp(smooth * delta, 0.0, 1.0))
	look_at(target.global_position + Vector3(0, 1, 0))
	if shake_amt > 0.001:
		global_position += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * shake_amt
		shake_amt = move_toward(shake_amt, 0.0, delta * 1.2)
