# Edin — Açılış ekranı: ejderhanın çevresinde dönen kamera, oyun adı, Devam et / Yeni yolculuk / Ayarlar.
extends Control

var main
var has_save := false
var box: VBoxContainer
var veil: ColorRect

func setup(m, saved: bool) -> void:
	main = m; has_save = saved; set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var g := Gradient.new(); g.colors = PackedColorArray([Color(0.05, 0.02, 0.01, 0.88), Color(0.05, 0.02, 0.01, 0.0)]); var gt := GradientTexture2D.new(); gt.gradient = g; gt.fill_to = Vector2(1, 0)
	var sh := TextureRect.new(); sh.texture = gt; sh.anchor_right = 0.62; sh.anchor_bottom = 1.0; sh.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; add_child(sh)
	box = VBoxContainer.new(); box.anchor_top = 0.5; box.anchor_bottom = 0.5; box.offset_left = 76; box.offset_right = 520; box.offset_top = -250; box.offset_bottom = 250; box.alignment = BoxContainer.ALIGNMENT_CENTER; box.add_theme_constant_override("separation", 14); add_child(box)
	_home(); veil = ColorRect.new(); veil.color = Color.BLACK; veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); veil.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(veil); create_tween().tween_property(veil, "color:a", 0.0, 1.4)

func _clear() -> void: for c in box.get_children(): c.queue_free()

func _home() -> void:
	_clear(); var t := EdinUi.label("EDİN", 128, EdinUi.ALTIN, true); t.add_theme_constant_override("outline_size", 14); box.add_child(t)
	var s := EdinUi.label("RUH KAPISI", 30, EdinUi.KREM, true); s.position.x = 8; box.add_child(s); var gap := Control.new(); gap.custom_minimum_size.y = 26; box.add_child(gap)
	var a := EdinUi.button("Devam et" if has_save else "Yolculuğa başla", Vector2(360, 66), 28); a.pressed.connect(_start if has_save else _choose); a.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; box.add_child(a)
	if has_save: var c: Dictionary = main.save["creature"]; box.add_child(EdinUi.label("%s · Seviye %d · %d galibiyet" % [Rules.data["creatures"][c["id"]]["name"], int(c["level"]), int(main.save["stats"].get("wins", 0))], 19, EdinUi.SOLUK)); var n := EdinUi.button("Yeni yolculuk", Vector2(360, 54), 22); n.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; n.pressed.connect(_ask_new); box.add_child(n)
	var o := EdinUi.button("Ayarlar", Vector2(360, 54), 22); o.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; o.pressed.connect(_settings); box.add_child(o)
	var y := EdinUi.button("Kayıt yedeği", Vector2(360, 54), 22); y.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; y.pressed.connect(func(): main.explore.yedek.open()); box.add_child(y)

func _settings() -> void:
	_clear(); box.add_child(EdinUi.label("AYARLAR", 34, EdinUi.ALTIN, true)); main.explore.settings_rows(box); var b := EdinUi.button("Geri", Vector2(200, 52), 22); b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; b.pressed.connect(_home); box.add_child(b)

func _ask_new() -> void:
	_clear(); box.add_child(EdinUi.label("YENİ YOLCULUK", 34, EdinUi.ALTIN, true)); var l := EdinUi.label("Şimdiki ejderhan yedeğe alınır ve oyun baştan başlar.", 22); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; box.add_child(l)
	var y := EdinUi.button("Ejderhanı seç", Vector2(300, 58), 24); y.pressed.connect(_choose); y.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; box.add_child(y); var b := EdinUi.button("Vazgeç", Vector2(300, 58), 24); b.pressed.connect(_home); b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; box.add_child(b)

## Ejderha seçimi: seçilen ejderha arkada canlı görünür
var _pick := "ejder_ates"
func _choose() -> void:
	_clear(); box.add_child(EdinUi.label("EJDERHANI SEÇ", 38, EdinUi.ALTIN, true)); var note := EdinUi.label("", 20, EdinUi.KREM); note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; note.custom_minimum_size = Vector2(430, 62); var bs := {}
	var pick := func(id: String) -> void:
		_pick = id; main.swap_model(id); main.player.get_node("Model").act("victory"); note.text = main.explore.T["ejderler"][id]; for k in bs: bs[k].modulate = Color.WHITE if k == id else Color(0.68, 0.64, 0.6)
	for id in Rules.data["start"]["creatureChoice"]: var b := EdinUi.button(Rules.data["creatures"][id]["name"], Vector2(360, 56), 23); b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; b.pressed.connect(func(): main.sfx("tik"); pick.call(id)); box.add_child(b); bs[id] = b
	box.add_child(note); var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 12); box.add_child(h)
	var go := EdinUi.button("Yolculuğa başla", Vector2(270, 62), 24); go.pressed.connect(func(): main.sfx("kapi"); var tw := create_tween(); tw.tween_property(veil, "color:a", 1.0, 0.45); tw.tween_callback(func(): main.new_game(_pick))); h.add_child(go)
	var bk := EdinUi.button("Geri", Vector2(140, 62), 22); bk.pressed.connect(func(): main.swap_model(main.save["creature"]["id"]); _home()); h.add_child(bk); pick.call(_pick)

func _start() -> void:
	main.sfx("kapi"); var tw := create_tween(); tw.tween_property(veil, "color:a", 1.0, 0.45); tw.tween_callback(main.leave_title); tw.tween_callback(func(): for c in get_children(): if c != veil: c.queue_free()); tw.tween_property(veil, "color:a", 0.0, 0.7); tw.tween_callback(queue_free)
