# Edin — Savaşta oyuncunun durduğu yere düşen yıldırım: yerde mavi uyarı dolar, sonra vurur. Yedi Kat'ın Yıldırım kuralı ve
# Fırtına Çağı ortak kullanır. kural: {r, uyari, aralik, hasar} ve isteğe bağlı {dusman, patron}: canavarın kaybettiği can payı.
class_name EdinYildirim
extends RefCounted

var main
var rule := {}
var wait := 4.0
var on := {}               # {t, pos, node}

func step(dt: float) -> void:
	var ctl = main.field_ctl
	if on.is_empty():
		if ctl.in_fight(): wait -= dt
		if wait > 0.0 or not ctl.in_fight(): return
		var mi := MeshInstance3D.new(); var q := PlaneMesh.new(); var r := float(rule["r"]); q.size = Vector2.ONE * r * 2.0; mi.mesh = q; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.material_override = EdinMaterials.shader_mat("telgraf", {"sekil": 2, "boyut": Vector2.ONE * r * 2.0, "renk": Color(0.45, 0.65, 1.0)}); main.add_child(mi)
		on = {"t": 0.0, "pos": main.player.global_position, "node": mi}; mi.global_position = main.player.global_position + Vector3(0, 0.12, 0); return
	on["t"] += dt; (on["node"].material_override as ShaderMaterial).set_shader_parameter("dolum", clampf(on["t"] / float(rule["uyari"]), 0.0, 1.0))
	if on["t"] < float(rule["uyari"]): return
	var at: Vector3 = on["pos"]; drop(); wait = float(rule["aralik"]); var flat := func(p: Vector3) -> float: return Vector2(p.x - at.x, p.z - at.z).length()
	if not main.fast: EdinFx._blast(main, at, "yildirim", Color(0.62, 0.78, 1.0), float(rule["r"])); main.sfx("yildirim")
	if rule.has("dusman"):
		for e in main.enemies.duplicate():
			if ctl.engaged(e) and flat.call(e.global_position) <= float(rule["r"]) + e.body: ctl.on_events(ctl.field.hazard_foe(e.key, float(rule["patron" if e.boss else "dusman"])))
	if flat.call(main.player.global_position) <= float(rule["r"]) and ctl.now() >= ctl.iframe_until: ctl.on_events(ctl.field.hazard(float(rule["hasar"])))

func drop() -> void:
	if not on.is_empty(): on["node"].queue_free(); on = {}
