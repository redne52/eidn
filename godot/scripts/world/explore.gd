# Edin — Keşif denetleyicisi: toplanabilir kaynaklar, sandıklar, kil tabletler, kamp ateşi, tezgâh, örs, yer keşfi,
# görev takibi ve bunların arayüzü (görev kutusu, etkileşim düğmesi, mini harita, menü, harita, dükkân).
# Kurallar EdinCamp'tadır (saf); metinler data/kesif.json, sayılar rules.json.
extends Node

var main
var player: CharacterBody3D
var R: Dictionary
var W: Dictionary
var T: Dictionary
var items := []              # {kind, id, pos, r, node?, type?}
var near = null              # en yakın etkileşim
var action := {}             # süren eylem: {type, left, total, it/id}
var quest_pos := Vector3.INF
var q_box: Control
var last_heal := -99.0
var returning := -1.0        # kapıya dönüş büyüsü: kalan sn
var hud: Control
var tracker: VBoxContainer
var q_title: Label
var q_text: Label
var place: Label
var place_sub: Label
var purse: Label
var mini_map: Control
var heal_btn: Button
var yedek: Node        # kayıt yedeği ekranı
var sira: Node         # Haftanın İnişi: sıralama (ag/sira.gd) ve ekranı (hafta_ui.gd)
var hafta_ui: Node
var birlik_ui: Node    # Kan Kardeşi: oda kurma ve katılma ekranı
var cepler: Node       # savaştaki dört cep
var menu: Control = null     # açık tam ekran pencere
var marker: Sprite3D
var _acc := 0.0
var _save_acc := 0.0
var _slow := 0
var _in_gate := false
var gate_ui: Node           # Ruh Kapısı ekranları (çekirdek, kadro, yolculuk, defter)
var _news := []             # sıradaki büyük bildirimler: [başlık, alt yazı, renk]
var _news_left := 0.0
var home_btn: Button        # Ruh Kapısı'na dönüş düğmesi
const RES_MODEL := {"cig_et": "kaynak_et", "sifali_ot": "kaynak_ot", "sifali_meyve": "kaynak_meyve", "ruh_mantari": "kaynak_mantar"}
const RES_KEY := {"ot": "sifali_ot", "meyve": "sifali_meyve", "ruh_mantari": "ruh_mantari", "et": "cig_et"}

func setup(m) -> void:
	main = m; player = m.player; R = Rules.data; W = R["field"]["world"]; T = JSON.parse_string(FileAccess.get_file_as_string("res://data/kesif.json"))
	EdinCamp.ensure(m.save); gate_ui = Node.new(); gate_ui.set_script(load("res://scripts/world/gate_ui.gd")); add_child(gate_ui); gate_ui.setup(m, self)
	_place_items(); _build_hud(); _quest_refresh()

# ---------------------------------------------------------------- dünya nesneleri
func _place_items() -> void:
	if main.descent: _marker(); return   # inişte yalnız kapı vardır (inis.gd ekler)
	var w: EdinKiyiWorld = main.world; var zone: String = main.ZONE
	# kaynaklar: tür ve sayı rules.json'dan; haritadaki "kaynak" işaretleri aynı türün ilk düğümlerini taşır
	var marks := {}
	for s in w.layout["minor"]: if s["kind"] == "kaynak": marks.get_or_add(RES_KEY.get(s["type"], s["type"]), []).append(s["pos"])
	var list: Array = R["resources"]["nodes"][zone]; var k: float = 1.0 / main.loc_scale
	for i in list.size():
		var t: String = list[i]["type"]; var pos: Vector3
		if marks.has(t) and not marks[t].is_empty(): pos = w.on_ground(marks[t].pop_front())
		else: pos = Vector3(list[i]["x"] * k - 120.0, 0, list[i]["z"] * k - 120.0)
		pos = w.resolve(pos, 1.0); var n := _model(RES_MODEL[t], pos, randf() * TAU)
		if n: n.add_child(_glint(Color(0.45, 0.8, 1.0) if t == "ruh_mantari" else Color(1.0, 0.92, 0.6))); n.add_child(_name_tag(R["resources"]["types"][t]["name"]))
		items.append({"kind": "node", "id": "%s:%d" % [zone, i], "type": t, "pos": pos, "r": maxf(float(R["resources"]["gatherRadius"]), float(W["interactRadius"])), "node": n})   # dokunmatikte rahat yaklaşma payı
	var ir := float(W["interactRadius"])
	for p in w.props:
		var at: Vector3 = w.on_ground([p["x"], p["z"]])
		match p["k"]:
			"sandik":
				var n := _model("sandik", at, p["yaw"]); var lid: Node3D = null
				if n:
					var ls := EdinKiyiWorld.model_scene("sandik_kapak")
					if ls and not ResourceLoader.exists("res://assets/models/sandik/sandik.glb"): lid = ls.instantiate(); EdinMaterials.apply(lid); lid.position = Vector3(0, 0.62, -0.37); n.add_child(lid)
					if not p["tip"] in main.save["kesif"]["sandik"]: n.add_child(_glint(Color(1.0, 0.8, 0.35)))
					elif lid: lid.rotation.x = -1.9
				items.append({"kind": "chest", "id": p["tip"], "pos": at, "r": ir, "node": n, "lid": lid})
			"tablet":
				var n := _model("tablet", at, p["yaw"]); if n: n.add_child(_glint(Color(0.55, 0.85, 1.0)))
				items.append({"kind": "tablet", "id": p["tip"], "pos": at, "r": ir, "node": n})
			"kamp_atesi": items.append({"kind": "camp", "id": "kamp", "pos": at, "r": float(R["camps"]["useRadius"])})
			"tezgah": items.append({"kind": "shop", "id": "tezgah", "pos": at, "r": ir + 0.8})
			"gecit", "son_kapi": items.append({"kind": "pass", "id": p["k"], "pos": at + Vector3(0, 0, 1.6), "r": ir + 2.6}); if p["k"] == "gecit": pass_at = at; refresh_pass()
			"ors": items.append({"kind": "smith", "id": "ors", "pos": at, "r": ir + 0.8})
	items.append({"kind": "gate", "id": "kapi", "pos": main.gate_pos, "r": float(W["gateRadius"])})
	_marker()

func _marker() -> void:
	marker = Sprite3D.new(); marker.texture = EdinUi.icon("isaret"); marker.modulate = Color(1.0, 0.82, 0.25); marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED; marker.no_depth_test = true; marker.fixed_size = true; marker.pixel_size = 0.00035; main.add_child(marker)

var pass_at := Vector3.INF; var _pass_open := false
## Sonraki bölge açıksa geçidin önü ruh ışığıyla dolar
func refresh_pass() -> void:
	if _pass_open or pass_at == Vector3.INF or not next_zone() in main.save["unlockedZones"]: return
	_pass_open = true; var q := MeshInstance3D.new(); var qm := QuadMesh.new(); qm.size = Vector2(3.7, 3.9); q.mesh = qm; q.material_override = EdinMaterials.by_name("portal"); q.position = pass_at + Vector3(0, 2.0, 0.55); q.name = "GecitIsigi"; main.world.add_child(q)
	main.world._glow(pass_at + Vector3(0, 2.6, 2.2), Color(0.35, 0.65, 1.0), 9.0, 2.0); main.world.add_child(main.world._motes(pass_at + Vector3(0, 2.0, 1.2), Vector3(1.8, 1.8, 0.8), Color(0.5, 0.85, 1.0), 22))

func _model(id: String, at: Vector3, yaw: float) -> Node3D:
	var s := EdinKiyiWorld.model_scene(id)
	if s == null: return null
	var n: Node3D = s.instantiate(); EdinMaterials.apply(n); main.world.add_child(n); n.position = at; n.rotation.y = yaw
	for mi in n.find_children("*", "MeshInstance3D", true, false): mi.visibility_range_end = 60.0
	return n

## Toplanabilir kaynağın adı: süs bitkilerinden ayırt edilsin
func _name_tag(text: String) -> Label3D:
	var l := Label3D.new(); l.text = text; l.name = "Ad"; l.font = EdinUi.bold_font(); l.font_size = 40; l.outline_size = 12; l.pixel_size = 0.008; l.modulate = Color(0.80, 1.0, 0.62); l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.no_depth_test = true; l.position.y = 1.35; l.visibility_range_end = 20.0; return l

func _glint(col: Color) -> Node3D:
	var p := EdinFx.particles("parlama", 5, 1.8, col, 0.2); p.name = "Parilti"; p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; p.emission_sphere_radius = 0.5; p.position.y = 0.5; p.gravity = Vector3(0, 0.35, 0); p.visibility_range_end = 32.0; return p

# ---------------------------------------------------------------- kare döngüsü
func _process(dt: float) -> void:
	if main.save.is_empty(): return   # bölge değişiyor
	main.save["clock"] = float(main.save.get("clock", 0)) + dt; if main.title == null: EdinCamp.pass_time(main.save, dt)
	_step_news(dt)
	hud.visible = main.battle == null and main.title == null and not (main.field_ctl and main.field_ctl.gear_ui and main.field_ctl.gear_ui.visible) and menu == null
	var fighting: bool = main.field_ctl != null and main.field_ctl.in_fight()
	var threat: bool = fighting and main.field_ctl.threatened()   # kovalanıyor ama canavar uzakta: toplama, kapı ve dönüş açık
	_step_action(dt, threat); _step_return(dt, threat); if main.descent: q_text.text = main.descent.status()
	_acc += dt
	if _acc > 0.12: _acc = 0.0; _scan(threat); _discover(); _gate_walk_in(threat); _slow += 1
	if _slow >= 4:
		_slow = 0
		if main.descent == null and not fighting and main.title == null and EdinCamp.current_quest(main.save, main.ZONE) != "" and _quest_done(): _quest_check()
		else: _quest_refresh()
	_save_acc += dt
	if _save_acc > 20.0 and not main.fast and main.title == null: _save_acc = 0.0; main.persist()
	marker.visible = quest_pos != Vector3.INF and player.global_position.distance_to(quest_pos) > 5.0 and main.title == null and not fighting
	if marker.visible: marker.global_position = quest_pos + Vector3(0, 3.6 + sin(Time.get_ticks_msec() * 0.003) * 0.2, 0)
	_heal_state(fighting, threat)
	q_box.modulate.a = move_toward(q_box.modulate.a, 0.0 if fighting and main.descent == null else 1.0, dt * 4.0); q_box.visible = q_box.modulate.a > 0.01   # savaşta görev kartı çekilir
	var pa := 0.0 if fighting and not _news_boss else 1.0; place.self_modulate.a = move_toward(place.self_modulate.a, pa, dt * 5.0); place_sub.self_modulate.a = place.self_modulate.a

func _scan(fighting: bool) -> void:
	near = null
	for it in items:
		if it["kind"] == "node" and it["node"]: it["node"].visible = EdinCamp.node_ready(main.save, it["id"])
	if fighting or main.battle != null or menu != null or player.locked: return
	var bd := INF
	for it in items:
		var d := Vector2(it["pos"].x - player.global_position.x, it["pos"].z - player.global_position.z).length()
		if d > it["r"] or d >= bd or _label(it) == "": continue
		bd = d; near = it

func _label(it: Dictionary) -> String:
	match it["kind"]:
		"node": return "%s topla" % R["resources"]["types"][it["type"]]["name"] if EdinCamp.node_ready(main.save, it["id"]) else ""
		"chest": return "Sandığı aç" if not it["id"] in main.save["kesif"]["sandik"] else ""
		"tablet": return "Tableti oku"
		"inis": return main.descent.gate_label()
		"camp": return "Kamp ateşi"
		"shop": return "Tezgâh"
		"smith": return "Demirci"
		"yapi": return main.city.label(it["id"])
		"gate":
			if float(main.save["carriedOz"]) > 0: return "Özü yatır (%d)" % int(main.save["carriedOz"])
			if not gate_ui.cores.pending(main.save).is_empty(): return "Ruh Kapısı: sonuç bekliyor"
			return "Dinlen" if float(main.save["creature"]["hp"]) < main.fr.max_hp(main.save) else "Ruh Kapısı"
		"pass":
			if it["id"] == "son_kapi": return "Tufanı başlat" if main.save["kesif"]["bitti"] and EdinAge.can_advance(R, main.save) else "Son Kapı"
			var nx := next_zone(); return "%s'%s geç" % [EdinKiyiWorld.zone_view(nx)["ad"], "a" if nx == "bozkir" else "e"] if nx in main.save["unlockedZones"] else "Mühürlü geçit"
	return ""

func next_zone() -> String:
	for i in R["zones"].size(): if R["zones"][i]["id"] == main.ZONE and i + 1 < R["zones"].size(): return R["zones"][i + 1]["id"]
	return ""

func _use_pass(it: Dictionary) -> void:
	if it["id"] == "son_kapi":
		if not EdinCamp.guardian_beaten(main.save, "usumgallu"): say("Kapı kıpırdamıyor. Onu Ušumgallu tutuyor.", Color(1, 0.75, 0.5), 3.5); main.sfx("tik")
		elif not main.save["kesif"]["bitti"]: open_ending()
		else: open_age()
		return
	var nx := next_zone()
	if not nx in main.save["unlockedZones"]: say("Geçit mühürlü. Bölge bekçisini yenince açılır.", Color(1, 0.75, 0.5), 3.5); main.sfx("tik")
	else: gate_ui.go(nx)

## Hikâye penceresi: başlık, ortalanmış metin, tek düğme
func story(t: Dictionary, button: String, f := Callable()) -> void:
	var v := open_window(t["ad"], Vector2(860, 560)); var l := EdinUi.label(t["metin"], 25, EdinUi.KREM); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.size_flags_vertical = Control.SIZE_EXPAND_FILL; l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(l)
	l.visible_ratio = 0.0; l.create_tween().tween_property(l, "visible_ratio", 1.0, 0.0 if main.fast else 3.0)
	var h := HBoxContainer.new(); h.alignment = BoxContainer.ALIGNMENT_CENTER; v.add_child(h); var b := EdinUi.button(button, Vector2(300, 60), 24); h.add_child(b); b.pressed.connect(func(): close_window(); if f.is_valid(): f.call())

func open_ending() -> void:
	var first: bool = not main.save["kesif"]["bitti"]; main.save["kesif"]["bitti"] = true; main.persist(); main.sfx("seviye")
	if first: for i in 4: EdinFx.ring(main, player.global_position, Color(1.0, 0.85, 0.5), 0.5, 10.0 + i * 5.0, 1.0 + i * 0.4)
	story(T["final"], "Yolculuğun özeti", _open_summary); _quest_check()

func _open_summary() -> void:
	var s: Dictionary = main.save; var v := open_window("YOLCULUĞUN ÖZETİ", Vector2(680, 520)); var c: Dictionary = s["creature"]; var mn := int(float(s.get("clock", 0)) / 60.0)
	for r in [["Ejderhan", "%s, %s derece" % [R["creatures"][c["id"]]["name"], c["grade"]]], ["Seviye", str(int(c["level"]))], ["Süre", "%d sa %d dk" % [mn / 60, mn % 60]], ["Galibiyet", str(int(s["stats"].get("wins", 0)))], ["Yenilgi", str(int(s["stats"].get("losses", 0)))], ["Okunan tablet", "%d / 15" % s["kesif"]["tablet"].size()], ["Açılan çekirdek", str(int(s["pulls"]["history"]["opened"]))]]:
		var h := HBoxContainer.new(); v.add_child(h); var a := EdinUi.label(r[0], 23, EdinUi.SOLUK); a.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(a); h.add_child(EdinUi.label(r[1], 23, EdinUi.KREM))
	var b := EdinUi.button("Yeni çağ", Vector2(260, 58), 23); b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; b.pressed.connect(open_age); v.add_child(b)

## Son Kapı: tufanı başlatır ya da kalan mühürleri gösterir
func open_age() -> void:
	var rest := EdinAge.remaining(R, main.save); var v := open_window("SON KAPI", Vector2(760, 520)); var line := func(t: String, size: int, col: Color) -> void:
		var l := EdinUi.label(t, size, col); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(l)
	var sp := func() -> void: var c := Control.new(); c.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(c)
	if not rest.is_empty():
		sp.call(); line.call("Kapıyı üç mühür tutuyor", 26, EdinUi.KREM); for g in rest: line.call("%s  ·  %s" % [EdinUi.monster_name(g[1]), EdinKiyiWorld.zone_view(g[2])["ad"]], 23, Color(1.0, 0.62, 0.5))
		line.call("Bu bekçileri yenince tufan yeniden başlayabilir.", 20, EdinUi.SOLUK); sp.call(); return
	var k := EdinAge.next_kind(R, main.save); line.call("%d. Çağ: %s" % [EdinAge.n(main.save) + 1, k["ad"]], 32, EdinUi.RUH); line.call(k["text"], 23, EdinUi.KREM); sp.call()
	line.call("Seninle gelir: ejderhan, eşyaların, levhaların, şehrin.", 20, Color(0.7, 1.0, 0.65)); line.call("Yeniden uyanır: üç bekçi yeni saldırılarla, dolu sandıklar.", 20, Color(1.0, 0.75, 0.55)); line.call("Canavarlar güçlenir, daha çok öz ve daha iyi eşya bırakır.", 20, EdinUi.SOLUK); sp.call()
	var b := EdinUi.button("Tufanı başlat", Vector2(320, 64), 25); b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; b.pressed.connect(func(): close_window(); main.start_age()); v.add_child(b)

## Etkileşim düğmesi ve [E]/[F] tuşu
func interact() -> void:
	if near == null or not action.is_empty() or player.locked or main.field_ctl.busy_fighting(): return
	main.buzz(12)
	match near["kind"]:
		"node":
			if EdinCamp.resource_room(R, main.save, near["type"]) < 1: say("Kaynak torban dolu.", Color(1, 0.7, 0.5)); return
			_begin("gather", float(R["resources"]["gatherSeconds"]), near); main.sfx("topla")
		"chest": _open_chest(near)
		"tablet": _read_tablet(near)
		"inis": main.descent.open_cards()
		"camp": open_camp()
		"shop": open_shop()
		"smith": main.field_ctl.open_gear()
		"yapi": main.city.use(near["id"])
		"pass": _use_pass(near)
		"gate":
			if float(main.save["carriedOz"]) > 0 or float(main.save["creature"]["hp"]) < main.fr.max_hp(main.save): main.bank_at_gate()
			gate_ui.open_gate()

## Kapı: taşınan özü yatırır, canı doldurur. Yapacak bir şey yoksa nedenini söyler.
func use_gate() -> void:
	if float(main.save["carriedOz"]) > 0 or float(main.save["creature"]["hp"]) < main.fr.max_hp(main.save): main.bank_at_gate()
	else: say("Canın dolu, yatıracak özün yok. Çekirdekler ve yolculuk için düğmeye bas.", EdinUi.RUH, 3.2)

## Kapının ışığına yürüyünce düğmeye basmadan çalışır (her girişte bir kez)
func _gate_walk_in(fighting: bool) -> void:
	var d := Vector2(main.portal_pos.x - player.global_position.x, main.portal_pos.z - player.global_position.z).length()
	if d > 4.0: _in_gate = false
	elif d < 2.0 and not _in_gate and not fighting and not player.locked and main.title == null: _in_gate = true; use_gate()

func _begin(type: String, sec: float, it) -> void:
	action = {"type": type, "left": sec, "total": sec, "it": it, "at": player.global_position}
	var mdl = player.get_node("Model"); mdl.act("absorb"); player.face_dir = Vector3.ZERO

func _step_action(dt: float, fighting: bool) -> void:
	if action.is_empty(): return
	if fighting or player.global_position.distance_to(action["at"]) > 0.6:
		say("Canavar geldi, yarım kaldı." if fighting else "Yarım kaldı. Bitene kadar yerinde dur.", Color(1, 0.75, 0.5)); action = {}; return
	action["left"] -= dt
	if action["left"] > 0.0: return
	var a := action; action = {}
	if a["type"] == "gather":
		var n := EdinCamp.gather(R, main.save, a["it"]["id"], a["it"]["type"])
		if n > 0:
			main.scribe("topla")
			main.sfx("al"); say("+%d %s" % [n, R["resources"]["types"][a["it"]["type"]]["name"]], Color(0.7, 1.0, 0.6)); EdinFx.burst(main, a["it"]["pos"] + Vector3(0, 0.5, 0), "yaprak", 12, 0.8, [Color(0.6, 0.8, 0.3), Color(0.8, 0.7, 0.3, 0.8), Color(0.8, 0.7, 0.3, 0)], 0.25, 1.0, 3.0, -4.0, false)
	elif a["type"] == "eat":
		var r := EdinCamp.eat(R, main.save, a["it"], main.fr.max_hp(main.save))
		if r["ok"]: main.sfx("al"); say("%s: +%d can" % [r["name"], int(r["healed"])] + (" · Saldırı arttı" if r["buff"] != null else ""), Color(0.5, 1.0, 0.6)); EdinFx.burst(main, player.global_position + Vector3(0, 0.6, 0), "parlama", 18, 0.9, [Color(0.5, 1, 0.5), Color(0.6, 1, 0.5, 0.7), Color(0.6, 1, 0.5, 0)], 0.22, 0.8, 2.0, 2.0)
	main.persist(); main._refresh_hud(); _quest_check()

# ---------------------------------------------------------------- iyileşme düğmesi: savaşta kemer, dışarıda yemek
func _heal_pick(fighting: bool) -> Dictionary:
	var c: Dictionary = main.save["creature"]
	if main.descent and (not fighting or main.field_ctl.field.pw.et.has("iksir_yok")): return {}   # inişte yemek yenmez, bırakılan iksir içilmez
	if fighting:
		var f: EdinField = main.field_ctl.field; var pl = f.player
		if pl == null: return {}
		var frac: float = pl["hp"] / pl["maxHp"]; var bad := false
		for s in pl["statuses"]: if s["id"] in ["zehir", "yanik"]: bad = true
		for s in pl["statuses"]: if s["id"] == "kanama" and not bad and EdinCamp.belt_count(main.save, "bandaj") > 0: return {"item": "bandaj", "n": EdinCamp.belt_count(main.save, "bandaj")}
		if bad and EdinCamp.belt_count(main.save, "panzehir") > 0: return {"item": "panzehir", "n": EdinCamp.belt_count(main.save, "panzehir")}
		for id in (["can_iksiri", "bandaj"] if frac < 0.65 else ["bandaj", "can_iksiri"]): if EdinCamp.belt_count(main.save, id) > 0: return {"item": id, "n": EdinCamp.belt_count(main.save, id)}
		return {}
	var mx: float = main.fr.max_hp(main.save); var e = EdinCamp.best_food(R, main.save, 1.0 - float(c["hp"]) / mx)
	return {} if e == null else {"food": e["id"], "n": e["count"]}

func heal() -> void:
	var fighting: bool = main.field_ctl.in_fight(); var p := _heal_pick(fighting)
	if p.is_empty(): say(("İksirlerini kapıda bıraktın." if main.field_ctl.field.pw.et.has("iksir_yok") else "Burada yalnız savaşta iksir içilir.") if main.descent else "Ceplerin boş. Tezgâhtan iksir al." if fighting else "Yemeğin yok. Meyve topla ya da kampta pişir.", Color(1, 0.75, 0.5)); return
	if p.has("item"): drink(p["item"])
	elif action.is_empty():
		if float(main.save["creature"]["hp"]) >= main.fr.max_hp(main.save): say("Canın zaten dolu.", EdinUi.KREM); return
		_begin("eat", float(R["recipes"]["eatSeconds"]), p["food"]); main.sfx("ye")

## Cepteki iksiri içer; bütün cepler aynı bekleme süresini paylaşır. pocket: dokunulan cep (-1: herhangi biri)
func drink(id: String, pocket := -1) -> void:
	var t: float = main.field_ctl.now()
	if t - last_heal < main.field_ctl.field.pw.potion_cooldown(): return
	var ev: Array = main.field_ctl.field.use_item(id, pocket)
	if ev.is_empty(): return
	last_heal = t; main.sfx("ye"); player.get_node("Model").flash(Color(0.4, 1.0, 0.5), 0.3, 0.5, 1.4); main.field_ctl.on_events(ev); say(R["items"][id]["name"], Color(0.5, 1.0, 0.6))

func _heal_state(fighting: bool, threat: bool) -> void:
	var p := _heal_pick(fighting); heal_btn.badge = str(p["n"]) if p.has("n") else ""; heal_btn.dim = p.is_empty()
	heal_btn.cd = clampf(1.0 - (main.field_ctl.now() - last_heal) / main.field_ctl.field.pw.potion_cooldown(), 0.0, 1.0) if main.field_ctl else 0.0
	home_btn.visible = main.descent == null and (returning >= 0.0 or player.global_position.distance_to(main.gate_pos) > 14.0); home_btn.dim = threat; home_btn.progress = clampf(1.0 - returning / float(R["constants"]["returnSpellSeconds"]), 0.01, 1.0) if returning >= 0.0 else 0.0; home_btn.sync()
	heal_btn.sync(); cepler.sync(fighting, heal_btn.cd); heal_btn.visible = not fighting and main.descent == null   # savaşta yerini dört cep alır
	main.action_btn.visible = near != null and not threat and main.title == null and menu == null
	if near != null: main.action_btn.text = ""; main.prompt.text = _label(near) + ("" if main.touch else "  [E]"); main.action_btn.progress = 0.0 if action.is_empty() else 1.0 - action["left"] / action["total"]; main.action_btn.sync()
	else: main.prompt.text = ""
	main.prompt.visible = main.action_btn.visible

# ---------------------------------------------------------------- sandık, tablet, yer keşfi
func _open_chest(it: Dictionary) -> void:
	var r := EdinCamp.open_chest(R, main.save, it["id"], it.get("tur", it["id"]), main.rng, main.ZONE)
	if r.has("why"): say(r["why"], Color(1, 0.75, 0.5)); main.sfx("tik"); return
	main.sfx("sandik"); main.buzz(40); var col := Color(R["gear"]["qualities"][r["item"]["quality"]]["color"])
	if it["lid"]: it["lid"].create_tween().tween_property(it["lid"], "rotation:x", -1.9, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if it["node"] and it["node"].has_node("Parilti"): it["node"].get_node("Parilti").queue_free()
	EdinFx.burst(main, it["pos"] + Vector3(0, 0.8, 0), "parlama", 40, 1.4, [Color.WHITE, col, Color(col, 0)], 0.25, 1.5, 4.5, -2.0, true, Vector3.UP, 40.0); EdinFx.ring(main, it["pos"], Color(col, 0.8), 0.5, 4.0, 0.7)
	say("%s   +%d şekel%s" % [EdinGear.display_name(r["item"]), r["sekel"], "   Mühür anahtarı!" if r["key"] else ""], col, 4.0)
	if EdinGear.has_power(r["item"]): main.sfx("mistik"); main.field_ctl.tell_power(r["item"])
	main.persist(); main._refresh_hud(); _quest_check()

func _read_tablet(it: Dictionary) -> void:
	var k: Dictionary = main.save["kesif"]; var t: Dictionary = T["tabletler"][it["id"]]; main.sfx("tablet")
	if not it["id"] in k["tablet"]: k["tablet"].append(it["id"])
	var v := open_window(t["ad"], Vector2(720, 420)); var l := EdinUi.label(t["metin"], 26, EdinUi.KREM); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.size_flags_vertical = Control.SIZE_EXPAND_FILL; l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(l)
	var here: Array = W["tablets"][main.ZONE]; v.add_child(EdinUi.label("Bu bölgede okunan tablet: %d / %d" % [k["tablet"].filter(func(x): return x in here).size(), here.size()], 18, EdinUi.SOLUK)); main.persist(); _quest_check()

func _discover() -> void:
	if main.title != null: return
	var k: Array = main.save["kesif"]["yer"]
	for p in main.world.layout["pois"]:
		var pk := EdinCamp.place_key(main.ZONE, p["id"]); if pk in k: continue
		var at: Vector3 = main.world.on_ground(p["pos"])
		if Vector2(at.x - player.global_position.x, at.z - player.global_position.z).length() < float(W["discoverRadius"]):
			k.append(pk); show_place(String(p["name"]).split(" — ")[0].replace(" (gizli)", ""), "Yeni yer keşfedildi"); main.sfx("kesif"); _quest_check()

func show_place(t: String, sub: String, urgent := false) -> void:
	news(t, sub, EdinUi.ALTIN, urgent)

## Büyük bildirimler üst üste binmez: sırayla gösterilir
var _news_boss := false   # ekrandaki haber savaşta da görünür (patronun adı)
func news(t: String, sub: String, col: Color, urgent := false) -> void:
	if urgent: _news.push_front([t, sub, col, true]); _news_left = 0.0
	else: _news.append([t, sub, col, false])
	if _news_left <= 0.0: _step_news(0.0)

func _step_news(dt: float) -> void:
	_news_left -= dt
	if _news_left > 0.0 or _news.is_empty(): return
	if not _news[0][3] and main.field_ctl and main.field_ctl.in_fight(): _news_boss = false; return   # yer ve görev haberleri savaşın bitmesini bekler
	var n: Array = _news.pop_front(); _news_boss = n[3]; _news_left = 3.4 if _news.size() < 2 else 2.6
	place.text = EdinUi.title_text(n[0]); place.add_theme_color_override("font_color", n[2]); place_sub.text = n[1]
	for l in [place, place_sub]:
		l.modulate.a = 0.0; var tw: Tween = l.create_tween(); tw.tween_property(l, "modulate:a", 1.0, 0.5); tw.tween_interval(2.4); tw.tween_property(l, "modulate:a", 0.0, 0.9)

func say(t: String, col: Color, dur := 2.4) -> void: if main.field_ctl: main.field_ctl._flash_label(main.field_ctl.toast, t, col, dur)

# ---------------------------------------------------------------- görev
func _quest_done() -> bool:
	var p := EdinCamp.quest_progress(R, main.save, EdinCamp.current_quest(main.save, main.ZONE)); return p[0] >= p[1]

func _quest_check() -> void:
	var id := EdinCamp.current_quest(main.save, main.ZONE)
	while id != "":
		var s := EdinCamp.advance_quest(R, main.save, main.ZONE)
		if s < 0: break
		main.sfx("gorev"); show_place(T["gorevler"][id]["ad"], "Görev tamamlandı   +%d şekel" % s); main.persist(); id = EdinCamp.current_quest(main.save, main.ZONE)
	main._refresh_hud(); _quest_refresh()

func _quest_refresh() -> void:
	if main.descent: quest_pos = main.descent.goal(); q_title.text = EdinUi.title_text(main.descent.title()); return
	var id := EdinCamp.current_quest(main.save, main.ZONE); var q: Dictionary = T["gorevler"][id] if id != "" else T["bittiler"][main.ZONE]
	if id == "" and _list_track(): return
	quest_pos = Vector3.INF; q_title.text = EdinUi.title_text(q["ad"])
	if id != "":
		var h = q["hedef"]; var best := INF
		if h is Array: quest_pos = main.world.on_ground(h)
		elif h == "kapi": quest_pos = main.gate_pos
		elif h == "kamp": quest_pos = main.world.poi("kamp")
		elif h == "tablet":
			for it in items: if it["kind"] == "tablet" and not it["id"] in main.save["kesif"]["tablet"] and it["pos"].distance_to(player.global_position) < best: best = it["pos"].distance_to(player.global_position); quest_pos = it["pos"]
		elif h == "canavar":
			for e in main.enemies: if e.alive and not e.boss and e.home.distance_to(player.global_position) < best: best = e.home.distance_to(player.global_position); quest_pos = e.home
		elif h == "mini" or h == "bekci":
			for e in main.enemies: if e.boss and e.guardian == (h == "bekci"): quest_pos = e.home
		elif h == "gecit":
			for it in items: if it["kind"] == "pass": quest_pos = it["pos"]
		elif h is String and h.begins_with("sandik:"):   # mühürlü: önce anahtarın olduğu diğer sandık
			var want: String = h.get_slice(":", 1); var key: String = W["chests"][want].get("key", "")
			for it in items: if it["kind"] == "chest" and (it["id"] == want) == (key in main.save["kesif"]["anahtarlar"]): quest_pos = it["pos"]
		if id == "ilk_ekipman" and "normal" in main.save["kesif"]["sandik"]: quest_pos = Vector3.INF
		if id == "muhur" and not main.save["kesif"]["anahtar"]: quest_pos = main.world.on_ground(T["gorevler"]["ilk_ekipman"]["hedef"])
	_quest_text(q, id)

## Bütün bölgelerin görevleri bittiyse izleyicide günün işi durur: sıradaki av, sonra haftanın patronu, sonra kan davalı
func _list_track() -> bool:
	if ["kiyi", "bozkir", "derin"].any(func(z): return EdinCamp.current_quest(main.save, z) != ""): return false
	var cag := _age_track()
	var a = EdinScribe.next_hunt(main.save); var h = main.save["liste"].get("haftalik"); var t := ""; quest_pos = Vector3.INF
	if a != null:
		t = EdinUi.monster_name(EdinScribe.text(R, a)) + ("  %d / %d" % [int(a["n"]), int(a["sayi"])] if int(a["sayi"]) > 1 else ""); var best := INF
		if a["tur"] == "av" and a["yer"] == main.ZONE:
			for e in main.enemies: if e.alive and not e.boss and e.kan.is_empty() and e.type_id == a["hedef"] and e.home.distance_to(player.global_position) < best: best = e.home.distance_to(player.global_position); quest_pos = e.home
	elif h is Dictionary and not h["bitti"]:
		t = "Haftanın patronu: " + weekly_name(h) + ("" if h["yer"] == main.ZONE else "\n" + EdinKiyiWorld.zone_view(h["yer"])["ad"])
		for e in main.enemies: if e.haftalik != null: quest_pos = e.home
	elif main.feud_enemy() != null: t = "Kan davan: " + main.feud_enemy().display_name(); quest_pos = main.feud_enemy().global_position
	elif cag.is_empty(): return false
	var ttl := "Kâtibin Listesi"
	if not cag.is_empty():   # çağın hedefi üstte, günün işi altında
		ttl = cag["ad"]; t = cag["t"] + ("\nListe: " + t if t != "" else ""); if cag["pos"] != Vector3.INF: quest_pos = cag["pos"]
	q_title.text = EdinUi.title_text(ttl); if quest_pos != Vector3.INF: t += "\n%d m" % int(player.global_position.distance_to(quest_pos))
	if q_text.text != t: q_text.text = t
	return true

## Çağın hedefi: sıradaki bekçi ya da açılan Son Kapı. {} ise çağ yolculuğu başlamamış
func _age_track() -> Dictionary:
	if not main.save["kesif"]["bitti"]: return {}
	var n := EdinAge.n(main.save); var o := {"ad": EdinAge.title(R, main.save) if n > 0 else "Son Kapı", "t": "Tufanı başlat: yeni bir çağ", "pos": Vector3.INF}
	if EdinAge.can_advance(R, main.save):
		if main.ZONE == "derin": for it in items: if it["kind"] == "pass" and it["id"] == "son_kapi": o["pos"] = it["pos"]
		if n > 0: o["t"] = "Son Kapı açıldı"
		if main.ZONE != "derin": o["t"] += " (Derin Edin)"
		return o
	var rest := EdinAge.remaining(R, main.save); var g: Array = rest[0]
	for x in rest: if x[2] == main.ZONE: g = x; for e in main.enemies: if e.guardian and e.alive: o["pos"] = e.home
	o["t"] = "Mühür %d / 3   Sıradaki: %s%s" % [3 - rest.size(), EdinUi.monster_name(g[1]), "" if g[2] == main.ZONE else " (%s)" % EdinKiyiWorld.zone_view(g[2])["ad"]]; return o

func weekly_name(h: Dictionary) -> String:
	var n := ""; if h["mini"]: n = R["field"]["minibosses"][h["id"]]["name"]
	else: for z in R["zones"]: if z["guardian"]["id"] == h["id"]: n = z["guardian"]["name"]
	return "%s %s" % [R["liste"]["haftalik"]["kurallar"][h["kural"]]["ad"], EdinUi.monster_name(n)]

func _quest_text(q: Dictionary, id: String) -> void:
	var t: String = q["metin"]
	if id == "ilk_ekipman" and "normal" in main.save["kesif"]["sandik"]: t = "Çantanı aç ve bir ekipman kuşan."
	if id != "": var p := EdinCamp.quest_progress(R, main.save, id); if p[1] > 1: t += "  %d / %d" % p
	if quest_pos != Vector3.INF: t += "\n%d m" % int(player.global_position.distance_to(quest_pos))
	if q_text.text != t: q_text.text = t

# ---------------------------------------------------------------- arayüz
func _build_hud() -> void:
	hud = Control.new(); hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); hud.mouse_filter = Control.MOUSE_FILTER_IGNORE; main.get_node("HUD").add_child(hud)
	var box := PanelContainer.new(); box.add_theme_stylebox_override("panel", EdinUi.panel("panel_ince", 0.72, 12)); box.position = Vector2(18, 128); box.custom_minimum_size = Vector2(296, 0); box.mouse_filter = Control.MOUSE_FILTER_IGNORE; hud.add_child(box)
	q_box = box; tracker = VBoxContainer.new(); tracker.add_theme_constant_override("separation", 1); tracker.mouse_filter = Control.MOUSE_FILTER_IGNORE; box.add_child(tracker)
	q_title = EdinUi.label("", 17, EdinUi.ALTIN, true); tracker.add_child(q_title); q_text = EdinUi.label("", 17); q_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; q_text.custom_minimum_size.x = 272; tracker.add_child(q_text)
	mini_map = Control.new(); mini_map.set_script(load("res://scripts/world/minimap.gd")); mini_map.anchor_left = 1.0; mini_map.anchor_right = 1.0; mini_map.offset_left = -186; mini_map.offset_right = -22; mini_map.offset_top = 20; mini_map.offset_bottom = 184; hud.add_child(mini_map); mini_map.setup(main, false); mini_map.visible = main.descent == null
	purse = EdinUi.label("", 18, EdinUi.KREM); purse.anchor_left = 1.0; purse.anchor_right = 1.0; purse.offset_left = -300; purse.offset_right = -22; purse.offset_top = 192; purse.offset_bottom = 218; purse.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; hud.add_child(purse)
	for i in 3:
		var b := _round(["menu", "harita", "canta"][i], EdinUi.ALTIN, "" if main.touch else ["Esc", "M", "I"][i]); b.anchor_left = 1.0; b.anchor_right = 1.0; b.offset_left = -260; b.offset_right = -196; b.offset_top = 14 + i * 68; b.offset_bottom = 78 + i * 68; hud.add_child(b); if i == 1 and main.descent: b.visible = false
		b.tapped.connect([open_menu, open_map, func(): main.field_ctl.open_gear()][i])
	home_btn = _round("kapi", EdinUi.RUH, "" if main.touch else "B"); home_btn.anchor_left = 1.0; home_btn.anchor_right = 1.0; home_btn.offset_left = -328; home_btn.offset_right = -264; home_btn.offset_top = 14; home_btn.offset_bottom = 78; hud.add_child(home_btn); home_btn.tapped.connect(_start_return)
	heal_btn = _round("iksir", Color(0.55, 1.0, 0.6), "" if main.touch else "H"); heal_btn.anchor_left = 1.0; heal_btn.anchor_right = 1.0; heal_btn.anchor_top = 1.0; heal_btn.anchor_bottom = 1.0; heal_btn.offset_left = -118; heal_btn.offset_right = -26; heal_btn.offset_top = -480; heal_btn.offset_bottom = -388; hud.add_child(heal_btn); heal_btn.tapped.connect(heal)
	yedek = Node.new(); yedek.set_script(load("res://scripts/world/yedek_ui.gd")); add_child(yedek); yedek.setup(main, self)
	sira = Node.new(); sira.set_script(load("res://scripts/ag/sira.gd")); add_child(sira); sira.setup(main); hafta_ui = Node.new(); hafta_ui.set_script(load("res://scripts/world/hafta_ui.gd")); add_child(hafta_ui); hafta_ui.setup(main, self)
	birlik_ui = Node.new(); birlik_ui.set_script(load("res://scripts/world/birlik_ui.gd")); add_child(birlik_ui); birlik_ui.setup(main, self)
	cepler = Node.new(); cepler.set_script(load("res://scripts/world/cepler.gd")); add_child(cepler); cepler.setup(main, self)
	place = EdinUi.label("", 44, EdinUi.ALTIN, true); place_sub = EdinUi.label("", 22, EdinUi.KREM)
	for a in [[place, 176, 236], [place_sub, 234, 266]]: var l: Label = a[0]; l.anchor_left = 0.5; l.anchor_right = 0.5; l.offset_left = -480; l.offset_right = 480; l.offset_top = a[1]; l.offset_bottom = a[2]; l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.modulate.a = 0.0; hud.add_child(l)

func _round(ic: String, col: Color, key: String) -> Button:
	var b := Button.new(); b.set_script(load("res://scripts/world/icon_button.gd")); b.setup(ic, col, key); return b

func refresh() -> void:
	var o := int(main.save["carriedOz"])
	if main.descent: o = main.descent.oz_at_risk()
	purse.text = ("Yaralı   " if EdinCamp.wounded(main.save) else "") + "%d şekel" % int(main.save["sekel"]) + ("   Taşınan öz %d" % o if o > 0 else "")
	_quest_refresh(); if main.city: main.city.refresh()

## Ortada tunç çerçeveli pencere; içerik kutusunu döndürür. Ejderha bekler.
func open_window(title: String, sz: Vector2) -> VBoxContainer:
	close_window(); menu = Control.new(); menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); main.get_node("HUD").add_child(menu); player.locked = true
	var dimr := ColorRect.new(); dimr.color = Color(0.04, 0.02, 0.01, 0.55); dimr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); menu.add_child(dimr)
	var p := PanelContainer.new(); p.add_theme_stylebox_override("panel", EdinUi.panel("panel", 1.0, 34)); p.anchor_left = 0.5; p.anchor_top = 0.5; p.anchor_right = 0.5; p.anchor_bottom = 0.5; p.offset_left = -sz.x / 2; p.offset_right = sz.x / 2; p.offset_top = -sz.y / 2; p.offset_bottom = sz.y / 2; menu.add_child(p)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 12); p.add_child(v)
	var top := HBoxContainer.new(); v.add_child(top); var t := EdinUi.label(EdinUi.title_text(title), 30, EdinUi.ALTIN, true); t.size_flags_horizontal = Control.SIZE_EXPAND_FILL; top.add_child(t)
	var x := EdinUi.button("Kapat", Vector2(120, 48), 20); x.pressed.connect(close_window); top.add_child(x); main.sfx("tik")
	return v

func close_window() -> void:
	if menu == null or gate_ui.opening: return
	menu.queue_free(); menu = null; if main.title == null: player.locked = false
	main.sfx("tik")

func open_map() -> void:
	if main.descent != null or main.field_ctl.busy_fighting(): return
	var v := open_window(main.world.V["baslik"], Vector2(690, 700)); var h := HBoxContainer.new(); h.alignment = BoxContainer.ALIGNMENT_CENTER; h.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(h)
	var m := Control.new(); m.set_script(load("res://scripts/world/minimap.gd")); m.custom_minimum_size = Vector2(540, 540); h.add_child(m); m.setup(main, true)

func open_menu() -> void:
	if main.battle != null: return
	var v := open_window("DURAKLAT", Vector2(1060, 530)); var g := GridContainer.new(); g.columns = 2; g.add_theme_constant_override("h_separation", 34); g.add_theme_constant_override("v_separation", 12); v.add_child(g); settings_rows(g)
	if main.descent: _descent_menu(v); return
	var tabs := int(main.save["bag"].get("donus_tableti", 0)); var r := EdinUi.button("Kapıya dön" + ("  (dönüş tableti: %d)" % tabs if tabs > 0 else "  (%d sn büyü)" % int(R["constants"]["returnSpellSeconds"])), Vector2(520, 54), 22); r.pressed.connect(_start_return); r.disabled = main.field_ctl.in_fight(); v.add_child(r)
	var y := EdinUi.button("Kayıt yedeği", Vector2(520, 54), 22); y.pressed.connect(func(): yedek.open()); y.disabled = not yedek.can_open(); v.add_child(y)
	var s := EdinUi.button("Kaydet ve açılışa dön", Vector2(520, 54), 22); s.pressed.connect(main.to_title); s.disabled = main.field_ctl.in_fight(); v.add_child(s)

func _descent_menu(v: VBoxContainer) -> void:
	var a := EdinUi.button("İnişi bırak  (özün yarısı kalır)", Vector2(520, 54), 22); a.pressed.connect(func(): close_window(); main.descent.give_up()); v.add_child(a)
	var s := EdinUi.button("Kaydet ve açılışa dön  (kat baştan başlar)", Vector2(520, 54), 22); s.pressed.connect(main.to_title); v.add_child(s)

func settings_rows(v: Container) -> void:
	var row := func(name: String, vals: Array, names: Array, key: String) -> void:
		var h := HBoxContainer.new(); h.size_flags_horizontal = Control.SIZE_EXPAND_FILL; var l := EdinUi.label(name, 22); l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(l); var b := EdinUi.button("", Vector2(230, 48), 20); h.add_child(b); v.add_child(h)
		var idx := func() -> int:
			for i in vals.size(): if (vals[i] is float and absf(vals[i] - float(EdinSettings.g(key))) < 0.01) or (not vals[i] is float and vals[i] == EdinSettings.g(key)): return i
			return 0
		b.text = names[idx.call()]
		b.pressed.connect(func(): var i: int = (idx.call() + 1) % vals.size(); EdinSettings.put(key, vals[i]); b.text = names[i]; main.sfx("tik"); if key == "kalite": main.atmos.apply_setting())
	row.call("Görüntü kalitesi", ["oto", "dusuk", "orta", "yuksek"], ["Otomatik", "Düşük", "Orta", "Yüksek"], "kalite")
	row.call("Ses", [0.0, 0.3, 0.6, 0.9], ["Kapalı", "Az", "Orta", "Yüksek"], "ses"); row.call("Müzik", [0.0, 0.3, 0.6, 0.9], ["Kapalı", "Az", "Orta", "Yüksek"], "muzik")
	row.call("Kamera hızı", [0.6, 1.0, 1.5], ["Yavaş", "Normal", "Hızlı"], "kamera"); row.call("Titreşim", [true, false], ["Açık", "Kapalı"], "titresim"); row.call("Kamera sarsıntısı", [true, false], ["Açık", "Kapalı"], "sarsinti"); row.call("FPS göster", [false, true], ["Kapalı", "Açık"], "fps")
	if main.field_ctl and main.title == null:
		var h := HBoxContainer.new(); h.size_flags_horizontal = Control.SIZE_EXPAND_FILL; var l := EdinUi.label("Savaş rehberi", 22); l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(l); var b := EdinUi.button("Yeniden göster", Vector2(230, 48), 20); h.add_child(b); v.add_child(h)
		b.pressed.connect(func(): main.field_ctl.rehber.replay(); b.text = "Sıradaki savaşta"; b.disabled = true; main.sfx("tik"))

func _start_return() -> void:
	if main.descent: return
	close_window(); var bag: Dictionary = main.save["bag"]
	if player.locked or main.field_ctl.busy_fighting(): say("Canavar çok yakın. Önce onu yen ya da biraz uzaklaş.", Color(1, 0.7, 0.5)); return
	if returning >= 0.0: returning = -1.0; say("Dönüş büyüsü durduruldu.", EdinUi.KREM); return
	if int(bag.get("donus_tableti", 0)) > 0: bag["donus_tableti"] = int(bag["donus_tableti"]) - 1; _arrive()
	else: returning = float(R["constants"]["returnSpellSeconds"]); action = {}; main.sfx("kapi")

func _step_return(dt: float, fighting: bool) -> void:
	if returning < 0.0: return
	if fighting or player.locked: returning = -1.0; say("Canavar saldırdı, dönüş büyüsü bozuldu.", Color(1, 0.7, 0.5)); return   # yürümek bozmaz (world.js ile aynı)
	var b := int(ceil(returning)); returning -= dt
	if int(ceil(returning)) != b: say("Kapıya dönüş: %d" % maxi(0, b - 1), EdinUi.RUH, 0.6); EdinFx.ring(main, player.global_position, Color(0.4, 0.8, 1.0, 0.8), 3.5, 0.5, 0.9)
	if returning <= 0.0: returning = -1.0; _arrive()

func _arrive() -> void:
	player.global_position = main.spawn_point(); main.cam.snap(); EdinFx.ring(main, player.global_position, Color(0.4, 0.8, 1.0), 0.5, 7.0, 0.8); main.bank_at_gate()

func open_shop() -> void:
	var v := open_window("TEZGÂH", Vector2(760, 580)); var head := HBoxContainer.new(); v.add_child(head); var money := EdinUi.label("%d şekel" % int(main.save["sekel"]), 22, EdinUi.ALTIN); money.size_flags_horizontal = Control.SIZE_EXPAND_FILL; head.add_child(money)
	var cb := EdinUi.button("Cepleri düzenle", Vector2(230, 50), 20); cb.pressed.connect(func(): cepler.open(0, open_shop, true)); head.add_child(cb)
	for id in R["items"]:
		var it: Dictionary = R["items"][id]; var h := HBoxContainer.new(); v.add_child(h); var c := VBoxContainer.new(); c.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(c)
		var nm: String = "Dönüş tableti" if id == "donus_tableti" else it["name"]
		c.add_child(EdinUi.label("%s   (cepte %d, çantada %d)" % [nm, EdinCamp.belt_count(main.save, id), int(main.save["bag"].get(id, 0))], 21)); c.add_child(EdinUi.label(cepler.desc(R, id), 17, EdinUi.SOLUK))
		var b := EdinUi.button("%d şekel" % int(it["price"]), Vector2(170, 52), 20); b.disabled = int(main.save["sekel"]) < int(it["price"]); h.add_child(b)
		b.pressed.connect(func(): var why := EdinCamp.buy(R, main.save, id); main.persist(); main._refresh_hud(); open_shop(); say(why if why != "" else nm + " alındı", Color(1, 0.7, 0.5) if why != "" else Color(0.7, 1, 0.6)); if why == "": main.sfx("al"))

func open_camp() -> void:
	var left := EdinCamp.cooks_left(R, main.save, main.ZONE); var v := open_window("KAMP ATEŞİ", Vector2(780, 520))
	var have := []; for t in main.save["resources"]: if main.save["resources"][t] > 0: have.append("%s %d" % [R["resources"]["types"][t]["name"], int(main.save["resources"][t])])
	v.add_child(EdinUi.label("Torban: " + (", ".join(have) if not have.is_empty() else "boş. Yerde parlayan bitkileri topla."), 19, EdinUi.SOLUK)); v.add_child(EdinUi.label("Bu seferde kalan pişirme: %d" % left, 19, EdinUi.ALTIN))
	for id in R["recipes"]["list"]:
		var r: Dictionary = R["recipes"]["list"][id]; var h := HBoxContainer.new(); v.add_child(h); var c := VBoxContainer.new(); c.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(c)
		var n := []; for k in r["needs"]: n.append("%d %s" % [int(r["needs"][k]), R["resources"]["types"][k]["name"].to_lower()])
		c.add_child(EdinUi.label("%s   (sende %d)" % [r["name"], int(main.save["food"].get(id, 0))], 21)); c.add_child(EdinUi.label("%s  →  %%%d can%s" % [", ".join(n), int(round(r["heal"] * 100)), ", %d savaş boyunca saldırı +%%%d" % [int(r["buff"]["fights"]), int(round(r["buff"]["atk"] * 100))] if r.get("buff") else ""], 17, EdinUi.SOLUK))
		if int(main.save["food"].get(id, 0)) > 0: var y := EdinUi.button("Ye", Vector2(80, 52), 20); h.add_child(y); y.pressed.connect(func(): var q := EdinCamp.eat(R, main.save, id, main.fr.max_hp(main.save)); main.sfx("ye"); main.persist(); main._refresh_hud(); open_camp(); say("%s yenildi" % q["name"] if q["ok"] else q["why"], EdinUi.KREM))
		var b := EdinUi.button("Pişir", Vector2(130, 52), 20); b.disabled = EdinCamp.can_cook(R, main.save, main.ZONE, id) != ""; h.add_child(b)
		b.pressed.connect(func(): if EdinCamp.cook(R, main.save, main.ZONE, id): main.sfx("pisir"); main.persist(); open_camp(); say(r["name"] + " hazır", Color(1, 0.8, 0.5)))

func _unhandled_key_input(e: InputEvent) -> void:
	if not e.pressed or e.echo or main.title != null or main.battle != null: return
	match e.keycode:
		KEY_ESCAPE:
			if menu: close_window()
			else: open_menu()
		KEY_M:
			if menu: close_window()
			else: open_map()
		KEY_H:
			if menu == null: heal()
		KEY_B:
			if menu == null: _start_return()
		KEY_1, KEY_2, KEY_3, KEY_4:
			if menu == null and cepler.btns[0].visible: cepler.use(e.keycode - KEY_1)
			else: return
		KEY_E, KEY_F:
			if menu == null: interact()
		_: return
	get_viewport().set_input_as_handled()
