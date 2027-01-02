# Edin — Cepler: savaşta ekranda duran dört iyileşme cebi ve onları düzenleme penceresi.
# Kurallar EdinCamp (doldurma, seçme) ve EdinField.use_item'dadır; burada yalnız ekran vardır.
extends Node

const LOOK := {"can_iksiri": ["iksir", Color(1.0, 0.42, 0.38)], "bandaj": ["bandaj", Color(0.98, 0.88, 0.70)], "panzehir": ["panzehir", Color(0.55, 0.95, 0.42)]}
const CURES := {"bandaj": ["kanama"], "panzehir": ["zehir", "yanik"]}
const SIZE := 82.0
const LOW_HP := 0.45   # bu canın altında önerilen cep parlar
var main
var ex                 # explore.gd
var R: Dictionary
var btns: Array[Button] = []
var shown: Array[String] = []   # cepte son görülen eşya: bitince yeri boşalmaz, "0" yazar

func setup(m, explore) -> void:
	main = m; ex = explore; R = Rules.data; var n: int = EdinCamp.pockets(R, main.save).size()
	for i in n:
		var b: Button = ex._round("", Color.WHITE, "" if main.touch else str(i + 1)); b.anchor_left = 1.0; b.anchor_right = 1.0; b.anchor_top = 1.0; b.anchor_bottom = 1.0
		b.offset_right = -24.0 - (n - 1 - i) * (SIZE + 6.0); b.offset_left = b.offset_right - SIZE; b.offset_top = -482.0; b.offset_bottom = b.offset_top + SIZE
		b.visible = false; ex.hud.add_child(b); b.tapped.connect(use.bind(i)); btns.append(b); shown.append("")

static func desc(R_: Dictionary, id: String) -> String:
	var p := int(round(str(R_["items"][id].get("heal", "0")).to_float() * 100))
	match id:
		"can_iksiri": return "Canın %%%d'ini hemen doldurur" % p
		"bandaj": return "Canın %%%d'unu yavaş yavaş doldurur, kanamayı durdurur" % (p * 3)
		"panzehir": return "Zehri ve yanığı siler, canın %%%d'unu doldurur" % p
		"donus_tableti": return "Savaş dışında seni hemen kapıya götürür"
	return ""

# ---------------------------------------------------------------- savaş ekranı
func sync(fighting: bool, cd: float) -> void:
	var on: bool = (fighting or main.descent != null) and main.title == null; var hint := suggestion() if fighting else ""; var lit := false
	var banned: bool = main.field_ctl != null and main.field_ctl.field.pw.et.has("iksir_yok"); var cep := EdinCamp.pockets(R, main.save)
	for i in btns.size():
		var b := btns[i]; b.visible = on; var p = main.save["belt"][i]
		if p: shown[i] = p["itemId"]
		elif cep[i] != "": shown[i] = cep[i]
		elif not fighting: shown[i] = ""
		if not on: continue
		var id := shown[i]; var n := int(p["count"]) if p else 0; var look: Array = LOOK.get(id, ["", Color.WHITE])
		b.icon_tex = EdinUi.icon(look[0]) if id != "" else null; b.tint = look[1]; b.badge = str(n) if id != "" else ""; b.dim = n <= 0 or banned; b.cd = cd if n > 0 else 0.0
		b.glow = 0.0
		if id == hint and n > 0 and cd <= 0.0 and not banned and not lit: lit = true; b.glow = 0.7 + 0.3 * sin(Time.get_ticks_msec() * 0.008)
		b.sync()

## Şu an en çok işe yarayacak eşya; gerek yoksa "" (o cep parlar)
func suggestion() -> String:
	var pl = main.field_ctl.field.player
	if pl == null: return ""
	for id in CURES: if _has_status(pl, CURES[id]) and EdinCamp.belt_count(main.save, id) > 0: return id
	if pl["hp"] >= pl["maxHp"] * LOW_HP: return ""
	for id in ["can_iksiri", "bandaj", "panzehir"]: if EdinCamp.belt_count(main.save, id) > 0: return id
	return ""

func _has_status(pl: Dictionary, ids: Array) -> bool: return pl["statuses"].any(func(s): return s["id"] in ids)

func use(i: int) -> void:
	if ex.menu != null: return
	var p = main.save["belt"][i]
	if not main.field_ctl.in_fight(): ex.say("Burada yalnız savaşta iksir içilir.", Color(1, 0.75, 0.5)); return
	if main.field_ctl.field.pw.et.has("iksir_yok"): ex.say("İksirlerini kapıda bıraktın.", Color(1, 0.75, 0.5)); return
	if not p: ex.say("Bu cep boş. Ruh Kapısı'nda doldur.", Color(1, 0.75, 0.5)); return
	var pl: Dictionary = main.field_ctl.field.player
	if pl["hp"] >= pl["maxHp"] and not _has_status(pl, CURES.get(p["itemId"], [])): ex.say("Canın zaten dolu.", EdinUi.KREM); return
	ex.drink(p["itemId"], i); main.field_ctl.rehber.did("cep")

# ---------------------------------------------------------------- düzenleme penceresi
## Cepler yalnız güvenli avluda değişir: Ruh Kapısı, demirci ya da tezgâh başı (world.js: atGate)
func can_edit() -> bool:
	return main.descent == null and (main.field_ctl.gear_ui.at_smith() or (ex.near != null and ex.near["kind"] == "shop")) and not main.field_ctl.busy_fighting()

func open(sel := 0, back := Callable(), editable := can_edit()) -> void:
	if editable: EdinCamp.fill_belt(R, main.save)
	var cep := EdinCamp.pockets(R, main.save); var belt: Array = main.save["belt"]
	var v: VBoxContainer = ex.open_window("CEPLER", Vector2(860, 550))
	v.add_child(EdinUi.label("Bir cebe dokun, sonra içine ne koyacağını seç." if editable else "Ceplerini Ruh Kapısı'nda değiştirebilirsin.", 20, EdinUi.KREM if editable else EdinUi.SOLUK))
	var row := HBoxContainer.new(); row.alignment = BoxContainer.ALIGNMENT_CENTER; row.add_theme_constant_override("separation", 16); v.add_child(row)
	for i in belt.size():
		var id: String = belt[i]["itemId"] if belt[i] else cep[i]; row.add_child(_tile(i, id, int(belt[i]["count"]) if belt[i] else 0, editable and i == sel, open.bind(i, back, editable)))
	for id in EdinCamp.pocket_items(R):
		var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 14); v.add_child(h); h.add_child(_icon(id, 54.0))
		var c := VBoxContainer.new(); c.size_flags_horizontal = Control.SIZE_EXPAND_FILL; c.add_theme_constant_override("separation", 0); h.add_child(c)
		c.add_child(EdinUi.label("%s   (çantada %d, cebe %d sığar)" % [R["items"][id]["name"], int(main.save["bag"].get(id, 0)), int(R["items"][id].get("pocketStack", 1))], 20)); c.add_child(EdinUi.label(desc(R, id), 17, EdinUi.SOLUK))
		var now: String = belt[sel]["itemId"] if belt[sel] else cep[sel]; var b := EdinUi.button("Seçili" if now == id and editable else "Cebe koy", Vector2(150, 54), 20); b.disabled = not editable or now == id; h.add_child(b); b.pressed.connect(_put.bind(sel, id, back))
	if back.is_valid(): var g := EdinUi.button("Geri", Vector2(160, 52), 20); g.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; g.pressed.connect(back); v.add_child(g)

func _put(i: int, id: String, back: Callable) -> void:
	EdinCamp.set_pocket(R, main.save, i, id); main.persist(); main._refresh_hud(); open(i, back, true); main.sfx("al")
	if EdinCamp.belt_count(main.save, id) == 0 or main.save["belt"][i] == null: ex.say("Cep ayrıldı. %s alınca dolar." % R["items"][id]["name"], EdinUi.KREM)

func _icon(id: String, sz: float) -> TextureRect:
	var t := TextureRect.new(); t.custom_minimum_size = Vector2(sz, sz); t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if LOOK.has(id): t.texture = EdinUi.icon(LOOK[id][0]); t.modulate = LOOK[id][1]
	return t

func _tile(i: int, id: String, n: int, on: bool, f: Callable) -> Button:
	var b := Button.new(); b.custom_minimum_size = Vector2(150, 124); b.focus_mode = Control.FOCUS_NONE; b.pressed.connect(f)
	var st := StyleBoxFlat.new(); st.bg_color = Color(0.08, 0.055, 0.045, 0.85); st.border_color = Color(1.0, 0.92, 0.7) if on else Color(0.55, 0.42, 0.28, 0.8); st.set_border_width_all(4 if on else 2); st.set_corner_radius_all(10)
	if on: st.shadow_color = Color(1.0, 0.8, 0.45, 0.45); st.shadow_size = 8
	for s in ["normal", "hover", "pressed", "focus", "disabled"]: b.add_theme_stylebox_override(s, st)
	var t := _icon(id, 0.0); t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); t.offset_top = 10; t.offset_bottom = -38; t.modulate.a = 1.0 if n > 0 else 0.35; b.add_child(t)
	var l := EdinUi.label("%d. cep: %s" % [i + 1, str(n) if id != "" else "boş"], 18, EdinUi.KREM if n > 0 else EdinUi.SOLUK); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM; l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); l.offset_bottom = -7; b.add_child(l)
	return b
