# Edin — İlk savaş rehberi: gereken düğmeyi, gerektiği an parlatır ve yanında tek satır yazar. Her ders bir kez öğrenilir
# (save.flags.rehber). İlk kırmızı alanda zaman kısa süre yavaşlar ki oyuncu Kaçın'ı bulabilsin. Savaş kuralına dokunmaz.
extends PanelContainer

const LESSONS := {   # ders: [düğme, simge, metin, kaç kez yapılınca öğrenilir]
	"yuru": ["", "", "Sol altta parmağını sürükle: yürü", 1],
	"dodge": ["dodge", "kanat", "Kırmızı alan dolmadan bas: kaçın", 1],
	"cep": ["", "iksir", "Canın azaldı: parlayan cebe dokun", 1],
	"breath": ["breath", "alev", "Kan Ateşi doldu: nefesinle yak", 1],
	"heavy": ["heavy", "agir", "Hızlı vuruşların ardından: ağır vur", 1],
	"quick": ["quick", "pence", "Basılı tut: art arda vur", 4]}
const SLOW := 0.25        # ilk uyarıda zamanın hızı
const SLOW_TRIES := 3     # uyarı bu kadar kez kaçırılırsa zaman artık yavaşlamaz

var main
var ctl
var now_on := ""
var _count := {}
var _tele := 0
var _tele_key = null
var _slowed := false
var _start := Vector3.INF
var _icon: TextureRect
var _text: Label

func setup(m, c) -> void:
	main = m; ctl = c; mouse_filter = Control.MOUSE_FILTER_IGNORE; visible = false
	var sb := StyleBoxFlat.new(); sb.bg_color = Color(0.07, 0.045, 0.03, 0.88); sb.border_color = EdinUi.ALTIN; sb.set_border_width_all(2); sb.set_corner_radius_all(14); sb.content_margin_left = 14; sb.content_margin_right = 18; sb.content_margin_top = 8; sb.content_margin_bottom = 8; add_theme_stylebox_override("panel", sb)
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 10); h.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(h)
	_icon = TextureRect.new(); _icon.custom_minimum_size = Vector2(38, 38); _icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; _icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; _icon.mouse_filter = Control.MOUSE_FILTER_IGNORE; h.add_child(_icon)
	_text = EdinUi.label("", 23); _text.mouse_filter = Control.MOUSE_FILTER_IGNORE; h.add_child(_text)

## Öğrenilmiş dersler. Rehberden önceki kayıtta birkaç savaş kazanmış oyuncuya rehber çıkmaz
func known() -> Array:
	var f: Dictionary = main.save["flags"]
	if not f.get("rehber") is Array: f["rehber"] = LESSONS.keys() if int(main.save["stats"].get("wins", 0)) >= 3 else []
	return f["rehber"]

func replay() -> void: main.save["flags"]["rehber"] = ["yuru"]; _count = {}; _tele = 0

func did(kind: String) -> void:
	if not LESSONS.has(kind) or kind in known(): return
	_count[kind] = int(_count.get(kind, 0)) + 1
	if _count[kind] >= int(LESSONS[kind][3]): known().append(kind)

func _pick() -> String:
	var k := known(); if k.size() >= LESSONS.size(): return ""
	if not ctl.in_fight():
		if "yuru" in k or main.descent != null: return ""
		if _start == Vector3.INF: _start = main.player.global_position
		if _start.distance_to(main.player.global_position) > 2.0: did("yuru"); return ""
		return "yuru"
	if not "dodge" in k and _threat() != null: return "dodge"
	if not "cep" in k and main.explore != null and main.explore.cepler.suggestion() != "": return "cep"
	if not "breath" in k and ctl.field.can_breathe(): return "breath"
	if not "heavy" in k and float(ctl.field.chain_hint().get("heavy", 0.0)) > 0.0 and ctl.btn["heavy"].cd <= 0.0: return "heavy"
	return "quick" if not "quick" in k else ""

## Uyarı alanının içinde olduğumuz canavar
func _threat():
	for e in main.enemies:
		if e.state == "windup" and e.pending.get("tele", false) and ctl.engaged(e) and e.in_telegraph(e.pending, main.player.global_position): return e
	return null

func step() -> void:
	now_on = _pick(); visible = now_on != ""
	var slow := false
	if now_on == "dodge":
		var e = _threat(); var left: float = e.pending["at"] - ctl.now(); var id := [e.key, e.pending["at"]]
		if id != _tele_key: _tele_key = id; _tele += 1
		slow = left < 0.65 and _tele <= SLOW_TRIES
	_set_slow(slow)
	if not visible: return
	var L: Array = LESSONS[now_on]; var t := Time.get_ticks_msec() * 0.001; var left_side: bool = now_on == "yuru"
	_text.text = L[2] if ctl.touch or now_on != "yuru" else "W A S D: yürü"; _icon.visible = L[1] != ""; if _icon.visible: _icon.texture = EdinUi.icon(L[1])
	reset_size(); var s: Vector2 = get_parent().size; var b: Control = ctl.btn.get(L[0]); var y: float = s.y - 330.0
	if b: b.glow = 0.75 + 0.25 * sin(t * 8.0); y = b.position.y + b.size.y * 0.5
	elif now_on == "cep" and main.explore.cepler.btns[0].visible: y = main.explore.cepler.btns[0].position.y + main.explore.cepler.btns[0].size.y * 0.5
	position = Vector2(40.0 if left_side else s.x - (360.0 if now_on != "cep" else 400.0) - size.x, y - size.y * 0.5)
	if now_on == "dodge": position = Vector2(s.x - 20.0 - size.x, b.position.y - size.y - 8.0)   # ejderhanın önünü kapatmasın: düğmenin hemen üstünde

func _set_slow(on: bool) -> void:
	if main.fast or ctl._hitstop_n > 0: return   # vuruş duraklaması bitince kendi hızını geri koyar
	if on: Engine.time_scale = SLOW
	elif _slowed: Engine.time_scale = 1.0
	_slowed = on

func _exit_tree() -> void: if _slowed: Engine.time_scale = 1.0
