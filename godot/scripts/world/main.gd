# Edin — Bölge sahnesi (Kıyı, Bozkır, Derin Edin; hangisi olduğu kayıttaki konumdan gelir): dolaş, canavarlarla sahada gerçek zamanlı savaş (field_controller.gd, v2 kuralları),
# ruh yut, kapıda özü yatır, kaydet. Sıra tabanlı v2 düellosu (start_fight) bekçiler için korunur.
extends Node3D

static var travelling := false   # bölge geçişi: sahne açılış ekranı olmadan yeniden yüklenir
var ZONE := "kiyi"
const HALF := 120.0        # dünya koordinatı = harita koordinatı − 120 (data/kiyi_layout.json, 240×240 m)
@export var fast := false  # testler: animasyon beklemeleri ve açılış ekranı atlanır
@export var save_path := SaveStore.PATH
@export var field_enabled := true  # saha savaşı (testlerde v2 düellosu için kapatılabilir)
@export var title_screen := true

var save: Dictionary
var cb: EdinCombat
var fr: EdinFightResult
var rng: EdinRng
var battle = null
var battle_enemy: Node3D = null
var busy := false
var enemies: Array = []
var gate_pos := Vector3(0, 0, 104)
var smith_pos := Vector3.ZERO
var portal_pos := Vector3.ZERO   # kapının ışığı
var stick: Control       # dokunmatik joystick
var action_btn: Button   # dokunmatik eylem düğmesi: topla, aç, pişir, özü yatır…
var field_ctl: Node = null
var world: EdinKiyiWorld
var atmos: EdinAtmosphere
var explore: Node = null
var city: Node = null             # Kapı Şehri (yalnız Kıyı; sehir.gd)
var descent: Node = null          # Yedi Kat denetleyicisi (yalnız iniş sürerken; inis.gd)
static var arrival := []          # inişten dönüşte gösterilecek haber: [başlık, alt yazı]
var audio: Node = null
var title: Control = null
var touch := false
var vignette: TextureRect
var flooding := false             # tufan sürüyor: konum artık Kıyı'nın kapısıdır
var _foot := 0.0
var loc_scale := 0.25    # kayıttaki konum rules.json bölge ölçüsündedir (60×60); Three.js sürümü de açabilsin diye çevrilir

@onready var player: CharacterBody3D = $Player
@onready var cam: Camera3D = $Camera
@onready var info: Label = $HUD/Info
@onready var prompt: Label = $HUD/Prompt
@onready var ui: Control = $HUD/Battle

func _ready() -> void:
	touch = DisplayServer.is_touchscreen_available()
	get_tree().quit_on_go_back = false
	EdinSettings.load_all()
	var disk = SaveStore.load_save(save_path); var had_save: bool = disk != null
	if disk == null: disk = JSON.parse_string(FileAccess.get_file_as_string("res://data/new_game.json"))[player.creature_id]
	save = disk; EdinGear.upgrade_saved(Rules.data, save); EdinCamp.ensure(save)   # eski kayda yeni alanlar (tekrar zararsız)
	var lz = save["location"].get("zoneId") if save.get("location") is Dictionary else null
	if lz is String and lz in save["unlockedZones"] and FileAccess.file_exists("res://data/%s_layout.json" % lz): ZONE = lz
	var deep: bool = field_enabled and EdinDescent.active(save)
	if deep: ZONE = EdinDescent.run_of(save).get("bolge", "kiyi"); EdinDescent.resume(save)
	if deep and not _fresh_run: EdinHafta.resumed(Rules.data, EdinDescent.run_of(save))
	_fresh_run = false
	world = $Ground; world.zone = "kat" if deep else ZONE
	if field_enabled and not deep and EdinAge.n(save) > 0:   # çağ: görünüş ve kuruyan nehir
		var ck := EdinAge.kind_id(Rules.data, save); world.dry = ck == "kurak"; world.tint = EdinCagView.data()["gorunum"][ck]; world.tint["ad"] = ck; world.tint["alt"] = EdinAge.title(Rules.data, save)
	world.build()
	if "bolge-yaz" in OS.get_cmdline_user_args(): print("BOLGE=", world.zone)   # tools/paket_dene.sh
	loc_scale = float(EdinFightResult.new(Rules.data).zone(ZONE)["size"][0]) / float(world.layout["size"][0])
	if deep: gate_pos = Vector3(9999, 0, 9999); smith_pos = gate_pos; portal_pos = gate_pos   # inişte Ruh Kapısı yok
	else: gate_pos = world.resolve(gate_pos, 0.6); smith_pos = _prop_pos("ors", gate_pos); portal_pos = _prop_pos("ruh_kapisi", gate_pos)
	audio = Node.new(); audio.set_script(load("res://scripts/world/audio.gd")); add_child(audio); audio.setup(self)
	atmos = EdinAtmosphere.new(); add_child(atmos)
	atmos.quality_changed.connect(world.set_quality); atmos.setup($WorldEnvironment, $Sun, world.V); atmos.thunder.connect(func(): sfx("gok_gurultusu", randf_range(0.8, 1.1)))
	player.camera = cam; player.world = world; cam.world = world
	cb = EdinCombat.new(Rules.data); fr = EdinFightResult.new(Rules.data)
	ui.cb = cb
	ui.choice.connect(_on_choice)
	rng = EdinRng.new(int(save.get("seed", 1)))  # testte belirlenimci
	if not fast: rng = EdinRng.new(int(Time.get_unix_time_from_system()))
	if player.get_node("Model").creature_id != save["creature"]["id"]: swap_model(save["creature"]["id"])   # model sahneyle birlikte yüklenmişti
	_build_touch()
	if deep: descent = Node.new(); descent.set_script(load("res://scripts/world/inis.gd")); add_child(descent); descent.prepare(self)
	else: _enter_zone(); _spawn_enemies()
	if field_enabled:
		field_ctl = Node.new(); field_ctl.set_script(load("res://scripts/world/field_controller.gd"))
		add_child(field_ctl); field_ctl.setup(self)
	if field_enabled:
		explore = Node.new(); explore.set_script(load("res://scripts/world/explore.gd")); add_child(explore); explore.setup(self)
	if descent: descent.setup()
	if explore and descent == null and ZONE == "kiyi": city = Node.new(); city.set_script(load("res://scripts/world/sehir.gd")); add_child(city); city.setup(self)
	if explore and descent == null and EdinAge.n(save) > 0: var cg := Node.new(); cg.set_script(load("res://scripts/world/cag.gd")); add_child(cg); cg.setup(self)
	_refresh_hud()
	refresh_gear_visuals.call_deferred()
	cam.snap()
	vignette = TextureRect.new(); vignette.texture = EdinUi.icon("kenar"); vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vignette.modulate = Color(0.05, 0.02, 0.0, 0.42); vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE; $HUD.add_child(vignette); $HUD.move_child(vignette, 0)
	if title_screen and not fast and field_enabled and explore:
		if travelling: _arrive_zone()
		else: _open_title(had_save)
	travelling = false; _add_air()

# ---------------------------------------------------------------- açılış, yeni oyun, yaşam döngüsü
func _open_title(had_save: bool) -> void:
	title = Control.new(); title.set_script(load("res://scripts/world/title.gd")); $HUD.add_child(title); title.setup(self, had_save)
	cam.cinematic = true; player.locked = true; stick.visible = false

func leave_title() -> void:
	title = null; cam.cinematic = false; player.locked = false; cam.look_from_behind(); cam.snap(); persist()
	if explore and descent == null: explore.show_place(world.V["ad"], world.V["alt"])

## Seçilen ejderhayla yeni kayıt (açılış ekranı; henüz kayıt yokken)
func start_as(id: String) -> void:
	save = JSON.parse_string(FileAccess.get_file_as_string("res://data/new_game.json"))[id]; EdinGear.upgrade_saved(Rules.data, save); EdinCamp.ensure(save)
	save["seed"] = randi() % 2147483647; SaveStore.save(save, save_path); travelling = true; get_tree().reload_current_scene()

# ---------------------------------------------------------------- bölge geçişi
## Başka bölgeye gider: konum o bölgenin kapısı olur, kayıt yazılır, sahne yeniden yüklenir. Dönen: "" ya da neden gidilemediği
func travel(zone: String) -> String:
	var why := EdinCamp.can_enter(Rules.data, save, zone)
	if why != "" or zone == ZONE: return why
	persist(); var s := float(fr.zone(zone)["size"][0]) / 240.0
	save["location"] = {"zoneId": zone, "x": snappedf(120.0 * s, 0.001), "z": snappedf(222.0 * s, 0.001)}; save["camps"] = {}
	SaveStore.save(save, save_path)
	if fast: return ""
	_reload(); return ""

func _reload() -> void:
	travelling = true; player.locked = true; sfx("kapi"); var veil := _veil(0.0)
	var tw := veil.create_tween(); tw.tween_property(veil, "color:a", 1.0, 0.7); tw.tween_callback(func(): if EdinAg.it: EdinAg.it.yolla({"t": "yukle"})); tw.tween_callback(func(): save = {}; get_tree().reload_current_scene())

# ---------------------------------------------------------------- Yedi Kat (saf kurallar EdinDescent'te, sahnesi inis.gd'de)
static var _fresh_run := false   # bu iniş şimdi başladı (oyun yeniden açılmadı)
## ek: birlikte iniş (Kan Kardeşi): {tohum, bolgeler, ortak}; Haftanın İnişi: EdinHafta.extras. Katılan oyuncu Laḫmu'yu henüz yenmemiş olabilir
func start_descent(floor_no: int, ek := {}) -> void:
	if EdinDescent.active(save) or (not ek.has("ortak") and not EdinDescent.unlocked(Rules.data, save)): return
	fr.arrive_at_gate(save); EdinMe.collect(Rules.data, save)
	EdinDescent.begin(Rules.data, save, floor_no, int(ek.get("tohum", randi())), fr.max_hp(save), ek)["bolge"] = ZONE; _fresh_run = true
	save["location"] = "gate"; SaveStore.save(save, save_path)
	if not fast: _reload()

## İniş bitti (kayıtta run silinmiş, öz taşınan öze geçmiş): öz yatırılır, girilen bölgenin kapısına dönülür
func end_descent(kat: int) -> void:
	var oz := int(save["carriedOz"]); var lv := int(save["creature"]["level"]); fr.arrive_at_gate(save); var me := EdinMe.collect(Rules.data, save); save["camps"] = {}; save["inRun"] = true
	var s := float(fr.zone(ZONE)["size"][0]) / 240.0; save["location"] = {"zoneId": ZONE, "x": snappedf(120.0 * s, 0.001), "z": snappedf(222.0 * s, 0.001)}
	SaveStore.save(save, save_path); var up := int(save["creature"]["level"]) > lv
	arrival = ["Seviye %d" % int(save["creature"]["level"]) if up else "%d. kattan döndün" % kat, "%d öz %s" % [oz, "Me Levhaları'na aktı" if me > 0 else "yatırıldı"]]
	if not fast: _reload()

# ---------------------------------------------------------------- Tufan: yeni çağ (kurallar EdinAge'de, sahnesi cag.gd'de)
func start_age() -> void:
	if not EdinAge.can_advance(Rules.data, save): return
	fr.arrive_at_gate(save); EdinMe.collect(Rules.data, save); var r := EdinAge.advance(Rules.data, save, rng)
	save["camps"] = {}; save["inRun"] = true; var s := float(fr.zone("kiyi")["size"][0]) / 240.0; save["location"] = {"zoneId": "kiyi", "x": snappedf(120.0 * s, 0.001), "z": snappedf(222.0 * s, 0.001)}
	SaveStore.save(save, save_path)
	arrival = [EdinAge.title(Rules.data, save), "%s\n\nÜç bekçi yeni saldırılarla uyandı. Üçünü de yen, Son Kapı yeniden açılsın.\n\nTufandan sana kalan: %s, %d şekel, %d bronz" % [EdinAge.kind(Rules.data, save)["text"], EdinGear.display_name(r["item"]), r["sekel"], r["bronz"]], "Yürü"]
	if fast: return
	_tip = EdinCagView.data()["tufan"]; flooding = true; load("res://scripts/world/cag.gd").flood(self, _reload)

func _veil(a: float) -> ColorRect:
	var v := ColorRect.new(); v.color = Color(0, 0, 0, a); v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); v.mouse_filter = Control.MOUSE_FILTER_IGNORE; $HUD.add_child(v)
	if _tip == "": var T: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/kesif.json"))["ipuclari"]; _tip = T[randi() % T.size()]
	var l := EdinUi.label(_tip, 24, EdinUi.KREM); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); l.offset_top = 330; l.offset_left = 180; l.offset_right = -180; l.modulate.a = a; v.add_child(l)
	if a < 0.5: l.create_tween().tween_property(l, "modulate:a", 1.0, 0.6)
	else: l.create_tween().tween_property(l, "modulate:a", 0.0, 0.5).set_delay(1.2); _tip = ""   # aynı ipucu iki sahnede de görünür, sonra değişir
	return v
static var _tip := ""

func _arrive_zone() -> void:
	if descent: player.rotation.y = PI; cam.look_from_behind(); cam.snap(); var dv := _veil(1.0); var dt := dv.create_tween(); dt.tween_interval(0.9); dt.tween_property(dv, "color:a", 0.0, 0.8); dt.tween_callback(dv.queue_free); return
	player.global_position = spawn_point(); player.rotation.y = PI; cam.look_from_behind(); cam.snap(); var v := _veil(1.0); var tw := v.create_tween(); tw.tween_interval(1.1); tw.tween_property(v, "color:a", 0.0, 1.0); tw.tween_callback(v.queue_free)
	if arrival.is_empty(): explore.show_place(world.V["ad"], world.V["alt"])
	elif arrival.size() == 3: explore.story({"ad": arrival[0], "metin": arrival[1]}, arrival[2]); arrival = []; sfx("seviye")   # yeni çağ
	else: explore.news(arrival[0], arrival[1], EdinUi.ALTIN); arrival = []; sfx("oz")
	persist()
	if int(save["stats"].get("fights", 0)) == 0 and float(save.get("clock", 0)) < 1.0: explore.story(explore.T["baslangic"], "Yürü")

## Oyuncunun çevresinde uçuşan toz (Bozkır) ya da ışıklı sporlar (Derin Edin)
func _add_air() -> void:
	var k: String = world.V["hava"]
	if world.V.has("ruh_isigi"):   # karanlık bölge: ejderhanın kendi ruh ışığı
		var a: Array = world.V["ruh_isigi"]; var l := OmniLight3D.new(); l.light_color = EdinMaterials.arr(a); l.light_energy = float(a[3]); l.omni_range = float(a[4]); l.position = Vector3(0, 3.0, 1.2); player.add_child(l)
		for e in enemies:
			if e.boss: var b := OmniLight3D.new(); b.light_color = Color(1.0, 0.55, 0.32); b.light_energy = 2.4; b.omni_range = 11.0; b.position = Vector3(0, 4.2, 2.6); b.distance_fade_enabled = true; b.distance_fade_begin = 40.0; e.add_child(b)
	if k == "" or fast: return
	var p := EdinFx.particles("duman" if k == "toz" else "parlama", 26 if k == "toz" else 46, 5.0, Color(0.9, 0.72, 0.5, 0.10) if k == "toz" else Color(0.4, 0.9, 1.0, 0.8), 3.2 if k == "toz" else 0.10, k != "toz")
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; p.emission_box_extents = Vector3(17, 3.0, 17); p.position.y = 2.6; p.local_coords = false; p.preprocess = 4.0; p.visibility_aabb = AABB(Vector3(-24, -6, -24), Vector3(48, 14, 48))
	if k == "toz": p.direction = Vector3(1, 0.05, 0.35); p.spread = 10.0; p.initial_velocity_min = 4.0; p.initial_velocity_max = 7.5
	else: p.initial_velocity_min = 0.1; p.initial_velocity_max = 0.5; p.gravity = Vector3(0, 0.05, 0)
	player.add_child(p); p.emitting = true

func to_title() -> void:
	if EdinAg.it: EdinAg.it.kapat()   # arkadaş varsa haber gider, onun inişi sürer
	persist(); get_tree().reload_current_scene()

## Yeni oyun: eski kayıt silinmez, edin_save_yedek.json olarak saklanır
func new_game(id := "ejder_ates") -> void:
	var p := ProjectSettings.globalize_path(save_path)
	if FileAccess.file_exists(p):
		if DirAccess.copy_absolute(p, p.replace(".json", "_yedek.json")) != OK: return   # yedek alınamazsa eski kayda dokunma
		DirAccess.remove_absolute(p)
	start_as(id)

func _notification(what: int) -> void:
	if save == null or save.is_empty() or fast or player == null: return
	if what == NOTIFICATION_APPLICATION_RESUMED and descent == null: today()
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST] and not (field_ctl and field_ctl.dying): persist()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST and explore:   # Android geri tuşu
		if field_ctl.gear_ui.visible: field_ctl.gear_ui.close()
		elif title != null: persist(); get_tree().quit()
		elif explore.menu: explore.close_window()
		else: explore.open_menu()

func sfx(n: String, pitch := 1.0) -> void: if audio: audio.play(n, pitch)
## Titreşim. Android'de VIBRATE izni yoksa çağrı uygulamayı kapatır; bu yüzden izin önce denetlenir.
var _can_buzz := -1
func buzz(ms: int) -> void:
	if not touch or not EdinSettings.g("titresim"): return
	if _can_buzz < 0: _can_buzz = 1 if OS.get_name() != "Android" or "android.permission.VIBRATE" in OS.get_granted_permissions() else 0
	if _can_buzz == 1: Input.vibrate_handheld(ms)

func hud_hurt() -> void:
	vignette.modulate = Color(0.75, 0.05, 0.02, 0.85); var tw := vignette.create_tween(); tw.tween_property(vignette, "modulate", Color(0.05, 0.02, 0.0, 0.42), 0.5)

func _prop_pos(kind: String, def: Vector3) -> Vector3:
	for p in world.props: if p["k"] == kind: return world.on_ground([p["x"], p["z"]])
	return def

## Oyuncu ejderhasının üstündeki ekipman görüntüsünü kayda göre yeniler
func refresh_gear_visuals() -> void:
	var mdl := player.get_node_or_null("Model")
	if mdl and mdl.has_method("set_gear"): mdl.set_gear(Rules.data, save)

## Oyuncunun yaratık modelini değiştirir (kadro, açılıştaki ejderha seçimi)
func swap_model(id: String) -> void:
	var old := player.get_node("Model"); player.remove_child(old); old.queue_free()
	var n := Node3D.new(); n.set_script(load("res://scripts/world/dragon_model.gd")); n.name = "Model"; n.creature_id = id; player.creature_id = id; player.add_child(n); refresh_gear_visuals()

func news(t: String, sub: String, col: Color) -> void: if explore: explore.news(t, sub, col)

func enemy_by_key(k: String):
	for e in enemies: if e.key == k: return e
	return null

func _enter_zone() -> void:
	var loc = save.get("location")
	if loc is Dictionary and loc.get("zoneId") == ZONE:
		player.position = world.resolve(Vector3(loc["x"] / loc_scale - HALF, 0, loc["z"] / loc_scale - HALF), 0.7)
		if player.position.distance_to(gate_pos) < 9.0: player.rotation.y = PI   # kapıdan bölgeye bakar
	else:
		player.position = spawn_point(); player.rotation.y = PI
	if not save.get("inRun", false): save["inRun"] = true
	_store_location()

func spawn_point() -> Vector3: return world.resolve(gate_pos + Vector3(0, 0, -5.0), 0.6)   # kameranın arkada yeri olsun, kapı düğmesi de yetişsin

func _store_location() -> void:
	if EdinDescent.active(save) or descent: return   # iniş sürerken konum "gate" kalır
	save["location"] = {"zoneId": ZONE, "x": snappedf((player.position.x + HALF) * loc_scale, 0.001), "z": snappedf((player.position.z + HALF) * loc_scale, 0.001)}

## Canavarlar harita verisinden (layout.minor). Haritadaki tür bu bölgenin kurallarında yoksa (ör. Uridimmu henüz
## rules.json'da değil) bölgenin ikinci canavarı kullanılır. Kapıya yakın sürüler düşük seviyeli doğar.
func _spawn_enemies() -> void:
	var ids := []
	for m in fr.zone(ZONE)["monsters"]: ids.append(m["id"])
	var camps: Array = world.layout["minor"].filter(func(sp): return sp["kind"] == "canavar"); if world.dry: var mz: Array = EdinCagView.data()["mezar"][ZONE]; camps.append({"type": ids[-1], "pos": [mz[0] - 3.5, mz[1] + 5.0], "count": 2})   # batık mezarın bekçileri
	var more := int(EdinAge.kind(Rules.data, save).get("kalabalik", 0)) if field_enabled else 0
	for sp in camps:
		var n := int(sp.get("count", 1)) + more; var c := world.on_ground(sp["pos"])
		for i in n:
			var e := Node3D.new(); e.set_script(load("res://scripts/world/enemy.gd"))
			e.type_id = sp["type"] if sp["type"] in ids else ids[-1]; e.zone_id = ZONE; e.world = world; e.loc_scale = loc_scale
			var a := TAU * i / n + 0.6; e.position = world.resolve(c + (Vector3(cos(a), 0, sin(a)) * (2.6 if n == 2 else 3.2) if n > 1 else Vector3.ZERO), 0.8)
			var lo := int(fr.zone(ZONE)["levels"][0]) if fr.zone(ZONE).has("levels") else (1 if ZONE == "kiyi" else 0)
			e.setup(rng, (1 if n == 1 else (2 if c.distance_to(gate_pos) < 75.0 else 99)) if ZONE == "kiyi" else (lo + 1 if c.distance_to(gate_pos) < 95.0 else 99)); if field_enabled: e.set_age(Rules.data, save)
			add_child(e); enemies.append(e)
	if not field_enabled: return   # patronlar yalnız saha savaşında
	var B: Dictionary = Rules.data["field"]["minibosses"]
	today()
	for id in B: if B[id] is Dictionary and B[id]["zone"] == ZONE: _spawn_boss(B[id]["type"], id, world.poi(B[id]["poi"]))
	for p in world.layout["pois"]: if p["kind"] == "bekci": _spawn_boss(fr.zone(ZONE)["guardian"]["id"], "", world.on_ground(p["pos"]))
	_spawn_feud()

# ---------------------------------------------------------------- Kan Davası ve Kâtibin Listesi (kurallar EdinFeud ve EdinScribe'da)
func day_number() -> int: return 20000 if fast else int(floor((Time.get_unix_time_from_system() + Time.get_time_zone_from_system()["bias"] * 60.0) / 86400.0))
## Günün listesi: gün değiştiyse yenilenir (bölge açılışı, kapı, oyuna dönüş)
func today() -> void:
	var fresh := EdinScribe.refresh(Rules.data, save, day_number())
	for e in enemies: if e.boss and not e.fighting() and e.state != "dying": e.set_weekly(EdinScribe.weekly_for(save, e.mini_id if e.mini_id != "" else e.type_id), int(save["creature"]["level"]))
	if fresh and explore: explore.refresh()

func scribe(tur: String, hedef := "", n := 1) -> void:
	var l := EdinScribe.note(Rules.data, save, tur, hedef, n)
	for x in l: news("Kâtibin Listesi  %d / %d" % [EdinScribe.done_count(save), save["liste"]["avlar"].size()], ("Üçü de bitti: sandığın Ruh Kapısı'nda" if x["sandik"] else "+%d öz   +%d şekel" % [x["oz"], x["sekel"]]), EdinUi.ALTIN); sfx("gorev")
	if not l.is_empty(): persist(); _refresh_hud()

## Kan davalının duracağı yer: sürülerden ve kapıdan uzak, oyuncunun görmediği bir nokta
func _feud_spot(i: int) -> Vector3:
	var far := float(Rules.data["kan"]["kapidanUzak"]); var spots := []
	for sp in world.layout["minor"]: if sp["kind"] == "canavar" and world.on_ground(sp["pos"]).distance_to(gate_pos) > far: spots.append(world.on_ground(sp["pos"]))
	var best := Vector3.INF; var score := -INF
	for j in spots.size():   # sıradaki yer; oyuncuya yakınsa bir sonraki
		var c: Vector3 = spots[(i + j) % spots.size()]
		for a in 12:
			var p: Vector3 = world.resolve(c + Vector3(cos(TAU * a / 12), 0, sin(TAU * a / 12)) * 13.0, 1.2); var d := 99.0
			for e in enemies: if e.kan.is_empty(): d = minf(d, e.home.distance_to(p) - (12.0 if e.boss else 0.0))
			for s in world.layout["pois"]: if s["kind"] == "guvenli": d = minf(d, world.on_ground(s["pos"]).distance_to(p) - 16.0)
			if d > score: score = d; best = p
		if score > 10.0 and (best.distance_to(player.global_position) > 65.0 or fast): return best
	return best

func _spawn_feud() -> void:
	var f = EdinFeud.of(save, ZONE); if f == null or not field_enabled: return
	f["yer"] = int(f["yer"]) + 1; var e := Node3D.new(); e.set_script(load("res://scripts/world/enemy.gd")); e.zone_id = ZONE; e.world = world; e.loc_scale = loc_scale
	e.position = _feud_spot(f["yer"]); e.setup_feud(EdinFeud.monster(Rules.data, save, ZONE)); e.key = "kan%d" % f["yer"]; add_child(e); enemies.append(e); e.refresh_label(int(save["creature"]["level"]))
	var l := OmniLight3D.new(); l.light_color = Color(1.0, 0.18, 0.12); l.light_energy = 2.2; l.omni_range = 5.5; l.position.y = 1.4; l.distance_fade_enabled = true; l.distance_fade_begin = 40.0; e.add_child(l)

func feud_enemy():
	for e in enemies: if e.alive and not e.kan.is_empty(): return e
	return null
func feud_wander(e: Node3D) -> void:
	var f = EdinFeud.of(save, ZONE); if f == null: return
	f["yer"] = int(f["yer"]) + 1; var p := _feud_spot(f["yer"]); if p.distance_to(player.global_position) > 65.0: e.position = p; e.home = p; e.wander_to = p

## Yenilgiden sonra: yeni kan davalı sahneye girer ya da eskisi yeni kademesiyle yeniden kurulur; yenen canavarın yeri boşalır
func feud_changed(key: String, tur: String) -> void:
	if tur == "topladi": return
	var old = feud_enemy(); if old != null: old.kill()
	elif enemy_by_key(key) != null: enemy_by_key(key).kill()
	enemies = enemies.filter(func(e): return e.alive or e.kan.is_empty()); if old != null: old.queue_free()
	_spawn_feud()

## Sürü başı patron: çevresine bölgenin canavarlarını çağırır (yenilince geri gelmezler)
var _called := 0
func call_pack(b: Node3D, n: int) -> void:
	var ms: Array = fr.zone(ZONE)["monsters"]
	for e in enemies: if e.cagrili != null and not e.alive: e.queue_free()
	enemies = enemies.filter(func(e): return e.cagrili == null or e.alive)
	for i in n:
		var e := Node3D.new(); e.set_script(load("res://scripts/world/enemy.gd")); e.type_id = ms[i % ms.size()]["id"]; e.zone_id = ZONE; e.world = world; e.loc_scale = loc_scale
		var a := TAU * i / n + randf(); e.position = world.resolve(b.global_position + Vector3(cos(a), 0, sin(a)) * 5.0, 0.9); e.left_fn = func() -> float: return 999.0
		e.setup(rng); e.set_age(Rules.data, save); e.cagrili = b; e.key = "cag%d" % _called; _called += 1; add_child(e); enemies.append(e); e.refresh_label(int(save["creature"]["level"]))
		if not fast: EdinFx.ring(self, e.position, Color(1.0, 0.4, 0.15, 0.9), 0.6, 4.0, 0.6)
		field_ctl.engage(e)

func _spawn_boss(type: String, mini: String, at: Vector3) -> void:
	var e := Node3D.new(); e.set_script(load("res://scripts/world/enemy.gd")); e.type_id = type; e.mini_id = mini; e.guardian = mini == ""; e.zone_id = ZONE; e.world = world; e.loc_scale = loc_scale
	e.position = world.resolve(at, 1.4); e.left_fn = func() -> float: return EdinCamp.boss_left(save, mini if mini != "" else type, mini != "")
	e.setup(rng); e.set_age(Rules.data, save); e.set_weekly(EdinScribe.weekly_for(save, mini if mini != "" else type), int(save["creature"]["level"])); add_child(e); enemies.append(e)
	if e.left_fn.call() > 0.0: e.kill()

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
	if world.visual and not cam.cinematic:
		var see := [player.global_position + Vector3(0, 0.9, 0)]; if is_instance_valid(cam.focus_enemy) and cam.focus_enemy: see.append(cam.focus_enemy.global_position + Vector3(0, 0.8, 0))
		world.fade_occluders(cam.get_camera_transform().origin if cam is Camera3D else cam.global_position, see, _d)
	_footsteps(_d)
	stick.visible = touch and title == null and not player.locked
	if field_enabled and explore:   # etkileşimler explore.gd'de; G kısayolu kapıda çalışır
		if Input.is_key_pressed(KEY_G) and save["carriedOz"] > 0 and player.global_position.distance_to(gate_pos) < float(Rules.data["field"]["world"]["gateRadius"]) and not player.locked and not field_ctl.busy_fighting(): bank_at_gate()
		return
	var at_gate := player.global_position.distance_to(gate_pos) < 3.0
	var fighting: bool = field_ctl != null and field_ctl.in_fight()
	var near := nearest_enemy() if not field_enabled else null
	if fighting: prompt.text = ""
	elif near: prompt.text = ("%s yakında" if touch else "E: %s ile savaş") % near.def["name"]
	elif at_gate: prompt.text = ("Taşınan öz: %d" if touch else "G: Kapıda özü yatır (%d)") % int(save["carriedOz"])
	else: prompt.text = ""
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
	action_btn = Button.new(); action_btn.set_script(load("res://scripts/world/icon_button.gd" if field_enabled else "res://scripts/world/touch_button.gd"))
	if field_enabled: action_btn.setup("el", Color(1.0, 0.92, 0.7), "")
	action_btn.anchor_left = 0.5; action_btn.anchor_right = 0.5; action_btn.anchor_top = 1.0; action_btn.anchor_bottom = 1.0
	action_btn.offset_left = -56.0; action_btn.offset_top = -196.0; action_btn.offset_right = 56.0; action_btn.offset_bottom = -84.0
	prompt.anchor_left = 0.5; prompt.anchor_right = 0.5; prompt.anchor_top = 1.0; prompt.anchor_bottom = 1.0; prompt.offset_left = -300; prompt.offset_right = 300; prompt.offset_top = -78; prompt.offset_bottom = -44; prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; prompt.add_theme_font_size_override("font_size", 24)
	action_btn.add_theme_font_size_override("font_size", 34)
	action_btn.visible = false
	$HUD.add_child(action_btn)
	action_btn.tapped.connect(_on_action)
	for l in [prompt, info]:
		l.add_theme_constant_override("outline_size", 8)
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))

func _on_action() -> void:
	if battle or busy: return
	if field_enabled and explore: explore.interact(); return
	var near := nearest_enemy() if not field_enabled else null
	if near: start_fight(near)
	elif player.global_position.distance_to(gate_pos) < 3.0 and save["carriedOz"] > 0: bank_at_gate()

func _footsteps(dt: float) -> void:
	var v := player.velocity.length()
	if v < 1.0 or player.dash_left > 0.0: _foot = 0.18; return
	_foot -= dt * v / 5.0
	if _foot > 0.0: return
	_foot = 0.34; var p := player.global_position; var stone: bool = p.distance_to(gate_pos) < 16.0
	sfx("adim_tas" if stone else "adim_kum", randf_range(0.85, 1.15))
	if v > 5.6 and not stone: EdinFx.dust(self, p - player.forward() * 0.5, 2, 0.6)

func _refresh_hud() -> void:
	info.visible = not field_enabled and battle == null
	if explore: explore.refresh()
	var c: Dictionary = save["creature"]
	var s := Rules.creature_stats(c["id"], int(c["level"]), c["grade"])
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
	if not battle and not flooding: _store_location()
	save["fight"] = {"hp": max(1, int(EdinCombat.jround(battle["player"]["hp"])))} if battle and not battle["over"] else null
	SaveStore.save(save, save_path)

func bank_at_gate() -> void:
	if field_ctl and field_enabled: field_ctl.break_off()   # süren kovalamacanın eski canı, kapıda dolan canın üstüne yazılmasın
	var lv := int(save["creature"]["level"]); var oz := int(save["carriedOz"])
	fr.arrive_at_gate(save); EdinCamp.fill_belt(Rules.data, save); save["camps"] = {}; var me := EdinMe.collect(Rules.data, save); today()
	if oz > 0 and explore: EdinCamp.ensure(save)["yatirdi"] = true
	if not fast:
		sfx("oz"); EdinFx.ring(self, player.global_position, Color(0.4, 0.8, 1.0, 0.9), 0.5, 6.0, 0.9)
		EdinFx.burst(self, player.global_position + Vector3(0, 0.6, 0), "parlama", 34, 1.3, [Color(0.6, 0.9, 1), Color(0.4, 0.75, 1, 0.8), Color(0.4, 0.75, 1, 0)], 0.22, 1.0, 3.0, 2.2)
		if int(save["creature"]["level"]) > lv: _level_up()
		elif field_ctl: field_ctl._toast(("%d öz Me Levhaları'na aktı · can doldu" % oz) if me > 0 else ("%d öz yatırıldı · can doldu" % oz) if oz > 0 else "Dinlendin · can doldu", EdinUi.RUH)
	save["inRun"] = true  # Godot dilimi: kapıdan hemen yeni sefere çıkılır
	_store_location(); persist(); _refresh_hud()
	if explore: explore._quest_check()

func _level_up() -> void:
	sfx("seviye"); buzz(80); player.get_node("Model").act("victory"); player.get_node("Model").flash(Color(1.0, 0.85, 0.4), 0.5, 1.2, 1.6)
	var p := player.global_position; EdinFx.ring(self, p, Color(1.0, 0.8, 0.3), 0.5, 9.0, 1.1); EdinFx.ring(self, p, Color(1.0, 0.95, 0.7), 0.3, 5.0, 0.7)
	EdinFx.burst(self, p + Vector3(0, 0.3, 0), "parlama", 70, 1.8, [Color(1, 0.95, 0.7), Color(1, 0.75, 0.25, 0.9), Color(1, 0.5, 0.1, 0)], 0.28, 2.0, 7.0, 1.0, true, Vector3.UP, 30.0); cam.kick(4.0)
	if explore: explore.show_place("Seviye %d" % int(save["creature"]["level"]), "Ejderhan güçlendi")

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
		player.position = world.resolve(Vector3(loc["x"] / loc_scale - HALF, 0, loc["z"] / loc_scale - HALF), 0.7)
	else:
		ui.add_log("Kapıya döndün. Kaybedilen öz: %d" % int(res.get("lost", 0)))
		var dm = player.get_node_or_null("Model")
		if dm and not fast: dm.act("die"); await _wait(1.4)
		if dm: dm.revive()
		player.position = spawn_point()
		save["inRun"] = true
	await _wait(0.8)
	battle = null; battle_enemy = null
	ui.visible = false
	player.set_physics_process(true)
	persist(); _refresh_hud()
