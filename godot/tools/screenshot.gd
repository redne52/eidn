# Edin — Ekran görüntüsü aracı (görsel kontrol için). Ana sahneyi açar, oyuncuyu ilk canavarın yanına koyar,
# kareyi PNG olarak kaydeder. Ekransız sunucuda:
#   xvfb-run -s "-screen 0 1280x720x24" godot --path godot --rendering-driver opengl3 -s res://tools/screenshot.gd -- /tmp/edin.png
extends SceneTree

func _initialize() -> void:
	var out := "/tmp/edin.png"
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: out = args[0]
	var m: Node = load("res://scenes/main.tscn").instantiate()
	m.save_path = "user://screenshot_save.json"
	root.add_child(m)
	for i in 20: await process_frame
	var e: Node3D = m.enemies[0]
	m.player.global_position = e.global_position + Vector3(1.6, 0.1, 1.6)
	for i in 40: await process_frame
	root.get_texture().get_image().save_png(out)
	print("SHOT=", out)
	quit()
