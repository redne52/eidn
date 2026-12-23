# Edin — Ekipman ekranı (Adım 4): 8 yuva, çanta, eşya ayrıntısı ve takılıyla karşılaştırma, toplam bonuslar,
# set durumu, malzemeler. Demirci (güçlendir, tamir, parçala) yalnız Kapı Avlusu'nda. Kurallar EdinGear'da.
# Aç/kapa: "Çanta" düğmesi ya da I tuşu; Esc kapatır. Savaş sırasında açılmaz.
extends Control

var main
var R: Dictionary
var sel_uid := ""
var slot_btns := {}
var bag_grid: GridContainer
var title_lbl: Label
var body_lbl: Label
var cmp_lbl: Label
var totals_lbl: Label
var msg_lbl: Label
var smith_lbl: Label
var b_equip: Button
var b_enh: Button
var b_rep: Button
var b_dis: Button
const SMITH_RANGE := 7.0

func setup(m) -> void:
	main = m; R = Rules.data
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := Panel.new(); dim.add_theme_stylebox_override("panel", EdinUi.panel("panel", 0.97)); dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(dim)
	var root := VBoxContainer.new(); root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 30; root.offset_top = 22; root.offset_right = -30; root.offset_bottom = -20
	root.add_theme_constant_override("separation", 8); add_child(root)
	# başlık satırı
	var top := HBoxContainer.new(); root.add_child(top)
	var t := Label.new(); t.text = "EKİPMAN"; t.add_theme_font_override("font", EdinUi.title_font()); t.add_theme_font_size_override("font_size", 28); t.add_theme_color_override("font_color", Color(0.95, 0.8, 0.5)); top.add_child(t)
	smith_lbl = Label.new(); smith_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL; smith_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	smith_lbl.add_theme_font_size_override("font_size", 18); top.add_child(smith_lbl)
	var x := _btn("Kapat  ×", Vector2(150, 48), 20); x.pressed.connect(close); top.add_child(x)
	# orta: yuvalar | çanta | ayrıntı
	var mid := HBoxContainer.new(); mid.size_flags_vertical = Control.SIZE_EXPAND_FILL; mid.add_theme_constant_override("separation", 16); root.add_child(mid)
	var slots := GridContainer.new(); slots.columns = 2; slots.add_theme_constant_override("h_separation", 8); slots.add_theme_constant_override("v_separation", 8)
	mid.add_child(slots)
	for sid in R["gear"]["slots"]:
		var b := _btn("", Vector2(190, 70), 15); b.pressed.connect(_pick_slot.bind(sid)); slots.add_child(b); slot_btns[sid] = b
	var bagbox := VBoxContainer.new(); mid.add_child(bagbox)
	var bl := Label.new(); bl.text = "Çanta"; bl.add_theme_font_size_override("font_size", 18); bagbox.add_child(bl)
	bag_grid = GridContainer.new(); bag_grid.columns = 4; bag_grid.add_theme_constant_override("h_separation", 6); bag_grid.add_theme_constant_override("v_separation", 6)
	bagbox.add_child(bag_grid)
	var det := VBoxContainer.new(); det.size_flags_horizontal = Control.SIZE_EXPAND_FILL; det.add_theme_constant_override("separation", 6); mid.add_child(det)
	title_lbl = Label.new(); title_lbl.add_theme_font_size_override("font_size", 22); title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; det.add_child(title_lbl)
	# açıklama kaydırılabilir; düğmeler her zaman görünür kalır (720 px yükseklikte de)
	var scroll := ScrollContainer.new(); scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; det.add_child(scroll)
	var txt := VBoxContainer.new(); txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL; scroll.add_child(txt)
	body_lbl = Label.new(); body_lbl.add_theme_font_size_override("font_size", 16); body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; txt.add_child(body_lbl)
	cmp_lbl = Label.new(); cmp_lbl.add_theme_font_size_override("font_size", 15); cmp_lbl.add_theme_color_override("font_color", Color(0.8, 0.85, 0.9)); cmp_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; txt.add_child(cmp_lbl)
	var acts := GridContainer.new(); acts.columns = 1; acts.add_theme_constant_override("h_separation", 8); acts.add_theme_constant_override("v_separation", 8); det.add_child(acts)
	b_equip = _btn("Kuşan", Vector2(330, 46), 18); b_equip.pressed.connect(_equip_toggle); acts.add_child(b_equip)
	b_enh = _btn("Güçlendir", Vector2(330, 46), 15); b_enh.pressed.connect(_enhance); acts.add_child(b_enh)
	b_rep = _btn("Tamir", Vector2(330, 46), 15); b_rep.pressed.connect(_repair); acts.add_child(b_rep)
	b_dis = _btn("Parçala", Vector2(330, 46), 15); b_dis.pressed.connect(_dismantle); acts.add_child(b_dis)
	for b in [b_equip, b_enh, b_rep, b_dis]: _style(b, Color(0.85, 0.68, 0.4))
	msg_lbl = Label.new(); msg_lbl.add_theme_font_size_override("font_size", 17); msg_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; det.add_child(msg_lbl)
	# alt: toplamlar
	totals_lbl = Label.new(); totals_lbl.add_theme_font_size_override("font_size", 16); totals_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	totals_lbl.add_theme_color_override("font_color", Color(0.95, 0.85, 0.65)); root.add_child(totals_lbl)
	visible = false

func _btn(text: String, size: Vector2, font: int) -> Button:
	var b := Button.new(); b.text = text; b.custom_minimum_size = size; b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", font); b.clip_text = true
	return b

func _style(b: Button, col: Color, filled := false) -> void:
	var st := StyleBoxFlat.new(); st.bg_color = Color(col.r, col.g, col.b, 0.28) if filled else Color(0.1, 0.08, 0.07, 0.9)
	st.border_color = col; st.set_border_width_all(3); st.set_corner_radius_all(6)
	for n in ["normal", "hover", "pressed", "focus"]: b.add_theme_stylebox_override(n, st)
	var ds: StyleBoxFlat = st.duplicate(); ds.border_color = Color(col.r, col.g, col.b, 0.35); ds.bg_color = Color(0.1, 0.08, 0.07, 0.6)
	b.add_theme_stylebox_override("disabled", ds)

# ---------------------------------------------------------------- aç / kapa
func open() -> void:
	visible = true; main.player.locked = true; msg_lbl.text = ""
	refresh()

func close() -> void:
	visible = false; main.player.locked = false
	main.persist(); main._refresh_hud()

func _unhandled_key_input(e: InputEvent) -> void:
	if visible and e.pressed and not e.echo and e.keycode in [KEY_ESCAPE, KEY_I]:
		close(); get_viewport().set_input_as_handled()

func at_smith() -> bool:
	var p: Vector3 = main.player.global_position
	return p.distance_to(main.gate_pos) < SMITH_RANGE or p.distance_to(main.smith_pos) < SMITH_RANGE

# ---------------------------------------------------------------- çizim
func _qcol(it: Dictionary) -> Color:
	return Color(R["gear"]["qualities"][it["quality"]]["color"])

func refresh() -> void:
	var save: Dictionary = main.save
	var g := EdinGear.ensure(save)
	smith_lbl.text = "Demirci burada: güçlendir · tamir · parçala" if at_smith() else "Demirci Kapı Avlusu'nda (güçlendirme, tamir, parçalama orada)"
	smith_lbl.add_theme_color_override("font_color", Color(0.6, 1.0, 0.6) if at_smith() else Color(0.8, 0.8, 0.8))
	for sid in slot_btns:
		var b: Button = slot_btns[sid]
		var uid = g["equipped"].get(sid)
		var it = EdinGear.find(save, uid) if uid else null
		if it != null:
			b.text = "%s\n%s" % [R["gear"]["slots"][sid]["name"], EdinGear.display_name(it)]
			_style(b, _qcol(it) if int(it["dur"]) > 0 else Color(0.9, 0.2, 0.2), it["uid"] == sel_uid)
		else:
			b.text = "%s\n— boş —" % R["gear"]["slots"][sid]["name"]
			_style(b, Color(0.35, 0.3, 0.28))
	for c in bag_grid.get_children(): c.queue_free()
	var bag := EdinGear.bag_items(save)
	for i in int(R["gear"]["bagSlots"]):
		var b := _btn("", Vector2(112, 58), 13)
		if i < bag.size():
			var it: Dictionary = bag[i]
			b.text = "%s\nSv %d%s" % [it["name"], int(it["level"]), (" +%d" % int(it["plus"])) if int(it["plus"]) > 0 else ""]
			_style(b, _qcol(it) if int(it["dur"]) > 0 else Color(0.9, 0.2, 0.2), it["uid"] == sel_uid)
			b.pressed.connect(_pick.bind(it["uid"]))
		else:
			_style(b, Color(0.22, 0.2, 0.19)); b.disabled = true
		bag_grid.add_child(b)
	_refresh_detail()
	_refresh_totals()

func _refresh_detail() -> void:
	var save: Dictionary = main.save
	var it = EdinGear.find(save, sel_uid) if sel_uid != "" else null
	var smith := at_smith()
	for b in [b_equip, b_enh, b_rep, b_dis]: b.disabled = true
	if it == null:
		title_lbl.text = "Bir eşya seç"; title_lbl.add_theme_color_override("font_color", Color.WHITE)
		body_lbl.text = "Yuvaya ya da çantadaki eşyaya dokun."; cmp_lbl.text = ""
		return
	title_lbl.text = EdinGear.display_name(it); title_lbl.add_theme_color_override("font_color", _qcol(it))
	body_lbl.text = "\n".join(EdinGear.describe(R, it))
	var equipped: bool = it["uid"] in EdinGear.ensure(save)["equipped"].values()
	b_equip.text = "Çıkar" if equipped else "Kuşan"; b_equip.disabled = false
	cmp_lbl.text = "" if equipped else _compare(it)
	if int(it["plus"]) < EdinGear.plus_cap(save):
		var c := EdinGear.enhance_cost(R, it)
		b_enh.text = "Güçlendir +%d · %d şekel · %d bronz%s · %%%d" % [int(it["plus"]) + 1, c["sekel"], c["bronz"], (" · %d lacivert" % c["lacivert"]) if c["lacivert"] > 0 else "", int(EdinGear.enhance_chance(R, it) * 100)]
		b_enh.disabled = not smith
	else:
		b_enh.text = "Güçlendir (en fazla +%d: ejderhanın seviyesi)" % EdinGear.plus_cap(save)
	var rc := EdinGear.repair_cost(R, it)
	b_rep.text = "Tamir   (%d şekel)" % rc if rc > 0 else "Tamir   (sağlam)"
	b_rep.disabled = not smith or rc <= 0
	var dm: Dictionary = R["gear"]["dismantle"][it["quality"]]
	var parts := []
	for m in dm: parts.append("%d %s" % [int(dm[m]), R["gear"]["materials"][m]["name"].to_lower()])
	b_dis.text = "Parçala → " + ", ".join(parts)
	b_dis.disabled = not smith or equipped

func _compare(it: Dictionary) -> String:
	var save: Dictionary = main.save
	var cur_uid = EdinGear.ensure(save)["equipped"].get(it["slot"])
	var cur = EdinGear.find(save, cur_uid) if cur_uid else null
	var a := EdinGear.item_stats(R, it)
	var b := EdinGear.item_stats(R, cur) if cur != null else {}
	var names: Dictionary = R["gear"]["statNames"]
	var lines := ["Takılıyla karşılaştırma" + (" (" + cur["name"] + ")" if cur != null else " (yuva boş)") + ":"]
	for st in EdinGear.STATS:
		var d: float = float(a.get(st, 0.0)) - float(b.get(st, 0.0))
		if absf(d) >= 0.05: lines.append("  %s %s%.1f" % [names[st], "+" if d > 0 else "−", absf(d)])
	if int(it["level"]) > int(save["creature"]["level"]): lines.append("  Seviye %d gerekir." % int(it["level"]))
	return "\n".join(lines)

func _refresh_totals() -> void:
	var save: Dictionary = main.save
	var t := EdinGear.totals(R, save)
	var names: Dictionary = R["gear"]["statNames"]
	var parts := []
	for st in EdinGear.STATS: if t["stats"][st] > 0.0: parts.append("%s +%.1f" % [names[st], t["stats"][st]])
	var sets := []
	var ss := EdinGear.set_state(R, save)
	for sid in ss:
		sets.append("%s %d parça%s%s" % [R["gear"]["sets"][sid]["name"], ss[sid]["count"], (" (%d'lü bonus)" % ss[sid]["tier"]) if ss[sid]["tier"] > 0 else "", " — karışık, zayıf" if ss[sid]["mult"] < 1.0 else ""])
	var m: Dictionary = EdinGear.ensure(save)["materials"]
	totals_lbl.text = "Ekipman bonusu: %s%s\nMalzeme: %d bronz parçası · %d lacivert taş · %d şekel   ·   Çanta %d / %d" % [
		", ".join(parts) if not parts.is_empty() else "yok", ("   ·   Set: " + "; ".join(sets)) if not sets.is_empty() else "",
		int(m.get("bronz", 0)), int(m.get("lacivert", 0)), int(save["sekel"]), EdinGear.bag_items(save).size(), int(R["gear"]["bagSlots"])]

# ---------------------------------------------------------------- eylemler
func _pick(uid: String) -> void:
	sel_uid = uid; msg_lbl.text = ""; refresh()

func _pick_slot(sid: String) -> void:
	var uid = EdinGear.ensure(main.save)["equipped"].get(sid)
	sel_uid = uid if uid else ""; msg_lbl.text = ""; refresh()

func _say(text: String, ok := true) -> void:
	msg_lbl.text = text; msg_lbl.add_theme_color_override("font_color", Color(0.6, 1.0, 0.6) if ok else Color(1.0, 0.55, 0.45))

func _after_change() -> void:
	var save: Dictionary = main.save
	save["creature"]["hp"] = min(float(save["creature"]["hp"]), main.fr.max_hp(save))
	main.persist(); main._refresh_hud()
	if main.has_method("refresh_gear_visuals"): main.refresh_gear_visuals()
	refresh()

func _equip_toggle() -> void:
	var save: Dictionary = main.save
	var it = EdinGear.find(save, sel_uid)
	if it == null: return
	var err: String
	if it["uid"] in EdinGear.ensure(save)["equipped"].values(): err = EdinGear.unequip(R, save, it["slot"])
	else: err = EdinGear.equip(R, save, it["uid"])
	_say(err if err != "" else "Tamam.", err == "")
	_after_change()

func _enhance() -> void:
	var r := EdinGear.enhance(R, main.save, sel_uid, main.rng)
	if not r["ok"]: _say(r["error"], false)
	elif r["success"]: _say("Güçlendirme başarılı: +%d" % int(r["plus"]))
	else: _say("Güçlendirme tutmadı. Malzeme ve şekel gitti, eşya sağlam.", false)
	_after_change()

func _repair() -> void:
	var r := EdinGear.repair(R, main.save, sel_uid)
	_say("Tamir edildi (%d şekel)." % r["cost"] if r["ok"] else r["error"], r["ok"])
	_after_change()

func _dismantle() -> void:
	var it = EdinGear.find(main.save, sel_uid)
	var r := EdinGear.dismantle(R, main.save, sel_uid)
	if r["ok"]:
		var parts := []
		for m in r["materials"]: parts.append("%d %s" % [int(r["materials"][m]), R["gear"]["materials"][m]["name"].to_lower()])
		_say("%s parçalandı: %s" % [it["name"], ", ".join(parts)]); sel_uid = ""
	else: _say(r["error"], false)
	_after_change()
