# Edin — Savaş arayüzü (kodla kurulur). Can çubukları, Kan Ateşi puanı, telgraf uyarısı, zincir ipuçları, hamle düğmeleri.
extends Control

signal choice(action: String, item_id: String)

var cb: EdinCombat
var p_bar: ProgressBar; var e_bar: ProgressBar
var p_lbl: Label; var e_lbl: Label; var pts_lbl: Label; var tele_lbl: Label; var hint_lbl: Label
var log_lbl: RichTextLabel
var buttons := {}
const KEYS := {"quick": KEY_1, "heavy": KEY_2, "guard": KEY_3, "finisher": KEY_4, "can_iksiri": KEY_5, "bandaj": KEY_6, "flee": KEY_7}

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var top := VBoxContainer.new(); top.position = Vector2(16, 90); top.custom_minimum_size = Vector2(380, 0); add_child(top)
	p_lbl = Label.new(); top.add_child(p_lbl)
	p_bar = _bar(Color(0.3, 0.8, 0.4)); top.add_child(p_bar)
	pts_lbl = Label.new(); top.add_child(pts_lbl)
	e_lbl = Label.new(); top.add_child(e_lbl)
	e_bar = _bar(Color(0.85, 0.3, 0.3)); top.add_child(e_bar)
	tele_lbl = Label.new(); tele_lbl.add_theme_color_override("font_color", Color(1, 0.5, 0.2)); tele_lbl.add_theme_font_size_override("font_size", 22); top.add_child(tele_lbl)
	hint_lbl = Label.new(); top.add_child(hint_lbl)
	log_lbl = RichTextLabel.new(); log_lbl.bbcode_enabled = true; log_lbl.scroll_following = true
	log_lbl.set_anchors_preset(Control.PRESET_TOP_RIGHT); log_lbl.position = Vector2(-436, 16); log_lbl.size = Vector2(420, 300)
	add_child(log_lbl)
	var row := HBoxContainer.new(); row.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	row.position = Vector2(-440, -70); add_child(row)
	for a in [["quick", "1 Hızlı"], ["heavy", "2 Ağır"], ["guard", "3 Savunma"], ["finisher", "4 Bitirici"],
			["can_iksiri", "5 Can iksiri"], ["bandaj", "6 Bandaj"], ["flee", "7 Kaç"], ["auto", "Boşluk: Oto"]]:
		var b := Button.new(); b.text = a[1]; b.custom_minimum_size = Vector2(108, 48)
		b.pressed.connect(_press.bind(a[0])); row.add_child(b); buttons[a[0]] = b
	visible = false

func _bar(c: Color) -> ProgressBar:
	var b := ProgressBar.new(); b.custom_minimum_size = Vector2(380, 18); b.show_percentage = false
	var sb := StyleBoxFlat.new(); sb.bg_color = c; b.add_theme_stylebox_override("fill", sb)
	return b

func _press(id: String) -> void:
	if id in ["can_iksiri", "bandaj"]: choice.emit("item", id)
	elif id == "auto": choice.emit("", "")
	else: choice.emit(id, "")

func _unhandled_key_input(e: InputEvent) -> void:
	if not visible or not e.pressed or e.echo: return
	if e.keycode == KEY_SPACE: _try("auto"); return
	for id in KEYS: if e.keycode == KEYS[id]: _try(id); return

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
	buttons["can_iksiri"].text = "5 Can iksiri (%d)" % int(b["belt"].get("can_iksiri", 0))
	buttons["bandaj"].text = "6 Bandaj (%d)" % int(b["belt"].get("bandaj", 0))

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
