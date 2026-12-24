# Edin — Yaratık animatörü: iki ayaklı (insan), dört ayaklı (dort), kanatlı (kus), akrep gövdeli (akrep). Kemik adları
# tools/art/make_creatures.py düzenindedir; harita iskeletten çıkarılır. Pozlar kanal eğrileridir (görsel; oyun kuralı değil).
extends "res://scripts/world/dragon_rig.gd"

const CH := ["neck", "head", "jaw", "lunge", "rise", "roll", "pitch", "spin", "spine", "twist", "armR", "armRo", "abR", "armL", "armLo", "abL", "droop", "wild", "crouch", "kick", "rear", "wing", "flap", "tail", "claw"]
const P := {
	"insan": {
		"quick": [[{"armR": 0.7, "abR": 0.9, "armRo": 0.9, "twist": -0.55, "spine": -0.1, "lunge": -0.15, "crouch": 0.15}, 15.0, 0.2], [{"armR": 1.35, "abR": -0.7, "armRo": 0.1, "twist": 0.75, "spine": 0.28, "lunge": 0.6, "armL": -0.6}, 28.0, 0.15], [{"lunge": 0.15}, 9.0, 0.14]],
		"quick2": [[{"armL": 0.8, "abL": 0.8, "armLo": 0.9, "twist": 0.55, "lunge": -0.15}, 15.0, 0.2], [{"armL": 1.4, "abL": -0.6, "armLo": 0.1, "twist": -0.7, "spine": 0.28, "lunge": 0.6}, 28.0, 0.15], [{"lunge": 0.15}, 9.0, 0.14]],
		"heavy": [[{"armR": 2.6, "armRo": 0.7, "armL": 2.3, "armLo": 0.8, "spine": -0.4, "head": 0.2, "jaw": 0.8, "lunge": -0.35, "rise": 0.12}, 6.5, 0.62], [{"armR": 0.75, "armRo": -0.2, "armL": 0.8, "spine": 0.75, "lunge": 1.0, "crouch": 0.7, "rise": 0.0}, 30.0, 0.26], [{"lunge": 0.0}, 8.0, 0.2]],
		"slam": [[{"armR": 2.7, "armRo": 0.5, "armL": 2.7, "armLo": 0.5, "spine": -0.45, "jaw": 1.0, "rise": 0.7, "crouch": 0.3}, 6.0, 0.7], [{"armR": 0.6, "armL": 0.6, "spine": 0.9, "crouch": 1.0, "rise": 0.0}, 32.0, 0.35], [{"crouch": 0.3}, 6.0, 0.25]],
		"charge": [[{"spine": 0.55, "crouch": 0.7, "armR": -0.6, "armL": -0.6, "head": -0.3, "lunge": -0.4}, 7.0, 0.6], [{"spine": 0.75, "head": -0.1, "lunge": 1.2, "crouch": 0.4}, 26.0, 0.35], [{"lunge": 0.0}, 7.0, 0.2]],
		"spin": [[{"armR": 1.0, "abR": 1.3, "twist": -0.9, "crouch": 0.4}, 7.0, 0.6], [{"spin": 6.28, "armR": 1.3, "abR": 0.9, "abL": 0.9, "armL": 1.0, "twist": 0.0}, 13.0, 0.4], [{"abR": 0.3}, 8.0, 0.15]],
		"hit": [[{"spine": -0.38, "head": -0.3, "twist": 0.35, "jaw": 0.7, "lunge": -0.22, "armL": 0.6, "abL": 0.4}, 26.0, 0.12]],
		"block": [[{"armL": 1.7, "armLo": 1.2, "abL": -0.4, "armR": 1.4, "armRo": 1.0, "crouch": 0.4, "spine": 0.1}, 24.0, 0.2]],
		"dodge": [[{"crouch": 0.8, "spine": 0.4, "roll": 0.35, "armR": -0.4}, 20.0, 0.22]],
		"absorb": [[{"spine": -0.35, "head": -0.4, "armR": 1.1, "abR": 0.8, "armL": 1.1, "abL": 0.8, "jaw": 0.7}, 8.0, 0.9]],
		"die": [[{"spine": -0.6, "head": -0.5, "armL": 1.2, "abL": 0.6, "jaw": 1.0}, 12.0, 0.28], [{"crouch": 1.5, "spine": 0.5, "head": 0.6}, 7.0, 0.32], [{"pitch": 1.35, "rise": 0.12, "crouch": 0.4, "spine": 0.1, "armL": 1.6, "armR": 1.4, "droop": 1.0}, 6.0, 0.6]],
		"roar": [[{"spine": -0.35, "head": -0.35, "jaw": 1.0, "armL": 0.6, "abL": 1.0, "armR": 0.6, "abR": 1.0, "armLo": 0.8, "wild": 0.5}, 9.0, 0.7]]},
	"dort": {
		"quick": [[{"neck": -0.6, "head": 0.3, "jaw": 0.7, "lunge": -0.25, "crouch": 0.2}, 14.0, 0.2], [{"neck": 0.75, "head": -0.45, "jaw": 1.0, "lunge": 0.75}, 30.0, 0.14], [{"jaw": 0.0, "lunge": 0.1}, 9.0, 0.16]],
		"heavy": [[{"rear": 0.55, "neck": -0.4, "head": 0.3, "jaw": 0.8, "wing": 1.0, "kick": 0.9, "lunge": -0.3}, 6.0, 0.62], [{"rear": -0.05, "neck": 0.6, "kick": -0.3, "lunge": 1.0, "wing": 0.3}, 30.0, 0.26], [{"lunge": 0.0}, 8.0, 0.2]],
		"slam": [[{"rear": 0.75, "neck": -0.3, "jaw": 1.0, "wing": 1.2, "kick": 1.0, "rise": 0.3}, 5.5, 0.72], [{"rear": -0.1, "neck": 0.5, "kick": -0.2, "crouch": 0.7, "rise": 0.0}, 32.0, 0.35], [{"crouch": 0.2}, 6.0, 0.25]],
		"breath": [[{"neck": -0.75, "head": 0.4, "jaw": 0.3, "wing": 0.8, "crouch": 0.3}, 6.0, 0.6], [{"neck": 0.35, "head": -0.1, "jaw": 1.3, "wild": 1.0, "wing": 0.9}, 16.0, 0.8], [{"jaw": 0.1, "wild": 0.0}, 8.0, 0.2]],
		"charge": [[{"neck": 0.5, "head": -0.6, "crouch": 0.6, "lunge": -0.4}, 7.0, 0.6], [{"neck": 0.6, "head": -0.3, "lunge": 1.3, "jaw": 0.8}, 26.0, 0.35], [{"lunge": 0.0}, 7.0, 0.2]],
		"spin": [[{"twist": -0.7, "crouch": 0.4, "tail": -0.8}, 7.0, 0.6], [{"spin": 6.28, "tail": 0.9, "twist": 0.3, "wing": 0.6}, 12.0, 0.45], [{"tail": 0.0}, 8.0, 0.15]],
		"hit": [[{"neck": -0.5, "head": -0.3, "jaw": 0.8, "lunge": -0.25, "twist": 0.25}, 26.0, 0.12]],
		"die": [[{"rear": 0.35, "neck": -0.6, "jaw": 1.0, "wing": 1.0, "wild": 0.6}, 12.0, 0.3], [{"crouch": 1.3, "neck": 0.7, "head": 0.4, "jaw": 0.4, "roll": 0.5, "wing": 0.2, "droop": 1.0, "rear": 0.0}, 5.0, 0.8]],
		"roar": [[{"neck": -0.45, "head": -0.15, "jaw": 1.2, "wing": 1.1, "wild": 0.6, "rear": 0.12}, 8.0, 0.8]]},
	"kus": {
		"quick": [[{"pitch": -0.4, "kick": -0.4, "lunge": -0.3, "rise": 0.25, "jaw": 0.4}, 13.0, 0.2], [{"pitch": -0.55, "kick": 1.2, "lunge": 0.9, "rise": -0.35, "jaw": 0.9}, 26.0, 0.16], [{"kick": 0.2, "lunge": 0.1}, 9.0, 0.16]],
		"heavy": [[{"wing": 1.0, "rise": 0.7, "pitch": -0.35, "jaw": 0.6, "lunge": -0.4}, 6.0, 0.62], [{"wing": -0.9, "rise": -0.4, "pitch": 0.65, "lunge": 1.1, "kick": 0.9, "jaw": 1.0}, 26.0, 0.28], [{"pitch": 0.0, "lunge": 0.0}, 7.0, 0.2]],
		"slam": [[{"wing": 1.0, "rise": 1.6, "pitch": -0.3, "jaw": 1.0}, 5.0, 0.72], [{"wing": -1.0, "rise": -0.7, "pitch": 0.2, "kick": 0.8}, 26.0, 0.35], [{"rise": 0.0}, 5.0, 0.3]],
		"breath": [[{"wing": 1.1, "pitch": -0.4, "neck": -0.4, "rise": 0.4}, 6.0, 0.6], [{"wing": 0.5, "flap": 1.0, "neck": 0.3, "jaw": 1.3, "wild": 1.0}, 14.0, 0.8], [{"flap": 0.0, "wild": 0.0}, 8.0, 0.2]],
		"charge": [[{"wing": 0.9, "pitch": -0.3, "rise": 0.7, "lunge": -0.5}, 6.0, 0.6], [{"wing": -0.3, "pitch": 1.0, "rise": -0.55, "lunge": 1.3, "kick": 0.6}, 20.0, 0.35], [{"pitch": 0.0, "lunge": 0.0}, 6.0, 0.25]],
		"spin": [[{"wing": 0.4, "twist": -0.8, "rise": 0.3}, 7.0, 0.6], [{"spin": 6.28, "wing": 0.2, "rise": 0.0}, 12.0, 0.45], [{"wing": 0.0}, 8.0, 0.15]],
		"hit": [[{"pitch": -0.35, "head": -0.3, "jaw": 0.8, "lunge": -0.3, "rise": -0.15}, 26.0, 0.12]],
		"die": [[{"pitch": -0.6, "wing": 1.2, "jaw": 1.0, "wild": 1.0}, 12.0, 0.3], [{"rise": -1.05, "pitch": 0.75, "roll": 0.6, "wing": -0.5, "droop": 1.0, "kick": -0.6}, 4.5, 0.8]],
		"roar": [[{"pitch": -0.35, "neck": -0.3, "jaw": 1.2, "wing": 0.9, "rise": 0.3, "wild": 0.6}, 8.0, 0.8]]},
	"akrep": {
		"quick": [[{"armR": 0.7, "abR": 0.9, "armRo": 0.9, "twist": -0.5, "lunge": -0.15, "claw": 1.0}, 15.0, 0.2], [{"armR": 1.35, "abR": -0.6, "twist": 0.7, "spine": 0.25, "lunge": 0.55, "claw": -0.6}, 28.0, 0.15], [{"lunge": 0.1}, 9.0, 0.14]],
		"heavy": [[{"tail": -0.8, "spine": -0.2, "armR": 0.9, "abR": 0.7, "armL": 0.9, "abL": 0.7, "crouch": 0.5, "lunge": -0.3, "claw": 1.0}, 6.0, 0.62], [{"tail": 1.35, "spine": 0.35, "crouch": 0.1, "lunge": 0.7}, 30.0, 0.26], [{"lunge": 0.0}, 8.0, 0.2]],
		"hit": [[{"spine": -0.35, "head": -0.3, "twist": 0.3, "jaw": 0.7, "lunge": -0.22}, 26.0, 0.12]],
		"block": [[{"claw": -1.0, "armL": 1.6, "armLo": 1.0, "crouch": 0.4}, 24.0, 0.2]],
		"dodge": [[{"crouch": 0.7, "roll": 0.3}, 20.0, 0.22]],
		"absorb": [[{"spine": -0.35, "head": -0.4, "armR": 1.1, "abR": 0.8, "armL": 1.1, "abL": 0.8, "tail": -0.4}, 8.0, 0.9]],
		"die": [[{"spine": -0.6, "head": -0.5, "armL": 1.2, "jaw": 1.0, "tail": -0.6}, 12.0, 0.28], [{"crouch": 1.6, "spine": 0.9, "head": 0.6, "tail": 0.5, "droop": 1.0, "claw": 0.4}, 5.0, 0.7]],
		"roar": [[{"spine": -0.3, "head": -0.3, "jaw": 1.0, "armL": 0.7, "abL": 0.9, "armR": 0.7, "abR": 0.9, "tail": -0.5, "claw": 1.0}, 9.0, 0.7]]}}
const ALIAS := {"finisher": "heavy", "hit_heavy": "hit", "victory": "roar", "slam": "heavy", "charge": "heavy", "spin": "heavy", "breath": "roar", "quick2": "quick", "block": "hit", "dodge": "hit", "absorb": "roar"}
var tur := "insan"
var node: Node3D
var base_pos := Vector3.ZERO
var base_basis := Basis.IDENTITY
var _alt := 0
var _tail := []
var _neck := []
var _k := 1.0

func setup(model_root: Node3D, rig_map: Dictionary) -> bool:
	var sks := model_root.find_children("*", "Skeleton3D", true, false)
	if sks.is_empty(): return false
	var names := []
	for i in (sks[0] as Skeleton3D).get_bone_count(): names.append((sks[0] as Skeleton3D).get_bone_name(i))
	if not super.setup(model_root, {"frame": rig_map["frame"], "b": names}): return false
	tur = rig_map["frame"]["tur"]; node = model_root; base_pos = node.position; base_basis = node.transform.basis
	for n in names:
		if n.begins_with("kuyruk_"): _tail.append(n)
		elif n.begins_with("boyun"): _neck.append(n)
	_tail.sort(); _neck.sort(); cur.clear(); tgt.clear(); rate.clear()
	for k in CH: cur[k] = 0.0; tgt[k] = 0.0; rate[k] = 8.0
	return true

func act(name: String) -> void:
	if not ready_ok or (dead and name != "die"): return
	var n := name
	if n == "quick": _alt += 1; if _alt % 2 == 0: n = "quick2"
	if not P[tur].has(n): n = ALIAS.get(n, n)
	if not P[tur].has(n): return
	seq += 1; cur["spin"] = 0.0; _run(P[tur][n], seq, n == "die")

func _defaults(r: float) -> void:
	for k in CH: tgt[k] = 0.0; rate[k] = r
	cur["spin"] = 0.0

func _arm(q: String, up: float, elbow: float, ab: float) -> void:
	var s := 1.0 if q == "L" else -1.0
	_rot("kol%s_u" % q, F, s * ab); _rot("kol%s_u" % q, L, -up); _rot("kol%s_o" % q, L, -elbow)

func _process(dt: float) -> void:
	if not ready_ok or not node.is_visible_in_tree(): return
	t += dt
	for k in cur: cur[k] += (tgt[k] - cur[k]) * minf(1.0, dt * rate[k])
	walk_amp += (walk_target - walk_amp) * minf(1.0, dt * 7.0); walk_ph += dt * (1.2 + {"insan": 6.2, "dort": 6.6, "kus": 4.0, "akrep": 8.5}[tur] * walk_amp)
	D.clear(); _k = 0.0 if dead else 1.0; var bob := 0.0; var yaw := 0.0
	match tur:
		"insan": bob = _biped()
		"dort": bob = _quad()
		"kus": bob = _bird()
		"akrep": bob = _scorpion()
	for i in _tail.size():
		if tur == "akrep": break
		var g := (i + 1.0) / _tail.size()
		_rot(_tail[i], U, (sin(t * 1.5 - i * 0.6) * 0.10 + sin(walk_ph - i * 0.55) * 0.10 * walk_amp) * g * _k + cur["tail"] * 0.32); _rot(_tail[i], L, sin(t * 1.1 - i * 0.5) * 0.04 * _k + cur["droop"] * 0.05)
	for n in info:
		var inf: Dictionary = info[n]
		sk.set_bone_pose_rotation(inf["i"], inf["Pi"] * D[n] * inf["P"] * inf["bind"] if D.has(n) else inf["bind"])
	node.transform = Transform3D(Basis(Vector3.FORWARD, cur["roll"]) * Basis(Vector3.UP, cur["spin"] + yaw) * Basis(Vector3.RIGHT, cur["pitch"]) * base_basis, base_pos + Vector3(0, cur["rise"] + bob, cur["lunge"]))

func _upper(br: float) -> void:
	for n in ["bel", "gogus"]: _rot(n, L, cur["spine"] * 0.5 + br * 0.018 * _k + 0.07 * walk_amp); _rot(n, U, cur["twist"] * 0.5 - sin(walk_ph) * 0.09 * walk_amp)
	for n in _neck: _rot(n, U, sin(t * 0.6) * 0.16 * _k - cur["twist"] * 0.5); _rot(n, L, -cur["spine"] * 0.25)
	_rot("bas", L, cur["head"] - cur["spine"] * 0.35 + cur["droop"] * 0.3 - 0.06 * walk_amp); _rot("bas", F, sin(t * 0.43) * 0.05 * _k + sin(t * 24.0) * 0.05 * cur["wild"]); _rot("cene", L, cur["jaw"] * 0.42 + maxf(0.0, br) * 0.03 * _k)
	var sw: float = sin(walk_ph) * 0.42 * walk_amp
	_arm("L", cur["armL"] + sw + br * 0.03 * _k, cur["armLo"] + 0.25 * walk_amp, cur["abL"] + 0.06); _arm("R", cur["armR"] - sw * 0.3 + br * 0.03 * _k, cur["armRo"], cur["abR"] + 0.04)

func _biped() -> float:
	var br := sin(t * 1.8); _upper(br); var c: float = cur["crouch"]; _rot("kok", U, sin(walk_ph) * 0.12 * walk_amp); _rot("kok", F, sin(t * 0.7) * 0.02 * _k)
	for q in ["L", "R"]:
		var ph: float = walk_ph + (0.0 if q == "L" else PI); var s := sin(ph) * 0.58 * walk_amp; var b := maxf(0.0, cos(ph)) * 0.85 * walk_amp
		_rot("bac%s_u" % q, L, -s - 0.62 * c - 0.1 * walk_amp); _rot("bac%s_o" % q, L, b + 1.15 * c + 0.1 * walk_amp); _rot("bac%s_a" % q, L, -b * 0.35 - 0.55 * c + s * 0.35); _rot("bac%s_u" % q, F, (1.0 if q == "L" else -1.0) * 0.06 * (1.0 + c))
	return absf(cos(walk_ph)) * 0.06 * walk_amp - 0.19 * c * base_basis.y.length() + br * 0.004 * _k

func _wings(open: float, flap: float, dwn := 0.0) -> void:
	for q in ["L", "R"]:
		if not info.has("kanat%s_0" % q): return
		var s := 1.0 if q == "L" else -1.0
		_rot("kanat%s_0" % q, F, s * (flap * 0.55 + open * 0.35 - dwn)); _rot("kanat%s_0" % q, U, s * (0.75 * (1.0 - clampf(open, 0.0, 1.0)))); _rot("kanat%s_1" % q, F, s * (flap * 0.3 + open * 0.12)); _rot("kanat%s_1" % q, U, s * 0.35 * (1.0 - clampf(open, 0.0, 1.0))); _rot("kanat%s_2" % q, F, s * flap * 0.35)

func _quad() -> float:
	var br := sin(t * 1.7); var c: float = cur["crouch"]; var n := float(maxi(1, _neck.size())); var rear: float = cur["rear"]
	_rot("kok", L, -rear); _rot("kok", U, sin(walk_ph) * 0.06 * walk_amp); _rot("bel", L, br * 0.012 * _k + sin(walk_ph * 2.0) * 0.03 * walk_amp); _rot("bel", U, cur["twist"] * 0.5); _rot("gogus", U, cur["twist"] * 0.5 - sin(walk_ph) * 0.05 * walk_amp); _rot("gogus", L, br * 0.012 * _k)
	var look := (sin(t * 0.5) * 0.22 + sin(t * 1.3) * 0.05) * _k
	for i in _neck.size(): _rot(_neck[i], L, (cur["neck"] + cur["droop"] * 0.6 + rear * 0.6 + br * 0.04 * _k + 0.18 * walk_amp) / n * 1.3); _rot(_neck[i], U, (look - cur["twist"]) / n + sin(t * 2.0 - i * 0.7) * 0.02 * _k + sin(t * 25.0 + i) * 0.02 * cur["wild"])
	_rot("bas", L, cur["head"] - 0.12 * walk_amp); _rot("bas", U, look * 0.4); _rot("cene", L, cur["jaw"] * 0.5 + maxf(0.0, br) * 0.03 * _k)
	var i := 0
	for q in ["L", "R"]:
		var ph: float = walk_ph + (0.0 if q == "L" else PI)
		var s := sin(ph) * 0.5 * walk_amp; var b := maxf(0.0, cos(ph)) * 0.8 * walk_amp; var kk: float = maxf(0.0, cur["kick"])
		_rot("on%s_u" % q, L, -s + 0.45 * c - cur["kick"] * 0.9 + rear * 0.3); _rot("on%s_o" % q, L, b * -0.0 + b - 0.95 * c + kk * 1.1); _rot("on%s_a" % q, L, b * 0.5 + 0.5 * c + kk * 0.5)
		ph += PI; s = sin(ph) * 0.45 * walk_amp; b = maxf(0.0, cos(ph)) * 0.6 * walk_amp
		_rot("ar%s_u" % q, L, -s - 0.5 * c + rear); _rot("ar%s_o" % q, L, b + 0.9 * c); _rot("ar%s_a" % q, L, -b * 0.5 - 0.42 * c + s * 0.3); i += 1
	_wings(cur["wing"], sin(t * 1.6) * 0.06 * _k + sin(walk_ph) * 0.10 * walk_amp + sin(t * 16.0) * 0.25 * cur["wild"] * cur["wing"])
	return absf(sin(walk_ph)) * 0.05 * walk_amp - 0.20 * c * base_basis.y.length() - maxf(0.0, rear) * 0.05

func _bird() -> float:
	var sp: float = 5.2 + 2.5 * walk_amp + 6.0 * cur["flap"]; flap_ph += get_process_delta_time() * sp * _k; var f := sin(flap_ph) * _k * (0.75 + 0.3 * walk_amp); var br := sin(t * 1.8)
	_wings(1.0, f + cur["wing"] * 1.1 * _k, 0.7 * cur["droop"]); _rot("bel", L, 0.30 * walk_amp); _rot("gogus", L, 0.12 * walk_amp + br * 0.02 * _k); _rot("gogus", U, cur["twist"])
	for n in _neck: _rot(n, L, cur["neck"] - 0.2 * walk_amp); _rot(n, U, sin(t * 0.7) * 0.2 * _k)
	_rot("bas", L, cur["head"] - 0.2 * walk_amp - cur["pitch"] * 0.5 + cur["droop"] * 0.5); _rot("bas", F, sin(t * 22.0) * 0.05 * cur["wild"]); _rot("cene", L, cur["jaw"] * 0.5)
	for q in ["L", "R"]: var w := sin(t * 2.2 + (0.0 if q == "L" else 1.3)) * 0.12 * _k; _rot("bac%s_u" % q, L, 0.35 - cur["kick"] * 1.1 + w + 0.5 * walk_amp); _rot("bac%s_o" % q, L, 0.55 - cur["kick"] * 0.5 + 0.2 * walk_amp); _rot("bac%s_a" % q, L, -0.35 - cur["kick"] * 0.2)
	return (0.55 - cos(flap_ph) * 0.09) * _k * base_basis.y.length() * 0.9 + 0.0

func _scorpion() -> float:
	var br := sin(t * 1.8); _upper(br); var c: float = cur["crouch"]
	for q in ["L", "R"]:
		var s := 1.0 if q == "L" else -1.0
		for i in 4:
			var ph: float = walk_ph + i * PI * 0.5 + (0.0 if q == "L" else PI); _rot("ay%s%d_u" % [q, i], U, s * -sin(ph) * 0.34 * walk_amp); _rot("ay%s%d_u" % [q, i], F, s * (maxf(0.0, cos(ph)) * 0.35 * walk_amp + 0.28 * c + sin(t * 1.3 + i) * 0.015 * _k)); _rot("ay%s%d_o" % [q, i], F, s * (-maxf(0.0, cos(ph)) * 0.2 * walk_amp + 0.34 * c + cur["droop"] * 0.3))
		_rot("kis%s_u" % q, U, s * (cur["claw"] * 0.45 + sin(t * 0.9 + s) * 0.08 * _k)); _rot("kis%s_o" % q, U, s * (-cur["claw"] * 0.35 + sin(t * 1.4) * 0.08 * _k)); _rot("kis%s_u" % q, L, -0.12 * absf(cur["claw"]))
	for i in _tail.size(): var g := (i + 1.0) / _tail.size(); _rot(_tail[i], L, cur["tail"] * 0.24 + sin(t * 1.3 - i * 0.5) * 0.035 * _k + cur["droop"] * -0.12); _rot(_tail[i], U, sin(t * 0.9 - i * 0.4) * 0.05 * g * _k)
	return absf(sin(walk_ph * 2.0)) * 0.02 * walk_amp - 0.24 * c * base_basis.y.length()
