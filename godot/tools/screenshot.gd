# Edin — Ekran görüntüsü aracı (görsel kontrol için). Ekransız sunucuda:
#   xvfb-run -s "-screen 0 1280x720x24" godot --path godot --rendering-driver opengl3 -s res://tools/screenshot.gd -- /tmp/edin
# Üç kare yazar: <önek>_dunya.png (canavar yanında), <önek>_yuruyus.png (yürürken), <önek>_savas.png (savaş ekranı)
extends SceneTree

func _shot(prefix: String, name: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [prefix, name])
	print("SHOT=%s_%s.png" % [prefix, name])

func _initialize() -> void:
	var prefix := "/tmp/edin"
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: prefix = args[0]
	var m: Node = load("res://scenes/main.tscn").instantiate()
	m.save_path = "user://screenshot_save.json"
	root.add_child(m)
	for i in 20: await process_frame
	var e: Node3D = m.enemies[0]
	m.player.global_position = e.global_position + Vector3(1.6, 0.1, 1.6)
	for i in 40: await process_frame
	_shot(prefix, "dunya")
	m.player.global_position = e.global_position + Vector3(6, 0.1, 6)
	m.player.touch_dir = Vector2(1, 0)   # sağa yürü: ejderha yandan görünür
	for i in 50: await process_frame
	_shot(prefix, "yuruyus")
	m.player.touch_dir = Vector2.ZERO
	m.player.global_position = e.global_position + Vector3(1.6, 0.1, 1.6)
	for i in 10: await process_frame
	m.start_fight(e)
	for i in 30: await process_frame
	_shot(prefix, "savas")
	quit()
