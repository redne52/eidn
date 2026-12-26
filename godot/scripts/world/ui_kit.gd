# Edin — Arayüz takımı: yazı tipleri, tunç çerçeveli paneller, düğmeler. Bütün ekranlar buradan kurulur.
class_name EdinUi
extends RefCounted

const ALTIN := Color(0.93, 0.76, 0.46)
const KREM := Color(0.96, 0.90, 0.78)
const SOLUK := Color(0.74, 0.66, 0.54)
const RUH := Color(0.50, 0.82, 1.0)

# yüklenen kaynaklar burada tutulur: çizim sırasında serbest kalan doku beyaz kutu görünür
static var _keep := {}
static func _res(p: String) -> Resource:
	if not _keep.has(p): _keep[p] = load(p)
	return _keep[p]
static func title_font() -> Font: return _res("res://assets/fonts/baslik.ttf")
static var _bold: FontVariation
static func bold_font() -> Font:
	if _bold == null: _bold = FontVariation.new(); _bold.base_font = load("res://assets/fonts/metin.ttf"); _bold.variation_embolden = 0.35
	return _bold
static func icon(n: String) -> Texture2D: return _res("res://assets/ui/%s.png" % n)

static func panel(tex := "panel", alpha := 1.0, pad := 18.0) -> StyleBoxTexture:
	var s := StyleBoxTexture.new(); s.texture = icon(tex); var m := 50.0 if tex == "panel" else 20.0
	s.set_texture_margin_all(m); s.set_content_margin_all(pad); s.modulate_color = Color(1, 1, 1, alpha); return s

## Başlık yazı tipinde olmayan harfler (ḫ) sadeleştirilir
static func title_text(t: String) -> String: return t.replace("ḫ", "h").replace("Ḫ", "H").replace("i\u0307", "i").replace("i", "i\u0307")   # başlık yazısının küçük harfleri küçük büyük harftir: i → noktalı İ

## Kurallardaki sade adların ekrandaki yazımı
static func monster_name(n: String) -> String: return n.replace(" (bekci)", "").replace("Lahmu", "Laḫmu").replace("Anzu", "Anzû").replace("Usumgallu", "Ušumgallu").replace("Mushussu", "Mušḫuššu").replace("Basmu", "Başmu").replace("Bašmu", "Başmu").replace("Kiyi", "Kıyı").replace("Bozkir", "Bozkır")

static func label(text: String, size := 20, col := KREM, title := false) -> Label:
	var l := Label.new(); l.text = title_text(text) if title else text; l.add_theme_font_size_override("font_size", size); l.add_theme_color_override("font_color", col)
	l.add_theme_constant_override("outline_size", 5); l.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.02, 0.85)); l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if title: l.add_theme_font_override("font", title_font())
	return l

static func button(text: String, size := Vector2(300, 58), font := 24) -> Button:
	var b := Button.new(); b.text = text; b.custom_minimum_size = size; b.focus_mode = Control.FOCUS_NONE; b.add_theme_font_size_override("font_size", font); b.add_theme_font_override("font", bold_font())
	b.add_theme_stylebox_override("normal", panel("dugme", 1.0, 10)); b.add_theme_stylebox_override("hover", panel("dugme_bas", 0.92, 10)); b.add_theme_stylebox_override("pressed", panel("dugme_bas", 1.0, 10)); b.add_theme_stylebox_override("disabled", panel("dugme", 0.4, 10))
	for c in ["font_color", "font_hover_color", "font_pressed_color"]: b.add_theme_color_override(c, KREM)
	b.add_theme_color_override("font_disabled_color", Color(0.7, 0.62, 0.5, 0.6)); return b
