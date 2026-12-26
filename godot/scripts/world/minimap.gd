# Edin — Mini harita (kuzey yukarı) ve büyük harita. İkisi de aynı pişirilmiş görüntüyü (assets/<bölge>/mini.png) kullanır.
extends Control

var main
var big := false
var span := 78.0          # mini haritada görünen genişlik (m)
var tex_rect: TextureRect
var over: Control
var mat: ShaderMaterial
var _acc := 0.0

func setup(m, is_big: bool) -> void:
	main = m; big = is_big; mouse_filter = Control.MOUSE_FILTER_IGNORE
	tex_rect = TextureRect.new(); tex_rect.texture = load("res://assets/%s/mini.png" % main.ZONE); tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mat = ShaderMaterial.new(); mat.shader = load("res://shaders/harita.gdshader"); tex_rect.material = mat; tex_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(tex_rect)
	mat.set_shader_parameter("kuru", main.world.dry)
	if big: mat.set_shader_parameter("daire", false); mat.set_shader_parameter("genis", 1.0); span = 240.0
	else: mat.set_shader_parameter("genis", span / 240.0)
	over = Control.new(); over.mouse_filter = Control.MOUSE_FILTER_IGNORE; over.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(over); over.draw.connect(_paint)

func _process(dt: float) -> void:
	_acc += dt
	if _acc < 0.05 or not is_visible_in_tree(): return
	_acc = 0.0
	if not big: var p: Vector3 = main.player.global_position; mat.set_shader_parameter("merkez", Vector2(p.x + 120, p.z + 120) / 240.0)
	over.queue_redraw()

func _at(w: Vector3) -> Vector2:
	var c := Vector2.ZERO if big else Vector2(main.player.global_position.x, main.player.global_position.z)
	return size * 0.5 + (Vector2(w.x, w.z) - c) / span * size

func _paint() -> void:
	var R := size.x * 0.5; var ex = main.explore
	var dot := func(w: Vector3, col: Color, r: float) -> void:
		var p := _at(w)
		if big or p.distance_to(size * 0.5) < R - 7: over.draw_circle(p, r + 1.5, Color(0, 0, 0, 0.7)); over.draw_circle(p, r, col)
	var ic := func(w: Vector3, n: String, col: Color, s: float) -> void:
		var p := _at(w)
		if big or p.distance_to(size * 0.5) < R - 9: over.draw_texture_rect(EdinUi.icon(n), Rect2(p - Vector2.ONE * (s * 0.5 + 1.5), Vector2.ONE * (s + 3)), false, Color(0, 0, 0, 0.8)); over.draw_texture_rect(EdinUi.icon(n), Rect2(p - Vector2.ONE * s * 0.5, Vector2.ONE * s), false, col)
	var k := 1.6 if big else 1.0
	ic.call(main.gate_pos, "oz", EdinUi.RUH, 16 * k)
	if ex:
		for it in ex.items:
			if it["kind"] == "node" and not big and EdinCamp.node_ready(main.save, it["id"]): dot.call(it["pos"], Color(0.5, 1.0, 0.45), 2.6)
			elif it["kind"] == "pass": ic.call(it["pos"], "kapi", EdinUi.ALTIN, 15 * k)
			elif it["kind"] == "camp": ic.call(it["pos"], "alev", Color(1.0, 0.6, 0.2), 15 * k)
			elif it["kind"] == "chest" and not (it["id"] in main.save["kesif"]["sandik"]) and (it["pos"] as Vector3).distance_to(main.player.global_position) < 40: ic.call(it["pos"], "canta", EdinUi.ALTIN, 13 * k)
	var kd = main.feud_enemy()   # kan davalı: nerede olduğu hep bellidir, kenarda da durur
	if kd != null:
		var kp := _at(kd.global_position); var kc := size * 0.5; if not big and kp.distance_to(kc) > R - 11: kp = kc + (kp - kc).normalized() * (R - 11)
		over.draw_circle(kp, 9.5 * k, Color(0.12, 0.0, 0.0, 0.9)); over.draw_texture_rect(EdinUi.icon("pence"), Rect2(kp - Vector2.ONE * 7.5 * k, Vector2.ONE * 15 * k), false, Color(1.0, 0.25, 0.22))
	for e in main.enemies:
		if not e.kan.is_empty(): continue
		if e.alive and e.state != "dying" and (not big or main.player.global_position.distance_to(e.global_position) < 60): dot.call(e.global_position, Color(1.0, 0.25, 0.15), (5.4 if e.boss else 3.2) * k)
	if ex and ex.quest_pos != Vector3.INF:
		var q := _at(ex.quest_pos); var c := size * 0.5
		if not big and q.distance_to(c) > R - 12: q = c + (q - c).normalized() * (R - 12)
		var s := (20.0 if big else 16.0) * (1.0 + 0.12 * sin(Time.get_ticks_msec() * 0.006)); over.draw_texture_rect(EdinUi.icon("isaret"), Rect2(q - Vector2.ONE * (s * 0.5 + 2), Vector2.ONE * (s + 4)), false, Color(0, 0, 0, 0.9)); over.draw_texture_rect(EdinUi.icon("isaret"), Rect2(q - Vector2.ONE * s * 0.5, Vector2.ONE * s), false, Color(1.0, 0.85, 0.25))
	var pp := _at(main.player.global_position); var s2 := 26.0 if big else 20.0
	over.draw_set_transform(pp, PI - main.player.rotation.y, Vector2.ONE)
	over.draw_texture_rect(EdinUi.icon("ok"), Rect2(-Vector2.ONE * (s2 * 0.5 + 2), Vector2.ONE * (s2 + 4)), false, Color(0, 0, 0, 0.9)); over.draw_texture_rect(EdinUi.icon("ok"), Rect2(-Vector2.ONE * s2 * 0.5, Vector2.ONE * s2), false, Color.WHITE); over.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	if big:
		for p in main.world.layout["pois"]:
			var known: bool = EdinCamp.place_key(main.ZONE, p["id"]) in main.save["kesif"]["yer"]; var at := _at(main.world.on_ground(p["pos"])); var f := EdinUi.bold_font(); var t: String = String(p["name"]).split(" — ")[0].replace(" (gizli)", "") if known else "?"
			over.draw_string_outline(f, at + Vector2(-90, 26), t, HORIZONTAL_ALIGNMENT_CENTER, 180, 16, 6, Color(0.05, 0.03, 0.02, 0.95)); over.draw_string(f, at + Vector2(-90, 26), t, HORIZONTAL_ALIGNMENT_CENTER, 180, 16, EdinUi.KREM if known else EdinUi.SOLUK)
	else: over.draw_texture_rect(EdinUi.icon("pusula"), Rect2(-Vector2.ONE * 9, size + Vector2.ONE * 18), false)
