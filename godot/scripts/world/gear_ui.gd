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
var pow_lbl: Label
var cmp_lbl: RichTextLabel
var totals_lbl: Label
var msg_lbl: Label
var smith_lbl: Label
var bag_lbl: Label
var b_equip: Button
var b_enh: Button
var b_rep: Button
var b_dis: Button
var b_best: Button
var b_junk: Button
var big: TextureRect
var doll: Control
var pv: EdinPreview = null
const SMITH_RANGE := 7.0
const ICONS := {"migfer": "y_migfer", "boyun": "y_boyun", "gogus": "y_gogus", "kanat": "kanat", "pence": "pence", "bacak": "y_bacak", "kuyruk": "y_kuyruk", "tilsim": "y_tilsim"}
const JUNK := ["gri", "yesil"]
const JUNK_T := "Sıradan ve kalitelileri parçala"

func setup(m) -> void:
	main = m; R = Rules.data
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := Panel.new(); dim.add_theme_stylebox_override("panel", EdinUi.panel("panel", 0.985)); dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(dim)
	var root := VBoxContainer.new(); root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 34; root.offset_top = 22; root.offset_right = -34; root.offset_bottom = -20
	root.add_theme_constant_override("separation", 10); add_child(root)
	var top := HBoxContainer.new(); root.add_child(top)
	top.add_child(EdinUi.label("EKİPMAN", 32, EdinUi.ALTIN, true))
	smith_lbl = EdinUi.label("", 19); smith_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL; smith_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; top.add_child(smith_lbl)
	var cp := EdinUi.button("Cepler", Vector2(130, 50), 20); cp.pressed.connect(func(): close(); main.explore.cepler.open()); cp.visible = main.descent == null; top.add_child(cp)
	var x := EdinUi.button("Kapat", Vector2(130, 50), 20); x.pressed.connect(close); top.add_child(x)
	# orta: ejderha ve yuvalar | çanta | ayrıntı
	var mid := HBoxContainer.new(); mid.size_flags_vertical = Control.SIZE_EXPAND_FILL; mid.add_theme_constant_override("separation", 20); root.add_child(mid)
	var left := HBoxContainer.new(); left.add_theme_constant_override("separation", 4); mid.add_child(left)
	var cols := []
	for i in 2: var c := VBoxContainer.new(); c.add_theme_constant_override("separation", 10); cols.append(c)
	left.add_child(cols[0]); var center := VBoxContainer.new(); left.add_child(center); left.add_child(cols[1])
	doll = Control.new(); doll.custom_minimum_size = Vector2(196, 330); doll.clip_contents = true; center.add_child(doll)
	b_best = EdinUi.button("En iyileri kuşan", Vector2(196, 56), 19); b_best.pressed.connect(_best); center.add_child(b_best)
	var order := ["migfer", "boyun", "gogus", "tilsim", "kanat", "pence", "bacak", "kuyruk"]; var k := 0
	for sid in order:
		if not R["gear"]["slots"].has(sid): continue
		var b := _cell(94); b.pressed.connect(_pick_slot.bind(sid)); cols[0 if k < 4 else 1].add_child(b); slot_btns[sid] = b; k += 1
	var bagbox := VBoxContainer.new(); bagbox.add_theme_constant_override("separation", 8); mid.add_child(bagbox)
	bag_lbl = EdinUi.label("", 20, EdinUi.ALTIN, true); bagbox.add_child(bag_lbl)
	bag_grid = GridContainer.new(); bag_grid.columns = 5; bag_grid.add_theme_constant_override("h_separation", 7); bag_grid.add_theme_constant_override("v_separation", 7); bagbox.add_child(bag_grid)
	var det := VBoxContainer.new(); det.size_flags_horizontal = Control.SIZE_EXPAND_FILL; det.add_theme_constant_override("separation", 7); mid.add_child(det)
	var hd := HBoxContainer.new(); hd.add_theme_constant_override("separation", 12); det.add_child(hd)
	big = TextureRect.new(); big.custom_minimum_size = Vector2(62, 62); big.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; big.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; hd.add_child(big)
	title_lbl = EdinUi.label("", 24); title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL; title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; hd.add_child(title_lbl)
	# açıklama kaydırılabilir; düğmeler her zaman görünür kalır (720 px yükseklikte de)
	var scroll := ScrollContainer.new(); scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; det.add_child(scroll)
	var txt := VBoxContainer.new(); txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL; scroll.add_child(txt)
	pow_lbl = EdinUi.label("", 19); pow_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; txt.add_child(pow_lbl)
	body_lbl = EdinUi.label("", 18); body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; txt.add_child(body_lbl)
	cmp_lbl = RichTextLabel.new(); cmp_lbl.bbcode_enabled = true; cmp_lbl.fit_content = true; cmp_lbl.scroll_active = false; cmp_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE; cmp_lbl.add_theme_font_override("normal_font", EdinUi.bold_font()); cmp_lbl.add_theme_font_size_override("normal_font_size", 18); txt.add_child(cmp_lbl)
	msg_lbl = EdinUi.label("", 18); msg_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; det.add_child(msg_lbl)
	b_equip = EdinUi.button("Kuşan", Vector2(300, 52), 21); b_equip.pressed.connect(_equip_toggle); det.add_child(b_equip)
	b_enh = EdinUi.button("Güçlendir", Vector2(300, 60), 17); b_enh.pressed.connect(_enhance); det.add_child(b_enh)
	var two := HBoxContainer.new(); two.add_theme_constant_override("separation", 8); det.add_child(two)
	b_rep = EdinUi.button("Tamir", Vector2(140, 58), 17); b_rep.pressed.connect(_repair); b_dis = EdinUi.button("Parçala", Vector2(140, 58), 17); b_dis.pressed.connect(_dismantle)
	for b in [b_rep, b_dis]: b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; two.add_child(b)
	for b in [b_equip, b_enh, b_rep, b_dis]: b.clip_text = true
	# alt: toplamlar ve toplu parçalama
	var foot := HBoxContainer.new(); foot.add_theme_constant_override("separation", 14); root.add_child(foot)
	totals_lbl = EdinUi.label("", 18, Color(0.95, 0.85, 0.65)); totals_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; totals_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL; foot.add_child(totals_lbl)
	b_junk = EdinUi.button(JUNK_T, Vector2(330, 50), 18); b_junk.pressed.connect(_junk); foot.add_child(b_junk)
	visible = false

## Simgeli eşya kutusu: yuva simgesi kalite renginde, altta seviye, üstte +güç, köşede "daha iyi" oku
func _cell(sz: float) -> Button:
	var b := Button.new(); b.custom_minimum_size = Vector2(sz, sz); b.focus_mode = Control.FOCUS_NONE; b.clip_contents = true
	var t := TextureRect.new(); t.name = "S"; t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; t.mouse_filter = Control.MOUSE_FILTER_IGNORE; t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var pad := sz * 0.17; t.offset_left = pad; t.offset_right = -pad; t.offset_top = pad * 0.65; t.offset_bottom = -pad * 1.35; b.add_child(t)
	for d in [["L", HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_BOTTOM, EdinUi.KREM], ["P", HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_TOP, EdinUi.ALTIN]]:
		var l := EdinUi.label("", 16, d[3]); l.name = d[0]; l.horizontal_alignment = d[1]; l.vertical_alignment = d[2]; l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); l.offset_left = 7; l.offset_right = -7; l.offset_top = 2; l.offset_bottom = -3; b.add_child(l)
	var u := TextureRect.new(); u.name = "U"; u.texture = EdinUi.icon("ok"); u.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; u.modulate = Color(0.45, 1.0, 0.45); u.mouse_filter = Control.MOUSE_FILTER_IGNORE; u.anchor_left = 1.0; u.anchor_right = 1.0; u.offset_left = -27; u.offset_right = -6; u.offset_top = 5; u.offset_bottom = 26; b.add_child(u)
	return b

func _fill(b: Button, it, slot: String, name_if_empty := "") -> void:
	var col := Color(0.42, 0.34, 0.26); var on := false
	if it != null: col = _qcol(it) if int(it["dur"]) > 0 else Color(0.95, 0.2, 0.18); on = it["uid"] == sel_uid
	b.get_node("S").texture = EdinUi.icon(ICONS[slot]) if slot != "" else null; b.get_node("S").modulate = col.lightened(0.35) if it != null else Color(0.55, 0.45, 0.36, 0.32)
	b.get_node("L").text = ("Kırık" if int(it["dur"]) <= 0 else "Sv %d" % int(it["level"])) if it != null else name_if_empty; b.get_node("L").modulate.a = 1.0 if it != null else 0.6
	b.get_node("P").text = "+%d" % int(it["plus"]) if it != null and int(it["plus"]) > 0 else ""; b.get_node("U").visible = it != null and name_if_empty == "" and EdinGear.is_upgrade(R, main.save, it)
	var st := StyleBoxFlat.new(); st.bg_color = Color(col.r * 0.30, col.g * 0.30, col.b * 0.30, 0.95) if it != null else Color(0.08, 0.055, 0.045, 0.8); st.border_color = Color(1.0, 0.92, 0.7) if on else (col if it != null else Color(col, 0.45)); st.set_border_width_all(4 if on else 2); st.set_corner_radius_all(9)
	if on or EdinGear.has_power(it): st.shadow_color = Color(col, 0.7); st.shadow_size = 7   # güçlü eşya hep parlar
	for n in ["normal", "hover", "pressed", "focus", "disabled"]: b.add_theme_stylebox_override(n, st)

# ---------------------------------------------------------------- aç / kapa
func open() -> void:
	visible = true; main.player.locked = true; msg_lbl.text = ""
	if pv == null and not main.fast: pv = EdinPreview.new(Vector2(330, 330)); doll.add_child(pv); pv.size = Vector2(330, 330); pv.position = Vector2(-67, 0)
	if pv: pv.show_creature(main.save["creature"]["id"]); pv.model.set_gear(R, main.save)
	refresh()

func close() -> void:
	visible = false; main.player.locked = false
	if pv: pv.queue_free(); pv = null   # kapalıyken çizim yükü kalmasın
	main.persist(); main._refresh_hud()

func _unhandled_key_input(e: InputEvent) -> void:
	if visible and e.pressed and not e.echo and e.keycode in [KEY_ESCAPE, KEY_I]:
		close(); get_viewport().set_input_as_handled()

func at_smith() -> bool:
	var p: Vector3 = main.player.global_position
	return p.distance_to(main.gate_pos) < SMITH_RANGE or p.distance_to(main.smith_pos) < SMITH_RANGE

# ---------------------------------------------------------------- çizim
func _qcol(it: Dictionary) -> Color:
	return Color(R["gear"]["qualities"][it["quality"]]["color"]).lightened(0.3 if it["quality"] == "kizil" else 0.0)   # koyu zeminde okunsun

func refresh() -> void:
	var save: Dictionary = main.save
	var g := EdinGear.ensure(save)
	smith_lbl.text = "Demirci burada: güçlendir · tamir · parçala" if at_smith() else "Demirci Kapı Avlusu'nda (güçlendirme, tamir, parçalama orada)"
	smith_lbl.add_theme_color_override("font_color", Color(0.6, 1.0, 0.6) if at_smith() else Color(0.8, 0.8, 0.8))
	for sid in slot_btns:
		var uid = g["equipped"].get(sid); _fill(slot_btns[sid], EdinGear.find(save, uid) if uid else null, sid, String(R["gear"]["slots"][sid]["name"]).split(" ")[0])
	for c in bag_grid.get_children(): c.queue_free()
	var bag := EdinGear.bag_items(save); var cap := int(R["gear"]["bagSlots"]); bag_lbl.text = "Çanta  %d / %d" % [bag.size(), cap]
	for i in maxi(cap, bag.size()):
		var b := _cell(81); _fill(b, bag[i] if i < bag.size() else null, bag[i]["slot"] if i < bag.size() else "")
		if i < bag.size(): b.pressed.connect(_pick.bind(bag[i]["uid"]))
		else: b.disabled = true
		bag_grid.add_child(b)
	b_best.disabled = not bag.any(func(it): return EdinGear.is_upgrade(R, save, it))
	b_junk.disabled = not at_smith() or not bag.any(func(it): return it["quality"] in JUNK and int(it.get("plus", 0)) == 0 and not EdinGear.is_upgrade(R, save, it))
	_refresh_detail()
	_refresh_totals()

func _refresh_detail() -> void:
	var save: Dictionary = main.save
	var it = EdinGear.find(save, sel_uid) if sel_uid != "" else null
	var smith := at_smith()
	for b in [b_equip, b_enh, b_rep, b_dis]: b.disabled = true
	pow_lbl.visible = EdinGear.has_power(it)
	if it == null:
		title_lbl.text = "Bir eşya seç"; title_lbl.add_theme_color_override("font_color", Color.WHITE)
		body_lbl.text = "Yuvaya ya da çantadaki eşyaya dokun. Yeşil ok, takılıdan daha iyi demektir."; cmp_lbl.text = ""; big.texture = null; big.visible = false
		return
	title_lbl.text = EdinGear.display_name(it); title_lbl.add_theme_color_override("font_color", _qcol(it))
	big.visible = true; big.texture = EdinUi.icon(ICONS[it["slot"]]); big.modulate = _qcol(it).lightened(0.3)
	if pow_lbl.visible:
		var pd: Dictionary = R["gear"]["powers"][it["guc"]]; pow_lbl.text = ("" if pd["name"] == it["name"] else pd["name"] + ": ") + EdinPowers.text(R, it["guc"]); pow_lbl.add_theme_color_override("font_color", Color(pd["color"]).lightened(0.2))
		if EdinGear.ensure(save)["equipped"].get(it["slot"]) == it["uid"] and not it["guc"] in EdinGear.active_powers(R, save): pow_lbl.text += "\n(Uykuda: aynı anda en çok %d güç çalışır.)" % int(R["gear"]["maxPowers"])
	body_lbl.text = "\n".join(EdinGear.describe(R, it))
	var equipped: bool = it["uid"] in EdinGear.ensure(save)["equipped"].values()
	b_equip.text = "Çıkar" if equipped else "Kuşan"; b_equip.disabled = false
	cmp_lbl.text = "" if equipped else _compare(it)
	if EdinGear.can_raise(save, it):
		var rcst := EdinGear.raise_cost(R, it); b_enh.text = "Seviye yükselt  %d → %d\n%d şekel · %d bronz" % [int(it["level"]), int(it["level"]) + 1, rcst["sekel"], rcst["bronz"]]; b_enh.disabled = not smith
	elif int(it["plus"]) < EdinGear.plus_cap(save):
		var c := EdinGear.enhance_cost(R, it)
		b_enh.text = "Güçlendir +%d  (şans %%%d)\n%d şekel · %d bronz%s" % [int(it["plus"]) + 1, int(EdinGear.enhance_chance(R, it) * 100), c["sekel"], c["bronz"], (" · %d lacivert" % c["lacivert"]) if c["lacivert"] > 0 else ""]
		b_enh.disabled = not smith
	else:
		b_enh.text = "Güçlendirme sınırı: +%d\n(ejderhanın seviyesi)" % EdinGear.plus_cap(save)
	var rc := EdinGear.repair_cost(R, it)
	b_rep.text = "Tamir\n%d şekel" % rc if rc > 0 else "Tamir\nsağlam"
	b_rep.disabled = not smith or rc <= 0
	var dm: Dictionary = R["gear"]["dismantle"][it["quality"]]
	var parts := []
	for m in dm: parts.append("%d %s" % [int(dm[m]), String(R["gear"]["materials"][m]["name"]).split(" ")[0].to_lower()])
	b_dis.text = "Parçala\n" + ", ".join(parts)
	b_dis.disabled = not smith or equipped

func _compare(it: Dictionary) -> String:
	var save: Dictionary = main.save
	var cur_uid = EdinGear.ensure(save)["equipped"].get(it["slot"])
	var cur = EdinGear.find(save, cur_uid) if cur_uid else null
	var a := EdinGear.item_stats(R, it)
	var b := EdinGear.item_stats(R, cur) if cur != null else {}
	var names: Dictionary = R["gear"]["statNames"]
	var lines := ["Takılıyla karşılaştırma" + (" (" + EdinGear.display_name(cur) + ")" if cur != null else " (yuva boş)") + ":"]
	for st in EdinGear.STATS:
		var d: float = float(a.get(st, 0.0)) - float(b.get(st, 0.0))
		if absf(d) >= 0.05: lines.append("[color=%s]  %s %s%.1f[/color]" % ["#8cf08a" if d > 0 else "#ff8a70", names[st], "+" if d > 0 else "−", absf(d)])
	if int(it["level"]) > int(save["creature"]["level"]): lines.append("[color=#ff8a70]Seviye %d gerekir.[/color]" % int(it["level"]))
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
	var np := EdinGear.active_powers(R, save).size(); if np > 0: sets.push_front("Güç %d / %d" % [np, int(R["gear"]["maxPowers"])])
	totals_lbl.text = "%s%s\n%d bronz parçası  ·  %d lacivert taş  ·  %d şekel" % ["  ·  ".join(parts) if not parts.is_empty() else "Takılı eşya yok", ("   |   " + "; ".join(sets)) if not sets.is_empty() else "", int(m.get("bronz", 0)), int(m.get("lacivert", 0)), int(save["sekel"])]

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
	if pv: pv.model.set_gear(R, main.save)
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
	var it = EdinGear.find(main.save, sel_uid)
	if it != null and EdinGear.can_raise(main.save, it):
		var u := EdinGear.raise(R, main.save, sel_uid); _say("Seviye %d oldu." % u["level"] if u["ok"] else u["error"], u["ok"])
		if u["ok"]: main.sfx("seviye")
		_after_change(); return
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

func _best() -> void:
	var n := EdinGear.equip_best(R, main.save); sel_uid = ""; _say("%d yuvaya daha iyi parça kuşandın." % n if n > 0 else "Zaten en iyileri takılı.", true); main.sfx("al"); _after_change()

var _sure := false
func _junk() -> void:
	if not _sure:   # geri alınamaz: ikinci dokunuş onaylar
		var n := EdinGear.bag_items(main.save).filter(func(it): return it["quality"] in JUNK and int(it.get("plus", 0)) == 0 and not EdinGear.is_upgrade(R, main.save, it)).size()
		_sure = true; b_junk.text = "Emin misin? %d eşya" % n; get_tree().create_timer(3.0).timeout.connect(func(): _sure = false; if is_instance_valid(b_junk): b_junk.text = JUNK_T); return
	_sure = false; b_junk.text = JUNK_T
	var r := EdinGear.dismantle_all(R, main.save, JUNK); var parts := []
	for m in r["materials"]: parts.append("%d %s" % [int(r["materials"][m]), R["gear"]["materials"][m]["name"].to_lower()])
	sel_uid = ""; _say("%d eşya parçalandı: %s" % [r["count"], ", ".join(parts)] if r["count"] > 0 else "Parçalanacak eşya yok.", r["count"] > 0); main.sfx("al"); _after_change()
