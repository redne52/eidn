# Edin — Üçüncü şahıs takip kamerası: sürükleyerek döndürme (telefonda ekranın boş yeri, bilgisayarda orta tuş ya da ←/→),
# yakınlaştırma, savaşta hedefi kadraja alma, yapıların içine girmeme, vuruş titreşimi ve kısa yakınlaşma.
extends Camera3D

@export var target_path: NodePath
@export var smooth := 7.0
var target: Node3D
var world: EdinKiyiWorld
var focus_enemy: Node3D = null    # savaş hedefi (field_controller verir)
var yaw := 0.0
var pitch := deg_to_rad(31.0)
var dist := 9.2
var shake_amt := 0.0
var _kick := 0.0
var _yaw_t := 0.0
var _pitch_t := deg_to_rad(31.0)
var _dist_t := 9.2
var _d := 9.2
var _pos := Vector3.ZERO
var _finger := -2
var cinematic := false            # açılış ekranı: yavaş dönüş
var _ct := 0.0

func shake(a: float) -> void: if EdinSettings.g("sarsinti"): shake_amt = maxf(shake_amt, a)
func kick(a: float) -> void: _kick = maxf(_kick, a)

func _ready() -> void:
	fov = 52.0; near = 0.15; far = 420.0
	target = get_node_or_null(target_path)
	snap()

func snap() -> void:
	if target: _pos = target.global_position; yaw = _yaw_t; pitch = _pitch_t; _d = _dist_t; _place(0.0)

func _unhandled_input(e: InputEvent) -> void:
	if cinematic: return
	var sp: float = 0.0045 * EdinSettings.g("kamera")
	if e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP: _dist_t = maxf(5.0, _dist_t * 0.9)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN: _dist_t = minf(16.0, _dist_t * 1.1)
	elif e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_MIDDLE: _turn(e.relative * sp)
	elif e is InputEventScreenTouch:
		if e.pressed and _finger == -2: _finger = e.index
		elif not e.pressed and e.index == _finger: _finger = -2
	elif e is InputEventScreenDrag and e.index == _finger: _turn(e.relative * sp)

func _turn(d: Vector2) -> void:
	if target and target.get("locked"): return
	_manual = 1.6; _yaw_t -= d.x; _pitch_t = clampf(_pitch_t + d.y, deg_to_rad(12), deg_to_rad(62))

func look_from_behind() -> void: if target: _yaw_t = target.rotation.y + PI; _pitch_t = deg_to_rad(26)

var _manual := 0.0
var _extra := 0.0                 # savaşta hedef uzaklaştıkça eklenen mesafe
const SHOULDER := 0.85            # savaşta hedefin ejderhanın arkasında kalmaması için yana kayma (rad)
const FOCUS_MAX := 13.0           # daha uzaktaki hedef artık kadraja alınmaz (patronlarda daha geniş)
var _lift := 0.0
var _tall := 0.0                  # uzun patronda bakış yükselir ve kamera açılır
func _process(delta: float) -> void:
	if not target: return
	if cinematic: _cine(delta); return
	var q := float(Input.is_key_pressed(KEY_LEFT)) - float(Input.is_key_pressed(KEY_RIGHT))
	if q != 0.0: _yaw_t += q * delta * 2.0; _manual = 1.6
	_manual = maxf(0.0, _manual - delta)
	# elle çevrilmiyorsa kamera yürüyüş yönüne yavaşça hizalanır; geriye yürürken dönmez
	if _manual <= 0.0 and focus_enemy == null and target is CharacterBody3D and target.velocity.length() > 1.5:
		var df := wrapf(atan2(target.velocity.x, target.velocity.z) + PI - _yaw_t, -PI, PI); _yaw_t += sin(df) * 0.75 * delta * (1.0 if absf(df) < 2.4 else 0.0)
	var k := 1.0 - exp(-smooth * delta)
	var want := target.global_position
	var extra := 0.0; var boss: bool = focus_enemy != null and is_instance_valid(focus_enemy) and focus_enemy.get("boss") == true
	_tall = lerpf(_tall, 1.0 if boss and focus_enemy.visible else 0.0, 1.0 - exp(-1.8 * delta))
	if focus_enemy and is_instance_valid(focus_enemy) and focus_enemy.visible and target.global_position.distance_to(focus_enemy.global_position) < FOCUS_MAX + (9.0 if boss else 0.0):
		var rel := focus_enemy.global_position - target.global_position; rel.y = 0.0; var sep := rel.length()
		var mv: Vector3 = target.move_dir() if target.has_method("move_dir") else Vector3.ZERO
		var flee := mv != Vector3.ZERO and sep > 0.1 and mv.dot(rel / sep) < -0.35
		# hedef kamerayla ejderhanın arasındaysa ekranın altından taşmasın: kadraj ona daha çok kayar ve biraz açılır
		var side := clampf(rel.dot(Vector3(sin(yaw), 0, cos(yaw))) / maxf(sep, 0.1), 0.0, 1.0)
		want += rel.limit_length(7.0) * lerpf(0.3, 0.5, side); extra = clampf((sep - lerpf(4.0, 2.5, side)) * 0.5, 0.0, 1.6)
		# savaş kamerası: hedef önde ve ejderhanın omzunun yanında kalır. Kaçarken dönmez (yön tuşları tersine dönmesin),
		# elle çevrilince 1,6 sn karışmaz.
		if _manual <= 0.0 and not flee and sep > 0.6:
			var off := wrapf(atan2(-rel.x, -rel.z) - _yaw_t, -PI, PI); off -= (signf(off) if absf(off) > 0.05 else 1.0) * SHOULDER
			_yaw_t += clampf(off * (3.0 if mv == Vector3.ZERO else 2.0), -2.6, 2.6) * delta
	else:
		if target is CharacterBody3D: want += target.velocity * Vector3(0.16, 0, 0.16)
	_lift = lerpf(_lift, 0.10 if focus_enemy and is_instance_valid(focus_enemy) else 0.0, 1.0 - exp(-2.5 * delta))   # savaşta biraz yukarıdan: hedefin gövdesi ejderhanın üstünde kalır
	_extra = lerpf(_extra, extra, 1.0 - exp(-2.5 * delta))
	_pos = _pos.lerp(want, k)
	yaw = lerp_angle(yaw, _yaw_t, 1.0 - exp(-14.0 * delta)); pitch = lerpf(pitch, minf(_pitch_t + _lift, deg_to_rad(62)), 1.0 - exp(-14.0 * delta))
	_place(delta)

func _place(delta: float) -> void:
	var look := _pos + Vector3(0, 1.25 + _tall * 0.75, 0)
	var dir := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	var want := _dist_t + _extra + _tall * 2.6; var full := want
	if world:
		var t := 1.5
		while t < full:
			if world.cam_blocked(look + dir * t): want = maxf(2.2, t - 0.7); break
			t += 0.5
	_d = lerpf(_d, want, 1.0 - exp(-(18.0 if want < _d else 4.0) * delta)) if delta > 0.0 else want
	global_position = look + dir * _d
	if world: global_position.y = maxf(global_position.y, world.height_at(global_position.x, global_position.z) + 0.6)
	look_at(look + Vector3(0, 0.25, 0))
	_kick = move_toward(_kick, 0.0, delta * 14.0); fov = 52.0 - _kick
	if shake_amt > 0.001:
		var a := shake_amt
		h_offset = randf_range(-1, 1) * a; v_offset = randf_range(-1, 1) * a
		shake_amt = move_toward(shake_amt, 0.0, delta * 0.9)
	else: h_offset = 0.0; v_offset = 0.0

func _cine(dt: float) -> void:   # açılış: ejderhanın çevresinde ağır dönüş, arkada Ruh Kapısı
	_ct += dt
	var a := PI + 0.55 + sin(_ct * 0.09) * 0.5; var c := target.global_position
	var p := c + Vector3(sin(a) * 6.2, 1.55 + sin(_ct * 0.13) * 0.35, cos(a) * 6.2)
	if world: p.y = maxf(p.y, world.height_at(p.x, p.z) + 0.7)
	global_position = p; fov = 46.0; look_at(c + Vector3(0, 1.75, 0) + global_transform.basis.x * 0.0)
