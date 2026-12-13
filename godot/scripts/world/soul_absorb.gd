# Edin — Ruh yutma efekti: canavardan çıkan ışık küreleri ejderhaya akar. Süre = rules.absorbFx.durations[tür].
# Sadece görseldir; öz ödülü finish() içinde BİR KEZ verilmiştir.
extends Node3D

signal finished

const COLORS := {"normal": Color(0.55, 0.85, 1.0), "rare": Color(0.8, 0.5, 1.0), "guardian": Color(1.0, 0.8, 0.3)}

func play(from: Vector3, target: Node3D, enemy: Node3D, kind: String, dur: float, oz: float) -> void:
	var col: Color = COLORS.get(kind, COLORS["normal"])
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col; mat.emission_enabled = true; mat.emission = col; mat.emission_energy_multiplier = 3.0
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var n := 14 if kind == "normal" else 24
	var tw := create_tween().set_parallel(true)
	if enemy: tw.tween_property(enemy, "scale", Vector3.ONE * 0.01, dur * 0.6)
	for i in n:
		var orb := MeshInstance3D.new(); var sm := SphereMesh.new()
		sm.radius = 0.08; sm.height = 0.16; orb.mesh = sm; orb.material_override = mat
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
	tw.tween_property(lbl, "global_position:y", lbl.global_position.y + 1.0, dur).set_delay(dur * 0.3)
	tw.tween_property(target, "scale", Vector3.ONE * 1.12, dur * 0.15).set_delay(dur * 0.8)
	tw.chain().tween_property(target, "scale", Vector3.ONE, dur * 0.15)
	await tw.finished
	for c in get_children(): c.queue_free()
	finished.emit()
