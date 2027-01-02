# Edin — Ruh Kapısı ekranları: ruh çekirdeği açma, bekleyen sonuçlar, kadro (Kan Bağları), bölge yolculuğu, canavar defteri.
# Kurallar EdinCores ve EdinCamp'tadır (saf); burada yalnız ekran ve kayıt çağrıları vardır.
extends Node

const GRADE := {"C": Color(0.80, 0.76, 0.68), "B": Color(0.40, 0.72, 1.0), "A": Color(0.80, 0.50, 1.0), "S": Color(1.0, 0.78, 0.25)}
const WHY := {"kapi": "Bunu yalnız Ruh Kapısı'nda yapabilirsin.", "yetersiz": "Yeterli çekirdek yok.", "sekel": "Şekelin yetmiyor.", "max": "Çanta en büyük hâlinde.", "aktif": "Birlikte yürüdüğün yaratık bırakılamaz.", "yok": "Bulunamadı.", "cozuldu": "Bu sonuç zaten kullanıldı."}
var main
var ex           # explore.gd (pencere ve bildirim)
var cores: EdinCores
var R: Dictionary
var opening := false

func setup(m, explore) -> void: main = m; ex = explore; R = Rules.data; cores = EdinCores.new(R, m.fr)

func _op() -> String: return "g%d-%d" % [int(Time.get_unix_time_from_system()), randi() % 1000000]
func _name(id: String) -> String: return R["creatures"][id]["name"]
func _saved() -> void: main.persist(); main._refresh_hud()

func _row(v: Container, sep := 14) -> HBoxContainer: var h := HBoxContainer.new(); h.add_theme_constant_override("separation", sep); v.add_child(h); return h
func _btn(parent: Container, t: String, w: float, f: Callable, on := true, h := 54.0, font := 20) -> Button:
	var b := EdinUi.button(t, Vector2(w, h), font); b.disabled = not on; b.pressed.connect(f); parent.add_child(b); return b
func _wrap(t: String, size: int, col: Color) -> Label:
	var l := EdinUi.label(t, size, col); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; return l
func _scroll(v: Container) -> VBoxContainer:
	var s := ScrollContainer.new(); s.size_flags_vertical = Control.SIZE_EXPAND_FILL; s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; v.add_child(s)
	var c := VBoxContainer.new(); c.size_flags_horizontal = Control.SIZE_EXPAND_FILL; c.add_theme_constant_override("separation", 10); s.add_child(c); return c

# ---------------------------------------------------------------- ana menü
func open_gate() -> void:
	var s: Dictionary = main.save; var v: VBoxContainer = ex.open_window("RUH KAPISI", Vector2(760, 580))
	v.add_child(_wrap("Burada güvendesin. Taşıdığın öz yatırıldı, canın dolu.", 19, EdinUi.SOLUK))
	var n: int = cores.bag_total(s) + cores.depot_total(s); var p: int = cores.pending(s).size()
	var deep := EdinDescent.unlocked(R, s); var rec := EdinDescent.record(s)
	var kr := _row(v, 14); _btn(kr, "Yedi Kat'a in" + ("   Rekor: %d" % rec if rec > 0 else "") if deep else "Yedi Kat   (önce Laḫmu'yu yen)", 400, open_descent, deep, 76, 27 if deep else 21); _btn(kr, "%s bağlı" % EdinAg.it.es["ad"] if EdinAg.it and EdinAg.it.bagli() else "Arkadaşınla in", 276, func(): ex.birlik_ui.open(), true, 76, 24)
	for pair in [[["Me Levhaları", open_me, deep], ["Ruh çekirdekleri (%d)" % n + (" ·  %d sonuç" % p if p > 0 else ""), open_cores, true]], [["Kan bağları (%d / %d)" % [s["roster"].size(), int(R["soulCores"]["rosterMax"])], open_roster, true], ["Yolculuk", open_travel, true]]]:
		var h := _row(v, 14); for x in pair: _btn(h, x[0], 338, x[1], x[2], 72, 22)
	var ls := EdinScribe.ensure(s); var lo := EdinScribe.unlocked(R, s); var lr := _row(v, 14)
	_btn(lr, "Kâtibin Listesi" + ("   sandık hazır" if ls["sandik"] > 0 else "   %d / %d" % [EdinScribe.done_count(s), ls["avlar"].size()]) if lo else "Kâtibin Listesi   (Seviye %d)" % int(R["liste"]["minSeviye"]), 338, open_list, lo, 72, 22); _btn(lr, "Canavar defteri", 338, open_book, true, 72, 22)
	_btn(v, "Cepler   %d / %d dolu" % [s["belt"].filter(func(x): return x != null).size(), EdinCamp.pockets(R, s).size()], 690, func(): ex.cepler.open(0, open_gate, true), true, 64, 22)

# ---------------------------------------------------------------- Kâtibin Listesi ve kan davaları
func open_list() -> void:
	main.today(); var s: Dictionary = main.save; var l := EdinScribe.ensure(s); var v: VBoxContainer = ex.open_window("KÂTİBİN LİSTESİ", Vector2(900, 640)); var c := _scroll(v); var r := EdinScribe.reward(R, s)
	c.add_child(EdinUi.label("Bugün", 24, EdinUi.ALTIN, true))
	for a in l["avlar"]:
		var d := EdinScribe.done(a); _line(c, EdinUi.monster_name(EdinScribe.text(R, a)), "Bitti ✓" if d else "%d / %d" % [int(a["n"]), int(a["sayi"])], EdinUi.SOLUK if d else EdinUi.KREM, Color(0.6, 0.95, 0.55) if d else EdinUi.RUH)
	c.add_child(_wrap("Her av +%d öz, +%d şekel. Üçü bitince Destansı ya da Efsanevi bir eşya sandığı." % [r["oz"], r["sekel"]], 18, EdinUi.SOLUK))
	if l["sandik"] > 0: _btn(c, "Sandığı aç" + (" (%d)" % l["sandik"] if l["sandik"] > 1 else ""), 300, _open_list_chest, true, 60, 22).size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	c.add_child(EdinUi.label("Bu hafta", 24, EdinUi.ALTIN, true)); var h = l["haftalik"]; var H: Dictionary = R["liste"]["haftalik"]
	if h == null: c.add_child(_wrap("İlk patronunu yenince burada her hafta güçlenmiş bir patron çıkar.", 20, EdinUi.SOLUK))
	else:
		_line(c, "%s, %s" % [ex.weekly_name(h), EdinKiyiWorld.zone_view(h["yer"])["ad"]], "Bitti ✓" if h["bitti"] else ("Seni bekliyor" if EdinCamp.boss_left(s, h["id"], h["mini"]) <= 0.0 else "%d dk sonra döner" % ceili(EdinCamp.boss_left(s, h["id"], h["mini"]) / 60.0)), EdinUi.SOLUK if h["bitti"] else EdinUi.KREM, Color(0.6, 0.95, 0.55) if h["bitti"] else EdinUi.RUH)
		c.add_child(_wrap("%s Yenince en az Efsanevi eşya, +%d öz, +%d şekel." % [H["kurallar"][h["kural"]]["text"], r["oz"] * int(H["ozKat"]), r["sekel"] * int(H["sekelKat"])], 18, EdinUi.SOLUK))
	c.add_child(EdinUi.label("Kan davaları", 24, Color(1.0, 0.45, 0.38), true)); var any := false
	for z in R["zones"]:
		var f = EdinFeud.of(s, z["id"]); if f == null: continue
		any = true; _line(c, "%s, %s" % [EdinUi.monster_name(EdinFeud.title(R, f)), EdinKiyiWorld.zone_view(z["id"])["ad"]], "%d özün onda" % int(f["oz"]) if f["oz"] > 0 else "Seni arıyor", EdinUi.KREM, Color(1.0, 0.55, 0.48))
	if not any: c.add_child(_wrap("Şu an seni yenip kaçan bir canavar yok." + (" Alınan intikam: %d" % EdinFeud.ensure(s)["alinan"] if EdinFeud.ensure(s)["alinan"] > 0 else ""), 20, EdinUi.SOLUK))
	var b := _row(v); b.alignment = BoxContainer.ALIGNMENT_CENTER; _btn(b, "Geri", 160, open_gate)

func _line(c: Container, a: String, b: String, ca: Color, cb: Color) -> void: var h := _row(c, 12); h.add_child(_wrap(a, 21, ca)); h.add_child(EdinUi.label(b, 20, cb))

func _open_list_chest() -> void:
	var r := EdinScribe.open_chest(R, main.save, main.rng)
	if r.has("why"): ex.say(r["why"], Color(1, 0.7, 0.5)); return
	_saved(); main.sfx("seviye"); main.buzz(50); open_list(); ex.say("%s, +%d bronz" % [EdinGear.display_name(r["item"]), r["bronz"]], Color(R["gear"]["qualities"][r["item"]["quality"]]["color"]).lightened(0.2), 4.0)

# ---------------------------------------------------------------- Yedi Kat ve Me Levhaları
func open_descent() -> void:
	var s: Dictionary = main.save; var d := EdinDescent.ensure(s); var v: VBoxContainer = ex.open_window("YEDİ KAT", Vector2(720, 560))
	v.add_child(_wrap("Her kapıda bir kut alır, bir şey bırakırsın. İstediğin kapıdan özünle yukarı çıkabilirsin; düşersen özün yarısı kalır. Bıraktıkların iniş bitince geri gelir.", 21, EdinUi.KREM))
	v.add_child(EdinUi.label("Rekorun: %d. kat" % int(d["rekor"]) if int(d["rekor"]) > 0 else "Henüz hiç inmedin.", 21, EdinUi.ALTIN))
	_btn(v, "Haftanın İnişi", 560, func(): ex.hafta_ui.open(), true, 66, 25).size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var steps: Array = d["basamak"].map(func(x): return int(x)); steps.sort(); var c := _scroll(v); steps.reverse()
	for k in steps: var b := _btn(c, "%d. kattan başla%s" % [k, "" if k == 1 else "  (%d kut seçerek)" % int(R["inis"]["baslangicKut"])], 560, _descend.bind(k), true, 62, 23); b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var f := _row(v); f.alignment = BoxContainer.ALIGNMENT_CENTER; _btn(f, "Geri", 160, open_gate)

func _descend(k: int) -> void: ex.close_window(); main.start_descent(k)

func open_me() -> void:
	var s: Dictionary = main.save; var m := EdinMe.ensure(s); var v: VBoxContainer = ex.open_window("ME LEVHALARI", Vector2(1120, 650)); var n := EdinMe.slots(R, s); var nx := EdinMe.next_slot(R, s)
	var top := _row(v, 26); top.add_child(EdinUi.label("Öz: %d" % int(m["oz"]), 24, EdinUi.RUH)); top.add_child(EdinUi.label("Takılı: %d / %d" % [m["takili"].size(), n], 24, EdinUi.ALTIN))
	if nx > 0: top.add_child(EdinUi.label("Sonraki yuva: Yedi Kat'ta %d. katı geç" % nx, 19, EdinUi.SOLUK))
	if int(s["creature"]["level"]) < int(R["meta"]["maxLevel"]): v.add_child(_wrap("%d. seviyeye ulaşınca yatırdığın öz levhalara akar." % int(R["meta"]["maxLevel"]), 19, EdinUi.SOLUK))
	var g := GridContainer.new(); g.columns = 2; g.add_theme_constant_override("h_separation", 12); g.add_theme_constant_override("v_separation", 10); _scroll(v).add_child(g)
	for id in R["me"]["levhalar"]: _tablet(g, id)
	var f := _row(v); f.alignment = BoxContainer.ALIGNMENT_CENTER; _btn(f, "Geri", 160, open_gate)

func _tablet(g: Container, id: String) -> void:
	var s: Dictionary = main.save; var L: Dictionary = R["me"]["levhalar"][id]; var lv := EdinMe.level(s, id); var on: bool = id in s["me"]["takili"]; var col := Color(L["color"]); var why := EdinMe.why_not(R, s, id); var top := lv >= int(R["me"]["maxLevel"])
	var p := PanelContainer.new(); p.add_theme_stylebox_override("panel", EdinUi.panel("panel_ince", 0.95 if on else 0.7, 12)); p.custom_minimum_size = Vector2(516, 0); g.add_child(p); var h := _row(p, 10)
	h.add_child(_gem(col, 40, lv > 0)); var t := VBoxContainer.new(); t.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(t)
	t.add_child(EdinUi.label(L["name"] + ("   Sv %d" % lv if lv > 0 else "") + ("   ✓" if on else ""), 21, col.lightened(0.3) if lv > 0 else EdinUi.KREM)); t.add_child(_wrap(EdinMe.text(R, id, lv), 17, EdinUi.KREM if lv > 0 else EdinUi.SOLUK))
	var b := VBoxContainer.new(); b.alignment = BoxContainer.ALIGNMENT_CENTER; h.add_child(b)
	if not top: _btn(b, "%s  %d öz" % ["Yükselt" if lv > 0 else "Aç", EdinMe.cost(R, s, id)], 158, _buy_me.bind(id), why == "", 48, 17)
	if lv > 0: _btn(b, "Çıkar" if on else "Tak", 158, _wear_me.bind(id), on or s["me"]["takili"].size() < EdinMe.slots(R, s), 48, 18)

func _buy_me(id: String) -> void:
	if EdinMe.buy(R, main.save, id): _saved(); main.sfx("seviye"); open_me()
func _wear_me(id: String) -> void:
	if id in main.save["me"]["takili"]: EdinMe.unequip(main.save, id)
	else: EdinMe.equip(R, main.save, id)
	main.save["creature"]["hp"] = minf(float(main.save["creature"]["hp"]), main.fr.max_hp(main.save)); _saved(); main.sfx("tik"); open_me()

# ---------------------------------------------------------------- çekirdekler
func open_cores() -> void:
	var s: Dictionary = main.save; var SC: Dictionary = R["soulCores"]; var v: VBoxContainer = ex.open_window("RUH ÇEKİRDEKLERİ", Vector2(1100, 640)); var h := _row(v, 12); h.alignment = BoxContainer.ALIGNMENT_CENTER
	for t in SC["order"]:
		var d: Dictionary = SC["types"][t]; var have := int(s["cores"]["bag"][t]) + int(s["cores"]["depot"][t]); var col := Color(d["color"]).lightened(0.2)
		var c := PanelContainer.new(); c.add_theme_stylebox_override("panel", EdinUi.panel("panel_ince", 0.9, 14)); c.custom_minimum_size = Vector2(246, 0); h.add_child(c); var b := VBoxContainer.new(); b.add_theme_constant_override("separation", 6); c.add_child(b)
		b.add_child(_gem(col, 84, have > 0)); var l := EdinUi.label(d["name"], 20, col.lightened(0.25), true); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; b.add_child(l)
		var g := []; for k in d["grades"]: g.append("%s %%%s" % [k, _pct(float(d["grades"][k]))])
		var gl := EdinUi.label("  ".join(g.slice(0, 2)) + "\n" + "  ".join(g.slice(2)), 18, EdinUi.SOLUK); gl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; b.add_child(gl)
		var mi := cores.mythic_info(s, t); var ml := EdinUi.label("Mitolojik %%%s" % _pct(mi["base"]) if mi["base"] > 0 else "Yalnız ejderha", 18, Color(1.0, 0.6, 0.8) if mi["base"] > 0 else EdinUi.SOLUK); ml.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; b.add_child(ml)
		var cl := EdinUi.label("%d adet" % have, 22, EdinUi.KREM if have > 0 else EdinUi.SOLUK); cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; b.add_child(cl)
		_btn(b, "Aç", 196, _open_core.bind(t, 1), have > 0, 50); _btn(b, "10 aç", 196, _open_core.bind(t, int(SC["tenPull"]["count"])), have >= int(SC["tenPull"]["count"]), 46, 18)
	var info := cores.mythic_info(s, "kader"); var up = cores.next_upgrade(s)
	v.add_child(_wrap("Mitolojik yaratıklar %d. seviyeden sonra çıkar. Garantiye kalan açılış: %d. 10 açılışta en az bir %s derece vardır." % [int(SC["mythicMinLevel"]), int(info["pityHard"]) - int(info["pity"]), SC["tenPull"]["minGrade"]] , 18, EdinUi.SOLUK))
	var f := _row(v); f.alignment = BoxContainer.ALIGNMENT_CENTER; var p := cores.pending(s).size()
	if p > 0: _btn(f, "Bekleyen sonuçlar (%d)" % p, 280, open_pending)
	if int(s["kaderMuhru"]) > 0: _btn(f, "Kader Mührü kullan (%d)" % int(s["kaderMuhru"]), 290, func(): var r := cores.use_seal(s, _op()); if r["ok"]: _saved(); _reveal(r["results"], "kader"))
	_btn(f, "Çanta %d → %d  (%d şekel)" % [int(s["cores"]["bagCap"]), int(up["cap"]), int(up["price"])] if up else "Çanta en büyük: %d" % int(s["cores"]["bagCap"]), 330, func(): var r := cores.upgrade_bag(s, true, _op()); _saved(); open_cores(); ex.say("Çekirdek çantan büyüdü." if r["ok"] else WHY.get(r["reason"], ""), Color(0.7, 1, 0.6) if r["ok"] else Color(1, 0.7, 0.5)), up != null and s["sekel"] >= up["price"])
	_btn(f, "Geri", 130, open_gate)

static func _pct(x: float) -> String: var p := x * 100.0; return ("%d" % int(round(p))) if absf(p - round(p)) < 0.01 else ("%.1f" % p)

## Çekirdek simgesi: ışıklı oval
func _gem(col: Color, sz: float, lit: bool) -> Control:
	var c := Control.new(); c.custom_minimum_size = Vector2(sz * 1.6, sz * 1.15); c.mouse_filter = Control.MOUSE_FILTER_IGNORE; var sp: Texture2D = load("res://assets/tex/fx_parlama.png")
	c.draw.connect(func():
		var m := c.size * 0.5; var k := 1.0 if lit else 0.35; var r := sz * 0.36
		if lit: c.draw_texture_rect(sp, Rect2(m - Vector2.ONE * sz * 0.85, Vector2.ONE * sz * 1.7), false, Color(col, 0.55))
		var pts := PackedVector2Array(); for i in 28: var a := TAU * i / 28; pts.append(m + Vector2(cos(a) * r * 0.82, sin(a) * r * 1.12))
		c.draw_colored_polygon(pts, Color(col.darkened(0.35) * k, 1.0)); var hi := PackedVector2Array(); for q in pts: hi.append(m + (q - m) * 0.72 + Vector2(-r * 0.10, -r * 0.16))
		c.draw_colored_polygon(hi, Color(col * k, 1.0)); var h2 := PackedVector2Array(); for q in pts: h2.append(m + (q - m) * 0.3 + Vector2(-r * 0.22, -r * 0.42))
		c.draw_colored_polygon(h2, Color(col.lightened(0.6) * k, 1.0)); pts.append(pts[0]); c.draw_polyline(pts, Color(0.85, 0.64, 0.36, 0.5 + 0.5 * k), 3.0, true))
	return c

func _open_core(type: String, count: int) -> void:
	if opening: return
	var r := cores.open(main.save, type, count, true, _op())
	if not r["ok"]: ex.say(WHY.get(r["reason"], ""), Color(1, 0.7, 0.5)); return
	_saved(); _reveal(r["results"], type)   # sonuç kayda yazıldıktan sonra gösterilir: oyun kapansa da kaybolmaz

## Açılış gösterisi: çekirdek titrer, çatlar, en iyi sonuç ortaya çıkar
func _reveal(results: Array, type: String) -> void:
	var best: Dictionary = results[0]
	for r in results: if (1 if r["mythic"] else 0) * 10 + EdinCores.RANK[r["grade"]] > (1 if best["mythic"] else 0) * 10 + EdinCores.RANK[best["grade"]]: best = r
	var col: Color = GRADE[best["grade"]]; var v: VBoxContainer = ex.open_window("", Vector2(760, 640)); opening = true; var stage := Control.new(); stage.custom_minimum_size = Vector2(680, 430); stage.clip_contents = false; v.add_child(stage)
	var glow := TextureRect.new(); glow.texture = load("res://assets/tex/fx_parlama.png"); glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; glow.size = Vector2(760, 760); glow.position = Vector2(-40, -165); glow.pivot_offset = glow.size / 2; glow.modulate = Color(Color(R["soulCores"]["types"][type]["color"]).lightened(0.3), 0.0); glow.mouse_filter = Control.MOUSE_FILTER_IGNORE; stage.add_child(glow)
	var gem := _gem(Color(R["soulCores"]["types"][type]["color"]).lightened(0.2), 190, true); stage.add_child(gem); gem.position = Vector2(340 - 152, 100); gem.size = gem.custom_minimum_size; gem.pivot_offset = gem.size / 2
	var tw := gem.create_tween(); main.sfx("cekirdek_ac"); tw.tween_property(glow, "modulate:a", 0.5, 0.5)
	if not main.fast:
		for i in 11: tw.tween_property(gem, "rotation", (0.05 + i * 0.012) * (1 if i % 2 else -1), 0.085); tw.parallel().tween_property(gem, "scale", Vector2.ONE * (1.0 + i * 0.018), 0.085)
		tw.tween_property(glow, "modulate", Color(col, 1.0), 0.18); tw.parallel().tween_property(glow, "scale", Vector2.ONE * 1.5, 0.18); tw.parallel().tween_property(gem, "scale", Vector2.ONE * 1.7, 0.16); tw.parallel().tween_property(gem, "modulate:a", 0.0, 0.18)
	tw.tween_callback(func():
		gem.visible = false; main.sfx("seviye" if best["mythic"] or best["grade"] in ["A", "S"] else "gorev"); main.buzz(70 if best["mythic"] or best["grade"] == "S" else 30)
		var pv := EdinPreview.new(Vector2(560, 400)); stage.add_child(pv); pv.position = Vector2(60, 10); pv.size = Vector2(560, 400); pv.show_creature(best["species"], "roar" if best["mythic"] else "victory"); pv.modulate.a = 0.0; pv.create_tween().tween_property(pv, "modulate:a", 1.0, 0.35)
		glow.create_tween().tween_property(glow, "modulate:a", 0.32, 1.2)
		var t := EdinUi.label(("MİTOLOJİK  ·  " if best["mythic"] else "") + "%s  —  %s derece" % [_name(best["species"]), best["grade"]], 30, col.lightened(0.2), true); t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(t)
		var h := _row(v); h.alignment = BoxContainer.ALIGNMENT_CENTER; opening = false
		if results.size() == 1: _choice_buttons(h, best)
		else: _btn(h, "%d sonucu gör" % results.size(), 300, open_pending))

func _choice_buttons(h: Container, p: Dictionary) -> void:
	_btn(h, "Kadroya al", 210, _keep.bind(p)); _btn(h, "Öze çevir  (+%d öz)" % cores.feed_value(p), 250, _feed.bind(p)); _btn(h, "Sonra", 130, open_cores)

func _feed(p: Dictionary) -> void:
	var lv := int(main.save["creature"]["level"]); var r := cores.resolve(main.save, p["id"], "feed", true, null, "f" + str(p["id"])); _saved(); main.sfx("oz")
	if cores.pending(main.save).is_empty(): open_cores()
	else: open_pending()
	if r["ok"]: ex.say("+%d ruh özü" % int(r["oz"]), EdinUi.RUH)
	if int(main.save["creature"]["level"]) > lv: main._level_up()

func _keep(p: Dictionary) -> void:
	var s: Dictionary = main.save; var rep = null
	if s["roster"].size() >= int(R["soulCores"]["rosterMax"]):
		for c in s["roster"]: if c["uid"] != s["activeUid"]: rep = c
		var v: VBoxContainer = ex.open_window("KADRO DOLU", Vector2(700, 380)); v.add_child(_wrap("%s (%s) kadroya girerse %s (%s, Seviye %d) kan bağından ayrılır ve geri gelmez." % [_name(p["species"]), p["grade"], _name(rep["id"]), rep["grade"], int(rep["level"])], 22, EdinUi.KREM))
		var h := _row(v); h.alignment = BoxContainer.ALIGNMENT_CENTER; _btn(h, "Değiştir", 220, _do_keep.bind(p, rep["uid"])); _btn(h, "Vazgeç", 220, open_pending); return
	_do_keep(p, null)

func _do_keep(p: Dictionary, rep) -> void:
	var r := cores.resolve(main.save, p["id"], "keep", true, rep, "k" + str(p["id"])); _saved()
	if not r["ok"]: ex.say(WHY.get(r["reason"], "Olmadı."), Color(1, 0.7, 0.5)); return
	main.sfx("gorev"); open_roster(); ex.say("%s kan bağına katıldı. Seviye %d" % [_name(p["species"]), int(r["char"]["level"])], GRADE[p["grade"]])

func open_pending() -> void:
	var s: Dictionary = main.save; var l := cores.pending(s)
	if l.is_empty(): open_cores(); return
	var v: VBoxContainer = ex.open_window("BEKLEYEN SONUÇLAR", Vector2(860, 640)); var sum := 0; for p in l: sum += cores.feed_value(p)
	var c := _scroll(v)
	for p in l:
		var h := _row(c); h.add_child(EdinUi.label(p["grade"], 30, GRADE[p["grade"]], true)); var n := EdinUi.label(("Mitolojik " if p["mythic"] else "") + _name(p["species"]), 23, GRADE[p["grade"]].lightened(0.2)); n.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(n)
		_btn(h, "Kadroya al", 170, _keep.bind(p), true, 50, 19); _btn(h, "+%d öz" % cores.feed_value(p), 140, _feed.bind(p), true, 50, 19)
	var f := _row(v); f.alignment = BoxContainer.ALIGNMENT_CENTER
	_btn(f, "Hepsini öze çevir  (+%d)" % sum, 340, func(): var lv := int(s["creature"]["level"]); var r := cores.feed_all(s, true, _op()); _saved(); main.sfx("oz"); open_cores(); ex.say("%d sonuç öze döndü: +%d" % [int(r["count"]), int(r["oz"])], EdinUi.RUH); if int(s["creature"]["level"]) > lv: main._level_up(), not l.any(func(p): return p["mythic"]))
	_btn(f, "Geri", 140, open_cores)
	if l.any(func(p): return p["mythic"]): v.add_child(_wrap("Listede mitolojik yaratık var; yanlışlıkla harcanmasın diye toplu çevirme kapalı.", 18, EdinUi.SOLUK))

# ---------------------------------------------------------------- kadro
func open_roster() -> void:
	var s: Dictionary = main.save; var v: VBoxContainer = ex.open_window("KAN BAĞLARI", Vector2(940, 640)); var h := _row(v, 18); h.alignment = BoxContainer.ALIGNMENT_CENTER; h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for i in int(R["soulCores"]["rosterMax"]):
		var p := PanelContainer.new(); p.add_theme_stylebox_override("panel", EdinUi.panel("panel_ince", 0.85, 14)); p.custom_minimum_size = Vector2(410, 440); h.add_child(p); var b := VBoxContainer.new(); b.add_theme_constant_override("separation", 6); p.add_child(b)
		if i >= s["roster"].size():
			b.alignment = BoxContainer.ALIGNMENT_CENTER; var e := _wrap("Boş yer.\nRuh çekirdeği açarak yeni bir yaratıkla kan bağı kur.", 20, EdinUi.SOLUK); e.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; b.add_child(e); continue
		var c: Dictionary = s["roster"][i]; var on: bool = c["uid"] == s["activeUid"]
		if on: c = s["creature"]
		var pv := EdinPreview.new(Vector2(380, 250)); b.add_child(pv); pv.show_creature(c["id"])
		var t := EdinUi.label("%s  %s" % [_name(c["id"]), c["grade"]], 24, GRADE[c["grade"]].lightened(0.15), true); t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; b.add_child(t)
		var st: Dictionary = Rules.creature_stats(c["id"], int(c["level"]), c["grade"]); var d := EdinUi.label("Seviye %d   Can %d   Saldırı %d   Savunma %d" % [int(c["level"]), int(st["maxHp"]), int(st["atk"]), int(st["def"])], 18); d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; b.add_child(d)
		var x := HBoxContainer.new(); x.alignment = BoxContainer.ALIGNMENT_CENTER; b.add_child(x); _btn(x, "Seninle yürüyor" if on else "Birlikte yürü", 260, _activate.bind(s["roster"][i]["uid"]), not on)
	var f := _row(v); f.alignment = BoxContainer.ALIGNMENT_CENTER; _btn(f, "Geri", 160, open_gate)

func _activate(uid) -> void:
	var r := cores.set_active(main.save, uid, true, _op())
	if not r["ok"]: ex.say(WHY.get(r["reason"], ""), Color(1, 0.7, 0.5)); return
	main.swap_model(main.save["creature"]["id"]); _saved(); main.sfx("kapi"); ex.close_window(); EdinFx.ring(main, main.player.global_position, EdinUi.RUH, 0.5, 7.0, 0.8); main.player.get_node("Model").act("victory"); ex.show_place(_name(main.save["creature"]["id"]), "Kan bağı uyandı")

# ---------------------------------------------------------------- yolculuk
func open_travel() -> void:
	var s: Dictionary = main.save; var v: VBoxContainer = ex.open_window("YOLCULUK", Vector2(860, 500))
	for z in R["zones"]:
		var w := EdinKiyiWorld.zone_view(z["id"]); var open_z: bool = z["id"] in s["unlockedZones"]; var here: bool = z["id"] == main.ZONE; var h := _row(v); var c := VBoxContainer.new(); c.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(c)
		c.add_child(EdinUi.label("%s   Seviye %d–%d" % [w["ad"], int(z["levels"][0]), int(z["levels"][1])], 25, EdinUi.ALTIN if open_z else EdinUi.SOLUK, true)); c.add_child(_wrap(w["anlat"] if open_z else "Önceki bölgenin bekçisini yenince açılır.", 18, EdinUi.KREM if open_z else EdinUi.SOLUK))
		if open_z and float(z["lossOnDeath"]) > 0: c.add_child(_wrap("Burada yenilirsen taşıdığın özün %%%d'ini kaybedersin." % int(round(float(z["lossOnDeath"]) * 100)), 18, Color(1.0, 0.62, 0.45)))
		_btn(h, "Buradasın" if here else ("Git" if open_z else "Kapalı"), 170, go.bind(z["id"]), open_z and not here, 60, 22)
	var f := _row(v); f.alignment = BoxContainer.ALIGNMENT_CENTER; _btn(f, "Geri", 160, open_gate)

func go(zone: String) -> void:
	var why: String = main.travel(zone)
	if why != "": ex.say(why, Color(1, 0.7, 0.5), 3.5); return
	ex.close_window(); main.player.locked = true

# ---------------------------------------------------------------- canavar defteri
func open_book() -> void:
	var v: VBoxContainer = ex.open_window("CANAVAR DEFTERİ", Vector2(860, 640)); var c := _scroll(v); var k: Dictionary = main.save["kesif"]["defter"]; var F: Dictionary = R["field"]["minibosses"]
	for z in R["zones"]:
		c.add_child(EdinUi.label(EdinKiyiWorld.zone_view(z["id"])["ad"], 24, EdinUi.ALTIN, true)); var ids := []
		for m in z["monsters"]: ids.append([m["id"], m["name"]])
		for id in F: if F[id] is Dictionary and F[id]["zone"] == z["id"]: ids.append([id, F[id]["name"]])
		ids.append([z["guardian"]["id"], z["guardian"]["name"]])
		for m in ids:
			var n := int(k.get(m[0], 0)); var nm: String = EdinUi.monster_name(m[1]) + (", bölge bekçisi" if m[0] == z["guardian"]["id"] else "")
			c.add_child(EdinUi.label("%s  ·  %d kez yenildi" % [nm, n] if n > 0 else "???", 20, EdinUi.KREM if n > 0 else EdinUi.SOLUK)); if n > 0: c.add_child(_wrap(ex.T["defter"].get(m[0], ""), 18, EdinUi.SOLUK))
	var f := _row(v); f.alignment = BoxContainer.ALIGNMENT_CENTER; _btn(f, "Geri", 160, open_gate)
