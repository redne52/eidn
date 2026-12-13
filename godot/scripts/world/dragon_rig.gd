# Edin — İskeletli ejderha için prosedürel kemik animatörü (game/src/ui/models/skelAnim.js'in Godot karşılığı).
# Her karede eşlenen bütün kemikler bind pozuna döner, sonra kanallardan hesaplanan dönüşler eklenir:
#   yürüyüş döngüsü (bacaklar yarım faz farkıyla), nefes, boyun/baş bakınma, kanat titreşimi ve çırpışı,
#   kuyruk dalgası, çene. Eylemler (ısırık, ağır saldırı, bitirici, darbe alma, blok, kaçınma, zafer,
#   ruh yutma, ölüm) kanalları zaman çizelgesiyle hedefe sürer.
# Dönüş eksenleri GLB sahne kökünün uzayındadır (harita "frame"); kemiğin yerel uzayına şöyle çevrilir:
#   yerel = P⁻¹ · D · P · bind   (P: ebeveynin bind pozundaki sahne-uzayı yönelimi)
# Buradaki sayılar animasyon eğrileridir (görsel), oyun kuralı değildir.
extends Node

const DEF := {"jaw": 0.04, "wingOpen": -0.35, "wingFwd": 0.0, "flapAmp": 0.0, "flapSpd": 9.0, "neck": 0.0,
	"head": 0.0, "yaw": 0.0, "crouch": 0.0, "tailCurl": 0.0, "droop": 0.0, "legSplay": 0.0, "roar": 0.0}

# Eylem zaman çizelgeleri: [kanallar, hız, bekleme sn] adımları (skelAnim.js ile aynı)
const ACTIONS := {
	"quick": [[{"neck": -0.25, "head": -0.15, "jaw": 0.5}, 18.0, 0.11], [{"neck": 0.45, "head": 0.25, "jaw": 1.0}, 22.0, 0.08], [{"jaw": 0.05}, 30.0, 0.12]],
	"heavy": [[{"wingOpen": 1.0, "neck": -0.35, "head": -0.2, "jaw": 0.6, "flapAmp": 0.0, "tailCurl": -0.4}, 9.0, 0.2],
		[{"flapAmp": 0.75, "flapSpd": 15.0}, 12.0, 0.33], [{"flapAmp": 0.0, "neck": 0.5, "head": 0.3, "jaw": 1.0, "wingOpen": 0.6}, 18.0, 0.15], [{"jaw": 0.1}, 12.0, 0.15]],
	"finisher": [[{"wingOpen": 1.1, "neck": -0.55, "head": -0.35, "jaw": 0.35, "flapAmp": 0.35, "flapSpd": 11.0, "tailCurl": -0.6}, 8.0, 0.45],
		[{"flapAmp": 0.0, "neck": 0.4, "head": 0.35, "jaw": 1.2, "wingOpen": 0.9}, 14.0, 0.55], [{"jaw": 0.15}, 10.0, 0.1]],
	"hit": [[{"neck": -0.35, "head": -0.2, "jaw": 0.5, "flapAmp": 0.15, "flapSpd": 22.0}, 20.0, 0.14]],
	"hit_heavy": [[{"neck": -0.49, "head": -0.2, "jaw": 0.5, "flapAmp": 0.3, "flapSpd": 22.0}, 20.0, 0.14]],
	"block": [[{"wingFwd": 1.0, "wingOpen": 0.3, "head": 0.2}, 22.0, 0.18]],
	"dodge": [[{"wingOpen": 0.9, "flapAmp": 0.6, "flapSpd": 16.0}, 18.0, 0.22]],
	"victory": [[{"wingOpen": 1.1, "neck": -0.4, "head": -0.35, "roar": 1.0, "flapAmp": 0.55, "flapSpd": 12.0, "tailCurl": -0.5}, 8.0, 0.75]],
	"absorb": [[{"neck": -0.1, "jaw": 1.05, "wingOpen": 0.35}, 9.0, 0.8], [{"jaw": 0.1}, 10.0, 0.2]],
	"die": [[{"crouch": 0.6, "neck": 0.2, "jaw": 0.5, "wingOpen": 0.4}, 6.0, 0.25],
		[{"crouch": 0.9, "droop": 1.0, "wingOpen": 0.8, "wingFwd": 0.0, "jaw": 0.35, "legSplay": 0.6, "tailCurl": 0.0}, 4.0, 0.55]],
}

var sk: Skeleton3D
var map: Dictionary
var F := Vector3(-1, 0, 0); var L := Vector3(0, 0, 1); var U := Vector3.UP
var info := {}          # kemik adı -> {i, bind, P, Pi}
var D := {}             # kemik adı -> bu karede biriken sahne-uzayı dönüşü
var cur := {}; var tgt := {}; var rate := {}
var t := 0.0
var walk_target := 0.0; var walk_amp := 0.0; var walk_ph := 0.0
var flap_ph := 0.0; var flap_auto := 0.0; var next_flap := 3.0
var seq := 0
var dead := false
var ready_ok := false

## Model köküne bağlanır; iskelet ya da harita eşleşmezse false döner (çağıran animasyonsuz devam eder).
func setup(model_root: Node3D, rig_map: Dictionary) -> bool:
	var list := model_root.find_children("*", "Skeleton3D", true, false)
	if list.is_empty(): return false
	sk = list[0]; map = rig_map
	var fr: Dictionary = map.get("frame", {})
	if fr.has("forward"): F = _v(fr["forward"]); L = _v(fr["left"]); U = _v(fr["up"])
	# iskelet düğümünün model köküne göre dönüşü (GLB sahne uzayı)
	var qs := Quaternion.IDENTITY
	var n: Node = sk
	while n and n != model_root:
		if n is Node3D: qs = (n as Node3D).quaternion * qs
		n = n.get_parent()
	for raw in _names(map):
		var bn := _godot_name(raw)
		var i := sk.find_bone(bn)
		if i < 0: push_warning("Kemik bulunamadı: " + bn); return false
		var p := sk.get_bone_parent(i)
		var P := qs * (sk.get_bone_global_rest(p).basis.get_rotation_quaternion() if p >= 0 else Quaternion.IDENTITY)
		info[raw] = {"i": i, "bind": sk.get_bone_rest(i).basis.get_rotation_quaternion(), "P": P, "Pi": P.inverse()}
	for k in DEF: cur[k] = DEF[k]; tgt[k] = DEF[k]; rate[k] = 8.0
	t = randf() * 10.0
	ready_ok = true
	return true

static func _v(a: Array) -> Vector3: return Vector3(a[0], a[1], a[2]).normalized()

static func _godot_name(s: String) -> String:
	# Three.js 'tripoRoot' <- GLB 'tripo::Root' -> Godot 'tripo__Root'
	return "tripo__" + s.substr(5) if s.begins_with("tripo") else s

static func _names(m: Dictionary) -> Array:
	var out := []
	var visit := func(v, self_ref) -> void:
		if v is String:
			if not v.begins_with("_") and not out.has(v): out.append(v)
		elif v is Array:
			for x in v: self_ref.call(x, self_ref)
		elif v is Dictionary:
			for k in v:
				if k != "frame" and k != "_not": self_ref.call(v[k], self_ref)
	visit.call(m, visit)
	return out

# ---------------------------------------------------------------- dışa açık
## 0..1: yürüyüş şiddeti (oyuncu hızı / en yüksek hız)
func walk(amount: float) -> void:
	walk_target = clampf(amount, 0.0, 1.0)

## Eylem oynatır: quick, heavy, finisher, hit, hit_heavy, block, dodge, victory, absorb, die
func act(name: String) -> void:
	if not ready_ok or not ACTIONS.has(name): return
	if dead and name != "die": return
	seq += 1
	_run(ACTIONS[name], seq, name == "die")

func revive() -> void:
	dead = false; seq += 1; _defaults(6.0)

# ---------------------------------------------------------------- iç işleyiş
func _run(steps: Array, my: int, is_die: bool) -> void:
	for s in steps:
		_set_ch(s[0], s[1])
		await get_tree().create_timer(s[2]).timeout
		if my != seq: return
	if is_die: dead = true
	else: _defaults(8.0)

func _set_ch(o: Dictionary, r: float) -> void:
	for k in o: tgt[k] = float(o[k]); rate[k] = r

func _defaults(r: float) -> void: _set_ch(DEF, r)

func _rot(name: String, axis: Vector3, ang: float) -> void:
	if ang == 0.0 or not is_finite(ang) or not info.has(name): return
	D[name] = Quaternion(axis, ang) * D.get(name, Quaternion.IDENTITY)

func _wing(side: String, open: float, fwd: float, flap: float) -> void:
	var w: Dictionary = map["wingL"] if side == "L" else map["wingR"]
	var sg := 1.0 if side == "L" else -1.0
	var raise := 0.32 * open + flap * 0.55 - 0.25 * fwd
	var sweep := -0.55 * fwd + 0.12 * open
	_rot(w["upper"], F, sg * raise)
	_rot(w["upper"], U, -sg * sweep)
	if w.has("fore"): _rot(w["fore"], F, sg * (0.18 * open + flap * 0.25))
	_rot(w["hand"], F, sg * (0.15 * open + flap * 0.3))
	var fingers: Array = w["fingers"]
	for i in fingers.size():
		var k := (i - 1.5) / 1.5
		_rot(fingers[i][0], U, -sg * k * 0.22 * open)
		_rot(fingers[i][0], F, sg * flap * 0.12)

func _leg(side: String, swing: float, bend: float, crouch: float) -> void:
	var g: Dictionary = map["legL"] if side == "L" else map["legR"]
	_rot(g["hip"], L, -swing - 0.42 * crouch)
	_rot(g["knee"], L, bend + 0.75 * crouch)
	_rot(g["ankle"], L, -bend * 0.6 - 0.38 * crouch)
	_rot(g["foot"], L, bend * 0.35 + swing * 0.3)

func _process(dt: float) -> void:
	if not ready_ok: return
	t += dt
	for k in cur: cur[k] += (tgt[k] - cur[k]) * minf(1.0, dt * rate[k])
	walk_amp += (walk_target - walk_amp) * minf(1.0, dt * 8.0)
	if walk_amp > 0.02: walk_ph += dt * (5.5 + 4.5 * walk_amp)
	if walk_amp > 0.75 and not dead:   # koşarken ara sıra kanat çırpışı
		next_flap -= dt
		if next_flap <= 0.0: flap_auto = 1.6; next_flap = 2.5 + randf() * 2.5
	flap_auto = maxf(0.0, flap_auto - dt)
	var auto_amp := sin((1.6 - flap_auto) / 1.6 * PI) * 0.7 if flap_auto > 0.0 else 0.0
	flap_ph += dt * cur["flapSpd"]
	var flap: float = (cur["flapAmp"] + auto_amp) * sin(flap_ph)
	D.clear()
	var br := sin(t * 2.2)
	var iw := 0.0 if dead else 1.0 - walk_amp * 0.5
	for n in map["spine"]: _rot(n, L, br * 0.012 * iw + cur["crouch"] * 0.06 + walk_amp * 0.04)
	var look := sin(t * 0.55) * 0.12 * iw + sin(t * 1.7) * 0.03 * iw
	for n in map["neck"]:
		_rot(n, L, (cur["neck"] + cur["droop"] * 0.5) / 3.0 + br * 0.01 * iw)
		_rot(n, U, (cur["yaw"] + look) / 3.0)
	_rot(map["head"], L, cur["head"] + cur["droop"] * 0.3 - cur["roar"] * 0.25)
	var chew := maxf(0.0, sin(walk_ph)) * 0.05 if walk_amp > 0.5 else 0.0
	_rot(map["jaw"], L, clampf(cur["jaw"] + cur["roar"] * 0.6, 0.0, 1.2) * 0.55 + chew)
	var flut := sin(t * 3.1) * 0.03 * iw
	_wing("L", cur["wingOpen"] - walk_amp * 0.25, cur["wingFwd"], flap + flut)
	_wing("R", cur["wingOpen"] - walk_amp * 0.25, cur["wingFwd"], flap + flut)
	var a := 0.42 * walk_amp; var b := 0.65 * walk_amp
	_leg("L", a * sin(walk_ph), b * maxf(0.0, cos(walk_ph)) + cur["legSplay"] * 0.3, cur["crouch"])
	_leg("R", a * sin(walk_ph + PI), b * maxf(0.0, cos(walk_ph + PI)) + cur["legSplay"] * 0.3, cur["crouch"])
	var tail: Array = map["tail"]
	for i in tail.size():
		var k := float(i) / tail.size()
		_rot(tail[i], U, sin(t * 1.3 - i * 0.45) * (0.035 + 0.03 * k) * (0.0 if dead else 1.0) + sin(walk_ph - i * 0.5) * 0.06 * walk_amp)
		_rot(tail[i], L, -cur["tailCurl"] * 0.06 + cur["droop"] * 0.04)
	for n in info:
		var inf: Dictionary = info[n]
		if D.has(n): sk.set_bone_pose_rotation(inf["i"], inf["Pi"] * D[n] * inf["P"] * inf["bind"])
		else: sk.set_bone_pose_rotation(inf["i"], inf["bind"])

## Test: kanalların anlık değeri
func channels() -> Dictionary:
	var o := cur.duplicate(); o["walkAmp"] = walk_amp
	return o
