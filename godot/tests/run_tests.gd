# Edin — Godot başsız testleri:  godot --headless --path godot -s res://tests/run_tests.gd
extends SceneTree

var fails := 0
var passes := 0

func check(cond: bool, msg: String) -> void:
	if cond: passes += 1
	else: fails += 1; printerr("  ✗ ", msg)

func _initialize() -> void:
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
	print("%d kontrol geçti, %d başarısız." % [passes, fails])
	quit(1 if fails > 0 else 0)
