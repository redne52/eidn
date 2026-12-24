# Edin — Kıyı dilimi: dolaş, canavarlarla sahada gerçek zamanlı savaş (field_controller.gd, v2 kuralları),
# ruh yut, kapıda özü yatır, kaydet. Sıra tabanlı v2 düellosu (start_fight) bekçiler için korunur.
extends Node3D

const ZONE := "kiyi"
const HALF := 30.0  # 60×60 bölge; dünya koordinatı = bölge koordinatı − 30
@export var fast := false  # testler: animasyon beklemeleri atlanır
@export var save_path := SaveStore.PATH
@export var field_enabled := true  # saha savaşı (testlerde v2 düellosu için kapatılabilir)

var save: Dictionary
var cb: EdinCombat
var fr: EdinFightResult
var rng: EdinRng
var battle = null
var battle_enemy: Node3D = null
var busy := false
var enemies: Array = []
var gate_pos := Vector3(0, 0, 26)
var stick: Control       # dokunmatik joystick
var action_btn: Button   # dokunmatik eylem düğmesi: Özü yatır (kapıda)
var field_ctl: Node = null

@onready var player: CharacterBody3D = $Player
@onready var cam: Camera3D = $Camera
@onready var info: Label = $HUD/Info
@onready var prompt: Label = $HUD/Prompt
@onready var ui: Control = $HUD/Battle

func _ready() -> void:
	player.camera = cam
	cb = EdinCombat.new(Rules.data); fr = EdinFightResult.new(Rules.data)
	ui.cb = cb
	ui.choice.connect(_on_choice)
	var loaded = SaveStore.load_save(save_path)
	if loaded == null:
		var tpl = JSON.parse_string(FileAccess.get_file_as_string("res://data/new_game.json"))
		loaded = tpl[player.creature_id]
	save = loaded
	EdinGear.ensure(save)   # Adım 4: eski kayda ekipman alanı (tekrar zararsız)
	rng = EdinRng.new(int(save.get("seed", 1)))  # testte belirlenimci
	if not fast: rng = EdinRng.new(int(Time.get_unix_time_from_system()))
	player.get_node("Model").creature_id = save["creature"]["id"]
	_build_touch()
	_enter_zone()
	_spawn_enemies()
	if field_enabled:
		field_ctl = Node.new(); field_ctl.set_script(load("res://scripts/world/field_controller.gd"))
		add_child(field_ctl); field_ctl.setup(self)
	_refresh_hud()
	refresh_gear_visuals.call_deferred()

## Oyuncu ejderhasının üstündeki ekipman görüntüsünü kayda göre yeniler
func refresh_gear_visuals() -> void:
	var mdl := player.get_node_or_null("Model")
	if mdl and mdl.has_method("set_gear"): mdl.set_gear(Rules.data, save)

func enemy_by_key(k: String):
	for e in enemies: if e.key == k: return e
	return null

func _enter_zone() -> void:
	var loc = save.get("location")
	if loc is Dictionary and loc.get("zoneId") == ZONE:
		player.position = Vector3(loc["x"] - HALF, 0.1, loc["z"] - HALF)
	else:
		player.position = gate_pos + Vector3(0, 0.1, -2)
	if not save.get("inRun", false): save["inRun"] = true
	_store_location()

func _store_location() -> void:
	save["location"] = {"zoneId": ZONE, "x": snappedf(player.position.x + HALF, 0.01), "z": snappedf(player.position.z + HALF, 0.01)}

func _spawn_enemies() -> void:
	var spots := [["basmu", Vector3(-4, 0, -6)], ["basmu", Vector3(7, 0, -10)], ["kulullu_yabani", Vector3(-10, 0, -14)]]
	for s in spots:
		var e := Node3D.new(); e.set_script(load("res://scripts/world/enemy.gd"))
		e.type_id = s[0]; e.zone_id = ZONE; e.position = s[1]
		e.setup(rng); add_child(e); enemies.append(e)

func nearest_enemy() -> Node3D:
	var best: Node3D = null; var bd := INF
	for e in enemies:
		if not e.alive: continue
		var d := player.global_position.distance_to(e.global_position)
		if d < bd: bd = d; best = e
	return best if bd <= float(Rules.c()["attackButtonRadius"]) else null

func _process(_d: float) -> void:
	var lvl := int(save["creature"]["level"])
	for e in enemies: e.refresh_label(lvl)
	if battle: return
	var at_gate := player.global_position.distance_to(gate_pos) < 3.0
	var touch := DisplayServer.is_touchscreen_available()
	var fighting: bool = field_ctl != null and field_ctl.in_fight()
	var near := nearest_enemy() if not field_enabled else null
	if fighting: prompt.text = ""
	elif near: prompt.text = ("%s yakında" if touch else "E: %s ile savaş") % near.def["name"]
	elif at_gate: prompt.text = ("Taşınan öz: %d" if touch else "G: Kapıda özü yatır (%d)") % int(save["carriedOz"])
	else: prompt.text = ""
	stick.visible = true
	action_btn.visible = not fighting and (near != null or (at_gate and save["carriedOz"] > 0))
	action_btn.text = "Savaş" if near else "Özü yatır"
	if Input.is_key_pressed(KEY_E) and near: start_fight(near)
	if Input.is_key_pressed(KEY_G) and at_gate and save["carriedOz"] > 0 and not fighting: bank_at_gate()

# ---------------------------------------------------------------- dokunmatik kontroller
func _build_touch() -> void:
	stick = Control.new(); stick.set_script(load("res://scripts/world/touch_stick.gd"))
	stick.anchor_top = 1.0; stick.anchor_bottom = 1.0
	stick.offset_top = -460.0; stick.offset_right = 560.0
	$HUD.add_child(stick)
	stick.changed.connect(func(v: Vector2) -> void: player.touch_dir = v)
	action_btn = Button.new(); action_btn.set_script(load("res://scripts/world/touch_button.gd"))
	action_btn.anchor_left = 0.5; action_btn.anchor_right = 0.5; action_btn.anchor_top = 1.0; action_btn.anchor_bottom = 1.0
	action_btn.offset_left = -140.0; action_btn.offset_top = -200.0; action_btn.offset_right = 140.0; action_btn.offset_bottom = -110.0
	action_btn.add_theme_font_size_override("font_size", 34)
	action_btn.visible = false
	$HUD.add_child(action_btn)
	action_btn.tapped.connect(_on_action)
	for l in [prompt, info]:
		l.add_theme_constant_override("outline_size", 8)
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))

func _on_action() -> void:
	if battle or busy: return
	var near := nearest_enemy() if not field_enabled else null
	if near: start_fight(near)
	elif player.global_position.distance_to(gate_pos) < 3.0 and save["carriedOz"] > 0: bank_at_gate()

func _refresh_hud() -> void:
	var c: Dictionary = save["creature"]
	var s := Rules.creature_stats(c["id"], int(c["level"]), c["grade"])
	var touch := DisplayServer.is_touchscreen_available()
	var help: String
	if field_enabled:
		help = "Sol alt: yürü · Sağ alt: saldırı düğmeleri" if touch else "WASD yürü · J/sol tık saldır · K/sağ tık ağır · Boşluk kaçın · R nefes · Tab hedef · G kapıda yatır"
	else:
		help = "Sol alt: yürü · Sağ alt düğme: savaş / öz yatır" if touch else "WASD: hareket · E: savaş · G: kapıda yatır"
	if field_enabled:   # ad ve can saha panelinde; burada ilerleme
		info.offset_top = 122.0
		info.text = "Öz %d / %d   Taşınan öz %d   Şekel %d\nGalibiyet %d · Yenilgi %d\n%s" % [
			c["oz"], EdinFightResult.oz_to_next(int(c["level"])), save["carriedOz"], save["sekel"],
			save["stats"].get("wins", 0), save["stats"].get("losses", 0), help]
	else:
		info.text = "%s (%s) — Sv %d   Can %d/%d\nÖz %d / %d   Taşınan öz %d   Şekel %d\nGalibiyet %d · Yenilgi %d · Kaçış %d\n%s" % [
			Rules.data["creatures"][c["id"]]["name"], c["grade"], c["level"], c["hp"], s["maxHp"],
			c["oz"], EdinFightResult.oz_to_next(int(c["level"])), save["carriedOz"], save["sekel"],
			save["stats"].get("wins", 0), save["stats"].get("losses", 0), save["stats"].get("flees", 0), help]

func persist() -> void:
	if not battle: _store_location()
	save["fight"] = {"hp": max(1, int(EdinCombat.jround(battle["player"]["hp"])))} if battle and not battle["over"] else null
	SaveStore.save(save, save_path)

func bank_at_gate() -> void:
	fr.arrive_at_gate(save)
	save["inRun"] = true  # Godot dilimi: kapıdan hemen yeni sefere çıkılır
	_store_location(); persist(); _refresh_hud()

# ---------------------------------------------------------------- savaş
func start_fight(e: Node3D) -> void:
	_store_location()
	battle = fr.start(save, e.info(), rng)
	battle_enemy = e
	player.set_physics_process(false)
	player.look_at(Vector3(e.global_position.x, player.global_position.y, e.global_position.z), Vector3.UP, true)
	e.look_at(Vector3(player.global_position.x, e.global_position.y, player.global_position.z), Vector3.UP, true)
	prompt.text = ""
	stick.visible = false; action_btn.visible = false; player.touch_dir = Vector2.ZERO; info.visible = false
	var wm = player.get_node_or_null("Model")
	if wm: wm.walk(0.0)
	ui.visible = true; ui.log_lbl.clear(); ui.add_log("[b]%s (Sv %d) ile savaş başladı[/b]" % [battle["enemy"]["name"], battle["enemy"]["level"]])
	if battle["tutorial"]: ui.add_log("İpucu: zincirleri tamamla, uyarı gelince SAVUN, 5 puanda BİTİRİCİ.")
	ui.refresh(battle); ui.set_busy(false, battle)
	persist()

func _on_choice(action: String, item_id: String) -> void:
	if not battle or busy or battle["over"]: return
	var ch := {} if action == "" else {"action": action}
	if item_id != "": ch["itemId"] = item_id
	busy = true; ui.set_busy(true)
	var evs := cb.play_turn(battle, ch)
	for ev in evs:
		var t: String = ui.describe(ev)
		if t != "": ui.add_log(t)
		await _animate(ev)
	ui.refresh(battle)
	busy = false
	if battle["over"]: await _end_fight()
	else: ui.set_busy(false, battle); persist()

func _wait(s: float) -> void:
	if fast: return
	await get_tree().create_timer(s).timeout

func _animate(ev: Dictionary) -> void:
	if fast or ev["type"] != "hit": return
	var att: Node3D = player if ev["by"] == "player" else battle_enemy
	var dfn: Node3D = battle_enemy if ev["by"] == "player" else player
	var start := att.global_position
	var to := start.lerp(dfn.global_position, 0.35)
	var mdl = att.get_node_or_null("Model") if att == player else att.model
	var dmdl = dfn.get_node_or_null("Model") if dfn == player else dfn.model
	var move: String = ev["move"] if ev["move"] in ["quick", "heavy", "finisher"] else "quick"
	if mdl: mdl.act(move)
	await _wait({"heavy": 0.45, "finisher": 0.75}.get(move, 0.1))  # kanat açma / güç toplama anı
	var tw := create_tween()
	tw.tween_property(att, "global_position", to, 0.12)
	tw.tween_property(att, "global_position", start, 0.18)
	await _wait(0.12)
	if dmdl: dmdl.act({"block": "block", "dodge": "dodge", "crit": "hit_heavy"}.get(ev["result"], "hit"))
	await tw.finished
	var lbl := Label3D.new(); lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED; lbl.font_size = 72; lbl.outline_size = 10
	var col := {"crit": Color.YELLOW, "block": Color.LIGHT_BLUE, "dodge": Color.GRAY}
	lbl.text = "Kaçtı" if ev["result"] == "dodge" else str(int(ev["dmg"]))
	lbl.modulate = col.get(ev["result"], Color.WHITE)
	add_child(lbl); lbl.global_position = dfn.global_position + Vector3(0, 2, 0)
	var t2 := create_tween(); t2.tween_property(lbl, "global_position:y", lbl.global_position.y + 1.0, 0.6); t2.tween_callback(lbl.queue_free)
	await _wait(0.15)

func _end_fight() -> void:
	var res := fr.finish(save, battle, ZONE, rng)
	var e := battle_enemy
	if res["winner"] == "player":   # Adım 4: düelloda da ganimet
		var gi = EdinGear.roll_drop(Rules.data, save, battle["monster"], rng)
		if gi != null:
			if field_ctl: field_ctl.spawn_loot(e.global_position, gi)
			elif EdinGear.add_item(Rules.data, save, gi): ui.add_log("Ganimet: " + gi["name"])
	if res["winner"] == "player":
		ui.add_log("[color=cyan]+%d ruh özü, +%d şekel[/color]" % [res["oz"], res["sekel"]])
		for d in res["drops"]: ui.add_log("Düştü: " + Rules.data["items"][d]["name"])
		var ab: Dictionary = res["absorb"]
		var pm = player.get_node_or_null("Model")
		if not fast:
			if pm: pm.act("victory")
			await _wait(0.8)
			if pm: pm.act("absorb")
			var fx := Node3D.new(); fx.set_script(load("res://scripts/world/soul_absorb.gd")); add_child(fx)
			fx.play(e.global_position, player, e, ab["kind"], float(ab["dur"]), float(ab["oz"]))
			await fx.finished
			fx.queue_free()
		e.kill()
	elif res["winner"] == "fled":
		var loc: Dictionary = save["location"]
		player.position = Vector3(loc["x"] - HALF, 0.1, loc["z"] - HALF)
	else:
		ui.add_log("Kapıya döndün. Kaybedilen öz: %d" % int(res.get("lost", 0)))
		var dm = player.get_node_or_null("Model")
		if dm and not fast: dm.act("die"); await _wait(1.4)
		if dm: dm.revive()
		player.position = gate_pos + Vector3(0, 0.1, -2)
		save["inRun"] = true
	await _wait(0.8)
	battle = null; battle_enemy = null
	ui.visible = false; info.visible = true
	player.set_physics_process(true)
	persist(); _refresh_hud()
