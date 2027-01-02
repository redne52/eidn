# Edin — Godot başsız testleri:  godot --headless --path godot -s res://tests/run_tests.gd [-- kural|sahne|bolge|inis|cag]
# Bölüm verilmezse hepsi çalışır; tools/test.sh beş bölümü aynı anda çalıştırır.
extends SceneTree

var fails := 0
var passes := 0

func check(cond: bool, msg: String) -> void:
	if cond: passes += 1
	else: fails += 1; printerr("  ✗ ", msg)

func _initialize() -> void:
	_run()

func _run() -> void:
	var a := OS.get_cmdline_user_args(); var part: String = a[0] if a.size() > 0 else ""
	var R = load("res://scripts/core/rules.gd").new()
	if part in ["", "kural"]: _run_rules(R)
	if part in ["", "sahne"]: await _run_scenes(R)
	if part in ["", "bolge"]: await load("res://tests/test_zones.gd").scene_test(self, R.data, check); await load("res://tests/test_huy.gd").scene_test(self, R.data, check); await load("res://tests/test_rehber.gd").scene_test(self, R.data, check); await load("res://tests/test_yedek.gd").scene_test(self, R.data, check)
	if part in ["", "inis"]: await load("res://tests/test_descent.gd").scene_test(self, R.data, check); await load("res://tests/test_feud.gd").scene_test(self, R.data, check); await load("res://tests/test_birlik.gd").scene_test(self, R.data, check); await load("res://tests/test_hafta.gd").scene_test(self, R.data, check)
	if part in ["", "cag"]: await load("res://tests/test_age.gd").scene_test(self, R.data, check)
	print("%d kontrol geçti, %d başarısız." % [passes, fails])
	quit(1 if fails > 0 else 0)

func _run_rules(R) -> void:
	# 1) JS combat.js ile stat paritesi
	var fx = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixture_stats.json"))
	for e in fx:
		var s: Dictionary = R.creature_stats(e.id, int(e.level), e.grade)
		var tag = "%s %s sv%d" % [e.id, e.grade, e.level]
		for k in R.STAT_KEYS: check(is_equal_approx(s[k], float(e.stats[k])), tag + " " + k)
		check(int(s.maxHp) == int(e.maxHp), tag + " maxHp")
		check(abs(R.crit_chance(s.krit) - e.crit) < 1e-9, tag + " krit")
		check(abs(R.block_chance(s.blok) - e.block) < 1e-9, tag + " blok")
		check(abs(R.dodge_chance(s.cev, s.cev) - e.dodgeVsSelf) < 1e-9, tag + " kaçınma")
		check(abs(R.base_damage(s.atk, 10) - e.dmgVs10) < 1e-9, tag + " hasar")
		var ch = R.unlocked_chains(e.id, int(e.level), e.grade).map(func(c): return c.id)
		check(ch == e.chains, tag + " zincirler")
	print("  ✓ combat.js stat paritesi (%d kayıt)" % fx.size())
	# 1b) combat.js tam savaş paritesi
	var nb = load("res://tests/test_combat.gd").run(R.data, check)
	print("  ✓ combat.js olay paritesi: %d savaş" % nb)
	# 1c) world.js savaş sonucu → kayıt paritesi
	var nr = load("res://tests/test_results.gd").run(R.data, check)
	print("  ✓ savaş sonucu → kayıt paritesi: %d savaş" % nr)
	# 1d) saha savaşı (gerçek zamanlı) — v2 ile eşitlik ve denge sınırları
	load("res://tests/test_cores.gd").run(R.data, check)
	load("res://tests/test_field.gd").run(R.data, check)
	# 1e) ekipman ve ganimet (Adım 4)
	load("res://tests/test_gear.gd").run(R.data, check)
	# 1f) Yedi Kat ve Me Levhaları
	load("res://tests/test_descent.gd").run(R.data, check)
	# 1g) Kan Davası ve Kâtibin Listesi
	load("res://tests/test_feud.gd").run(R.data, check)
	# 1h) Tufan, Çağlar ve Kapı Şehri
	load("res://tests/test_age.gd").run(R.data, check)
	# 1i) Kan Kardeşi: iki kişilik iniş
	load("res://tests/test_birlik.gd").run(R.data, check)
	# 1j) Haftanın İnişi
	load("res://tests/test_hafta.gd").run(R.data, check)
	# 2) oynanabilir ejderhalar
	check(R.playable_ids() == R.data.start.creatureChoice, "oynanabilir id = start.creatureChoice")
	# 3) kayıt gidiş-dönüş
	var p := "user://test_save.json"
	check(SaveStore.save({"version": 3, "sekel": 80}, p), "kayıt yazılır")
	check(SaveStore.load_save(p).sekel == 80, "kayıt okunur")
	SaveStore.save({"version": 1}, p)
	var eski = SaveStore.load_save(p); check(eski != null and int(eski["version"]) == 3 and eski.has("roster"), "eski sürüm kayıt v3'e yükseltilir")
	# 4) Ateş Ejderhası GLB yüklenir, iskelet içerir
	var glb = load("res://assets/models/ejder_ates/ejder_ates.glb")
	check(glb is PackedScene, "ejder_ates.glb PackedScene")
	if glb:
		var n: Node = glb.instantiate()
		check(n.find_children("*", "MeshInstance3D", true, false).size() > 0, "GLB mesh var")
		check(n.find_children("*", "Skeleton3D", true, false).size() > 0, "GLB iskelet var")
		n.free()
	# 4a) titreşim izni APK'da olmalı: izinsiz titreşim Android'de oyunu kapatır
	var cfg := ConfigFile.new(); cfg.load("res://export_presets.cfg")
	check(cfg.get_value("preset.0", "platform") == "Android" and cfg.get_value("preset.0.options", "permissions/vibrate", false) == true, "APK titreşim izni")
	# 4b) Kıyı kuralları ve haritası
	var W = load("res://tests/test_world.gd")
	W.rules_test(R.data, JSON.parse_string(FileAccess.get_file_as_string("res://data/new_game.json"))["ejder_ates"], check)
	for z in ["kiyi", "bozkir", "derin"]: W.map_test(check, z)
	print("  ✓ Kıyı kuralları ve üç bölgenin haritası")
	load("res://tests/test_zones.gd").rules_test(R.data, check)
	load("res://tests/test_huy.gd").rules_test(R.data, check)
	load("res://tests/test_yedek.gd").rules_test(R.data, check)
	print("  ✓ bekçiler, saldırı kalıpları, bölge görevleri")

func _run_scenes(R) -> void:
	# 5) ana sahne açılır ve gerekli düğümler var
	var main = load("res://scenes/main.tscn")
	check(main is PackedScene, "main.tscn yüklenir")
	if main:
		var m: Node = main.instantiate()
		for path in ["Player", "Player/Model", "Camera", "Ground", "HUD/Info"]:
			check(m.has_node(path), "sahnede " + path)
		m.free()
	# 6) oynanabilir dilim: sahnede düşmana yaklaş, savaş, ruh yut, kaydet
	await _scene_playtest()
	# 6b) saha savaşı sahnede: saldır basılı → canavar ölür, ödül kayda; ölüm → kapı
	await _field_scene_test()
	# 6c) ekipman sahnede: yerdeki ganimet toplanır, ekipman ekranı açılır, kuşanma bonusu ve kanat zırhı görünür
	await _gear_scene_test()
	# 7) ejderha kemik animatörü: harita eşleşir, yürüyüşte bacak, eylemde çene oynar, sonra bind pozuna döner
	await _rig_test()
	# 8) savaş arayüzü: düğmeler ekranın içinde (1280×720 tasarım alanı)
	_battle_ui_test()
	# 9) keşif, toplama, kamp, dükkân, görev sahnede
	await load("res://tests/test_world.gd").scene_test(self, R.data, check)
	await _monster_rig_test()

func _scene_playtest() -> void:
	var sp := "user://scene_test_save.json"
	if FileAccess.file_exists(sp): DirAccess.remove_absolute(ProjectSettings.globalize_path(sp))
	var m: Node = load("res://scenes/main.tscn").instantiate()
	m.fast = true; m.save_path = sp; m.field_enabled = false   # v2 düellosu (bekçiler için korunan yol)
	root.add_child(m)
	await process_frame
	var want := 0
	for mk in m.world.layout["minor"]: if mk["kind"] == "canavar": want += int(mk.get("count", 1))
	check(want > 0 and m.enemies.size() == want, "canavarlar harita verisinden doğar (%d)" % want)
	var wins := 0; var fights := 0
	for round in 12:
		var e = null
		for x in m.enemies: if x.alive: e = x
		if e == null: break
		m.player.global_position = e.global_position + Vector3(1.5, 0, 0)
		check(m.nearest_enemy() == e, "yakın canavar bulunur")
		var oz0: float = m.save.carriedOz; var w0: int = m.save.stats.get("wins", 0)
		m.start_fight(e)
		check(m.battle != null and m.ui.visible, "savaş başlar, arayüz açılır")
		var guard := 0
		while m.battle != null and guard < 300:
			await m._on_choice("", "")
			guard += 1
		fights += 1
		check(m.battle == null, "savaş biter")
		if m.save.stats.get("wins", 0) > w0:
			wins += 1
			check(not e.alive, "yenilen canavar haritadan kalkar")
			check(m.save.carriedOz > oz0, "ruh özü taşınana eklenir")
	check(fights > 0 and wins > 0, "en az bir zafer (%d/%d)" % [wins, fights])
	var disk = SaveStore.load_save(sp)
	check(disk != null and int(disk.stats.fights) == fights, "kayıt diske yazıldı, savaş sayısı doğru")
	check(disk != null and int(disk.stats.wins) == wins, "kayıtta galibiyet sayısı doğru")
	m.player.global_position = m.gate_pos
	var lv0: int = m.save.creature.level; var banked0: float = m.save.creature.oz + m.save.carriedOz
	m.bank_at_gate()
	check(m.save.carriedOz == 0, "kapıda taşınan öz yatırılır")
	check(m.save.creature.level >= lv0 and (m.save.creature.level > lv0 or m.save.creature.oz == banked0), "öz seviyeye/bankaya geçer")
	print("  ✓ sahne oynanışı: %d savaş, %d zafer, sv %d" % [fights, wins, m.save.creature.level])
	print("SAVE_OUT=" + ProjectSettings.globalize_path(sp))
	m.queue_free()
	await process_frame

func _rig_test() -> void:
	var dm := Node3D.new(); dm.set_script(load("res://scripts/world/dragon_model.gd"))
	dm.creature_id = "ejder_ates"
	root.add_child(dm)
	check(dm.rig != null, "ejder_ates kemik animatörü kuruldu (harita 78 kemikle eşleşti)")
	check(is_equal_approx(dm.model.rotation.y, float(JSON.parse_string(FileAccess.get_file_as_string("res://data/models.json"))["ejder_ates"]["rotY"])), "model +Z yönüne çevrildi (rotY)")
	if dm.rig == null: dm.queue_free(); return
	var sk: Skeleton3D = dm.rig.sk
	var hip: int = sk.find_bone("bone_45"); var jaw: int = sk.find_bone("tripo__Head_5")
	var hip_rest := sk.get_bone_rest(hip).basis.get_rotation_quaternion()
	dm.walk(1.0)
	var moved := 0.0
	for i in 40:
		await process_frame
		moved = maxf(moved, sk.get_bone_pose_rotation(hip).angle_to(hip_rest))
	check(moved > 0.05, "yürüyüşte sol arka kalça döner (%.3f rad)" % moved)
	dm.walk(0.0)
	var jaw_rest := sk.get_bone_rest(jaw).basis.get_rotation_quaternion()
	dm.act("quick")
	var opened := 0.0
	for i in 30:
		await process_frame
		opened = maxf(opened, sk.get_bone_pose_rotation(jaw).angle_to(jaw_rest))
	check(opened > 0.2, "ısırıkta çene açılır (%.3f rad)" % opened)
	dm.queue_free()
	print("  ✓ ejderha kemik animatörü: yürüyüş %.2f rad, ısırık %.2f rad" % [moved, opened])

func _battle_ui_test() -> void:
	var ui := Control.new(); ui.set_script(load("res://scripts/world/battle_ui.gd"))
	var host := Control.new(); host.size = Vector2(1280, 720)
	root.add_child(host); host.add_child(ui)
	ui.visible = true
	var screen := Rect2(Vector2.ZERO, Vector2(1280, 720))
	for id in ui.buttons:
		var b: Button = ui.buttons[id]
		var r := Rect2(b.get_global_rect())
		check(screen.encloses(r) and r.size.x >= 150, "savaş düğmesi ekranda: %s %s" % [id, r])
	host.queue_free()
	print("  ✓ savaş arayüzü: %d düğme ekranın içinde" % ui.buttons.size())

func _field_scene_test() -> void:
	var sp := "user://field_test_save.json"
	if FileAccess.file_exists(sp): DirAccess.remove_absolute(ProjectSettings.globalize_path(sp))
	var m: Node = load("res://scenes/main.tscn").instantiate()
	m.fast = true; m.save_path = sp
	root.add_child(m)
	await process_frame
	var ctl = m.field_ctl
	check(ctl != null and ctl.btn.size() == 4, "saha denetleyicisi ve 4 eylem düğmesi")
	m.save["flags"]["firstFightDone"] = true
	Engine.time_scale = 4.0
	var e = m.enemies[0]
	e.level = 1   # adil savaş: aynı seviye (rastgele seviye 3 çıkarsa kaçınmayan ejderha kaybedebilir)
	m.player.global_position = e.global_position + Vector3(1.8, 0.1, 0)
	var w0: int = int(m.save["stats"].get("wins", 0)); var oz0: float = m.save["carriedOz"]
	ctl.held_quick = true; ctl.press("quick")
	var frames := 0
	while e.alive and e.state != "dying" and frames < 4000:
		await process_frame; frames += 1
		if not ctl.in_fight() and e.state == "idle" and frames > 60: ctl.press("quick")
	ctl.held_quick = false
	check(int(m.save["stats"].get("wins", 0)) == w0 + 1, "sahada canavar öldürüldü (galibiyet +1)")
	check(m.save["carriedOz"] > oz0, "sahada öz kazanıldı (%d)" % int(m.save["carriedOz"] - oz0))
	check(not e.alive, "ölen canavar haritadan kalktı")
	var disk = SaveStore.load_save(sp)
	check(disk != null and int(disk["stats"]["wins"]) == w0 + 1, "saha zaferi diske yazıldı")
	# ölüm: can 1 ile en yakın canavarın yanına, saldırmadan bekle
	var e2 = null
	for x in m.enemies: if x.alive: e2 = x
	m.save["creature"]["hp"] = 1
	m.player.global_position = e2.global_position + Vector3(1.5, 0.1, 0)
	var l0: int = int(m.save["stats"].get("losses", 0))
	frames = 0
	while int(m.save["stats"].get("losses", 0)) == l0 and frames < 3000:
		await process_frame; frames += 1
	check(int(m.save["stats"].get("losses", 0)) == l0 + 1, "sahada ölüm işlendi (yenilgi +1)")
	check(m.player.global_position.distance_to(m.gate_pos) < 6.0 and not m.player.locked, "ölümden sonra kapıda, kontroller açık")
	check(not ctl.in_fight(), "ölümden sonra savaş kapandı")
	Engine.time_scale = 1.0
	print("  ✓ saha savaşı sahnede: zafer ve ölüm (%d kare)" % frames)
	m.queue_free()
	await process_frame

func _gear_scene_test() -> void:
	var sp := "user://gear_test_save.json"
	if FileAccess.file_exists(sp): DirAccess.remove_absolute(ProjectSettings.globalize_path(sp))
	var m: Node = load("res://scenes/main.tscn").instantiate()
	m.fast = true; m.save_path = sp
	root.add_child(m)
	await process_frame
	var R: Dictionary = m.get_node("/root/Rules").data
	var s: Dictionary = m.save
	check(s.has("gear") and s["gear"]["items"].is_empty(), "sahnede kayda ekipman alanı eklendi")
	var ctl = m.field_ctl
	var it := EdinGear.make_item(R, s, "kulullu_yuzgec_kanat", 1, "altin", EdinRng.new(3))
	ctl.spawn_loot(m.player.global_position, it)
	for i in 5: await process_frame
	check(EdinGear.find(s, it["uid"]) != null and ctl.loots.is_empty(), "yerdeki ganimet üstüne yürüyünce çantaya girdi")
	check(SaveStore.load_save(sp)["gear"]["items"].size() == 1, "toplanan eşya diske yazıldı")
	var my := EdinGear.make_item(R, s, "anzu_kanat", 1, "kizil", EdinRng.new(4), "", "anzu_kanat")   # patrondan düşen Mistik: ışık sürerken de çantada
	EdinGear.add_item(R, s, my); ctl.spawn_loot(m.player.global_position + Vector3(9, 0, 0), my, true); check(EdinGear.find(s, my["uid"]) != null, "Mistik eşya düştüğü an çantada")
	for i in 5: await process_frame
	check(ctl.loots.is_empty() and s["gear"]["items"].size() == 2, "Mistik eşya bir kez verilir, ışığı söner")
	EdinGear.equip(R, s, my["uid"]); m.player.get_node("Model").set_gear(R, s); check(m.player.get_node("Model").trace_nodes.size() > 0, "gücün izi ejderhada görünür")
	s["gear"]["equipped"].erase("kanat"); s["gear"]["items"].erase(my); m.player.get_node("Model").set_gear(R, s); check(m.player.get_node("Model").trace_nodes.is_empty(), "eşya çıkınca iz kalkar")
	ctl.open_gear()
	await process_frame
	check(ctl.gear_ui.visible and m.player.locked, "ekipman ekranı açıldı (ejderha bekler)")
	ctl.gear_ui._pick(it["uid"]); ctl.gear_ui._equip_toggle()
	await process_frame
	check(s["gear"]["equipped"].get("kanat") == it["uid"], "ekrandan kuşanıldı")
	var rm: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/rig_ates.json"))
	var want := 0
	for side in ["wingL", "wingR"]: for k in ["upper", "fore", "hand"]: if rm[side].has(k): want += 1
	check(m.player.get_node("Model").gear_nodes.size() == want, "kanat zırhı ejderhada görünür (%d plaka)" % want)
	ctl.gear_ui.close()
	# 1280×720 tasarım alanında en kalabalık eşya (Altın, 4 ek özellik) seçiliyken düğmeler sığmalı
	var host := Control.new(); host.size = Vector2(1280, 720); root.add_child(host)
	var gu := Control.new(); gu.set_script(load("res://scripts/world/gear_ui.gd")); host.add_child(gu); gu.setup(m)
	var big := EdinGear.make_item(R, s, "basmu_pul_gogus", 1, "altin", EdinRng.new(8), "akrep"); EdinGear.add_item(R, s, big)
	gu.open(); gu._pick(big["uid"])
	for i in 3: await process_frame
	var screen := Rect2(Vector2.ZERO, Vector2(1280, 720))
	var ok := true
	for b in [gu.b_equip, gu.b_enh, gu.b_rep, gu.b_dis]:
		if not screen.encloses(b.get_global_rect()): ok = false
	check(ok, "ekipman ekranı düğmeleri 1280×720'de ekranın içinde")
	gu.close(); host.queue_free()
	check(not m.player.locked, "ekran kapanınca kontroller açık")
	var fd := EdinField.new(R, s, "kiyi", EdinRng.new(1))
	fd.engage("m", {"typeId": "basmu", "level": 1})
	var cbx := EdinCombat.new(R)
	var naked := cbx.make_combatant({"kind": "creature", "id": "ejder_ates", "level": 1, "grade": s["creature"]["grade"]})
	check(fd.player["stats"]["cev"] > naked["stats"]["cev"], "kuşanılan kanat zırhı savaşta çeviklik verir")
	# en iyileri kuşan / toplu parçalama
	var s2: Dictionary = s.duplicate(true); s2["creature"]["level"] = 5; s2["gear"] = {}; s2.erase("gear"); EdinGear.ensure(s2); var gr := EdinRng.new(21)
	for q in ["gri", "mavi", "yesil"]: EdinGear.add_item(R, s2, EdinGear.make_item(R, s2, "basmu_pul_gogus", 4, q, gr))
	EdinGear.add_item(R, s2, EdinGear.make_item(R, s2, "basmu_pul_gogus", 9, "altin", gr))
	check(EdinGear.equip_best(R, s2) == 1 and EdinGear.equipped_items(s2)[0]["quality"] == "mavi" and EdinGear.equip_best(R, s2) == 0, "en iyileri kuşan: seviyesi yeten en güçlü parça, ikinci kez değişmez")
	var dj := EdinGear.dismantle_all(R, s2, ["gri", "yesil"]); check(dj["count"] == 2 and EdinGear.bag_items(s2).size() == 1 and EdinGear.equipped_items(s2).size() == 1, "toplu parçalama takılıya ve değerliye dokunmaz")
	print("  ✓ ekipman sahnede: ganimet, ekran, kuşanma, görünen kanat zırhı")
	m.queue_free()
	await process_frame

## Canavar kemik animatörleri: harita modeldeki kemiklerle eşleşir, yürüyüş ve saldırı pozları oynar
func _monster_rig_test() -> void:
	for id in ["basmu", "kulullu_yabani"]:
		var dm := Node3D.new(); dm.set_script(load("res://scripts/world/dragon_model.gd")); dm.creature_id = id; root.add_child(dm)
		check(dm.rig != null, id + " kemik animatörü kuruldu")
		if dm.rig == null: dm.queue_free(); continue
		var sk: Skeleton3D = dm.rig.sk; var moved := 0.0
		dm.walk(1.0); dm.act("heavy")
		for i in 30:
			await process_frame
			for b in sk.get_bone_count(): moved = maxf(moved, sk.get_bone_pose_rotation(b).angle_to(sk.get_bone_rest(b).basis.get_rotation_quaternion()))
		check(moved > 0.1, "%s hareket eder (%.2f rad)" % [id, moved]); dm.queue_free()
	print("  ✓ canavar kemik animatörleri: Başmu, Kulullu")
