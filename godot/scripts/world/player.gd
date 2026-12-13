# Edin — Oyuncu ejderhası: WASD ya da dokunmatik joystick, kameraya göre yön. Hız rules.json constants.moveSpeed.
extends CharacterBody3D

@export var creature_id := "ejder_ates"
@export var turn_speed := 10.0
var speed := 5.0
var camera: Camera3D
var touch_dir := Vector2.ZERO  # dokunmatik joystick (touch_stick.gd); boşken klavye geçerli

func _ready() -> void:
	speed = float(Rules.c()["moveSpeed"])

func input_dir() -> Vector2:
	if touch_dir.length() > 0.0: return touch_dir
	return Input.get_vector("move_left", "move_right", "move_forward", "move_back")

func _physics_process(delta: float) -> void:
	var iv := input_dir()
	var dir := Vector3(iv.x, 0, iv.y)
	if camera:
		var b := camera.global_transform.basis
		var fwd := Vector3(b.z.x, 0, b.z.z).normalized()
		var right := Vector3(b.x.x, 0, b.x.z).normalized()
		dir = (right * iv.x + fwd * iv.y)
	if dir.length() > 0.01:
		dir = dir.normalized()
		var target := atan2(dir.x, dir.z)
		rotation.y = lerp_angle(rotation.y, target, clamp(turn_speed * delta, 0.0, 1.0))
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	velocity.y = 0.0 if is_on_floor() else velocity.y - 9.8 * delta
	move_and_slide()
	var mdl := get_node_or_null("Model")
	if mdl: mdl.walk(Vector2(velocity.x, velocity.z).length() / maxf(speed, 0.01))
