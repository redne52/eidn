# Edin — Haftanın İnişi ekranı (Ruh Kapısı → Yedi Kat'a in): kalan süre, kendi en iyin, tek ve iki kişilik sıralama.
extends Node

var main
var ex
var tur := "tek"
var _win: Control = null

func setup(m, x) -> void: main = m; ex = x; ex.sira.changed.connect(func(): if showing(): open(false))
func showing() -> bool: return _win != null and is_instance_valid(_win) and ex.menu == _win

func open(ask := true) -> void:
	var g = ex.gate_ui; var s = ex.sira; var now := Time.get_unix_time_from_system(); var h: Dictionary = EdinHafta.ensure(main.save, EdinHafta.no(now)); var v: VBoxContainer = ex.open_window("HAFTANIN İNİŞİ", Vector2(860, 660)); _win = ex.menu
	if ask and s.open_(): s.push(); s.fetch(tur)
	v.add_child(g._wrap("Bu hafta herkes aynı katlara iner. En derine inen kazanır, eşitlikte hızlı olan öne geçer. Yeni hafta: %s sonra." % EdinHafta.left_text(now), 20, EdinUi.KREM))
	var t: HBoxContainer = g._row(v); for x in [["tek", "Tek kişi"], ["cift", "İki kişi"]]: var b: Button = g._btn(t, x[1], 396, _tab.bind(x[0]), true, 54, 22); b.modulate = Color.WHITE if tur == x[0] else Color(0.6, 0.6, 0.6)
	var me = h[tur]; v.add_child(EdinUi.label("Bu haftaki en iyin: " + ("%d. kat, %s%s" % [int(me["kat"]), EdinHafta.time_text(me["sn"]), "  ·  %s ile" % me["es"]["ad"] if me.has("es") else ""] if me != null else "henüz yok"), 22, EdinUi.ALTIN))
	var c: VBoxContainer = g._scroll(v); _list(c, g, s)
	var f: HBoxContainer = g._row(v); f.alignment = BoxContainer.ALIGNMENT_CENTER; g._btn(f, "Geri", 160, g.open_descent, true, 62)
	if tur == "tek": g._btn(f, "1. kattan in", 360, go, true, 62, 25)
	else: g._btn(f, "Arkadaşınla in", 360, func(): ex.birlik_ui.open(), true, 62, 25)

func _tab(x: String) -> void: tur = x; open()

func _list(c: Container, g, s) -> void:
	if not s.open_(): c.add_child(g._wrap("Sıralama yakında açılacak. En iyi inişin kayıtlı kalır.", 20, EdinUi.SOLUK)); return
	if s.hata != "": c.add_child(g._wrap(s.hata, 20, Color(1.0, 0.7, 0.5)))
	var d = s.liste.get(tur); if d == null: if s.hata == "": c.add_child(g._wrap("Sıralama yükleniyor…", 20, EdinUi.SOLUK))
	if d == null: return
	if not d["gecen"].is_empty(): c.add_child(g._wrap("Geçen haftanın birincisi: %s, %d. kat" % [_who(d["gecen"][0]), int(d["gecen"][0]["kat"])], 20, Color(1.0, 0.82, 0.35)))
	if d["ilk"].is_empty(): c.add_child(g._wrap("Bu hafta henüz kimse inmedi. İlk sen ol.", 20, EdinUi.KREM))
	var ben = d.get("ben"); var shown := false
	for r in d["ilk"]: var mine: bool = ben is Dictionary and int(ben["sira"]) == int(r["sira"]); shown = shown or mine; _row(c, g, r, mine)
	if ben is Dictionary and not shown: _row(c, g, ben, true)
	if tur == "cift" and s.main.save["hafta"]["cift"] != null and ben == null: c.add_child(g._wrap("Skorunuz, arkadaşının telefonu da sonucu yollayınca görünür.", 18, EdinUi.SOLUK))

func _who(r: Dictionary) -> String: return " ve ".join(r["ad"])

func _row(c: Container, g, r: Dictionary, mine: bool) -> void:
	var i := int(r["sira"]); var col: Color = Color(Rules.data["hafta"]["tac"][i - 1]) if i <= 3 else (EdinUi.RUH if mine else EdinUi.KREM); var h: HBoxContainer = g._row(c, 12)
	var n := EdinUi.label("%d." % i, 22, col); n.custom_minimum_size.x = 54; h.add_child(n); h.add_child(g._wrap(_who(r) + ("  (sen)" if mine else ""), 22, EdinUi.RUH if mine else EdinUi.KREM)); h.add_child(EdinUi.label("%d. kat   %s" % [int(r["kat"]), EdinHafta.time_text(float(r["sn"]))], 21, col))

func go() -> void: _win = null; ex.close_window(); main.field_ctl.break_off(); main.start_descent(1, EdinHafta.extras(Rules.data, ex.sira.week()))
