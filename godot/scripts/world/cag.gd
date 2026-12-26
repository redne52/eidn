# Edin — Çağın sahnesi: Kuraklık'ta nehir yatağındaki batık mezar, Fırtına'da savaşa düşen yıldırım. Kurallar EdinAge'de, görünüş
# EdinCagView'dadır; canavarların seviyesi ve sürü sayısı main._spawn_enemies içinde uygulanır. Yalnız çağ ≥ 1 iken kurulur.
extends Node

var main
var kind := {}
var bolt: EdinYildirim

func setup(m) -> void:
	main = m; kind = EdinAge.kind(Rules.data, m.save)
	if kind.has("yildirim"): bolt = EdinYildirim.new(); bolt.main = m; bolt.rule = kind["yildirim"]
	if m.world.dry: _tomb(EdinCagView.data()["mezar"][m.ZONE])

func _process(dt: float) -> void: if bolt and main.field_ctl and not main.save.is_empty() and not main.player.locked: bolt.step(dt)

## Batık mezar: taş lahit, devrik sütunlar ve bu kuraklıkta bir kez açılan sandık
func _tomb(at: Array) -> void:
	var w: EdinKiyiWorld = main.world; var x = main.explore; var c: Vector3 = w.on_ground(at); var id: String = "mezar:" + main.ZONE
	for p in [["lahit", Vector3(0, 0, -2.4), 0.0], ["sutun_kirik", Vector3(-3.6, 0, -1.8), 0.7], ["sutun_kirik", Vector3(3.7, 0, -2.2), 2.4], ["kup", Vector3(2.2, 0, -3.0), 1.0]]:
		var q: Vector3 = c + p[1]; q.y = w.height_at(q.x, q.z); var n: Node3D = x._model(p[0], q, p[2]); if n: n.rotation.z = 0.06
	var at2 := Vector3(c.x, w.height_at(c.x, c.z + 0.6), c.z + 0.6); var ch: Node3D = x._model("sandik", at2, 0.0); var lid: Node3D = null
	if ch:
		var ls := EdinKiyiWorld.model_scene("sandik_kapak"); if ls and not ResourceLoader.exists("res://assets/models/sandik/sandik.glb"): lid = ls.instantiate(); EdinMaterials.apply(lid); lid.position = Vector3(0, 0.62, -0.37); ch.add_child(lid)
		if not id in main.save["kesif"]["sandik"]: ch.add_child(x._glint(Color(1.0, 0.8, 0.35)))
		elif lid: lid.rotation.x = -1.9
	if not main.fast: w._glow(c + Vector3(0, 1.8, -1.0), Color(0.35, 0.9, 0.85), 8.0, 1.6)
	x.items.append({"kind": "chest", "id": id, "tur": "mezar", "pos": at2, "r": float(Rules.data["field"]["world"]["interactRadius"]), "node": ch, "lid": lid})

## Sularını yükselten tufan: su ejderhanın üstüne çıkar, ekran kararır. Bitince then çağrılır.
static func flood(m, then: Callable) -> void:
	m.player.locked = true; if m.explore: m.explore.hud.visible = false; m.explore.set_process(false); m.prompt.visible = false; m.action_btn.visible = false; m.stick.visible = false
	var pm := PlaneMesh.new(); pm.size = Vector2(360, 360); var su := MeshInstance3D.new(); su.mesh = pm; su.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.add_child(su); var y0: float = m.player.global_position.y - 0.6; su.position.y = y0
	su.material_override = EdinMaterials.shader_mat("su", {"arazi_n": load("res://assets/%s/arazi_n.png" % m.ZONE), "su": EdinMaterials.tex("su"), "alcak": -0.5, "sig": Vector3(0.22, 0.42, 0.45), "derin": Vector3(0.02, 0.12, 0.2), "gok": Vector3(0.6, 0.7, 0.8)})
	var mavi := ColorRect.new(); mavi.color = Color(0.02, 0.12, 0.2, 0.0); mavi.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); mavi.mouse_filter = Control.MOUSE_FILTER_IGNORE; m.get_node("HUD").add_child(mavi)
	m.sfx("gok_gurultusu"); m.buzz(120); m.player.get_node("Model").act("roar")
	for i in 5: m.get_tree().create_timer(0.5 + i * 0.7).timeout.connect(func(): m.cam.shake(0.25); m.sfx("carpma_yer" if i % 2 else "gok_gurultusu", 0.7))
	var tw: Tween = su.create_tween(); tw.tween_property(su, "position:y", y0 + 0.9, 1.6).set_trans(Tween.TRANS_SINE); tw.tween_property(su, "position:y", y0 + 9.0, 2.2).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.parallel().tween_property(mavi, "color:a", 0.96, 2.0); tw.tween_callback(then)
