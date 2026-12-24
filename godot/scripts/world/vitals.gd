# Edin — Sol üst gösterge: seviye madalyonu, ad, can (gecikmeli kırmızı iz), seviye özü, Kan Ateşi; üst orta: hedefin canı.
extends Control

var hp := 1.0; var max_hp := 1.0; var lag := 1.0
var level := 1; var title := ""; var oz := 0.0; var oz_max := 1.0
var pts := 0; var pts_max := 5
var foe_name := ""; var foe := 0.0; var foe_lag := 1.0; var foe_col := Color.WHITE; var foe_warn := false; var foe_a := 0.0
var boss := false; var rage := false   # patron: geniş çubuk, yarıda öfke çizgisi
var _boss_w := 380.0
var _hp_show := 1.0
var _ring: Texture2D
var _pip: Texture2D

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE; set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); _ring = EdinUi.icon("halka"); _pip = EdinUi.icon("isaret")

func _process(dt: float) -> void:
	var f := hp / maxf(1.0, max_hp)
	_hp_show = lerpf(_hp_show, f, minf(1.0, dt * 14.0)); lag = maxf(f, move_toward(lag, f, dt * 0.45))
	foe_lag = maxf(foe, move_toward(foe_lag, foe, dt * 0.5)); foe_a = move_toward(foe_a, 1.0 if foe_name != "" else 0.0, dt * 5.0)
	queue_redraw()

func _bar(r: Rect2, f: float, lg: float, col: Color, skew := 8.0) -> void:
	var q := func(x0: float, x1: float, inset: float) -> PackedVector2Array:
		return PackedVector2Array([Vector2(x0 + inset, r.position.y + inset), Vector2(x1 - inset, r.position.y + inset), Vector2(x1 - skew - inset, r.end.y - inset), Vector2(x0 + inset, r.end.y - inset)])
	draw_colored_polygon(q.call(r.position.x - 3, r.end.x + 3, -2.0), Color(0.80, 0.60, 0.33)); draw_colored_polygon(q.call(r.position.x - 2, r.end.x + 2, 0.0), Color(0.07, 0.04, 0.03))
	if lg > f + 0.004: draw_colored_polygon(q.call(r.position.x, r.position.x + maxf(skew + 6, r.size.x * lg), 1.5), Color(1.0, 0.86, 0.6, 0.85))
	if f > 0.004:
		var x1 := r.position.x + maxf(skew + 6, r.size.x * f); draw_colored_polygon(q.call(r.position.x, x1, 1.5), col.darkened(0.25))
		draw_colored_polygon(PackedVector2Array([Vector2(r.position.x + 1.5, r.position.y + 1.5), Vector2(x1 - 1.5, r.position.y + 1.5), Vector2(x1 - skew * 0.5 - 1.5, r.position.y + r.size.y * 0.48), Vector2(r.position.x + 1.5, r.position.y + r.size.y * 0.48)]), col.lightened(0.12))

func _text(p: Vector2, t: String, s: int, col: Color, al := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0, title_f := false) -> void:
	var f := EdinUi.title_font() if title_f else EdinUi.bold_font()
	if title_f: t = EdinUi.title_text(t)
	draw_string_outline(f, p, t, al, w, s, 6, Color(0.04, 0.02, 0.01, 0.9)); draw_string(f, p, t, al, w, s, col)

func _draw() -> void:
	var o := Vector2(18, 14); var f := _hp_show
	var hc := Color(0.80, 0.16, 0.12) if f > 0.3 else Color(1.0, 0.25, 0.1).lerp(Color(0.6, 0.05, 0.05), 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.012))
	_bar(Rect2(o + Vector2(78, 32), Vector2(262, 21)), f, lag, hc)
	_bar(Rect2(o + Vector2(78, 60), Vector2(214, 8)), clampf(oz / maxf(1.0, oz_max), 0, 1), 0.0, Color(0.36, 0.68, 1.0), 4.0)
	draw_texture_rect(_ring, Rect2(o - Vector2(2, 0), Vector2(88, 88)), false)
	_text(o + Vector2(-2, 56), str(level), 34, EdinUi.ALTIN, HORIZONTAL_ALIGNMENT_CENTER, 88, true)
	_text(o + Vector2(86, 24), title, 19, EdinUi.KREM, HORIZONTAL_ALIGNMENT_LEFT, -1, true)
	_text(o + Vector2(78, 49), "%d / %d" % [int(ceil(hp)), int(max_hp)], 16, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 256)
	for i in pts_max:
		var on := i < pts; var p := o + Vector2(92 + i * 27, 76); var k := 1.0 + (0.12 * sin(Time.get_ticks_msec() * 0.008 + i) if on and pts == pts_max else 0.0)
		draw_texture_rect(_pip, Rect2(p + Vector2(12, 12) - Vector2(12, 12) * k, Vector2(24, 24) * k), false, Color(0.55, 0.38, 0.2))
		draw_texture_rect(_pip, Rect2(p + Vector2(12, 12) - Vector2(9, 9) * k, Vector2(18, 18) * k), false, Color(1.0, 0.42, 0.08) if on else Color(0.10, 0.06, 0.05))
	if foe_a > 0.01:
		if foe_name != "": _boss_w = clampf(size.x - 730.0, 420.0, 680.0) if boss else 380.0   # sol gösterge ile sağ düğmelerin arası
		var big := _boss_w > 400.0; var w := _boss_w; var x := (size.x - w) * 0.5 + (16.0 if big else 0.0); draw_set_transform(Vector2.ZERO, 0, Vector2.ONE); modulate.a = 1.0
		if big: _text(Vector2(x, 40), foe_name, 27, Color(1.0, 0.42, 0.25, foe_a) if rage else Color(EdinUi.ALTIN, foe_a), HORIZONTAL_ALIGNMENT_CENTER, w, true)
		else: _text(Vector2(x, 38), foe_name, 20, Color(foe_col, foe_a), HORIZONTAL_ALIGNMENT_CENTER, w, true)
		if foe_a > 0.5: _bar(Rect2(x, 52 if big else 48, w, 18 if big else 13), foe, foe_lag, Color(0.95, 0.45, 0.1) if foe_warn else (Color(0.95, 0.16, 0.08) if rage else Color(0.72, 0.12, 0.10)), 0.0)
		if big and foe_a > 0.5: draw_rect(Rect2(x + w * 0.5 - 1, 51, 2, 20), Color(1.0, 0.85, 0.55, 0.85))
