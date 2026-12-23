# Edin — Bakış noktalarından ekran görüntüsü (görsel kontrol). Ekransız sunucuda:
#   xvfb-run -a -s "-screen 0 1280x720x24" godot --path godot --rendering-method mobile --audio-driver Dummy -s res://tools/shots.gd -- <önek> [ad,ad…] [arayüz: 0/1]
extends SceneTree
const V := {   # ad: [oyuncu haritada x, z, kamera yönü°, eğim°, uzaklık]
	"kapi": [120, 206, 180, 14, 11], "avlu": [120, 212, 0, 30, 9.2], "yol": [119, 186, 0, 31, 9.2], "kanal": [96, 150, 20, 28, 10], "kamp": [122, 133, 10, 26, 9.2], "zigurat": [134, 76, 25, 9, 11],
	"nehir": [196, 128, -60, 22, 10], "magara": [203, 113, -40, 22, 9], "koy": [168, 181, 30, 28, 11], "lamassu": [44, 90, 25, 14, 11], "hurmalik": [158, 212, 0, 24, 10], "lahmu": [178, 44, -10, 22, 12], "gol": [70, 160, 60, 25, 10]}
func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); var pre: String = a[0] if a.size() > 0 else "/tmp/edin_"
	var names: Array = Array(a[1].split(",")) if a.size() > 1 and a[1] != "" else V.keys()
	var m: Node = load("res://scenes/main.tscn").instantiate(); m.save_path = "user://shots_save.json"; m.title_screen = false
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://shots_save.json"))
	root.add_child(m); await process_frame
	m.atmos.auto = false; m.atmos.set_level(2); root.msaa_3d = Viewport.MSAA_DISABLED
	if a.size() > 2 and a[2] == "0": m.get_node("HUD").visible = false
	for n in names:
		var v: Array = V[n]; m.player.global_position = m.world.resolve(Vector3(v[0] - 120, 0, v[1] - 120)); m.player.rotation.y = deg_to_rad(v[2] + 150)
		var c = m.cam; c._yaw_t = deg_to_rad(v[2]); c._pitch_t = deg_to_rad(v[3]); c._dist_t = v[4]; c.snap()
		for i in 5: await process_frame
		RenderingServer.force_draw(); root.get_texture().get_image().save_png("%s%s.png" % [pre, n])
		print(Time.get_ticks_msec(), " ", "%s üçgen %d çizim %d" % [n, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	print("bitti"); OS.kill(OS.get_process_id())
