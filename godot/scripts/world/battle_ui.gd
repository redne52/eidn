# Edin — Savaş arayüzü (kodla kurulur). Can çubukları, Kan Ateşi puanı, telgraf uyarısı, zincir ipuçları, hamle düğmeleri.
extends Control

signal choice(action: String, item_id: String)

var cb: EdinCombat
var p_bar: ProgressBar; var e_bar: ProgressBar
var p_lbl: Label; var e_lbl: Label; var pts_lbl: Label; var tele_lbl: Label; var hint_lbl: Label
var log_lbl: RichTextLabel
var buttons := {}
# Klavye: zincir ipuçlarındaki harflerle aynı (H = Hızlı, A = Ağır) + eski rakam kısayolları
const KEYS := {"quick": [KEY_H, KEY_1], "heavy": [KEY_A, KEY_2], "guard": [KEY_S, KEY_3], "finisher": [KEY_B, KEY_4],
	"can_iksiri": [KEY_5], "bandaj": [KEY_6], "flee": [KEY_K, KEY_7], "auto": [KEY_SPACE]}
const NAMES := {"quick": "Hızlı", "heavy": "Ağır", "guard": "Savunma", "finisher": "Bitirici",
	"can_iksiri": "Can iksiri", "bandaj": "Bandaj", "flee": "Kaç", "auto": "Oto"}
const KEY_LABELS := {"quick": "H", "heavy": "A", "guard": "S", "finisher": "B", "can_iksiri": "5", "bandaj": "6", "flee": "K", "auto": "Boşluk"}
var touch := false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)  # yalnız çapa değil boyut da tam ekran olmalı
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	touch = DisplayServer.is_touchscreen_available()
	# sol üst: can, puan, telgraf, zincir ipuçları
	var st := _panel(Vector4(0, 0, 0, 0), Vector4(16, 16, 436, 0)); add_child(st)
	var top := VBoxContainer.new(); st.add_child(top)
	p_lbl = Label.new(); top.add_child(p_lbl)
	p_bar = _bar(Color(0.3, 0.8, 0.4)); top.add_child(p_bar)
	pts_lbl = Label.new(); pts_lbl.add_theme_font_size_override("font_size", 22); top.add_child(pts_lbl)
	e_lbl = Label.new(); top.add_child(e_lbl)
	e_bar = _bar(Color(0.85, 0.3, 0.3)); top.add_child(e_bar)
	tele_lbl = Label.new(); tele_lbl.add_theme_color_override("font_color", Color(1, 0.55, 0.2)); tele_lbl.add_theme_font_size_override("font_size", 22)
	tele_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; tele_lbl.custom_minimum_size = Vector2(400, 0); top.add_child(tele_lbl)
	hint_lbl = Label.new(); hint_lbl.add_theme_color_override("font_color", Color(1, 0.85, 0.55)); top.add_child(hint_lbl)
	# sağ üst: savaş günlüğü
	var lg := _panel(Vector4(1, 0, 1, 0), Vector4(-436, 16, -16, 236)); add_child(lg)
	log_lbl = RichTextLabel.new(); log_lbl.bbcode_enabled = true; log_lbl.scroll_following = true
	log_lbl.custom_minimum_size = Vector2(400, 204); lg.add_child(log_lbl)
	# sağ alt: saldırı düğmeleri (2×2, büyük — telefonda sağ başparmak)
	var grid := GridContainer.new(); grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12); grid.add_theme_constant_override("v_separation", 12)
	_anchor(grid, Vector4(1, 1, 1, 1), Vector4(-404, -236, -24, -24)); add_child(grid)
	for id in ["quick", "heavy", "guard", "finisher"]:
		grid.add_child(_button(id, Vector2(184, 100), 28))
	# sol alt: eşyalar, kaç, oto
	var col := VBoxContainer.new(); col.add_theme_constant_override("separation", 10)
	_anchor(col, Vector4(0, 1, 0, 1), Vector4(24, -310, 244, -24)); add_child(col)
	for id in ["can_iksiri", "bandaj", "flee", "auto"]:
		col.add_child(_button(id, Vector2(220, 62), 22))
	visible = false

func _anchor(c: Control, a: Vector4, o: Vector4) -> void:
	c.anchor_left = a.x; c.anchor_top = a.y; c.anchor_right = a.z; c.anchor_bottom = a.w
	c.offset_left = o.x; c.offset_top = o.y; c.offset_right = o.z; c.offset_bottom = o.w

func _panel(a: Vector4, o: Vector4) -> PanelContainer:
	var pc := PanelContainer.new(); _anchor(pc, a, o)
	var sb := StyleBoxFlat.new(); sb.bg_color = Color(0.08, 0.06, 0.05, 0.62); sb.set_corner_radius_all(10)
	sb.content_margin_left = 12; sb.content_margin_right = 12; sb.content_margin_top = 10; sb.content_margin_bottom = 10
	pc.add_theme_stylebox_override("panel", sb); pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return pc

func _button(id: String, size: Vector2, font: int) -> Button:
	var b := Button.new(); b.custom_minimum_size = size; b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", font)
	b.text = _label(id, -1)
	b.pressed.connect(_press.bind(id)); buttons[id] = b
	return b

func _label(id: String, count: int) -> String:
	var t: String = NAMES[id] + ("  ×%d" % count if count >= 0 else "")
	return t if touch else "%s  [%s]" % [t, KEY_LABELS[id]]

func _bar(c: Color) -> ProgressBar:
	var b := ProgressBar.new(); b.custom_minimum_size = Vector2(400, 20); b.show_percentage = false
	var sb := StyleBoxFlat.new(); sb.bg_color = c; b.add_theme_stylebox_override("fill", sb)
	return b

func _press(id: String) -> void:
	if id in ["can_iksiri", "bandaj"]: choice.emit("item", id)
	elif id == "auto": choice.emit("", "")
	else: choice.emit(id, "")

func _unhandled_key_input(e: InputEvent) -> void:
	if not visible or not e.pressed or e.echo: return
	for id in KEYS:
		if e.keycode in KEYS[id]: _try(id); get_viewport().set_input_as_handled(); return

func _try(id: String) -> void:
	if buttons.has(id) and not buttons[id].disabled: _press(id)

func set_busy(busy: bool, b: Dictionary = {}) -> void:
	for id in buttons:
		var ok := not busy
		if ok and not b.is_empty():
			if id in ["can_iksiri", "bandaj"]: ok = cb.can_use(b, "item", id)
			elif id != "auto": ok = cb.can_use(b, id)
		buttons[id].disabled = not ok

func refresh(b: Dictionary) -> void:
	var p: Dictionary = b["player"]; var e: Dictionary = b["enemy"]
	p_lbl.text = "%s  Sv %d   %d / %d" % [p["name"], p["level"], p["hp"], p["maxHp"]]
	e_lbl.text = "%s  Sv %d   %d / %d" % [e["name"], e["level"], e["hp"], e["maxHp"]]
	p_bar.max_value = p["maxHp"]; p_bar.value = p["hp"]; e_bar.max_value = e["maxHp"]; e_bar.value = e["hp"]
	pts_lbl.text = "Kan Ateşi: " + "●".repeat(int(p["points"])) + "○".repeat(int(Rules.data["combat2"]["maxPoints"] - p["points"]))
	tele_lbl.text = "⚠ Düşman güçlü saldırı hazırlıyor — SAVUN (karşı saldırı)!" if e["telegraph"] else ""
	var hs := []
	for h in cb.combo_hints(b):
		var seq := []
		for i in h["seq"].size():
			var n: String = "H" if h["seq"][i] == "quick" else "A"
			seq.append("[%s]" % n if i < h["step"] else n)
		hs.append("%s: %s" % [h["name"], " ".join(seq)])
	hint_lbl.text = "\n".join(hs)
	buttons["can_iksiri"].text = _label("can_iksiri", int(b["belt"].get("can_iksiri", 0)))
	buttons["bandaj"].text = _label("bandaj", int(b["belt"].get("bandaj", 0)))

func add_log(t: String) -> void: log_lbl.append_text(t + "\n")

func describe(ev: Dictionary) -> String:
	var who := func(s): return "Ejderhan" if s == "player" else "Düşman"
	match ev["type"]:
		"hit":
			var nm: String = ev.get("name", EdinCombat.MOVE_NAMES.get(ev["move"], ev["move"]))
			match ev["result"]:
				"dodge": return "%s — %s: [color=gray]kaçındı![/color]" % [who.call(ev["by"]), nm]
				"crit": return "%s — %s: [color=yellow]KRİTİK %d[/color]" % [who.call(ev["by"]), nm, ev["dmg"]]
				"block": return "%s — %s: [color=lightblue]bloklandı %d[/color]" % [who.call(ev["by"]), nm, ev["dmg"]]
			return "%s — %s: %d" % [who.call(ev["by"]), nm, ev["dmg"]]
		"combo": return "[color=orange]Zincir: %s![/color]" % ev["name"]
		"finisher": return "[color=red]BİTİRİCİ: %s (%d puan)[/color]" % [ev["name"], ev["points"]]
		"counter": return "[color=cyan]Karşı saldırı![/color]"
		"telegraph": return "[color=orange]Düşman güç topluyor…[/color]"
		"status": return "%s: %s (%d tur)" % [who.call(ev["on"]), EdinCombat.STATUS_NAMES.get(ev["status"], ev["status"]), ev["turns"]]
		"dot": return "%s: %s −%d" % [who.call(ev["on"]), EdinCombat.STATUS_NAMES.get(ev["status"], ev["status"]), ev["dmg"]]
		"heal": return "%s: [color=green]+%d can[/color]" % [who.call(ev["on"]), ev["amount"]]
		"stun": return "%s sersem, sırasını kaçırdı" % who.call(ev["on"])
		"flee": return "Kaçış " + ("başarılı" if ev["ok"] else "başarısız")
		"fatigue": return "[color=red]Yorgunluk başladı: hasar artıyor[/color]"
		"end":
			var w = {"player": "[color=green]ZAFER![/color]", "enemy": "[color=red]Yenildin…[/color]", "fled": "Kaçtın."}
			return w.get(ev["winner"], "")
	return ""
