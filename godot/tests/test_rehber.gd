# Edin — İlk savaş rehberi: dersler sırayla çıkar, yapılınca kaybolur, kayda yazılır; eski oyuncuya çıkmaz.
extends RefCounted

static func scene_test(tree: SceneTree, R: Dictionary, check: Callable) -> void:
	var Z = load("res://tests/test_zones.gd"); var sp := "user://rehber_test_save.json"; var m: Node = await Z._open(tree, "kiyi", 2, sp); var c = m.field_ctl; var g = c.rehber; var L: Dictionary = g.LESSONS
	for k in L: check.call((L[k][0] == "" or c.btn.has(L[k][0])) and L[k][2].length() <= 36, "dersin düğmesi var, metni kısa: " + k)
	check.call(g.known().is_empty(), "yeni oyuncu hiçbir dersi bilmiyor"); g.step(); check.call(g.now_on == "yuru" and g.visible, "önce yürümek"); m.player.global_position += Vector3(3, 0, 0); g.step(); g.step(); check.call(g.now_on == "" and "yuru" in g.known(), "yürüyünce ders biter")
	var e = m.enemies.filter(func(x): return not x.boss)[0]; m.player.global_position = m.world.resolve(e.global_position + Vector3(0, 0, 2.0), 0.7); c.engage(e); e.next_attack = c.now() + 99.0; c.field.player["hp"] = c.field.player["maxHp"]
	g.step(); check.call(g.now_on == "quick" and c.btn["quick"].glow > 0.4, "ilk savaşta Saldır parlar"); for i in 4: g.did("quick")
	g.step(); check.call(g.now_on != "quick", "dört vuruştan sonra öğrenilir")
	e.begin_warned(c, c.now(), m.player.global_position - e.global_position, "heavy"); g.step(); check.call(g.now_on == "dodge" and c.btn["dodge"].glow > 0.4, "kırmızı alanda Kaçın parlar"); m.player.global_position = e.global_position + Vector3(0, 0, 20); g.step(); check.call(g.now_on != "dodge", "alanın dışındayken çıkmaz")
	m.player.global_position = m.world.resolve(e.global_position + Vector3(0, 0, 2.0), 0.7); e.pending["dir"] = (m.player.global_position - e.global_position).normalized(); g.step(); c._dodge(); g.step(); check.call("dodge" in g.known() and Engine.time_scale == 1.0, "kaçınınca öğrenilir, zaman normale döner")
	e.pending = {}; e.state = "chase"; c.field.player["points"] = 5; g.step(); check.call(g.now_on == "breath", "Kan Ateşi dolunca Nefes parlar"); g.did("breath"); EdinCamp.fill_belt(R, m.save); c.field.player["hp"] = c.field.player["maxHp"] * 0.3; g.step(); check.call(g.now_on == "cep", "can azalınca cep"); g.did("cep"); g.did("heavy"); g.step(); check.call(g.now_on == "" and not g.visible and g.known().size() == L.size(), "bütün dersler bitince rehber susar")
	m.persist(); check.call(SaveStore.load_save(sp)["flags"]["rehber"].size() == L.size(), "dersler kayda yazılır"); g.replay(); check.call(g.known() == ["yuru"], "ayarlardan yeniden açılır")
	m.save["flags"].erase("rehber"); m.save["stats"]["wins"] = 12; check.call(g.known().size() == L.size(), "eski oyuncuya rehber çıkmaz"); print("SAVE_OUT=" + ProjectSettings.globalize_path(sp)); m.queue_free(); await tree.process_frame; print("  ✓ ilk savaş rehberi")
