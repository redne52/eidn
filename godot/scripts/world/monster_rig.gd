# Edin — Canavar animatörü (Başmu: yılan, Kulullu: balık adam). dragon_rig.gd'nin kemik çözümünü kullanır; pozlar burada.
# Ek kanallar: lunge (öne atılma, m), rise (yükselme), roll (yana devrilme), arm/armR (kollar), twist (gövde dönüşü).
# Sayılar animasyon eğrisidir (görsel), oyun kuralı değildir.
extends "res://scripts/world/dragon_rig.gd"

const DEFM := {"neck": 0.0, "head": 0.0, "jaw": 0.0, "lunge": 0.0, "rise": 0.0, "roll": 0.0, "spine": 0.0, "twist": 0.0, "armR": 0.0, "armRo": 0.0, "armL": 0.0, "droop": 0.0, "wild": 0.0}
const POSES := {
	"yilan": {
		"quick": [[{"neck": -0.75, "head": 0.35, "jaw": 0.7, "lunge": -0.25}, 14.0, 0.2], [{"neck": 1.15, "head": -0.5, "jaw": 1.0, "lunge": 0.75}, 30.0, 0.14], [{"jaw": 0.0, "lunge": 0.1, "neck": 0.2}, 9.0, 0.16]],
		"heavy": [[{"neck": -1.05, "head": 0.6, "jaw": 1.0, "rise": 0.28, "lunge": -0.45, "wild": 1.0}, 6.0, 0.62], [{"neck": 1.45, "head": -0.6, "rise": 0.0, "lunge": 1.1}, 30.0, 0.24], [{"jaw": 0.0, "lunge": 0.0, "wild": 0.0}, 8.0, 0.18]],
		"hit": [[{"neck": -0.7, "head": -0.3, "jaw": 0.8, "lunge": -0.25, "wild": 0.7}, 26.0, 0.12]],
		"die": [[{"neck": -0.9, "jaw": 1.0, "rise": 0.25, "wild": 1.0}, 12.0, 0.24], [{"neck": 1.9, "head": 0.3, "jaw": 0.3, "rise": -0.05, "roll": 0.5, "wild": 0.0, "droop": 1.0}, 7.0, 0.6]],
		"roar": [[{"neck": -0.7, "head": 0.1, "jaw": 1.1, "rise": 0.2, "wild": 0.6}, 9.0, 0.5]]},
	"kulullu": {
		"quick": [[{"twist": -0.55, "armL": 1.3, "spine": -0.12, "lunge": -0.15}, 15.0, 0.2], [{"twist": 0.75, "armL": -0.9, "spine": 0.32, "lunge": 0.55}, 28.0, 0.15], [{"lunge": 0.1}, 9.0, 0.14]],
		"heavy": [[{"armR": 2.3, "armRo": 0.7, "spine": -0.42, "head": 0.25, "twist": 0.4, "rise": 0.32, "jaw": 0.8, "lunge": -0.35}, 6.5, 0.62], [{"armR": 0.35, "armRo": -0.7, "spine": 0.75, "twist": -0.35, "rise": 0.0, "lunge": 1.0}, 30.0, 0.26], [{"lunge": 0.0}, 8.0, 0.18]],
		"hit": [[{"spine": -0.38, "head": -0.3, "twist": 0.35, "jaw": 0.7, "lunge": -0.22, "armL": 0.5}, 26.0, 0.12]],
		"die": [[{"spine": -0.6, "head": -0.5, "armL": 1.2, "armR": 0.8, "jaw": 1.0}, 12.0, 0.26], [{"spine": 1.0, "head": 0.6, "roll": 1.25, "rise": -0.35, "armL": -0.2, "armR": 0.2, "droop": 1.0}, 6.0, 0.6]],
		"roar": [[{"spine": -0.35, "head": -0.35, "jaw": 1.0, "armL": 0.9, "armR": 1.1, "rise": 0.15}, 9.0, 0.5]]}}
const ALIAS := {"finisher": "heavy", "hit_heavy": "hit", "victory": "roar"}
var tur := "yilan"
var node: Node3D
var base_pos := Vector3.ZERO
var base_basis := Basis.IDENTITY

func setup(model_root: Node3D, rig_map: Dictionary) -> bool:
	if not super.setup(model_root, rig_map): return false
	tur = rig_map["frame"]["tur"]; node = model_root; base_pos = node.position; base_basis = node.transform.basis
	cur.clear(); tgt.clear(); rate.clear()
	for k in DEFM: cur[k] = 0.0; tgt[k] = 0.0; rate[k] = 8.0
	return true

func act(name: String) -> void:
	var n: String = ALIAS.get(name, name)
	if not ready_ok or not POSES[tur].has(n) or (dead and n != "die"): return
	seq += 1; _run(POSES[tur][n], seq, n == "die")

func _defaults(r: float) -> void: _set_ch(DEFM, r)

func _process(dt: float) -> void:
	if not ready_ok or not node.is_visible_in_tree(): return
	t += dt
	for k in cur: cur[k] += (tgt[k] - cur[k]) * minf(1.0, dt * rate[k])
	walk_amp += (walk_target - walk_amp) * minf(1.0, dt * 7.0)
	walk_ph += dt * (1.6 + 6.5 * walk_amp)
	D.clear()
	var alive_k := 0.0 if dead else 1.0
	if tur == "yilan": _snake(alive_k)
	else: _merman(alive_k)
	for n in info:
		var inf: Dictionary = info[n]
		sk.set_bone_pose_rotation(inf["i"], inf["Pi"] * D[n] * inf["P"] * inf["bind"] if D.has(n) else inf["bind"])
	node.transform = Transform3D(Basis(Vector3.FORWARD, cur["roll"]) * Basis(Vector3.UP, sin(walk_ph) * 0.09 * walk_amp) * base_basis, base_pos + Vector3(0, cur["rise"] + absf(sin(walk_ph)) * (0.03 if tur == "yilan" else 0.09) * walk_amp, cur["lunge"]))

func _snake(k: float) -> void:
	var neck: Array = map["neck"]; var br := sin(t * 1.9)
	var sway: float = (sin(t * 0.9) * 0.16 + sin(t * 2.3) * 0.05) * k + sin(walk_ph + 1.2) * 0.16 * walk_amp + sin(t * 26.0) * 0.05 * cur["wild"]
	for i in neck.size():
		_rot(neck[i], L, (cur["neck"] + br * 0.05 * k - 0.1 * walk_amp) / neck.size())
		_rot(neck[i], U, sway * sin((i + 1.0) / neck.size() * PI) * 0.6)
	for n in map["head"]: _rot(n, L, cur["head"] * 0.5 - br * 0.02 * k); _rot(n, U, -sway * 0.7)
	_rot(map["jaw"], L, cur["jaw"] * 0.4)
	var b: Array = map["body"]
	for i in b.size():
		var g := smoothstep(0.0, 3.0, i)
		_rot(b[i], U, (sin(walk_ph - i * 0.75) * (0.035 * k + 0.13 * walk_amp) + sin(t * 9.0 - i * 0.9) * 0.07 * cur["wild"]) * g)
	for i in 2: _rot(map["legs"][i], U, sin(walk_ph + i * PI) * 0.35 * walk_amp)

func _merman(k: float) -> void:
	var br := sin(t * 1.8)
	_rot(map["root"], U, sin(walk_ph) * 0.16 * walk_amp)
	for n in map["spine"]:
		_rot(n, L, cur["spine"] * 0.5 + br * 0.018 * k + 0.09 * walk_amp); _rot(n, U, cur["twist"] * 0.5 - sin(walk_ph) * 0.12 * walk_amp)
	for n in map["neck"]: _rot(n, U, sin(t * 0.6) * 0.18 * k - cur["twist"] * 0.5)
	for n in map["head"]: _rot(n, L, cur["head"] - cur["spine"] * 0.45 + cur["droop"] * 0.3 - 0.1 * walk_amp)
	_rot(map["jaw"], L, -cur["jaw"] * 0.35 + br * 0.05)
	var b: Array = map["body"]
	for i in b.size():
		_rot(b[i], U, sin(walk_ph - i * 0.7) * (0.07 * k + 0.24 * walk_amp)); _rot(b[i], L, sin(t * 1.4 - i * 0.6) * 0.035 * k - cur["droop"] * 0.05)
	var aL: Array = map["armL"]; var aR: Array = map["armR"]; var sw: float = sin(walk_ph) * 0.3 * walk_amp
	_rot(aL[0], L, -cur["armL"] - sw - br * 0.04 * k); _rot(aL[0], U, -cur["armL"] * 0.35); _rot(aL[1], L, -absf(cur["armL"]) * 0.4)
	_rot(aR[0], L, -cur["armR"] + sw * 0.4 - br * 0.04 * k); _rot(aR[1], L, -cur["armRo"])
	for i in 2: _rot(map["legs"][i], U, (sin(walk_ph + i * PI) * 0.55 * walk_amp + br * 0.05 * k) * (1 if i == 0 else -1))
