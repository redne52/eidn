# Edin — Haritadaki canavar. Tip ve seviye rules.json zones[].monsters'tan.
# Saha savaşı davranışı (rules.json field.monster): yuvasında dolaşır → yaklaşan oyuncuya saldırıya geçer →
# kovalar → ısırır ya da yerde kırmızı alanla telgraflı saldırı yapar (biçimler: field.patterns) → oyuncu çok uzaklaşırsa
# yuvaya döner. Ara patron (mini_id) ve bekçi (guardian) aynı betiği field.miniboss / field.guardian değerleriyle kullanır.
# Hasar ve sonuç EdinField (v2 kuralları) ile hesaplanır; bu betik yalnız zamanlama, hareket ve görüntüdür.
extends Node3D

@export var type_id := "basmu"
@export var zone_id := "kiyi"
var world: EdinKiyiWorld
var loc_scale := 1.0
var key := ""                 # EdinField anahtarı (sahnede benzersiz)
var level := 1
var def: Dictionary
var alive := true
var respawn_left := 0.0
var home := Vector3.ZERO
var model: Node3D
var label: Label3D
var t := 0.0

# saha savaşı
var state := "idle"           # idle, chase, windup, recover, return
var next_attack := 0.0
var pending := {}             # {intent, at, tele, dir, start}
var recover_until := 0.0
var wander_to := Vector3.ZERO
var wander_wait := 0.0
var decal: MeshInstance3D
var _tele_mat: ShaderMaterial
var bar_bg: MeshInstance3D
var bar_fg: MeshInstance3D
var hp_frac := 1.0
var top := 2.0                # isim ve can çubuğunun yüksekliği (görsel)
var bar_lag := 1.0

var bar_on_top := false: set = _set_bar_on_top   # hedefin canı ekranın üstünde: kafasındaki çubuk gizlenir
func _set_bar_on_top(v: bool) -> void: if v != bar_on_top: bar_on_top = v; _bar(hp_frac)
var engaged_hide := false   # savaşta adlar üst üste binmesin; hedefin adı ekranın üstünde

var mini_id := ""             # ara patron kimliği (field.minibosses)
var guardian := false
var boss := false
var body := 0.0               # gövde yarıçapı: oyuncunun menziline eklenir
var MP: Dictionary            # bu sınıfın saha değerleri
var left_fn := Callable()     # ara patron/bekçi: kayıttaki dönüş süresi (sn)
var enraged := false
var _decals := []             # hedef saldırısının ek daireleri
var _detour := -99.0          # engelin çevresinden dolanmanın bitişi
var _detour_side := 1.0
var hedef: Node3D = null      # Kan Kardeşi: kovaladığı arkadaş (boşsa oyuncunun kendisi)
var kukla := false            # Kan Kardeşi: bu canavarı arkadaşın telefonu yönetiyor; burada yalnız görünür ve bana vurabilir
var ag := {}                  # kuklanın son bildirilen hâli: {p, v, r, w, t}
var huy: EdinHuy = null        # sıradan canavarın kendine özgü hareketi (field.huy)

func setup(rng: EdinRng, max_level := 99) -> void:
	for z in Rules.data["zones"]:
		if z["id"] != zone_id: continue
		if guardian: def = z["guardian"]; level = int(def["level"])
		else: for m in z["monsters"]: if m["id"] == type_id: def = m
	if mini_id != "": var d: Dictionary = Rules.data["field"]["minibosses"][mini_id]; def = def.duplicate(); def["name"] = d["name"]; level = int(d["level"])
	elif not guardian: level = mini(rng.int_range(int(def["levels"][0]), int(def["levels"][1])), maxi(max_level, int(def["levels"][0])))
	boss = guardian or mini_id != ""; MP = EdinField.tier_params(Rules.data, "guardian" if guardian else ("miniboss" if boss else "monster")); body = float(MP.get("body", 0.0))
	own_level = level; home = position
	wander_to = home

## Çağlarda canavar ejderhanın seviyesine yükselir ve çağın kuralını taşır (EdinAge)
var own_level := 1
var aged := false
func set_age(R: Dictionary, save: Dictionary) -> void:
	aged = EdinAge.n(save) > 0; if not aged: return
	level = EdinAge.level(save, level); var g := float(EdinAge.kind(R, save).get("gorus", 1.0)); if g != 1.0 and not boss: MP = MP.duplicate(); MP["aggroRadius"] = float(MP["aggroRadius"]) * g

## Yedi Kat canavarı (EdinDescent.monster): yuvası yoktur, doğar doğmaz saldırır, kaçmaz, yeniden doğmaz
var deep := {}
var boy := 1.0                # görüntü büyüklüğü
func setup_deep(cb: EdinCombat, m: Dictionary) -> void:
	deep = m; type_id = m["typeId"]; mini_id = m.get("miniId", ""); guardian = m["isGuardian"]; boss = guardian or mini_id != ""; level = int(m["level"])
	def = cb.find_monster_def(type_id)["def"]; if m.has("name"): def = def.duplicate(); def["name"] = m["name"]
	MP = EdinField.tier_params(Rules.data, EdinField.tier(m)).duplicate(); body = float(MP.get("body", 0.0)) + (float(m["boy"]) - 1.0) * 0.9
	for k in ["aggroRadius", "leashRadius", "giveUpDistance", "giveUpSec"]: MP[k] = 9999.0
	boy = float(m["boy"]); home = position; wander_to = home; left_fn = func() -> float: return 999.0

## Kan davalı (EdinFeud.monster): sürüsüz gezer, uzağa kadar kovalar, yenilince geri gelmez
var kan := {}
var _gez := 0.0
func setup_feud(m: Dictionary) -> void:
	kan = m; type_id = m["typeId"]; level = int(m["level"]); boy = float(m["boy"])
	for z in Rules.data["zones"]: for x in z["monsters"]: if x["id"] == type_id: def = x.duplicate()
	def["name"] = m["name"]; MP = EdinField.tier_params(Rules.data, "kan"); body = (boy - 1.0) * 0.9
	home = position; wander_to = home; left_fn = func() -> float: return 999.0

## Haftanın patronu (Kâtibin Listesi): bu haftaki kuralı; yenilince boşalır
var haftalik = null
func set_weekly(h, player_level: int) -> void:
	haftalik = h; var own := int(Rules.data["field"]["minibosses"][mini_id]["level"] if mini_id != "" else def["level"]); level = maxi(own, player_level) if h != null or aged else own
var _yanki := false
var cagrili: Node3D = null    # sürü başının çağırdığı canavar: patron savaşmıyorsa dağılır

func display_name() -> String: return ("" if haftalik == null else Rules.data["liste"]["haftalik"]["kurallar"][haftalik["kural"]]["ad"] + " ") + EdinUi.monster_name(String(def.get("name", type_id)))

func _ready() -> void:
	model = Node3D.new(); model.set_script(load("res://scripts/world/dragon_model.gd"))
	model.creature_id = mini_id if mini_id != "" else type_id; model.target_height = 1.2; model.fallback_color = Color(0.35, 0.55, 0.3)
	add_child(model); if boy != 1.0: model.scale = Vector3.ONE * boy
	top = float(model.target_height) * boy + 0.35
	label = Label3D.new(); label.position.y = top + 0.28; label.pixel_size = 0.0042; label.font = load("res://assets/fonts/baslik.ttf") if ResourceLoader.exists("res://assets/fonts/baslik.ttf") else null; label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 44; label.outline_size = 8; label.no_depth_test = true; add_child(label)
	_build_bar()
	_build_decal(); huy = EdinHuy.of(self)

func info() -> Dictionary:
	if not deep.is_empty(): return deep.duplicate(true)
	if not kan.is_empty(): var k := kan.duplicate(true); k["pos"] = {"x": (position.x + 120.0) * loc_scale, "z": (position.z + 120.0) * loc_scale}; return EdinAge.apply(Rules.data, get_parent().save, k)
	var o := {"typeId": type_id, "level": level, "rare": def.get("rare", false) or mini_id != "", "isGuardian": guardian,
		"pos": {"x": (position.x + 120.0) * loc_scale, "z": (position.z + 120.0) * loc_scale}}
	if mini_id != "": var d: Dictionary = Rules.data["field"]["minibosses"][mini_id]; o.merge({"miniId": mini_id, "name": d["name"], "mods": d["mods"], "minQuality": d["minQuality"]})
	if haftalik != null: EdinScribe.apply_weekly(Rules.data, get_parent().save, o, haftalik)
	return EdinAge.apply(Rules.data, get_parent().save, o)

func refresh_label(player_level: int) -> void:
	if aged and level < player_level and not fighting() and deep.is_empty() and kan.is_empty(): level = player_level
	var colors := {"kirmizi": Color(1.0, 0.36, 0.28), "turuncu": Color(1.0, 0.65, 0.3), "sari": Color(1.0, 0.88, 0.5), "yesil": Color(0.72, 0.92, 0.55), "gri": Color(0.75, 0.72, 0.66)}
	var diff := level - player_level
	var col := "gri"
	for row in Rules.data["levelDiff"]:
		if diff >= row["minDiff"]: col = row["color"]; break
	label.text = "%s  Sv %d" % [display_name(), level]
	label.modulate = Color(1.0, 0.25, 0.3) if not kan.is_empty() else (Color(1.0, 0.8, 0.35) if haftalik != null else colors.get(col, Color.WHITE))

## Şu an oyuncuyla dövüşüyor mu
func fighting() -> bool: return alive and state in ["chase", "windup", "recover"]

var calm_until := -99.0   # kovalamayı bıraktı: bu ana kadar kendiliğinden saldırmaz
func give_up(ctl, now: float) -> void:
	ctl.disengage(self); calm_until = now + float(M()["giveUpCalmSec"])
	if huy: huy.reset()
	if fighting(): state = "return"; pending = {}; _show_decal(false)

func kill() -> void:
	alive = false; haftalik = null
	state = "idle"; pending = {}; _next = {}; _show_decal(false)
	respawn_left = float(Rules.c()["monsterRespawnSeconds"]); enraged = false; if huy: huy.reset()
	visible = false

func _process(delta: float) -> void:
	t += delta
	if not alive:
		respawn_left = float(left_fn.call()) if left_fn.is_valid() else respawn_left - delta
		if respawn_left <= 0.0:
			alive = true; visible = true; scale = Vector3.ONE; position = home; hp_frac = 1.0; _bar(1.0)
			if model: model.revive()
			state = "idle"; wander_to = home

# ---------------------------------------------------------------- saha davranışı (field_controller çağırır)
func M() -> Dictionary: return MP

## Kovaladığı ejderha
func prey(ctl) -> Node3D: return hedef if hedef != null and is_instance_valid(hedef) else ctl.player

## Her kare: ctl = field_controller. now = saha saati (EdinField.time).
func field_update(dt: float, ctl, now: float) -> void:
	if not alive or state == "dying": return
	if cagrili != null and (not is_instance_valid(cagrili) or not cagrili.fighting()):
		ctl.disengage(self); if visible: EdinFx.dust(get_parent(), global_position, 10, 1.4)
		kill(); return
	if decal.visible:
		var fill := clampf((now - pending.get("start", now)) / maxf(0.01, pending.get("at", now) - pending.get("start", now)), 0.0, 1.0); _tele_mat.set_shader_parameter("dolum", fill)
	var pp: Vector3 = prey(ctl).global_position
	var to_p := Vector3(pp.x - global_position.x, 0, pp.z - global_position.z)
	var d := to_p.length()
	var near := d < (95.0 if boss else 62.0) or state != "idle"      # uzaktakiler çizilmez ve canlandırılmaz
	if model: model.visible = near
	label.visible = d < (32.0 if boss or not kan.is_empty() else 20.0) and state != "dying" and not engaged_hide
	if not kan.is_empty() and not near:   # gözden uzakken başka yere geçer
		_gez += dt; if _gez > float(Rules.data["kan"]["gezSaniye"]): _gez = 0.0; ctl.main.feud_wander(self)
	if not near: return
	if kukla: _puppet(ctl, now, dt); return
	match state:
		"idle":
			if not boss: _wander(dt)
			elif d < 24.0: _face(to_p, dt * 0.3)
			if boss and model: model.walk(0.0)
			if d < float(M()["aggroRadius"]) and now >= calm_until and ctl.can_engage(): ctl.engage(self)
		"chase":
			if global_position.distance_to(home) > float(M()["leashRadius"]) or not ctl.engaged(self):
				ctl.disengage(self); state = "return"; pending = {}; _show_decal(false); return
			if (boss or not kan.is_empty()) and not enraged and ctl.field.raged(key):   # öfke: kükrer, kısa duraklar, sonra hızlanır
				enraged = true; state = "recover"; recover_until = now + 1.3; ctl.on_rage(self); return
			if ctl.field.frozen(key):   # sersem ya da donmuş: kımıldamaz
				if model: model.walk(0.0)
				return
			if huy != null and huy.chase(ctl, now, dt, to_p, d):
				if state == "chase": _separate(ctl, dt)
				return
			_face(to_p, dt)
			var reach := float(M()["attackRange"])
			if d > reach * 0.85:
				_walk_to(to_p.normalized(), float(M()["chaseSpeed"]) * dt, now)
				if model: model.walk(1.0)
			elif model: model.walk(0.0)
			_separate(ctl, dt)
			if now >= next_attack and d <= reach + 0.4:
				if not ctl.field.enemy_ready(key):
					next_attack = now + 0.5
				else:
					_begin_attack(ctl, now, to_p)
		"windup":
			if model: model.walk(0.0)
			if not pending["tele"]: _face(to_p, dt)
			if now >= pending["at"]: _resolve(ctl, now)
		"recover":
			if now >= recover_until:
				if _next.is_empty(): state = "chase"
				else: var nx := _next; _next = {}; _follow(ctl, now, nx)
		"return":
			var to_h := Vector3(home.x - global_position.x, 0, home.z - global_position.z)
			if to_h.length() < 0.5:
				state = "idle"; if model: model.walk(0.0)
			else:
				_face(to_h, dt); _move(to_h.normalized() * float(M()["returnSpeed"]) * dt)
				if model: model.walk(1.0)
			hp_frac = 1.0; _bar(1.0); enraged = false; _next = {}

func _begin_attack(ctl, now: float, to_p: Vector3) -> void:
	var intent: String = ctl.field.enemy_intent(key)
	if intent != "quick": begin_warned(ctl, now, to_p, intent); return
	pending = {"intent": intent, "tele": false, "dir": to_p.normalized(), "start": now, "origin": global_position, "at": now + float(M()["biteWindup"])}; state = "windup"; _tell(ctl)
	if model: model.act("quick2" if boss and randf() < 0.5 else "quick")

## Yerde uyarı veren saldırı. pt boşsa canavarın kalıplarından biri seçilir
func begin_warned(ctl, now: float, to_p: Vector3, intent: String, pt := {}) -> void:
	if pt.is_empty(): pt = ctl.field.pick_pattern(key, intent)
	pending = {"intent": intent, "tele": true, "dir": to_p.normalized(), "start": now, "origin": global_position, "at": now + float(pt["sure"])}
	_aim(ctl, pt); state = "windup"; _face(to_p, 1.0); _place_decal(); _show_decal(true); _tell(ctl)
	if ctl.main.has_method("sfx"): ctl.main.sfx("uyari")
	if intent == "finisher" and boss: ctl.on_boss_finisher(self)
	if model: model.act(pt.get("eylem", "heavy"))

## Saldırı kalıbını bekleyen vuruşa yerleştirir: hedef noktaları ve kolların yönleri
func _aim(ctl, pt: Dictionary) -> void:
	pending["p"] = pt; pending["pts"] = [global_position]
	if pt["sekil"] == "hedef":   # daireler: biri oyuncunun yerine, kalanı çevresine
		var pts := [prey(ctl).global_position]; var a0 := randf() * TAU
		for i in int(pt["adet"]) - 1:
			var a := a0 + TAU * i / maxf(1.0, float(pt["adet"]) - 1.0); pts.append(pts[0] + Vector3(cos(a), 0, sin(a)) * float(pt["yay"]) * randf_range(0.8, 1.1))
		pending["pts"] = pts
	elif pt["sekil"] == "kollar":   # ilki oyuncuya bakan, gövdeden yayılan şeritler
		pending["pts"] = []
		for i in int(pt["kol"]): pending["pts"].append(global_position)

func _follow(ctl, now: float, p: Dictionary) -> void:
	var to: Vector3 = prey(ctl).global_position - global_position; to.y = 0.0; var pt: Dictionary = p["p"]["devam"]
	pending = {"intent": p["intent"], "tele": true, "dir": to.normalized() if to.length() > 0.1 else p["dir"], "start": now, "origin": global_position, "at": now + float(pt["sure"])}
	_aim(ctl, pt); state = "windup"; _face(to, 1.0); _place_decal(); _show_decal(true); _tell(ctl)
	if ctl.main.has_method("sfx"): ctl.main.sfx("uyari", 1.2)
	if model: model.act(pt.get("eylem", "heavy"))

var _next := {}   # atılma biterken bekleyen ikinci saldırı
func _follow_from(ctl, now: float, p: Dictionary) -> void:
	var dist := float(p["p"].get("atil", 0.0))
	if dist <= 0.0: _follow(ctl, now, p)
	else: _next = p; state = "recover"; recover_until = now + maxf(0.12, dist * 0.03) + 0.05

func _resolve(ctl, now: float) -> void:
	var p: Dictionary = pending
	_show_decal(false)
	var hit: bool = ctl.player_hittable(self, p)
	# atılma: telgraflı saldırıda ileri fırlar
	var crash := false
	if p["tele"]:
		var dist := float(p["p"].get("atil", 0.0))
		if dist > 0.0:
			var tw := create_tween(); var to: Vector3 = global_position + p["dir"] * dist
			if world: to = world.resolve(global_position + p["dir"] * dist * 0.5, 0.7); to = world.resolve(to + p["dir"] * dist * 0.5, 0.7)
			if world and huy != null and huy.tur == "hucum": var l := huy.lunge(global_position, p["dir"], dist); to = l["to"]; crash = l["crash"]
			tw.tween_property(self, "global_position", to, maxf(0.12, dist * 0.03))
			if visible: EdinFx.dust(get_parent(), to, 9, 1.5 + body)
		if visible: EdinFx.strike(get_parent(), p, body); if boss or p["p"].has("tur"): ctl.on_strike(self, p)
	_strike_me(ctl, p, hit)
	pending = {}
	if not ctl.field.foes.has(key): return    # oyuncu bu vuruşta yenildi
	if p["tele"] and p["p"].has("devam"): _follow_from(ctl, now, p); return
	if p["tele"] and haftalik != null and haftalik["kural"] == "yanki" and not _yanki and p["p"].get("tekrar", true):   # yankı: aynı saldırı oyuncunun yeni yerine bir kez daha
		_yanki = true; _echo(ctl, now, p); return
	_yanki = false
	next_attack = now + ctl.field.attack_interval(key) * ctl.field.rng.range_f(0.8, 1.2)
	recover_until = now + (0.55 if boss else 0.35)
	state = "recover"
	if huy != null and p["tele"]: huy.struck(ctl, p, crash)

## Vuruşun bana düşen payı. Arkadaşıma yapılan saldırı bana yalnız alanındaysam değer
func _strike_me(ctl, p: Dictionary, hit: bool) -> void:
	if not p.get("bana", true) and not hit and not p.get("ic", false): ctl.field.enemy_away(key, p["intent"]); return
	var events: Array = ctl.field.enemy_strike(key, p["intent"], hit)
	if not hit and p["tele"] and ctl.dodged_since(p["start"]):
		events.append_array(ctl.field.dodged_telegraph(key))
		ctl.on_counter_window(self)
	ctl.on_events(events, self)

# ---------------------------------------------------------------- Kan Kardeşi (world/birlik.gd)
## Kurucu: saldırı arkadaşın telefonunda da başlasın
func _tell(ctl) -> void:
	if ctl.birlik == null: return
	pending["bana"] = prey(ctl) == ctl.player; pending["ic"] = pending["tele"] and in_telegraph(pending, ctl.player.global_position); ctl.birlik.attack(self)

## Katılan: kurucunun bildirdiği saldırı. Uyarı burada dolar ve bana değip değmediğine bu telefon karar verir
func net_attack(ctl, now: float, m: Dictionary) -> void:
	if not alive or state == "dying": return
	pending = {"intent": m["i"], "tele": m["u"], "dir": m["d"], "start": now, "origin": m["o"], "at": now + float(m["sn"]), "bana": m["h"], "p": m["p"], "pts": m["pts"]}; state = "windup"; ag["p"] = m["o"]; ag["v"] = Vector3.ZERO
	if ctl.field.foes.has(key): ctl.field.foes[key]["e"]["points"] = int(m["puan"])
	if not m["u"]:
		if model: model.act("quick")
		return
	pending["ic"] = in_telegraph(pending, ctl.player.global_position); _place_decal(); _show_decal(true); rotation.y = atan2(m["d"].x, m["d"].z); ctl.main.sfx("uyari")
	if m["i"] == "finisher" and boss: ctl.on_boss_finisher(self)
	if model: model.act(m["p"].get("eylem", "heavy"))
	if huy != null and huy.tur == "uzak" and m["p"] == huy.H["atis"]: EdinHuyFx.orb(self, m["pts"][0], float(m["sn"]))

func _puppet(ctl, now: float, dt: float) -> void:
	if state == "dogus": return
	if state == "idle" and ctl.can_engage(): ctl.engage(self)
	if boss and not enraged and ctl.field.raged(key): enraged = true; ctl.on_rage(self)
	if not ag.is_empty():
		ag["t"] += dt; var want: Vector3 = ag["p"] + ag["v"] * minf(ag["t"], 0.2); want.y = world.height_at(want.x, want.z) if world else want.y
		global_position = want if global_position.distance_to(want) > 7.0 else global_position.lerp(want, 1.0 - exp(-12.0 * dt)); rotation.y = lerp_angle(rotation.y, ag["r"], 1.0 - exp(-12.0 * dt))
		if model: model.walk(0.0 if state == "windup" else ag["w"])
	if state != "windup" or now < pending["at"]: return
	var p := pending; _show_decal(false); var hit: bool = ctl.player_hittable(self, p)
	if p["tele"]:
		if visible: EdinFx.strike(get_parent(), p, body)
		if boss or p["p"].has("tur"): ctl.on_strike(self, p)
	_strike_me(ctl, p, hit); pending = {}; if state == "windup": state = "chase"

func _echo(ctl, now: float, p: Dictionary) -> void:
	var to: Vector3 = ctl.player.global_position - global_position; to.y = 0.0; var sure: float = maxf(0.6, float(p["p"]["sure"]) * float(Rules.data["liste"]["haftalik"]["kurallar"]["yanki"]["yankiSure"]))
	pending = {"intent": p["intent"], "tele": true, "dir": to.normalized() if to.length() > 0.1 else p["dir"], "start": now, "origin": global_position, "at": now + sure, "p": p["p"], "pts": [global_position]}
	if p["p"]["sekil"] != "hedef": _aim(ctl, p["p"])
	else: var off: Vector3 = ctl.player.global_position - p["pts"][0]; pending["pts"] = p["pts"].map(func(q): return q + off)
	state = "windup"; _face(to, 1.0); _place_decal(); _show_decal(true)
	if ctl.main.has_method("sfx"): ctl.main.sfx("uyari", 1.2)
	if model: model.act(p["p"].get("eylem", "heavy"))

## Oyuncu uyarı alanının içinde mi
func in_telegraph(p: Dictionary, point: Vector3) -> bool:
	var o: Vector3 = p["origin"]; var dir: Vector3 = p["dir"]; var s: Dictionary = p["p"]
	var rel := Vector3(point.x - o.x, 0, point.z - o.z); var d := rel.length()
	match s["sekil"]:
		"koni": return d <= float(s["r"]) and (d < 0.6 or dir.angle_to(rel) <= deg_to_rad(float(s["aci"]) * 0.5))
		"daire": return d <= float(s["r"])
		"halka": return d <= float(s["r"]) and d >= float(s["ic"])
		"kollar": return EdinFx.arms(p).any(func(v): var al: float = rel.dot(v); return al >= -0.5 and al <= float(s["boy"]) and absf(rel.dot(Vector3(-v.z, 0, v.x))) <= float(s["en"]) * 0.5)
		"hedef": return p["pts"].any(func(c): return Vector2(point.x - c.x, point.z - c.z).length() <= float(s["r"]))
	var along := rel.dot(dir)
	var side := absf(rel.dot(Vector3(-dir.z, 0, dir.x)))
	return along >= -0.5 and along <= float(s["boy"]) and side <= float(s["en"]) * 0.5

func _wander(dt: float) -> void:
	var c := Rules.c()
	wander_wait -= dt
	var to_w := Vector3(wander_to.x - global_position.x, 0, wander_to.z - global_position.z)
	if to_w.length() < 0.3:
		if model: model.walk(0.0)
		if wander_wait <= 0.0:
			var r := float(c["monsterWanderRadius"]) * 0.5
			wander_to = home + Vector3(randf_range(-r, r), 0, randf_range(-r, r))
			wander_wait = randf_range(2.0, 4.0)
	else:
		_face(to_w, dt); _move(to_w.normalized() * float(c["monsterWanderSpeed"]) * dt)
		if model: model.walk(0.3)

func _separate(ctl, dt: float) -> void:
	for o in ctl.main.enemies:
		if o == self or not o.alive: continue
		var v := Vector3(global_position.x - o.global_position.x, 0, global_position.z - o.global_position.z)
		var l := v.length()
		if l > 0.01 and l < 1.6: _move(v / l * (1.6 - l) * 3.0 * dt)

func _move(v: Vector3) -> void:
	global_position = world.resolve(global_position + v, 0.7) if world else global_position + v

## Hedefe yürür; önünü taş ya da sütun kapatırsa kısa süre yana açılıp çevresinden dolanır
func _walk_to(dir: Vector3, step: float, now: float) -> void:
	if now < _detour: dir = (dir * 0.3 + Vector3(-dir.z, 0, dir.x) * _detour_side).normalized()
	var was := global_position; _move(dir * step)
	if global_position.distance_to(was) < step * 0.35 and now >= _detour: _detour = now + 0.7; _detour_side = 1.0 if randf() < 0.5 else -1.0

func _face(dir: Vector3, dt: float) -> void:
	if dir.length() < 0.01: return
	var target := atan2(dir.x, dir.z)
	rotation.y = lerp_angle(rotation.y, target, clampf(10.0 * dt, 0.0, 1.0))

# ---------------------------------------------------------------- can çubuğu ve telgraf görüntüsü
func set_hp_frac(f: float) -> void:
	hp_frac = clampf(f, 0.0, 1.0); _bar(hp_frac)

func _bar_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.no_depth_test = true; m.render_priority = 2
	return m

func _build_bar() -> void:
	bar_bg = MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2(1.2, 0.12); bar_bg.mesh = q
	bar_bg.material_override = _bar_mat(Color(0.1, 0.05, 0.04, 0.85)); bar_bg.position.y = top; add_child(bar_bg)
	bar_fg = MeshInstance3D.new(); var q2 := QuadMesh.new(); q2.size = Vector2(1.16, 0.08); bar_fg.mesh = q2
	var fm := _bar_mat(Color(0.9, 0.25, 0.2)); fm.render_priority = 3
	bar_fg.material_override = fm; bar_fg.position.y = top; add_child(bar_fg)
	_bar(1.0)

func _bar(f: float) -> void:
	if not bar_fg: return
	var vis := f < 0.999 and not bar_on_top
	bar_bg.visible = vis; bar_fg.visible = vis
	(bar_fg.mesh as QuadMesh).size = Vector2(max(0.001, 1.16 * f), 0.08)
	(bar_fg.mesh as QuadMesh).center_offset = Vector3(-(1.16 - 1.16 * f) * 0.5, 0, 0)

func _build_decal() -> void:
	_tele_mat = EdinMaterials.shader_mat("telgraf"); decal = _new_decal()

func _new_decal() -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.material_override = _tele_mat; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.top_level = true; add_child(mi); mi.visible = false; return mi

## Araziye oturan dörtgen ağ: w × l metre, c noktasından dir yönünde (from: başlangıç uzaklığı)
func _drape(c: Vector3, dir: Vector3, w: float, l: float, from: float) -> ArrayMesh:
	var nx := clampi(int(w / 1.1), 2, 12); var nz := clampi(int(l / 1.1), 2, 12); var side := Vector3(dir.z, 0, -dir.x)
	var vs := PackedVector3Array(); var uv := PackedVector2Array(); var idx := PackedInt32Array(); var y0 := c.y
	for j in nz + 1:
		for i in nx + 1:
			var u := float(i) / nx; var v := float(j) / nz; var q := c + side * (u - 0.5) * w + dir * (from + v * l)
			vs.append(Vector3(q.x - c.x, (world.height_at(q.x, q.z) if world else y0) - c.y + 0.12, q.z - c.z)); uv.append(Vector2(u, v))
	for j in nz: for i in nx: var o := j * (nx + 1) + i; idx.append_array([o, o + 1, o + nx + 2, o, o + nx + 2, o + nx + 1])
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = vs; a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return m

func _place_decal() -> void:
	var s: Dictionary = pending["p"]; var dir: Vector3 = pending["dir"]; var kind: String = s["sekil"]; var pts: Array = pending["pts"]
	_tele_mat.set_shader_parameter("dolum", 0.0); _tele_mat.set_shader_parameter("sekil", {"cizgi": 0, "kollar": 0, "koni": 1, "daire": 2, "hedef": 2, "halka": 3}[kind])
	_tele_mat.set_shader_parameter("renk", Color(1.0, 0.05, 0.22) if s.get("bitirici", false) else Color(1.0, 0.16, 0.05))
	if kind == "cizgi":
		_tele_mat.set_shader_parameter("boyut", Vector2(s["en"], s["boy"])); decal.mesh = _drape(pts[0], dir, float(s["en"]), float(s["boy"]), 0.0); decal.global_position = pts[0]; return
	while _decals.size() < pts.size() - 1: _decals.append(_new_decal())
	if kind == "kollar":
		_tele_mat.set_shader_parameter("boyut", Vector2(s["en"], s["boy"]))
		var ds := EdinFx.arms(pending)
		for i in pts.size(): var k: MeshInstance3D = decal if i == 0 else _decals[i - 1]; k.mesh = _drape(pts[i], ds[i], float(s["en"]), float(s["boy"]), 0.0); k.global_position = pts[i] + Vector3(0, 0.004 * i, 0)
		return
	var r := float(s["r"]); _tele_mat.set_shader_parameter("boyut", Vector2(r * 2, r * 2)); _tele_mat.set_shader_parameter("aci", deg_to_rad(float(s.get("aci", 90)) * 0.5)); _tele_mat.set_shader_parameter("ic", float(s.get("ic", 0.0)) / r)
	for i in pts.size():
		var d: MeshInstance3D = decal if i == 0 else _decals[i - 1]; d.mesh = _drape(pts[i], dir, r * 2, r * 2, -r); d.global_position = pts[i]

func _show_decal(on: bool) -> void:
	if decal: decal.visible = on
	for i in _decals.size(): _decals[i].visible = on and pending.has("pts") and i < pending["pts"].size() - 1
