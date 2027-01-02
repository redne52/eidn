# Edin — Yuvarlak, simgeli eylem düğmesi: tunç halka, bekleme süresi örtüsü, Kan Ateşi dilimleri, tuş/adet yazısı.
extends "res://scripts/world/touch_button.gd"

var icon_tex: Texture2D
var tint := Color(0.95, 0.80, 0.52)
var key_text := ""
var badge := ""
var cd := 0.0            # 0..1 kalan bekleme
var pips := -1           # >=0: çevrede dolu dilim sayısı
var pip_max := 5
var glow := 0.0          # 0..1 dikkat parlaması
var dim := false
var progress := 0.0      # 0..1 süren eylem
static var _ring: Texture2D
static var _spark: Texture2D
var _last := ""

func setup(tex: String, col: Color, key := "") -> void:
	icon_tex = EdinUi.icon(tex) if tex != "" else null; tint = col; key_text = key; flat = true
	for s in ["normal", "hover", "pressed", "disabled", "focus"]: add_theme_stylebox_override(s, StyleBoxEmpty.new())
	if _ring == null: _ring = EdinUi.icon("halka"); _spark = load("res://assets/tex/fx_parlama.png")

func sync() -> void:   # yalnız değişince yeniden çizer
	var k := "%.2f|%d|%.2f|%s|%s|%.2f|%s" % [cd, pips, glow, dim, badge, progress, icon_tex]
	if k != _last: _last = k; queue_redraw()

func _draw() -> void:
	var c := size * 0.5; var r := minf(c.x, c.y)
	if glow > 0.01: draw_texture_rect(_spark, Rect2(c - Vector2.ONE * r * 1.7, Vector2.ONE * r * 3.4), false, Color(tint.r, tint.g * 0.8, tint.b * 0.5, glow * 0.85))
	draw_texture_rect(_ring, Rect2(c - Vector2.ONE * r, Vector2.ONE * r * 2.0), false)
	if glow > 0.01:   # parlayan halka: kalabalık zeminde de seçilir
		draw_arc(c, r * 1.07, 0, TAU, 48, Color(tint, glow * 0.35), r * 0.22, true); draw_arc(c, r * 1.0, 0, TAU, 48, Color(tint.lightened(0.35), glow), 5.0, true)
	var a := 0.38 if dim or cd > 0.0 else 1.0; var ir := r * 0.5
	if icon_tex:
		draw_texture_rect(icon_tex, Rect2(c - Vector2.ONE * ir + Vector2(0, 2), Vector2.ONE * ir * 2.0), false, Color(0, 0, 0, 0.5 * a))
		draw_texture_rect(icon_tex, Rect2(c - Vector2.ONE * ir, Vector2.ONE * ir * 2.0), false, Color(tint, a))
	if cd > 0.0:
		draw_arc(c, r * 0.40, -PI * 0.5 - TAU * cd, -PI * 0.5, 32, Color(0, 0, 0, 0.5), r * 0.80)
		draw_arc(c, r * 0.84, -PI * 0.5 - TAU * cd, -PI * 0.5, 40, Color(tint, 0.9), 3.0, true)
	if progress > 0.0: draw_arc(c, r * 0.86, -PI * 0.5, -PI * 0.5 + TAU * progress, 48, Color(0.6, 1.0, 0.6), 6.0, true)
	if pips >= 0:
		for i in pip_max:
			var a0 := -PI * 0.5 + TAU * (i + 0.12) / pip_max; var a1 := -PI * 0.5 + TAU * (i + 0.88) / pip_max
			draw_arc(c, r * 0.86, a0, a1, 14, Color(1.0, 0.45, 0.1) if i < pips else Color(0.3, 0.18, 0.12, 0.8), 6.0, true)
	var f := EdinUi.bold_font()
	if key_text != "": draw_string_outline(f, Vector2(0, size.y - 2), key_text, HORIZONTAL_ALIGNMENT_CENTER, size.x, 15, 5, Color(0, 0, 0, 0.8)); draw_string(f, Vector2(0, size.y - 2), key_text, HORIZONTAL_ALIGNMENT_CENTER, size.x, 15, Color(1, 0.94, 0.8, 0.9))
	if badge != "":
		var bc := c + Vector2(r * 0.66, -r * 0.62); draw_circle(bc, 14, Color(0.08, 0.05, 0.03, 0.95)); draw_arc(bc, 14, 0, TAU, 24, Color(0.84, 0.64, 0.36), 2.0, true)
		draw_string(f, bc + Vector2(-14, 6), badge, HORIZONTAL_ALIGNMENT_CENTER, 28, 17, Color.WHITE)
