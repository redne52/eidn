# Edin — Godot başsız testleri:  godot --headless --path godot -s res://tests/run_tests.gd
extends SceneTree

var fails := 0
var passes := 0

func check(cond: bool, msg: String) -> void:
	if cond: passes += 1
	else: fails += 1; printerr("  ✗ ", msg)

func _initialize() -> void:
	_run()

func _run() -> void:
	var R = load("res://scripts/core/rules.gd").new()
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
	# 2) oynanabilir ejderhalar
	check(R.playable_ids() == R.data.start.creatureChoice, "oynanabilir id = start.creatureChoice")
	# 3) kayıt gidiş-dönüş
	var p := "user://test_save.json"
	check(SaveStore.save({"version": 3, "sekel": 80}, p), "kayıt yazılır")
	check(SaveStore.load_save(p).sekel == 80, "kayıt okunur")
	SaveStore.save({"version": 1}, p)
	check(SaveStore.load_save(p) == null, "eski sürüm şimdilik reddedilir (migrate portu bekliyor)")
	# 4) Ateş Ejderhası GLB yüklenir, iskelet içerir
	var glb = load("res://assets/models/ejder_ates/ejder_ates.glb")
	check(glb is PackedScene, "ejder_ates.glb PackedScene")
	if glb:
		var n: Node = glb.instantiate()
		check(n.find_children("*", "MeshInstance3D", true, false).size() > 0, "GLB mesh var")
		check(n.find_children("*", "Skeleton3D", true, false).size() > 0, "GLB iskelet var")
		n.free()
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
	print("%d kontrol geçti, %d başarısız." % [passes, fails])
	quit(1 if fails > 0 else 0)

func _scene_playtest() -> void:
	var sp := "user://scene_test_save.json"
	if FileAccess.file_exists(sp): DirAccess.remove_absolute(ProjectSettings.globalize_path(sp))
	var m: Node = load("res://scenes/main.tscn").instantiate()
	m.fast = true; m.save_path = sp
	root.add_child(m)
	await process_frame
	check(m.enemies.size() == 3, "sahnede 3 canavar")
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
