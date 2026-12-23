# Edin — Oyuncu ejderhası: WASD ya da dokunmatik joystick, kameraya göre yön. Hız rules.json constants.moveSpeed.
# Saha savaşı: saldırırken yavaşlar ve hedefe döner (face_dir), kaçınmada kısa atılma yapar (dash).
extends CharacterBody3D

@export var creature_id := "ejder_ates"
@export var turn_speed := 10.0
var speed := 5.0
var camera: Camera3D
var touch_dir := Vector2.ZERO  # dokunmatik joystick (touch_stick.gd); boşken klavye geçerli
var move_scale := 1.0          # saldırı sırasında < 1
var face_dir := Vector3.ZERO   # sıfır değilse ejderha bu yöne döner (hedef)
var dash_vel := Vector3.ZERO
var dash_left := 0.0
var locked := false            # ölüm/geçiş sırasında girdi kapalı
var world: EdinKiyiWorld       # zemin yüksekliği ve engeller
var run_t := 0.0               # kesintisiz yürüme süresi: savaş dışında koşuya geçer
var can_run := true
var auto_dir := Vector3.ZERO   # saldırı için hedefe kendiliğinden yürüme (girdi yokken)

func _ready() -> void:
	speed = float(Rules.c()["moveSpeed"])

func input_dir() -> Vector2:
	if touch_dir.length() > 0.0: return touch_dir
	return Input.get_vector("move_left", "move_right", "move_forward", "move_back")

## Girdi yönü dünya uzayında (kameraya göre), normalleştirilmiş; girdi yoksa sıfır.
func move_dir() -> Vector3:
	var iv := input_dir()
	var dir := Vector3(iv.x, 0, iv.y)
	if camera:
		var b := camera.global_transform.basis
		var fwd := Vector3(b.z.x, 0, b.z.z).normalized()
		var right := Vector3(b.x.x, 0, b.x.z).normalized()
		dir = (right * iv.x + fwd * iv.y)
	return dir.normalized() if dir.length() > 0.01 else Vector3.ZERO

func forward() -> Vector3:
	return Vector3(sin(rotation.y), 0, cos(rotation.y))

func dash(v: Vector3, dur: float) -> void:
	dash_vel = v; dash_left = dur
	if dur > 0.0 and v.length() > 0.01: rotation.y = atan2(v.x, v.z)

func _physics_process(delta: float) -> void:
	var mdl := get_node_or_null("Model")
	RenderingServer.global_shader_parameter_set("oyuncu_poz", global_position)
	if dash_left > 0.0:
		dash_left -= delta
		velocity = Vector3(dash_vel.x, 0, dash_vel.z)
		_step(delta)
		if mdl: mdl.walk(1.0)
		return
	var dir := Vector3.ZERO if locked else move_dir()
	if dir == Vector3.ZERO and not locked and auto_dir.length() > 0.01: dir = auto_dir
	var look := face_dir if face_dir.length() > 0.01 else dir
	if look.length() > 0.01:
		var target := atan2(look.x, look.z)
		rotation.y = lerp_angle(rotation.y, target, clamp(turn_speed * delta, 0.0, 1.0))
	var amt := 1.0 if touch_dir == Vector2.ZERO else clampf(touch_dir.length() * 1.15, 0.35, 1.0)
	run_t = run_t + delta if dir != Vector3.ZERO and can_run and amt > 0.9 and move_scale >= 1.0 else 0.0
	var W: Dictionary = Rules.data["field"]["world"]
	var run := lerpf(1.0, float(W["runMult"]), smoothstep(float(W["runAfterSec"]), float(W["runAfterSec"]) + 0.6, run_t))
	var want := dir * speed * move_scale * run * amt
	velocity = velocity.lerp(want, 1.0 - exp(-14.0 * delta)) if want.length() > 0.1 else velocity.move_toward(Vector3.ZERO, 40.0 * delta)
	velocity.y = 0.0
	_step(delta)
	if mdl:
		mdl.walk(velocity.length() / maxf(speed, 0.01))
		if mdl.has_method("lean"): mdl.lean(wrapf(atan2(look.x, look.z) - rotation.y, -PI, PI) if look.length() > 0.01 else 0.0, delta)

func _step(delta: float) -> void:
	var p := global_position + velocity * delta
	global_position = world.resolve(p, 0.6) if world else p
