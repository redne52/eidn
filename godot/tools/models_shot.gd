# Edin — Karakter önizlemesi: modeller yan yana, seçilen eylemde (görsel kontrol). shots.gd gibi çalıştırılır: <önek> <id:eylem,…>
extends SceneTree
func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); var w := Node3D.new(); root.add_child(w)
	var we := WorldEnvironment.new(); w.add_child(we); var sun := DirectionalLight3D.new(); w.add_child(sun); var at := EdinAtmosphere.new(); w.add_child(at); await process_frame
	at.auto = false; at.setup(we, sun); at.auto = false; root.msaa_3d = Viewport.MSAA_4X; root.scaling_3d_scale = 1.0
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(80, 80); g.mesh = pm; var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.72, 0.58, 0.40); g.material_override = gm; w.add_child(g)
	var L: Array = Array(a[1].split(",")); var ms := []; var sc: GDScript = load("res://scripts/world/dragon_model.gd")
	for i in L.size():
		var p: PackedStringArray = L[i].split(":"); var m := Node3D.new(); m.set_script(sc); m.creature_id = p[0]; m.position = Vector3((i - (L.size() - 1) * 0.5) * 3.6, 0, 0); m.rotation.y = deg_to_rad(float(p[2]) if p.size() > 2 else -35.0); w.add_child(m); ms.append([m, p[1]])
	var c := Camera3D.new(); w.add_child(c); c.position = Vector3(0, 2.3, 2.6 + L.size() * 2.5); c.fov = 42; c.look_at(Vector3(0, 1.1, 0))
	for i in 3: await process_frame
	for m in ms:
		if m[1] == "walk": m[0].walk(1.0)
		elif m[1] != "idle": m[0].act(m[1])
	var t0 := Time.get_ticks_msec(); var lim := int(a[2]) if a.size() > 2 else 700
	while Time.get_ticks_msec() - t0 < lim: await process_frame
	RenderingServer.force_draw(); root.get_texture().get_image().save_png(a[0] + "model.png"); print("bitti"); OS.kill(OS.get_process_id())
