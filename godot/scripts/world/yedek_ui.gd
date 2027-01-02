# Edin — Kayıt yedeği ekranı: yedeği kopyala ya da dosyaya kaydet; yazıdan ya da dosyadan geri yükle; son yedeğe dön.
# Yedek dosyası da aynı yazıyı taşır: telefon dosyayı oyuna açmazsa içindeki yazı kopyalanıp yapıştırılabilir.
extends Node

const FILE_MIME := "*.txt;Edin yedeği;text/plain"
var main
var ex

func setup(m, x) -> void: main = m; ex = x

func old_path() -> String: return main.save_path.replace(".json", "_yedek.json")

func can_open() -> bool: return main.descent == null and not (main.title == null and main.field_ctl.in_fight())

func open(note := "", col := EdinUi.KREM) -> void:
	var v: VBoxContainer = ex.open_window("KAYIT YEDEĞİ", Vector2(860, 480))
	_line(v, "Yedeğin tek satırlık bir yazıdır. Kopyala, kendine mesaj olarak gönder ve sakla. Telefon değişince aynı yazıyla kaldığın yerden sürer.", 21)
	var g := GridContainer.new(); g.columns = 2; g.add_theme_constant_override("h_separation", 16); g.add_theme_constant_override("v_separation", 12); v.add_child(g)
	var has := has_progress(); _btn(g, "Yedeği kopyala", copy, has); _btn(g, "Dosyaya kaydet", save_file, has); _btn(g, "Kopyaladığım yedeği yükle", paste); _btn(g, "Dosyadan yükle", load_file)
	var old = SaveStore.load_save(old_path())
	if old != null and EdinYedek.check(Rules.data, old).has("save"): _btn(v, "Önceki kaydıma dön  (%s)" % EdinYedek.summary(Rules.data, old), _ask.bind(old))
	if note != "": var l := _line(v, note, 22); l.add_theme_color_override("font_color", col)

func has_progress() -> bool: return FileAccess.file_exists(main.save_path)

func text() -> String:
	if main.title == null: main.persist()
	return EdinYedek.encode(JSON.parse_string(FileAccess.get_file_as_string(main.save_path)))

func copy() -> void:
	DisplayServer.clipboard_set(text()); open("Kopyalandı. Şimdi bir mesaja ya da nota yapıştır.", Color(0.6, 1.0, 0.6))

func paste() -> void: offer(DisplayServer.clipboard_get())

func offer(t: String) -> void:
	if t.strip_edges() == "": open("Önce yedek yazısını kopyala, sonra buraya dön.", Color(1, 0.75, 0.5)); return
	var r := EdinYedek.decode(Rules.data, t)
	if r.has("why"): open(r["why"], Color(1, 0.6, 0.5)); return
	_ask(r["save"])

func _ask(s: Dictionary) -> void:
	var v: VBoxContainer = ex.open_window("BU KAYIT YÜKLENSİN Mİ?", Vector2(760, 320))
	_line(v, "Yüklenecek:  " + EdinYedek.summary(Rules.data, s), 24)
	if has_progress(): _line(v, "Şimdiki:  " + EdinYedek.summary(Rules.data, main.save), 22); _line(v, "Şimdiki kaydın silinmez; istersen aynı ekrandan geri dönersin.", 20)
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 16); v.add_child(h); _btn(h, "Yükle", restore.bind(s)); _btn(h, "Vazgeç", open)

## Şimdiki kaydı yedeğe alır, yenisini yerine yazar ve sahneyi baştan açar. Dönen: oldu mu
func restore(s: Dictionary) -> bool:
	if has_progress():
		if main.title == null: main.persist()
		if DirAccess.copy_absolute(ProjectSettings.globalize_path(main.save_path), ProjectSettings.globalize_path(old_path())) != OK: open("Şimdiki kaydın yedeklenemedi. Hiçbir şey değişmedi.", Color(1, 0.6, 0.5)); return false
	if not SaveStore.save(s, main.save_path): open("Kayıt yazılamadı.", Color(1, 0.6, 0.5)); return false
	main.save = s; if not main.fast: main.travelling = false; main.get_tree().reload_current_scene()
	return true

# ---------------------------------------------------------------- dosya
func file_name() -> String: var d := Time.get_datetime_dict_from_system(); return "edin-yedek-%04d-%02d-%02d.txt" % [d["year"], d["month"], d["day"]]

func save_file() -> void:
	var t := text()
	if DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE) and not OS.has_feature("android"):
		DisplayServer.file_dialog_show("Yedeği kaydet", OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS), file_name(), false, DisplayServer.FILE_DIALOG_MODE_SAVE_FILE, PackedStringArray([FILE_MIME]), func(ok: bool, p: PackedStringArray, _i: int): if ok and p.size() > 0: _wrote(write_file(p[0], t), p[0])); return
	var path := OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS).path_join(file_name()); var n := 2
	while FileAccess.file_exists(path) and n < 50: path = OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS).path_join(file_name().replace(".txt", " (%d).txt" % n)); n += 1
	_wrote(write_file(path, t), path)

func write_file(path: String, t: String) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE); if f == null: return false
	f.store_string(t); f.close(); return FileAccess.get_file_as_string(path) == t

func _wrote(ok: bool, path: String) -> void:
	if ok: open("Kaydedildi: %s klasöründe %s" % ["İndirilenler (Download)" if OS.has_feature("android") else path.get_base_dir(), path.get_file()], Color(0.6, 1.0, 0.6))
	else: open("Dosya yazılamadı. Yedeği kopyalayıp bir mesaja yapıştır.", Color(1, 0.75, 0.5))

func load_file() -> void:
	if not DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE): open("Dosyayı aç, içindeki yazıyı kopyala, sonra \"Kopyaladığım yedeği yükle\"ye bas.", EdinUi.KREM); return
	DisplayServer.file_dialog_show("Yedeği seç", OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS), "", false, DisplayServer.FILE_DIALOG_MODE_OPEN_FILE, PackedStringArray(["text/plain"] if OS.has_feature("android") else [FILE_MIME]), _picked)

func _picked(ok: bool, p: PackedStringArray, _i := 0) -> void: _read.call_deferred(ok, p)

func _read(ok: bool, p: PackedStringArray) -> void:
	var t := FileAccess.get_file_as_string(p[0]) if ok and p.size() > 0 else ""
	if t != "": offer(t)
	elif ok: open("Telefon bu dosyayı oyuna açmadı. Dosyayı aç, içindeki yazıyı kopyala, sonra \"Kopyaladığım yedeği yükle\"ye bas.", Color(1, 0.75, 0.5))

# ---------------------------------------------------------------- parça
func _line(v: Control, t: String, sz: int) -> Label: var l := EdinUi.label(t, sz, EdinUi.KREM); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.custom_minimum_size.x = 600; v.add_child(l); return l

func _btn(v: Control, t: String, f: Callable, on := true) -> void:
	var b := EdinUi.button(t, Vector2(380, 62), 22); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b.disabled = not on; b.pressed.connect(func(): main.sfx("tik"); f.call()); v.add_child(b)
