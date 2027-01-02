# Edin — Kan Kardeşi göstergesi: kat kutusunun altında arkadaşın adı, canı ve taç sayıları; düşünce kaldırılma çubuğu.
extends Control

var birlik
var _hp := 1.0

func _ready() -> void: mouse_filter = Control.MOUSE_FILTER_IGNORE; set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
func _process(dt: float) -> void: _hp = lerpf(_hp, 0.0 if birlik.ally.down else birlik.ally.hp, minf(1.0, dt * 12.0)); queue_redraw()

func _text(p: Vector2, t: String, s: int, col: Color, al := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	var f := EdinUi.bold_font(); draw_string_outline(f, p, t, al, w, s, 6, Color(0.04, 0.02, 0.01, 0.9)); draw_string(f, p, t, al, w, s, col)

func _bar(r: Rect2, f: float, col: Color) -> void:
	draw_rect(r.grow(2), Color(0.35, 0.62, 0.72)); draw_rect(r, Color(0.05, 0.04, 0.04)); if f > 0.0: draw_rect(Rect2(r.position, Vector2(r.size.x * f, r.size.y)), col)

func _draw() -> void:
	var a = birlik.ally; var o := Vector2(26, 238); var far: bool = not a.visible
	_text(o, birlik.friend() + ("  düştü" if a.down else ("  iniyor…" if far else "")), 18, Color(1.0, 0.55, 0.45) if a.down else a.RENK)
	_bar(Rect2(o + Vector2(0, 8), Vector2(200, 10)), _hp, Color(0.30, 0.72, 0.85))
	if birlik.skor[0] + birlik.skor[1] > 0: _text(o + Vector2(212, 19), "Taç %d - %d" % birlik.skor, 17, EdinUi.ALTIN)
	if birlik.ctl.field.down:
		var c := Vector2(size.x * 0.5, size.y * 0.66); _text(c - Vector2(300, 14), "Kaldırılıyorsun…" if birlik.es_lift > 0.0 else "%s seni kaldırabilir" % birlik.friend(), 24, EdinUi.KREM, HORIZONTAL_ALIGNMENT_CENTER, 600)
		_bar(Rect2(c - Vector2(150, 0), Vector2(300, 14)), birlik.es_lift, a.RENK)
