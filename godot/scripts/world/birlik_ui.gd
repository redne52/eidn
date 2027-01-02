# Edin — Kan Kardeşi ekranı (Ruh Kapısı → Arkadaşınla in): takma ad, oda kur, koda gir, arkadaş gelince birlikte in.
# Bağlantı ag.gd'dedir ve sahne yeniden yüklenirken açık kalır; iniş bitince ikisi kapıda yeniden buluşur.
extends Node

var main
var ex
var ag: EdinAg
var net := false            # false: aynı Wi-Fi · true: internet (data/online.json adresi doluysa)
var sunucu := ""
var typed := ""
var es_acik := false        # arkadaşımın bu ekranı açık mı (kurucu ancak o zaman başlatabilir)
var _win: Control = null
var _mode := ""             # "" ana · "kod" kod yazma
var _note := ""

func setup(m, x) -> void:
	main = m; ex = x; ag = EdinAg.it; var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/online.json")); sunucu = d.get("adres", "") if d is Dictionary else ""; net = sunucu != ""
	if ag == null: return
	ag.degisti.connect(_changed); ag.koptu.connect(_lost); ag.geldi.connect(_got)

func _exit_tree() -> void: if ag and ag.degisti.is_connected(_changed): ag.degisti.disconnect(_changed); ag.koptu.disconnect(_lost); ag.geldi.disconnect(_got)

func showing() -> bool: return _win != null and is_instance_valid(_win) and ex.menu == _win
func name_of_me() -> String: var n: String = EdinSettings.g("ad"); return n if n != "" else String(Rules.data["creatures"][main.save["creature"]["id"]]["name"]).get_slice(" ", 0)

## Arkadaşa giden tanıtım. surum: kurallar aynı değilse katlar tutmaz, bağlantı kabul edilmez
func card() -> Dictionary:
	var d := EdinDescent.ensure(main.save); return {"surum": "%d:%s" % [int(Rules.data["birlik"]["ag"]["surum"]), FileAccess.get_file_as_string("res://data/rules.json").md5_text().left(8)], "ad": name_of_me(), "id": main.save["creature"]["id"],
		"sv": int(main.save["creature"]["level"]), "rekor": EdinDescent.record(main.save), "basamak": d["basamak"].map(func(x): return int(x)), "bolgeler": main.save["unlockedZones"].duplicate(), "hafta": EdinHafta.no(Time.get_unix_time_from_system()), "kimlik": EdinHafta.public_id(ex.sira.secret())}

func _process(_dt: float) -> void:
	if _win != null and not showing(): _win = null; _mode = ""; if ag.bagli(): ag.yolla({"t": "lobi", "a": false})

func _changed() -> void: if showing(): open()
func _lost(why: String) -> void:
	es_acik = false; if main.descent != null: return   # inişte haberi birlik.gd verir
	_note = why; if showing(): open()
	elif main.title == null: ex.say(why, Color(1.0, 0.75, 0.5), 4.0)

func _got(m: Dictionary) -> void:
	if main.descent != null: return
	match m["t"]:
		"lobi": es_acik = m["a"]; if showing(): open(false)
		"basla": if not ag.kurucu: _start(int(m["kat"]), _week(int(m["hafta"])) if m.has("hafta") else {"ortak": true, "tohum": int(m["tohum"]), "bolgeler": m["bolgeler"]})

# ---------------------------------------------------------------- ekran
func open(tell := true) -> void:
	var v: VBoxContainer = ex.open_window("KAN KARDEŞİ", Vector2(820, 560)); _win = ex.menu; var g = ex.gate_ui
	if ag == null: return
	if ag.bagli():
		_lobby(v, g)
		if tell: ag.yolla({"t": "lobi", "a": true})
	elif ag.durum == "bekliyor": _waiting(v, g)
	elif ag.durum != "": v.add_child(g._wrap("Bağlanılıyor…", 26, EdinUi.KREM)); _cancel(v, g)
	elif _mode == "kod": _typing(v, g)
	else: _home(v, g)

func _home(v: Container, g) -> void:
	var h: HBoxContainer = g._row(v); h.add_child(EdinUi.label("Takma adın", 21, EdinUi.SOLUK)); var e := LineEdit.new(); e.text = EdinSettings.g("ad"); e.placeholder_text = name_of_me(); e.max_length = 12; e.custom_minimum_size = Vector2(300, 52); e.add_theme_font_size_override("font_size", 24); h.add_child(e)
	e.text_changed.connect(func(t: String): EdinSettings.put("ad", t.strip_edges()))
	v.add_child(g._wrap("Yedi Kat'a iki kişi inersiniz. Düşeni öbürü kaldırır, her katın sonunda tacı en çok katkı veren alır.", 21, EdinUi.KREM))
	if sunucu != "":
		var r: HBoxContainer = g._row(v); for x in [[true, "İnternet"], [false, "Aynı Wi-Fi"]]: var b: Button = g._btn(r, x[1] + ("  ✓" if net == x[0] else ""), 376, func(): net = x[0]; open(), true, 54, 21); b.modulate = Color.WHITE if net == x[0] else Color(0.7, 0.7, 0.7)
	else: v.add_child(g._wrap("İki telefon aynı Wi-Fi'ya bağlı olmalı. Wi-Fi yoksa biriniz internet paylaşımını açsın, öbürü ona bağlansın.", 19, EdinUi.SOLUK))
	var can := EdinDescent.unlocked(Rules.data, main.save); var k: HBoxContainer = g._row(v, 16)
	g._btn(k, "Oda kur", 376, host, can, 84, 28); g._btn(k, "Koda gir", 376, func(): _mode = "kod"; typed = ""; _note = ""; open(), true, 84, 28)
	if not can: v.add_child(g._wrap("Oda kurmak için önce Laḫmu'yu yen. Arkadaşının odasına şimdi de katılabilirsin.", 19, EdinUi.SOLUK))
	_say_note(v, g)

func _say_note(v: Container, g) -> void: if _note != "": v.add_child(g._wrap(_note, 21, Color(1.0, 0.7, 0.5)))

func _waiting(v: Container, g) -> void:
	v.add_child(g._wrap("Bu kodu arkadaşına söyle. O da Ruh Kapısı'nda Arkadaşınla in, Koda gir'e bassın.", 22, EdinUi.KREM)); var l := EdinUi.label("  ".join(ag.kod.split("")), 92, EdinUi.ALTIN, true); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(l)
	v.add_child(g._wrap("Arkadaşın bekleniyor…" + ("" if ag.internet else "  İkiniz de aynı Wi-Fi'da olun."), 20, EdinUi.SOLUK)); _cancel(v, g)

## Harfler kendi düğmelerimizle yazılır: telefon klavyesi yatay ekranın yarısını kapatırdı
func _typing(v: Container, g) -> void:
	var L: String = Rules.data["birlik"]["ag"]["harfler"]; var t := EdinUi.label("  ".join((typed + "____").left(4).split("")), 62, EdinUi.ALTIN, true); t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(t); _say_note(v, g)
	var c := GridContainer.new(); c.columns = 7; c.add_theme_constant_override("h_separation", 8); c.add_theme_constant_override("v_separation", 8); c.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; v.add_child(c)
	for x in L: g._btn(c, x, 98, key.bind(x), typed.length() < 4, 62, 26)
	var r: HBoxContainer = g._row(v); r.alignment = BoxContainer.ALIGNMENT_CENTER; g._btn(r, "Geri", 180, func(): _mode = ""; _note = ""; open(), true, 62); g._btn(r, "Sil", 180, func(): typed = typed.left(-1); open(), typed != "", 62); g._btn(r, "Katıl", 260, join, typed.length() == 4, 62, 24)

func key(x: String) -> void: if typed.length() < 4: typed += x; _note = ""; open()

func _cancel(v: Container, g) -> void: var r: HBoxContainer = g._row(v); r.alignment = BoxContainer.ALIGNMENT_CENTER; g._btn(r, "Vazgeç", 240, leave, true, 60)

func _lobby(v: Container, g) -> void:
	var es: Dictionary = ag.es; v.add_child(EdinUi.label(str(es["ad"]), 34, Color(0.42, 0.86, 1.0), true)); var cr: Dictionary = Rules.data["creatures"].get(es["id"], {})
	v.add_child(g._wrap("%s, Seviye %d%s" % [cr.get("name", ""), int(es["sv"]), "  ·  Yedi Kat rekoru: %d" % int(es["rekor"]) if int(es["rekor"]) > 0 else ""], 22, EdinUi.KREM))
	v.add_child(g._wrap("Canavarlar herkese kendi seviyesinde gelir. İki hızlı vuruşunun ardından arkadaşın Ağır vurursa Kardeş Zinciri olur.", 20, EdinUi.SOLUK))
	if not ag.kurucu: v.add_child(g._wrap("%s başlatınca birlikte ineceksiniz. Bu ekranı açık tut." % es["ad"], 24, EdinUi.ALTIN))
	else:
		var s := EdinDescent.common(EdinDescent.ensure(main.save)["basamak"], es["basamak"]); s.reverse(); var c: VBoxContainer = g._scroll(v)
		if ag.es["hafta"] == ag.selam["hafta"]: g._btn(c, "Haftanın İnişi: iki kişilik sıralama", 560, begin_week, es_acik, 66, 24).size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		for k in s: var b: Button = g._btn(c, ("%d. kattan birlikte in" % k) if es_acik else "%s hazır değil" % es["ad"], 560, begin.bind(int(k)), es_acik, 66, 24); b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_cancel(v, g)

# ---------------------------------------------------------------- eylemler
func host() -> void:
	_note = ""; es_acik = false; if net: ag.kur_internet(card(), sunucu); open()
	else: _note = ag.kur_wifi(card()); open()

func join() -> void:
	_note = ""; _mode = ""; var k := EdinKod.temiz(typed, Rules.data["birlik"]["ag"]["harfler"]); if net: ag.katil_internet(card(), sunucu, k)
	else: _note = ag.katil_wifi(card(), k)
	if _note != "": _mode = "kod"
	open()

func leave() -> void: _note = ""; es_acik = false; ag.kapat(); open()

func begin(k: int) -> void:
	if not ag.bagli() or not ag.kurucu or not es_acik: return
	var ek := {"ortak": true, "tohum": randi() % 1000000007, "bolgeler": main.save["unlockedZones"].duplicate()}; ag.yolla({"t": "basla", "kat": k, "tohum": ek["tohum"], "bolgeler": ek["bolgeler"]}); _start(k, ek)

## Haftanın İnişi, iki kişilik sıralama: ikisi de aynı haftadaysa 1. kattan
func begin_week() -> void:
	if not ag.bagli() or not ag.kurucu or not es_acik: return
	var w := int(ag.selam["hafta"]); ag.yolla({"t": "basla", "kat": 1, "hafta": w}); _start(1, _week(w))
func _week(w: int) -> Dictionary: return EdinHafta.extras(Rules.data, w, {"ad": str(ag.es["ad"]), "kimlik": str(ag.es["kimlik"])})

func _start(k: int, ek: Dictionary) -> void:
	if main.descent != null or EdinDescent.active(main.save) or main.field_ctl.dying: return
	_win = null; ex.close_window(); main.field_ctl.break_off(); main.start_descent(k, ek)
