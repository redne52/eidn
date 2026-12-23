# Edin — Oynanış ekran görüntüleri: açılış, savaş (telgraf, vuruş, nefes), pencereler. shots.gd gibi çalıştırılır: <önek> <ad,ad…>
extends SceneTree
var m
var pre: String
func shot(n: String) -> void: RenderingServer.force_draw(); root.get_texture().get_image().save_png("%s%s.png" % [pre, n]); print(Time.get_ticks_msec(), " ", n)
func frames(n: int) -> void: for i in n: await process_frame
func secs(s: float) -> void:   # oyun süresi; yazılımla çizimde kare yavaş olduğu için gerçek süre değil
	var t: float = m.field_ctl.now()
	while m.field_ctl.now() - t < s: await process_frame
func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); pre = a[0]; var L := a[1].split(",")
	m = load("res://scenes/main.tscn").instantiate(); m.save_path = "user://scn_%s.json" % a[1].md5_text().left(6); DirAccess.remove_absolute(ProjectSettings.globalize_path(m.save_path)); m.title_screen = "acilis" in L
	root.add_child(m); await process_frame; m.atmos.auto = false; m.atmos.set_level(1); root.scaling_3d_scale = 1.0; root.msaa_3d = Viewport.MSAA_DISABLED; Engine.max_fps = 0
	if "acilis" in L: await create_timer(2.6).timeout; shot("acilis")
	if "savas" in L or "nefes" in L or "kulullu" in L:
		var e = m.enemies[0]
		if "kulullu" in L: for x in m.enemies: if x.type_id == "kulullu_yabani": e = x; break
		m.save["creature"]["level"] = 4; m.save["creature"]["hp"] = 400; m.player.global_position = m.world.resolve(e.global_position + Vector3(0.8, 0, 2.6)); m.player.rotation.y = PI; m.cam._yaw_t = 0.5; m.cam._pitch_t = 0.36; m.cam._dist_t = 7.5; m.cam.snap()
		await frames(3); m.field_ctl.engage(e); await frames(2)
		if "savas" in L or "kulullu" in L:
			m.field_ctl.press("quick"); await secs(0.17); shot("vurus"); await secs(0.5)
			e.pending = {"intent": "heavy", "at": m.field_ctl.now() + 1.0, "tele": true, "dir": (m.player.global_position - e.global_position).normalized(), "start": m.field_ctl.now(), "origin": e.global_position}; e.state = "windup"; e._place_decal(e.pending["dir"]); e._show_decal(true); e.model.act("heavy"); await secs(0.6); shot("telgraf")
		if "nefes" in L: m.field_ctl.field.player["points"] = 5; await frames(1); m.field_ctl.press("breath"); await secs(float(root.get_node("Rules").data["field"]["player"]["breathWindup"]) + 0.28); shot("nefes")
		if "olum" in L: e.set_hp_frac(0.1); m.field_ctl.field.foes[e.key]["e"]["hp"] = 1.0; m.field_ctl.press("quick"); await secs(0.9); shot("olum")
	for w in L:
		match w:
			"harita": m.save["kesif"]["yer"].append_array(["kapi_avlusu", "kamp", "sazlik_koyu"]); m.explore.open_map(); await frames(4); shot(w)
			"menu": m.explore.open_menu(); await frames(4); shot(w)
			"kamp": m.save["resources"] = {"cig_et": 3, "sifali_ot": 2}; m.explore.open_camp(); await frames(4); shot(w)
			"tezgah": m.explore.open_shop(); await frames(4); shot(w)
			"tablet": m.explore._read_tablet({"id": "lamassu_tepesi"}); await frames(4); shot(w)
			"canta":
				for i in 5: EdinGear.add_item(root.get_node("Rules").data, m.save, EdinGear.make_item(root.get_node("Rules").data, m.save, root.get_node("Rules").data["gear"]["bases"].keys()[i], 2, ["gri", "yesil", "mavi", "mor", "altin"][i], m.rng))
				m.field_ctl.open_gear(); await frames(4); shot(w)
		if w in ["harita", "menu", "kamp", "tezgah", "tablet"]: m.explore.close_window()
	print("bitti"); OS.kill(OS.get_process_id())
