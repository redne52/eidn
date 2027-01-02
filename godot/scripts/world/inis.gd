# Edin — Yedi Kat'ın sahnesi: dalgalar, kat kuralları, kapı ve seçim kartları. Kurallar ve sayılar saf EdinDescent'tedir;
# burası yalnız "kat" haritasını (tools/art/bake_kat.py) yönetir. Katlar arasında sahne yeniden yüklenmez, ejderha taşınır.
# main.gd iniş sürerken (save.inis.run) bu düğümü kurar; iniş bitince main.end_descent bölgeye döner.
extends Node

const MOR := Color(0.72, 0.62, 1.0)
var main
var R: Dictionary
var run: Dictionary
var plan := {}
var rule := {}             # inis.kurallar kaydı
var arena := {}
var mine: Array = []       # bu katın sahnedeki canavarları
var wave := 0              # doğmuş dalga sayısı
var wait := 0.0            # sonraki dalgaya (ya da kat başına) kalan süre
var left := 0.0            # "dayan" katında kalan süre
var refill := []           # "dayan": ölen canavarların yerine doğacakların kalan süreleri
var open := false          # kat temizlendi, kapı açık
var ended := false         # yenilgi özeti ekranda
var ended_at := 0
var moving := false        # katlar arası karartma
var portal := Vector3.INF
var gate_nodes := []
var _in_portal := false
var _n := 0
var birlik = null          # Kan Kardeşi: arkadaş yanındayken dolu (birlik.gd)
var _cards := []           # açık kart penceresinin düğmeleri

func prepare(m) -> void:
	main = m; R = Rules.data; run = EdinDescent.run_of(m.save); _load_floor()
	main.player.position = _at(arena["kapi"] if run["hal"] == "kapi" else arena["giris"]) + (Vector3(0, 0, 3.0) if run["hal"] == "kapi" else Vector3.ZERO)

func setup() -> void:
	if run.get("ortak", false) and EdinAg.it != null and EdinAg.it.bagli(): birlik = Node.new(); birlik.set_script(load("res://scripts/world/birlik.gd")); add_child(birlik); birlik.setup(self)
	if birlik == null and run.has("es"): run["hafta_bitti"] = true   # arkadaş gelmeden iki kişilik skor olmaz
	if run["hal"] == "kapi": _open_gate(); wait = 1.6
	else: _begin()

func _at(a: Array) -> Vector3: return main.world.on_ground(a)

## Katın planı, arenası ve ışığı
func _load_floor() -> void:
	plan = EdinDescent.plan(R, main.save, int(run["kat"])); rule = R["inis"]["kurallar"][plan["kural"]]; arena = main.world.layout["arenas"][int(plan["arena"])]
	var v: Dictionary = main.world.V.duplicate(); var P: Array = v["katlar"]; v.merge(P[(int(run["kat"]) - 1) % P.size()], true)
	if plan["kural"] == "karanlik": v["ortam"] = [v["ortam"][0], v["ortam"][1] * 0.4]; v["gunes"] = [v["gunes"][0], v["gunes"][1], v["gunes"][2], v["gunes"][3] * 0.22]; v["sis"] = [v["sis"][0].map(func(x): return x * 0.35), v["sis"][1] * 1.5]
	elif plan["kural"] == "kan_ayi": v["gunes"] = [v["gunes"][0], v["gunes"][1], [1.0, 0.34, 0.26], v["gunes"][3] * 1.15]
	main.world.apply_view(v)
	if main.atmos.sun: main.atmos.apply_view(v)

func _begin() -> void:
	open = false; wave = 0; wait = 1.4; left = float(plan["sure"]); refill = []; _yil.wait = 4.0
	var f: EdinField = main.field_ctl.field; f.hold = true; f.inis_rule = plan["kural"]
	if birlik: birlik.new_floor()
	main.explore.show_place(title_short(), rule["ad"] + ": " + rule["text"] if rule["ad"] != "" else {"dayan": "%d saniye dayan" % int(plan["sure"]), "elit": "Güçlü bir düşman seni bekliyor", "patron": "Kapının bekçisi"}.get(plan["tur"], "Bütün düşmanları yen"), true)
	main.explore._quest_refresh()

# ---------------------------------------------------------------- arayüzün sorduğu
func title_short() -> String: return "%d. KAT" % int(run["kat"])
func weekly() -> String: return "\nHaftanın İnişi  " + EdinHafta.time_text(run["sn"]) if run.has("hafta") and not run.get("hafta_bitti", false) else ""
func title() -> String: return "%d. Kat · %s" % [int(run["kat"]), EdinDescent.gate_name(R, int(run["kat"]))]
func status() -> String:
	if ended: return ""
	if open: return "Kapı açık. İçine yürü."
	var t := "%d saniye dayan" % ceili(left) if plan["tur"] == "dayan" and left > 0.0 else ("Son düşmanları bitir" if plan["tur"] == "dayan" else "Dalga %d / %d" % [maxi(1, wave), plan["dalgalar"].size()])
	return t + ("\n" + rule["ad"] if rule["ad"] != "" else "") + weekly()
func goal() -> Vector3: return portal if open else Vector3.INF
func oz_at_risk() -> int: return int(main.save["carriedOz"]) if ended or not EdinDescent.active(main.save) else int(run["oz"] + run["kat_oz"])
func gate_label() -> String: return "Kapıdan geç"
func last_wave() -> bool: return plan["tur"] != "dayan" and wave >= plan["dalgalar"].size() and living().is_empty()
func living() -> Array: return mine.filter(func(e): return is_instance_valid(e) and e.alive and e.state != "dying")

# ---------------------------------------------------------------- kat döngüsü
func _process(dt: float) -> void:
	if main.save.is_empty() or moving or main.title != null: return
	if ended:   # özet penceresi hangi yoldan kapanırsa kapansın kapıya dönülür
		if main.explore.menu == null and ended_at > 0 and Time.get_ticks_msec() - ended_at > 300: ended_at = 0; moving = true; main.end_descent(int(run["kat"]))
		return
	for e in mine.duplicate(): if not e.alive: mine.erase(e); main.enemies.erase(e); e.queue_free()
	if open: _step_gate(dt); return
	if (main.player.locked and birlik == null) or main.field_ctl.dying: return
	if birlik and not birlik.together(): return   # arkadaş henüz inmedi
	if run.has("sn"): run["sn"] += dt
	_step_bolt(dt); if birlik and birlik.konuk: return   # dalgaları odayı kuran yönetir
	wait -= dt
	if plan["tur"] == "dayan": _step_endure(dt); return
	if living().is_empty() and wait <= 0.0:
		if wave >= plan["dalgalar"].size(): _clear(); return
		var w: Array = plan["dalgalar"][wave]; wave += 1; _spawn_group(w); wait = 0.0
	elif not living().is_empty(): wait = float(R["inis"]["dalga"]["ara"])

func _step_endure(dt: float) -> void:
	if wait > 0.0: return
	if wave == 0: wave = 1; _spawn_group(plan["dalgalar"][0]); return
	left -= dt
	var missing: int = plan["dalgalar"][0].size() - living().size() - refill.size()
	for i in missing: refill.append(float(R["inis"]["dayan"]["yenile"]))
	if left > 0.0:
		for i in range(refill.size() - 1, -1, -1):
			refill[i] -= dt
			if refill[i] <= 0.0: refill.remove_at(i); var kinds: Array = plan["dalgalar"][1]; _spawn_group([EdinDescent.monster(R, main.save, int(run["kat"]), kinds[main.rng.int_range(0, kinds.size() - 1)], rule)])
	elif living().is_empty(): _clear()

## Canavarlar ejderhanın karşısında, yerdeki ışıktan çıkar
func _spawn_group(l: Array) -> void:
	var c := _at(arena["pos"]); var r := float(arena["r"]); var p: Vector3 = main.player.global_position; var away := Vector3(c.x - p.x, 0, c.z - p.z)
	var base: float = atan2(away.x, away.z) if away.length() > 1.5 else main.rng.range_f(0.0, TAU); var born := []
	for i in l.size():
		var a: float = base + (i - (l.size() - 1) * 0.5) * 0.55 + main.rng.range_f(-0.12, 0.12); var boss: bool = l[i]["sinif"] != ""; var d: float = (9.5 if boss else 8.0) + main.rng.range_f(0.0, 1.5)
		var at: Vector3 = p + Vector3(sin(a), 0, cos(a)) * d; var off: Vector3 = Vector3(at.x - c.x, 0, at.z - c.z)
		if off.length() > r - 5.0: at = c + off.normalized() * (r - 5.0)
		at = main.world.resolve(at, 1.4 if boss else 0.9); born.append(["i%d" % _n, l[i], at]); _spawn(l[i], at)
	if birlik: birlik.born(born)

## Kurucunun doğurduğu canavar: aynı tür, benim ejderhamın seviyesinde
func spawn_net(key: String, m: Dictionary, at: Vector3) -> void:
	if main.enemy_by_key(key) != null or open: return
	_n = int(key.substr(1)); m = m.duplicate(true); m["level"] = int(main.save["creature"]["level"]); _spawn(m, at); mine[-1].kukla = true

func _spawn(m: Dictionary, at: Vector3) -> void:
	var e := Node3D.new(); e.set_script(load("res://scripts/world/enemy.gd")); e.zone_id = main.ZONE; e.world = main.world; e.loc_scale = main.loc_scale; e.position = at
	e.setup_deep(main.cb, m); e.key = "i%d" % _n; _n += 1; main.add_child(e); main.enemies.append(e); mine.append(e); e.refresh_label(int(main.save["creature"]["level"]))
	if main.fast: return
	e.state = "dogus"; var full: Vector3 = e.scale; e.scale = full * 0.05; EdinFx.ring(main, at, Color(MOR, 0.9), 0.6, 5.0 + e.body * 2.0, 0.7); EdinFx.burst(main, at + Vector3(0, 0.2, 0), "parlama", 18, 0.8, [Color.WHITE, MOR, Color(MOR, 0)], 0.3, 1.5, 5.0, 1.5); main.sfx("kapi", 1.5)
	var tw: Tween = e.create_tween(); tw.tween_property(e, "scale", full, 0.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK); tw.tween_callback(func(): if e.state == "dogus": e.state = "idle")

func _clear() -> void:
	if birlik: birlik.stand(); if not birlik.konuk: birlik.cleared()
	open = true; _drop_bolt(); var ctl = main.field_ctl; var f: EdinField = ctl.field; f.hold = false
	if f.player != null: main.save["creature"]["hp"] = maxf(1.0, EdinCombat.jround(f.player["hp"])); f.player = null
	f.foes.clear(); ctl.target = null
	var res := EdinDescent.clear_floor(R, main.save, main.rng, main.fr.max_hp(main.save), plan["kural"]); if res.is_empty(): return
	if EdinGear.add_item(R, main.save, res["item"]): ctl.spawn_loot(_at(arena["pos"]), res["item"], true)
	var best := EdinHafta.mark(main.save, run); main.scribe("kat"); _open_gate(); main.persist(); main._refresh_hud(); main.sfx("gorev"); main.buzz(40)
	var sub := "%d öz güvende · +%d şekel" % [int(run["oz"]), int(res["sekel"])]
	if res["rekor"]: sub += " · Yeni rekor"
	main.explore.news("Kat temizlendi", sub, EdinUi.ALTIN)
	if best: main.explore.news("Haftanın en iyisi: %d. kat" % int(run["kat"]), "Süren %s" % EdinHafta.time_text(run["sn"]), EdinUi.ALTIN); main.explore.sira.push()
	if int(res["yuva"]) > 0: main.explore.news("Yeni levha yuvası", "Ruh Kapısı'nda bir Me Levhası daha takabilirsin", Color(0.7, 0.95, 1.0))
	if res.has("basamak"): main.explore.news("%d. kattan başlayabilirsin" % int(res["basamak"]), "Sonraki inişinde Ruh Kapısı'nda seç", EdinUi.ALTIN)

# ---------------------------------------------------------------- kapı
func _open_gate() -> void:
	open = true; portal = _at(arena["kapi"]) + Vector3(0, 0, -1.0); var w: EdinKiyiWorld = main.world; var g := _at([arena["pos"][0], arena["pos"][1] - arena["r"] - 0.4])
	var q := MeshInstance3D.new(); var qm := QuadMesh.new(); qm.size = Vector2(3.7, 3.9); q.mesh = qm; q.material_override = EdinMaterials.by_name("portal"); w.add_child(q); q.position = g + Vector3(0, 2.0, 0.55)
	var l := OmniLight3D.new(); l.light_color = Color(0.45, 0.7, 1.0); l.omni_range = 11.0; l.light_energy = 2.6; w.add_child(l); l.position = g + Vector3(0, 2.6, 2.4)
	var m := w._motes(g + Vector3(0, 2.0, 1.4), Vector3(1.8, 1.8, 0.8), Color(0.5, 0.85, 1.0), 22); w.add_child(m); m.emitting = true; gate_nodes = [q, l, m]
	main.explore.items.append({"kind": "inis", "id": "kapi", "pos": portal, "r": 3.2}); main.explore._quest_refresh()
	if main.fast: return
	main.sfx("kapi"); EdinFx.ring(main, portal, Color(0.5, 0.8, 1.0, 0.9), 0.6, 9.0, 0.9)

func _step_gate(dt: float) -> void:
	if wait > 0.0 and int(run["kalan"]) > 1 and run["bedelsiz"]:   # derinden başlangıç: kartlar kendiliğinden açılır
		wait -= dt
		if wait <= 0.0: open_cards()
		return
	var d := Vector2(main.player.global_position.x - portal.x, main.player.global_position.z - portal.z).length()
	if d > 3.4: _in_portal = false
	elif d < 1.7 and not _in_portal and not main.player.locked: _in_portal = true; open_cards()

func open_cards() -> void:
	if not open or run["hal"] != "kapi" or moving: return
	_cards = []; _in_portal = true; var ex = main.explore; var nx := int(run["kat"]) + 1; var free: bool = run["bedelsiz"]; var tail := " · patron" if EdinDescent.is_boss(R, nx) else ""
	var v: VBoxContainer = ex.open_window("%d kut seç" % int(run["kalan"]) if free else "%d. Kat: %s%s" % [nx, EdinDescent.gate_name(R, nx), tail], Vector2(1060, 600))
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 16); h.alignment = BoxContainer.ALIGNMENT_CENTER; h.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(h)
	for i in run["secim"].size(): _card(h, i, run["secim"][i])
	if not run["kut"].is_empty(): v.add_child(_line("Kutların:  " + ", ".join(run["kut"].keys().map(func(k): return R["inis"]["kutlar"][k]["name"] + (" ×%d" % int(run["kut"][k]) if int(run["kut"][k]) > 1 else ""))), 18, EdinUi.SOLUK))
	var f := HBoxContainer.new(); f.alignment = BoxContainer.ALIGNMENT_CENTER; f.add_theme_constant_override("separation", 14); v.add_child(f)
	var b := EdinUi.button("Vazgeç, yukarı çık" if free else "Yukarı çık   +%d öz" % int(run["oz"]), Vector2(380, 58), 22); b.pressed.connect(leave); f.add_child(b); mark_votes()

func _line(t: String, size: int, col: Color) -> Label:
	var l := EdinUi.label(t, size, col); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; return l

func _card(h: Container, i: int, c: Dictionary) -> void:
	var K: Dictionary = R["inis"]["kutlar"][c["kut"]]; var col := Color(K["color"])
	var p := PanelContainer.new(); p.add_theme_stylebox_override("panel", EdinUi.panel("panel_ince", 0.95, 18)); p.custom_minimum_size = Vector2(316, 350); h.add_child(p)
	var b := VBoxContainer.new(); b.add_theme_constant_override("separation", 10); p.add_child(b)
	b.add_child(main.explore.gate_ui._gem(col, 62, true)); b.add_child(_line(EdinUi.title_text(K["name"]), 25, col.lightened(0.3))); b.add_child(_line(EdinDescent.kut_text(R, c["kut"]), 21, EdinUi.KREM))
	var sp := Control.new(); sp.size_flags_vertical = Control.SIZE_EXPAND_FILL; b.add_child(sp)
	if c["bedel"] != "": b.add_child(_line("Bırak", 17, Color(1.0, 0.5, 0.42))); b.add_child(_line(EdinDescent.cost_text(R, c), 19, Color(1.0, 0.74, 0.66)))
	var x := EdinUi.button("Al" if c["bedel"] == "" else "Al ve in", Vector2(260, 58), 23); x.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; x.pressed.connect(pick.bind(i)); b.add_child(x); _cards.append(x)

## Birlikte inişte kart iki kişinin oyuyla seçilir: oylar düğmelerde görünür
func mark_votes() -> void:
	if main.explore.menu == null: return
	for i in _cards.size():
		if not is_instance_valid(_cards[i]): _cards = []; return
		var who := []; if birlik: who = ([birlik.friend()] if birlik.es_oy == i else []) + (["Sen"] if birlik.oy == i else [])
		_cards[i].text = "Seçen: " + " ve ".join(who) if not who.is_empty() else ("Al" if run["secim"].size() > i and run["secim"][i]["bedel"] == "" else "Al ve in"); _cards[i].modulate = Color(1.25, 1.15, 0.8) if birlik and birlik.oy == i else Color.WHITE

func pick(i: int) -> void:
	if birlik: birlik.vote(i); return
	commit(i)

func commit(i: int) -> void:
	if moving or not EdinDescent.choose(R, main.save, i, func() -> float: return main.fr.max_hp(main.save)): return
	main.sfx("cekirdek"); main.persist(); main.explore.close_window()
	if run["hal"] == "kapi": open_cards(); return
	_next()

func leave() -> void:
	var k := int(run["kat"]); if EdinDescent.leave(main.save).is_empty(): return
	if birlik: birlik.bye()
	main.explore.close_window(); moving = true; main.end_descent(k)

## Duraklat menüsünden: kapıdaysa öz tam, kat ortasındaysa yarısı kalır
func give_up() -> void:
	if moving or ended: return
	if run["hal"] == "kapi": leave(); return
	if birlik: birlik.bye()
	var k := int(run["kat"]); moving = true; EdinDescent.fail(R, main.save); main.field_ctl.field.hold = false; main.field_ctl.break_off(); main.end_descent(k)

# ---------------------------------------------------------------- katlar arası
func _next() -> void:
	moving = true; main.player.locked = true
	if main.fast: _land(); return
	main.sfx("kapi", 0.8); var v: ColorRect = main._veil(0.0); var tw := v.create_tween(); tw.tween_property(v, "color:a", 1.0, 0.45); tw.tween_callback(_land); tw.tween_interval(0.35); tw.tween_property(v, "color:a", 0.0, 0.6); tw.tween_callback(v.queue_free)

func _land() -> void:
	for e in mine: main.enemies.erase(e); e.queue_free()
	for n in gate_nodes: n.queue_free()
	for L in main.field_ctl.loots: if L["own"]: L["node"].queue_free()
	main.field_ctl.loots = main.field_ctl.loots.filter(func(L): return not L["own"])
	mine = []; gate_nodes = []; portal = Vector3.INF; _in_portal = false; main.explore.items = main.explore.items.filter(func(x): return x["kind"] != "inis"); main.explore.near = null
	_load_floor(); main.player.global_position = _at(arena["giris"]); main.player.rotation.y = PI; main.player.velocity = Vector3.ZERO; main.cam.look_from_behind(); main.cam.snap()
	main.player.locked = false; moving = false; _begin(); main.persist(); main._refresh_hud()

# ---------------------------------------------------------------- Yıldırım kuralı
var _yil := EdinYildirim.new()
func _step_bolt(dt: float) -> void: if rule.has("hasar"): _yil.main = main; _yil.rule = rule; _yil.step(dt)
func _drop_bolt() -> void: _yil.drop()

# ---------------------------------------------------------------- yenilgi özeti (field_controller._die_deep)
func over(res: Dictionary) -> void:
	ended = true; _drop_bolt(); main.field_ctl.field.hold = false
	if main.fast: return
	var v: VBoxContainer = main.explore.open_window("%d. Katta düştün" % int(res["kat"]), Vector2(600, 400))
	v.get_child(0).get_child(1).visible = false; v.add_child(_line("%d öz seninle döndü, %d öz aşağıda kaldı." % [int(res["oz"]), int(res["lost"])], 23, EdinUi.RUH))
	v.add_child(_line("Rekorun: %d. kat. Takımın ve bıraktığın her şey yerinde." % EdinDescent.record(main.save), 20, EdinUi.SOLUK))
	if birlik: v.add_child(_line("Taçlar: sen %d, %s %d. Kapıda yeniden birlikte inebilirsiniz." % [birlik.skor[0], birlik.friend(), birlik.skor[1]], 20, EdinUi.ALTIN))
	var sp := Control.new(); sp.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(sp)
	var b := EdinUi.button("Ruh Kapısı'na dön", Vector2(340, 62), 24); b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; b.pressed.connect(main.explore.close_window); v.add_child(b); ended_at = Time.get_ticks_msec()
