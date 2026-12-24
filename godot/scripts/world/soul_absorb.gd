# Edin — Ruh yutma efekti: canavardan çıkan ışık küreleri ejderhaya akar. Süre = rules.absorbFx.durations[tür].
# Sadece görseldir; öz ödülü finish() içinde BİR KEZ verilmiştir.
extends Node3D

var main_text := true
signal finished

const COLORS := {"normal": Color(0.55, 0.85, 1.0), "rare": Color(0.8, 0.5, 1.0), "guardian": Color(1.0, 0.8, 0.3)}

func play(from: Vector3, target: Node3D, enemy: Node3D, kind: String, dur: float, oz: float) -> void:
	var col: Color = COLORS.get(kind, COLORS["normal"])
	var n := 14 if kind == "normal" else 24
	var tw := create_tween().set_parallel(true)
	if enemy:
		tw.tween_property(enemy, "scale", Vector3.ONE * 0.01, dur * 0.45).set_delay(dur * 0.55 + 0.35)
		if enemy.get("model") and enemy.model.has_method("flash"): enemy.model.flash(col, 0.0, dur + 0.4, 2.2)
	EdinFx.burst(self, from + Vector3(0, 0.7, 0), "parlama", 40, dur + 0.5, [Color(col, 0), col, Color(col, 0)], 0.22, 0.4, 1.6, 1.2)
	EdinFx.ring(self, from, Color(col, 0.8), 0.6, 4.5, 0.7)
	var omat := EdinFx.mat("parlama", true, false).duplicate() as StandardMaterial3D; omat.albedo_color = col; omat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED; omat.billboard_keep_scale = true
	for i in n:
		var orb := MeshInstance3D.new(); var sm := QuadMesh.new()
		sm.size = Vector2.ONE * randf_range(0.45, 0.8); orb.mesh = sm; orb.material_override = omat; orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(orb)
		orb.global_position = from + Vector3(randf_range(-0.4, 0.4), randf_range(0.3, 1.2), randf_range(-0.4, 0.4))
		var mid := orb.global_position.lerp(target.global_position, 0.5) + Vector3(0, 1.5 + randf(), 0)
		var delay := dur * 0.4 * float(i) / n
		var start := orb.global_position
		tw.tween_method(func(k: float):
			if not is_instance_valid(orb): return
			var a := start.lerp(mid, k); var b := mid.lerp(target.global_position + Vector3(0, 0.9, 0), k)
			orb.global_position = a.lerp(b, k)
			orb.scale = Vector3.ONE * (1.0 - 0.6 * k), 0.0, 1.0, dur * 0.6).set_delay(delay).set_ease(Tween.EASE_IN)
	var lbl := Label3D.new(); lbl.text = "+%d ruh özü" % int(oz); lbl.modulate = col; lbl.font_size = 64
	lbl.outline_size = 10; lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED; add_child(lbl)
	lbl.global_position = target.global_position + Vector3(0, 2.2, 0)
	lbl.visible = main_text   # saha savaşında yazı ekranda zaten var
	tw.tween_property(lbl, "global_position:y", lbl.global_position.y + 1.0, dur).set_delay(dur * 0.3)
	tw.tween_property(target, "scale", Vector3.ONE * 1.12, dur * 0.15).set_delay(dur * 0.8)
	tw.chain().tween_property(target, "scale", Vector3.ONE, dur * 0.15)
	await tw.finished
	for c in get_children(): c.queue_free()
	finished.emit()
