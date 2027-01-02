# Edin — Kıyı dünyası, toplama/kamp/dükkân/sandık/görev kuralları ve bunların sahnede çalışması.
extends RefCounted

static func rules_test(R: Dictionary, s: Dictionary, check: Callable) -> void:
	EdinCamp.ensure(s); s["food"] = {}; s["resources"] = {}; s["camps"] = {}; s["nodes"] = {}; s["bag"] = {}
	# toplama: verim, yeniden doğma süresi, yığın sınırı
	var t: Dictionary = R["resources"]["types"]["cig_et"]; s["clock"] = 100.0
	check.call(EdinCamp.gather(R, s, "kiyi:0", "cig_et") == int(t.get("yield", 1)), "kaynak verimi kuraldan")
	check.call(EdinCamp.gather(R, s, "kiyi:0", "cig_et") == 0, "aynı düğüm hemen yeniden toplanmaz")
	s["clock"] = 100.0 + float(t["respawnSeconds"]); check.call(EdinCamp.node_ready(s, "kiyi:0"), "düğüm süresi dolunca yeniden doğar")
	s["resources"]["cig_et"] = int(R["inventory"]["resourceStack"]); check.call(EdinCamp.gather(R, s, "kiyi:0", "cig_et") == 0, "dolu yığına toplanmaz")
	# pişirme: malzeme düşer, sefer başına sınır
	var need: int = R["recipes"]["list"]["pismis_et"]["needs"]["cig_et"]; var lim := int(R["camps"]["cooksPerRunPerCamp"]); var before: int = s["resources"]["cig_et"]
	for i in lim: check.call(EdinCamp.cook(R, s, "kiyi", "pismis_et"), "pişirme %d" % i)
	check.call(not EdinCamp.cook(R, s, "kiyi", "pismis_et") and s["resources"]["cig_et"] == before - lim * need and s["food"]["pismis_et"] == lim, "pişirme sınırı ve malzeme")
	# yemek
	var mx := 200.0; s["creature"]["hp"] = 50.0; var r := EdinCamp.eat(R, s, "pismis_et", mx)
	check.call(r["ok"] and s["creature"]["hp"] == 50.0 + EdinCombat.jround(mx * R["recipes"]["list"]["pismis_et"]["heal"]), "yemek canı kuraldaki kadar doldurur")
	s["creature"]["hp"] = mx; check.call(not EdinCamp.eat(R, s, "pismis_et", mx)["ok"], "can doluyken yemek harcanmaz")
	# dükkân
	s["sekel"] = int(R["items"]["panzehir"]["price"]); s["belt"] = [null, null, null]
	check.call(EdinCamp.buy(R, s, "panzehir") == "" and s["sekel"] == 0 and EdinCamp.belt_count(s, "panzehir") == 1, "satın alma şekeli düşer, kemere girer")
	check.call(EdinCamp.buy(R, s, "panzehir") != "" and s["sekel"] == 0, "parasız satın alınmaz")
	pockets(R, check)
	# sandık: anahtar, tek açılış
	var rng := EdinRng.new(7); s["kesif"] = {}; EdinCamp.ensure(s)
	check.call(EdinCamp.open_chest(R, s, "muhurlu", "muhurlu", rng).has("why"), "mühürlü sandık anahtarsız açılmaz")
	var c := EdinCamp.open_chest(R, s, "normal", "normal", rng); check.call(c.has("item") and c["key"] and c["item"]["quality"] == R["field"]["world"]["chests"]["normal"]["quality"], "ilk sandık eşya ve anahtar verir")
	check.call(EdinCamp.open_chest(R, s, "normal", "normal", rng).has("why"), "sandık ikinci kez açılmaz")
	check.call(EdinCamp.open_chest(R, s, "muhurlu", "muhurlu", rng).has("item"), "anahtarla mühürlü sandık açılır")
	# görevler sırayla ve bir kez öder
	s["stats"] = {"wins": 0}; check.call(EdinCamp.advance_quest(R, s) == -1, "bitmemiş görev ödemez")
	s["stats"]["wins"] = 1; var sk: int = s["sekel"]
	check.call(EdinCamp.advance_quest(R, s) == int(R["field"]["world"]["quests"]["ilk_av"]["sekel"]) and s["sekel"] > sk, "ilk av ödülü")
	check.call(EdinCamp.current_quest(s) == "ilk_yatirim" and EdinCamp.advance_quest(R, s) == -1, "sıradaki görev; ödül tekrarlanmaz")

static func map_test(check: Callable, zone := "kiyi") -> void:
	var w := EdinKiyiWorld.new(); w.zone = zone; w.load_data(); var raw := FileAccess.get_file_as_string("res://data/%s_layout.json" % zone)
	check.call(w.bake["layout_sha256"] == raw.sha256_text(), "pişirilmiş arazi güncel: %s (değilse: tools/art/bake_kiyi.py ya da bake_bolge.py)" % zone)
	# kapıdan yürüyerek her yere varılır (1 m adımlı taşma dolgusu)
	var seen := PackedByteArray(); seen.resize(240 * 240); var g := w.poi("kapi_avlusu") if w.poi("kapi_avlusu") != Vector3.ZERO else w.on_ground([120, 210]); g = w.resolve(g, 0.6)
	var q := [Vector2i(int(g.x) + 120, int(g.z) + 120)]; seen[q[0].y * 240 + q[0].x] = 1
	while not q.is_empty():
		var p: Vector2i = q.pop_back()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = p + d
			if n.x < 0 or n.y < 0 or n.x > 239 or n.y > 239 or seen[n.y * 240 + n.x] or w.walk_dist(n.x - 120.0, n.y - 120.0) < 0.5: continue
			seen[n.y * 240 + n.x] = 1; q.append(n)
	var reach := func(a: Array, name: String) -> void:
		var ok := false; var c := w.on_ground(a)
		for dx in range(-2, 3): for dz in range(-2, 3): ok = ok or seen[clampi(int(c.z) + 120 + dz, 0, 239) * 240 + clampi(int(c.x) + 120 + dx, 0, 239)] == 1
		check.call(ok, "yürüyerek varılır: " + name)
	for p in w.props: if p["k"] in ["gecit", "son_kapi", "ruh_kapisi"]: reach.call([p["x"], p["z"] + (3.0 if p["k"] != "ruh_kapisi" else 0.0)], zone + " " + p["k"])   # düğme 1,6 m önde, yarıçapı ~5 m
	for s in w.layout["minor"]: if s["kind"] != "gecit": reach.call(s["pos"], zone + " " + str(s["kind"]) + " " + str(s["pos"]))
	for s in w.layout["pois"]: reach.call(s["pos"], zone + " " + s["id"])
	for p in w.props: if p["k"] in ["sandik", "tablet", "tezgah", "ors", "kamp_atesi"]: reach.call([p["x"], p["z"]], p["k"] + " " + str(p.get("tip", "")))
	w.free()

static func scene_test(tree: SceneTree, R: Dictionary, check: Callable) -> void:
	var sp := "user://world_test_save.json"
	if FileAccess.file_exists(sp): DirAccess.remove_absolute(ProjectSettings.globalize_path(sp))
	var m: Node = load("res://scenes/main.tscn").instantiate(); m.fast = true; m.save_path = sp; tree.root.add_child(m); await tree.process_frame
	var ex = m.explore; check.call(ex != null, "keşif sistemi kurulur")
	var kinds := {}; for it in ex.items: kinds[it["kind"]] = kinds.get(it["kind"], 0) + 1
	check.call(kinds.get("node", 0) == R["resources"]["nodes"]["kiyi"].size() and kinds.get("chest", 0) == 2 and kinds.get("tablet", 0) == int(R["field"]["world"]["quests"]["tabletler"]["count"]) and kinds.has("camp") and kinds.has("shop") and kinds.has("smith") and kinds.has("gate"), "dünya nesneleri tam: %s" % str(kinds))
	for e in m.enemies: e.kill()   # savaş araya girmesin
	var go := func(it) -> void: m.player.global_position = it["pos"]; ex._scan(false)
	for it in ex.items:
		go.call(it)
		if it["kind"] in ["node", "chest", "tablet", "camp", "shop", "smith"]: check.call(ex.near != null, "yanında etkileşim çıkar: %s %s" % [it["kind"], it["id"]])
	var node = ex.items[0]; go.call(node); ex.near = node; ex.interact(); ex._step_action(99.0, false)
	check.call(int(m.save["resources"].get(node["type"], 0)) > 0, "sahnede kaynak toplanır")
	for it in ex.items: if it["kind"] == "chest" and it["id"] == "normal": ex._open_chest(it)
	check.call(m.save["kesif"]["anahtar"] and EdinGear.bag_items(m.save).size() == 1, "sandık sahnede açılır")
	for f in ["open_map", "open_menu", "open_shop", "open_camp"]: ex.call(f); check.call(ex.menu != null and m.player.locked, f + " açılır, ejderha bekler"); ex.close_window(); check.call(not m.player.locked, f + " kapanır")
	for it in ex.items: if it["kind"] == "tablet": ex._read_tablet(it)
	ex.close_window(); m.save["carriedOz"] = 5; m.bank_at_gate(); m.save["stats"]["wins"] = 1; ex._quest_check()
	check.call(int(m.save["kesif"]["gorev"]) == 2, "görev zinciri ilerler (kampa kadar)")
	ex._start_return(); m.player.velocity = Vector3.ZERO
	for i in 3: ex._step_return(float(R["constants"]["returnSpellSeconds"]) / 2.0, false)
	check.call(ex.returning < 0.0 and m.player.global_position.distance_to(m.spawn_point()) < 2.0, "dönüş büyüsü kapıya götürür")
	m.persist(); var d = SaveStore.load_save(sp); check.call(d != null and d["kesif"]["tablet"].size() == kinds["tablet"] and "normal" in d["kesif"]["sandik"], "keşif kaydı diske yazılır")
	# savaşta kemer eşyası: bir adet düşer, can artar
	var e = m.enemies[0]; e.alive = true; e.visible = true; e.state = "idle"; m.player.global_position = e.global_position + Vector3(1.5, 0, 0); m.save["belt"] = [{"itemId": "can_iksiri", "count": 1}, null, null]
	m.field_ctl.engage(e); var pl: Dictionary = m.field_ctl.field.player; pl["hp"] = 1.0
	m.field_ctl.field.use_item("can_iksiri")
	check.call(pl["hp"] > 1.0 and EdinCamp.belt_count(m.save, "can_iksiri") == 0 and m.field_ctl.field.use_item("can_iksiri").is_empty(), "savaşta iksir can verir, kemerden bir kez düşer")
	_pocket_hud(m, R, check)
	_gate_and_camera(m, R, check)
	fight_ends(m, R, check)
	fight_view(m, R, check)
	print("SAVE_OUT=" + ProjectSettings.globalize_path(sp)); m.queue_free(); await tree.process_frame
	print("  ✓ Kıyı dünyası: yürünebilirlik, toplama, kamp, dükkân, sandık, tablet, görev, dönüş")

## Kapıya yürüyerek dönüş, yürürken dönüş büyüsü ve savaş kamerası (telefonda bildirilen hatalar)
static func _gate_and_camera(m, R: Dictionary, check: Callable) -> void:
	var ex = m.explore; var pl = m.player
	for x in m.enemies: if m.field_ctl.engaged(x): m.field_ctl.disengage(x)
	for x in m.enemies: x.kill()
	# kapının ışığına kadar yürünür; yol boyunca düğme görünür kalır, ışıkta öz kendiliğinden yatar
	var disk: Dictionary = m.save.duplicate(true)
	pl.global_position = m.spawn_point(); m.cam._yaw_t = 0.0; m.cam.snap(); check.call(m.cam._d > 8.0, "kapıda doğunca kamera ejderhanın dibine girmez (%.1f m)" % m.cam._d)
	m.save["carriedOz"] = 7; pl.global_position = m.spawn_point(); ex._in_gate = false; var lost := false
	for i in 200:
		var to: Vector3 = m.portal_pos - pl.global_position; to.y = 0.0
		pl.global_position = m.world.resolve(pl.global_position + to.limit_length(0.1), 0.6); ex._scan(false); lost = lost or ex.near == null; ex._gate_walk_in(false)
		if int(m.save["carriedOz"]) == 0: break
	check.call(not lost and int(m.save["carriedOz"]) == 0, "kapının ışığına yürüyünce öz yatar, düğme yolda kaybolmaz")
	# dönüş büyüsü yürürken bozulmaz, savaşta bozulur
	pl.global_position = m.world.poi("kamp"); ex._start_return(); pl.velocity = Vector3(4, 0, 0); ex._step_return(1.0, false); check.call(ex.returning > 0.0, "yürümek dönüş büyüsünü bozmaz")
	ex._step_return(0.1, true); check.call(ex.returning < 0.0, "savaş dönüş büyüsünü bozar"); pl.velocity = Vector3.ZERO
	# savaş kamerası: canavar arkada başlasa da kadraja girer ve orada kalır
	var e = m.enemies[1]; e.alive = true; e.visible = true; var c = m.cam; c.focus_enemy = e
	for ang in [0.0, 1.2, 2.4, 3.1, -1.8]:
		e.global_position = m.world.resolve(m.world.poi("kamp") + Vector3(9, 0, 9)); pl.global_position = m.world.resolve(e.global_position + Vector3(sin(ang), 0, cos(ang)) * 3.0)
		c._manual = 0.0; c._yaw_t = 0.0; c.snap()
		for i in 60: c._process(1.0 / 30.0)
		var p: Vector3 = e.global_position + Vector3(0, 0.8, 0); var v: Vector3 = c.global_transform.affine_inverse() * p
		check.call(v.z < 0.0 and absf(v.x / v.z) < 0.6 and absf(v.y / v.z) < 0.42, "savaş kamerası hedefi 2 sn içinde kadraja alır (açı %.1f)" % ang)
	c.focus_enemy = null; m.save.merge(disk, true); m.persist()

## "Savaşta görünüyorum, kapıya gidemiyorum, ot toplayamıyorum" (telefonda bildirildi): savaş gerçekten bitince ya da
## canavar uzaklaşınca kapı, dönüş ve toplama yeniden açılmalı
static func fight_ends(m, R: Dictionary, check: Callable) -> void:
	var c = m.field_ctl; var ex = m.explore; var pl = m.player; var disk: Dictionary = m.save.duplicate(true); var dt := 0.05
	m.save["flags"]["firstFightDone"] = true; pl.locked = false; ex.returning = -1.0; ex.action = {}; ex.menu = null
	var e = null
	for x in m.enemies: if not x.boss and e == null: e = x
	var reset := func() -> void:
		c.break_off(); c.field.results.clear(); c.held_quick = false; c.sched = {}; c.approach = {}; c.buffered = ""; c.target = null
		for x in m.enemies: x.kill(); x.global_position = x.home
		e.alive = true; e.visible = true; e.state = "idle"; e.calm_until = -99.0; m.save["creature"]["hp"] = m.fr.max_hp(m.save)
		pl.global_position = m.world.resolve(e.home + Vector3(1.8, 0, 0), 0.6)
	# 1) canavar yanıktan ölürken Saldır basılı: savaş kapanır, ödül bir kez verilir
	reset.call(); c.engage(e); var f: Dictionary = c.field.foes[e.key]["e"]; f["hp"] = 1.0; f["statuses"].append({"id": "yanik", "turns": 3, "value": 0.05}); e.next_attack = INF
	c.busy_until = c.now() + 60.0; var wins := int(m.save["stats"].get("wins", 0)); var n := 0
	while e.alive and n < 200:   # vuruş yanıkla aynı kareye denk gelsin: oyuncu her karede saldırmaya hazır, ama canavarı yanık öldürür
		n += 1; c.busy_until = 0.0 if c.field._tick_acc + dt >= float(R["field"]["secondsPerTurn"]) else c.now() + 60.0; c.held_quick = true; c._process(dt)
	for i in 10: c._process(dt)
	check.call(not e.alive and int(m.save["stats"]["wins"]) == wins + 1, "yanık canavarı öldürür, galibiyet bir kez sayılır")
	check.call(not c.in_fight() and c.field.foes.is_empty(), "yanıkla ölen canavardan yalancı savaş kalmaz")
	# 2) ölmekte olan canavara yeniden saldırılmaz
	reset.call(); e.state = "dying"; c.engage(e); check.call(not c.in_fight(), "ölmekte olan canavarla savaş açılmaz")
	# 3) sahnede savaşmayan canavarla açık kalmış savaş kendiliğinden kapanır
	reset.call(); c.engage(e); e.kill(); c._process(dt); check.call(not c.in_fight(), "yalancı savaş bir karede temizlenir")
	# 4) canavar engele takılı, oyuncu 11 m ötede: savaş kısa sürede biter
	reset.call(); c.engage(e); var at: Vector3 = e.global_position; var t := 0.0
	while c.in_fight() and t < 30.0: t += dt; e.global_position = at; pl.global_position = at + Vector3(11, 0, 0); c._process(dt)
	check.call(t <= float(R["field"]["monster"]["giveUpSec"]) + 1.0, "ulaşamayan canavar kovalamayı bırakır (%.1f sn)" % t)
	# 5) hâlâ kovalanırken: canavar uzaktaysa kapı, dönüş ve toplama açık, yakındaysa kapalı
	var node = null
	for it in ex.items: if it["kind"] == "node" and EdinCamp.node_ready(m.save, it["id"]) and EdinCamp.resource_room(R, m.save, it["type"]) > 0 and node == null: node = it
	reset.call(); c.engage(e); pl.global_position = node["pos"]; e.global_position = node["pos"] + Vector3(3, 0, 0); ex._process(0.2)
	check.call(c.threatened() and ex.near == null, "canavar dibindeyken toplanmaz"); ex._start_return(); check.call(ex.returning < 0.0, "canavar dibindeyken dönüş büyüsü başlamaz")
	e.global_position = node["pos"] + Vector3(12, 0, 0); ex._process(0.2); check.call(c.in_fight() and ex.near != null, "canavar uzaktayken toplama düğmesi çıkar")
	var had := int(m.save["resources"].get(node["type"], 0)); ex.near = node; ex.interact(); ex._step_action(99.0, false)
	check.call(int(m.save["resources"].get(node["type"], 0)) > had and not c.in_fight(), "kovalanırken uzaktaki canavara rağmen ot toplanır")
	reset.call(); c.engage(e); pl.global_position = e.global_position + Vector3(12, 0, 0); ex._start_return(); check.call(ex.returning > 0.0, "canavar uzaktayken dönüş büyüsü başlar"); ex.returning = -1.0
	# 6) kapıya varınca savaş kapanır, can dolu kalır
	reset.call(); c.engage(e); c.field.player["hp"] = 5.0; m.bank_at_gate(); c._process(dt)
	check.call(not c.in_fight() and float(m.save["creature"]["hp"]) >= m.fr.max_hp(m.save), "kapıda savaş kapanır ve can dolu kalır")
	reset.call(); c.engage(e); pl.global_position = m.spawn_point(); e.global_position = m.spawn_point() + Vector3(4, 0, 0); c._process(dt); check.call(not c.in_fight(), "kapının çevresi güvenlidir")
	reset.call(); for x in m.enemies: x.kill()
	m.save.merge(disk, true); m.persist()

## Savaş ekranı: görev kartı ve yer haberleri çekilir, hedef ayrı renkte çizgilenir, zincir düğmesi parlar
static func fight_view(m, _R: Dictionary, check: Callable) -> void:
	var c = m.field_ctl; var ex = m.explore; var e = null; var disk: Dictionary = m.save.duplicate(true)
	for x in m.enemies: if not x.boss and e == null: e = x
	c.break_off(); e.alive = true; e.visible = true; e.state = "idle"; e.global_position = e.home; m.player.global_position = m.world.resolve(e.home + Vector3(1.8, 0, 0), 0.6)
	if m.title: m.title.queue_free(); m.title = null
	ex._news.clear(); ex._news_left = 0.0; e.next_attack = INF
	c.engage(e); e.next_attack = INF; c.target = e; c.field.player_attack(e.key, "heavy"); e.model.visible = true; c._update_hud()
	check.call(e.model._line_col == m.world.line_color(true) and m.player.get_node("Model")._line_col == m.world.line_color(), "hedef ve ejderha ayrı renkte çizgilenir")
	check.call(e.bar_on_top and not e.bar_fg.visible, "hedefin canı yalnız ekranın üstünde görünür")
	check.call(c.btn["quick"].glow > 0.4, "zinciri tamamlayacak düğme parlar")
	ex.news("Yer", "deneme", Color.WHITE); check.call(ex._news.size() == 1, "yer haberi savaşta bekler")
	for i in 10: ex._process(0.1)
	check.call(not ex.q_box.visible, "görev kartı savaşta çekilir")
	c.break_off(); for i in 10: ex._process(0.1)
	c._update_hud(); check.call(ex._news.is_empty() and ex.q_box.visible and not e.bar_on_top, "savaş bitince haber gösterilir, görev kartı döner")
	m.save.merge(disk, true); m.persist()

## Cepler: kendiliğinden dolma, oyuncunun seçimi, sayıların korunması
static func pockets(R: Dictionary, check: Callable) -> void:
	var total := func(s: Dictionary, id: String) -> int: return int(s["bag"].get(id, 0)) + EdinCamp.belt_count(s, id)
	var ids := func(s: Dictionary) -> Array: return s["belt"].map(func(p): return p["itemId"] if p else "")
	var s := {"bag": {"can_iksiri": 5, "bandaj": 7, "panzehir": 1}, "belt": [{"itemId": "can_iksiri", "count": 1}, {"itemId": "bandaj", "count": 1}, null]}
	EdinCamp.fill_belt(R, s)
	check.call(ids.call(s) == ["can_iksiri", "bandaj", "panzehir", "can_iksiri"] and s["belt"][1]["count"] == 3, "eski kayıt: dört cebin dördü de dolar (%s)" % [s["belt"]])
	check.call(total.call(s, "can_iksiri") == 6 and total.call(s, "bandaj") == 8 and total.call(s, "panzehir") == 1, "cep dolarken eşya kaybolmaz, çoğalmaz")
	var once := s.duplicate(true); EdinCamp.fill_belt(R, s); check.call(s == once, "yeniden doldurmak bir şey değiştirmez")
	for i in 4: EdinCamp.set_pocket(R, s, i, "can_iksiri")
	check.call(ids.call(s) == ["can_iksiri", "can_iksiri", "can_iksiri", "can_iksiri"] and total.call(s, "can_iksiri") == 6 and s["bag"]["bandaj"] == 8, "dört cebe de iksir konabilir, çıkanlar çantaya döner")
	s["bag"]["can_iksiri"] = 0; s["belt"][2] = null; s["bag"]["panzehir"] = 2; EdinCamp.fill_belt(R, s); check.call(s["belt"][2] == null, "seçilen cep başka eşyayla dolmaz")
	s["bag"]["can_iksiri"] = 1; EdinCamp.fill_belt(R, s); check.call(s["belt"][2] == {"itemId": "can_iksiri", "count": 1}, "seçilen eşya gelince cebi dolar")
	EdinCamp.set_pocket(R, s, 0, "panzehir"); EdinCamp.set_pocket(R, s, 3, "panzehir"); check.call(s["belt"][3] == {"itemId": "panzehir", "count": 2} and s["belt"][0] == null, "az kalan eşya en son seçilen cebe girer")
	check.call(not EdinCamp.set_pocket(R, s, 0, "donus_tableti") and not EdinCamp.set_pocket(R, s, 9, "bandaj"), "dönüş tableti cebe girmez")

## Savaşta dört cep görünür; dokunulan cep kullanılır
static func _pocket_hud(m, R: Dictionary, check: Callable) -> void:
	var ex = m.explore; var c = ex.cepler; var fc = m.field_ctl; var g = null
	for x in m.enemies: if fc.engaged(x): fc.disengage(x)
	for x in m.enemies: if x.guardian: g = x
	m.save["bag"] = {"can_iksiri": 3, "bandaj": 3}; m.save["belt"] = [null, null, null, null]; m.save["cep"] = ["can_iksiri", "bandaj", "can_iksiri", ""]; EdinCamp.fill_belt(R, m.save)
	ex._heal_state(false, false); check.call(not c.btns[0].visible and ex.heal_btn.visible, "savaş dışında cepler gizli, yemek düğmesi açık")
	g.alive = true; g.visible = true; g.state = "idle"; m.player.global_position = g.global_position + Vector3(3, 0, 0); fc.engage(g); var pl: Dictionary = fc.field.player; pl["hp"] = pl["maxHp"]; ex.last_heal = -99.0
	ex._heal_state(true, true); check.call(c.btns.size() == 4 and c.btns.all(func(b): return b.visible) and not ex.heal_btn.visible, "patron savaşında dört cep görünür")
	check.call(c.btns[1].badge == "3" and c.btns[0].badge == "1", "ceplerde kalan adet yazar")
	c.use(0); check.call(m.save["belt"][0] != null, "can doluyken iksir boşa gitmez")
	pl["hp"] = pl["maxHp"] * 0.2; ex._heal_state(true, true); check.call(c.btns[0].glow > 0.0 and c.btns[1].glow == 0.0, "can azalınca iksir cebi parlar")
	c.use(2); check.call(m.save["belt"][2] == null and m.save["belt"][0] != null and pl["hp"] > pl["maxHp"] * 0.5, "dokunulan cep boşalır, öteki iksir durur")
	c.use(0); check.call(m.save["belt"][0] != null, "bekleme süresi dolmadan ikinci iksir içilmez")
	ex.last_heal = -99.0; pl["statuses"].append({"id": "kanama", "turns": 3, "value": 1}); ex._heal_state(true, true); check.call(c.btns[1].glow > 0.0, "kanarken bandaj cebi parlar")
	c.use(1); check.call(m.save["belt"][1]["count"] == 2 and not pl["statuses"].any(func(x): return x["id"] == "kanama"), "bandaj kanamayı keser, bir adet düşer")
	ex._heal_state(true, true); check.call(c.btns[2].badge == "0" and c.btns[2].dim, "biten cep yerinde kalır, 0 yazar"); fc.disengage(g); ex.last_heal = -99.0
	m.player.global_position = m.spawn_point(); c.open(0, Callable(), true); c._put(1, "panzehir", Callable()); check.call(ex.menu != null and m.save["cep"][1] == "panzehir", "pencerede cep seçilir"); ex.close_window()
	m.save["bag"]["panzehir"] = 2; m.bank_at_gate(); check.call(m.save["belt"][1] == {"itemId": "panzehir", "count": 2}, "kapıya gelince seçilen cepler çantadan dolar")
