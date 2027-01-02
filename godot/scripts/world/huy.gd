# Edin — Canavar huyu (rules.json → field.huy): canavarın kovalarken ve saldırırken kendine özgü hareketi.
#   hucum : uzaktan koşarak saldırır; kayaya ya da duvara çarparsa sersemler (Kusarikku)
#   doner : saldırılar arasında çevrende döner, arkana geçip atılır; ağır vurulunca dönmeyi bırakır (Ugallu)
#   uzak  : arada mesafe bırakır ve uzaktan su fırlatır; dibine girince geri çekilir (Kulullu)
#   zehir : zehirli saldırısının değdiği yerde bir süre zehir gölü kalır (Girtablullu)
# Hasarı v2 hamlesi belirler; burada yalnız konum ve zamanlama vardır. Patronlarda huy yoktur.
class_name EdinHuy
extends RefCounted

var e                 # enemy.gd
var H: Dictionary
var tur := ""
var _roll := 0.0      # sonraki hücum denemesi
var _side := 1.0      # dönüş yönü
var _cut := -99.0     # ağır vurulunca huy bu ana kadar susar
var _back := -99.0    # geri çekilmenin bitişi
var _back_next := 0.0
var _late := 0.0      # arkana geçmek için en çok bu ana kadar bekler

static func of(enemy) -> EdinHuy:
	var d = Rules.data["field"]["huy"].get(enemy.type_id)
	if enemy.boss or not d is Dictionary: return null
	var h := EdinHuy.new(); h.e = enemy; h.H = d; h.tur = d["tur"]; return h

func hurt(now: float) -> void: _cut = now + float(H.get("susar", 0.0)); _back = -99.0

func reset() -> void: _cut = -99.0; _back = -99.0; _back_next = 0.0; _roll = 0.0; _late = 0.0

## Kovalama karesi. true: hareketi (ya da saldırıyı) bu betik yaptı
func chase(ctl, now: float, dt: float, to_p: Vector3, d: float) -> bool:
	match tur:
		"hucum": return _charge(ctl, now, dt, to_p, d)
		"doner": return _circle(ctl, now, dt, to_p, d)
		"uzak": return _ranged(ctl, now, dt, to_p, d)
	return false

func _ready_to_hit(ctl, now: float) -> bool:
	if now < e.next_attack: return false
	if ctl.field.enemy_ready(e.key): return true
	e.next_attack = now + 0.5; return false

## Boğa dibindeyken arada bir geri geri açılır, sonra koşar
func _charge(ctl, now: float, dt: float, to_p: Vector3, d: float) -> bool:
	if d < float(H["enAz"]) and now >= _back_next and now >= e.next_attack: _back = now + float(H["cekilSn"]); _back_next = now + float(H["cekilAra"])
	if now < _back:
		if d < float(H["rahat"]):
			e._move(-to_p.normalized() * float(H["hiz"]) * dt); e._face(to_p, dt); if e.model: e.model.walk(1.0)
			return true
		_back = -99.0; _roll = 0.0; if _start_charge(ctl, now, to_p): return true
	if d < float(H["enAz"]) or d > float(H["enCok"]) or now < _roll: return false
	_roll = now + float(H["deneme"])
	return randf() <= float(H["sans"]) and _ready_to_hit(ctl, now) and _start_charge(ctl, now, to_p)

func _start_charge(ctl, now: float, to_p: Vector3) -> bool:
	for p in Rules.data["field"]["patterns"][e.type_id]: if p["sekil"] == "cizgi": e.begin_warned(ctl, now, to_p, "heavy", p); return true
	return false

func _circle(ctl, now: float, dt: float, to_p: Vector3, d: float) -> bool:
	var r := float(H["yaricap"])
	if now < _cut or d > r + 1.5: _late = 0.0; return false
	if d < r - 1.2:   # dibindeyken her zaman dönemez: arada bir sıyrılıp açılır
		if now >= _back_next: _back = now + float(H["cekilSn"]); _back_next = now + float(H["cekilAra"])
		if now >= _back: return false
	if now >= e.next_attack:
		if _late == 0.0: _late = now + float(H["bekle"])
		if _behind(ctl, to_p) or now >= _late: _late = 0.0; if _pounce(ctl, now, to_p, d): return true
	var dir := to_p.normalized(); var tan := Vector3(-dir.z, 0, dir.x) * _side; var before: Vector3 = e.global_position
	e._move((tan + dir * clampf((d - r) * 0.9, -1.0, 1.0)).normalized() * float(H["hiz"]) * dt); e._face(tan.lerp(dir, 0.45), dt)
	if e.global_position.distance_to(before) < float(H["hiz"]) * dt * 0.3: _side = -_side   # kayaya dayandı: öbür yana döner
	if e.model: e.model.walk(1.0)
	return true

func _behind(ctl, to_p: Vector3) -> bool: return e.prey(ctl).forward().angle_to(to_p) < deg_to_rad(float(H["arka"]))

func _pounce(ctl, now: float, to_p: Vector3, d: float) -> bool:
	if not _ready_to_hit(ctl, now): return false
	_side = 1.0 if randf() < 0.5 else -1.0; var intent: String = ctl.field.enemy_intent(e.key)
	if intent == "quick": _cut = now + 1.5; return false   # hızlı ısırık için düz koşar
	e.begin_warned(ctl, now, to_p, intent, Rules.data["field"]["patterns"][e.type_id][0] if d > 3.0 else {}); return true

func _ranged(ctl, now: float, dt: float, to_p: Vector3, d: float) -> bool:
	if d < float(H["yakin"]) and now >= _back_next and now >= _cut: _back = now + float(H["cekilSn"]); _back_next = _back + float(H["cekilAra"])
	if now < _back and d < float(H["rahat"]):
		e._move(-to_p.normalized() * float(H["hiz"]) * dt); e._face(to_p, dt); if e.model: e.model.walk(1.0)
		return true
	if d < float(H["yakin"]) or d > float(H["menzil"]): return false
	e._face(to_p, dt); if e.model: e.model.walk(0.0)
	if _ready_to_hit(ctl, now): e.begin_warned(ctl, now, to_p, ctl.field.enemy_intent(e.key), H["atis"]); EdinHuyFx.orb(e, e.pending["pts"][0], float(H["atis"]["sure"]))
	return true

## Atılmanın biteceği nokta. hucum: yol kapalıysa orada durur ve sersemler (dönen: {to, crash})
func lunge(from: Vector3, dir: Vector3, dist: float) -> Dictionary:
	var p := from; var n := maxi(1, int(ceil(dist / 0.5)))
	for i in n:
		var want := p + dir * dist / n; var got: Vector3 = e.world.resolve(want, 0.7)
		if Vector2(got.x - want.x, got.z - want.z).length() > 0.3: return {"to": p, "crash": e.world.height_at(p.x + dir.x * 1.6, p.z + dir.z * 1.6) > e.world.su_y}   # suya çarpılmaz
		p = got
	return {"to": p, "crash": false}

## Uyarılı vuruş indi: hücumda çarptıysa sersemler, zehirde göl bırakır
func struck(ctl, p: Dictionary, crash: bool) -> void:
	if tur == "hucum" and crash:
		ctl.field.stun(e.key, float(H["sersemSn"])); ctl.on_crash(e)
	elif tur == "zehir" and p["p"].get("tur", "") == "zehir":
		var pts: Array = p["pts"].slice(0, int(H["enCok"])) if p["p"]["sekil"] == "hedef" else [p["origin"] + p["dir"] * float(p["p"]["boy"]) * 0.7]
		for c in pts:
			EdinHuyFx.pool(ctl, c, H)
			if ctl.birlik: ctl.birlik.tell({"t": "gol", "k": e.key, "p": c})
