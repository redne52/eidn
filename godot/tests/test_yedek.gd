# Edin — Kayıt yedeği: yazıya çevirme ve geri açma, bozuk yedek, eski sürüm, geri yükleme ve önceki kayda dönüş.
extends RefCounted

static func rules_test(R: Dictionary, check: Callable) -> void:
	var s: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/new_game.json"))["ejder_su"]; EdinGear.ensure(s); EdinCamp.ensure(s); s["creature"]["level"] = 9.0; s["stats"]["wins"] = 41.0; s["not"] = "Ušumgallu ğüşıöç"
	var t := EdinYedek.encode(s); check.call(not t.contains("\n") and t.length() < 6000, "yedek tek satır ve kısa (%d harf)" % t.length())
	var full: Dictionary = JSON.parse_string(JSON.stringify(s)); var r := EdinYedek.decode(R, t); check.call(r.has("save") and r["save"] == full, "yedek birebir geri açılır")
	check.call(EdinYedek.decode(R, "Edin yedeğim:\n " + t.left(40) + "\r\n" + t.substr(40, 90) + " \n" + t.substr(130) + "\n").get("save") == full, "mesajda bölünen yazı da açılır")
	for bad in ["", "merhaba", "EDIN1.", t.left(t.length() / 2), t.replace(t.substr(60, 4), "AAAA"), "EDIN1.YWJj." + "YWJj".sha256_text().left(8)]: check.call(EdinYedek.decode(R, bad).has("why"), "bozuk yedek reddedilir")
	var n := full.duplicate(true); n["version"] = 99; check.call(EdinYedek.decode(R, EdinYedek.encode(n)).get("why", "").contains("güncelle"), "yeni sürümün yedeği açıklamayla reddedilir")
	n = full.duplicate(true); n["creature"]["id"] = "yok"; check.call(EdinYedek.decode(R, EdinYedek.encode(n)).has("why"), "tanınmayan ejderha reddedilir"); n = full.duplicate(true); n.erase("bag"); check.call(EdinYedek.decode(R, EdinYedek.encode(n)).has("why"), "eksik kayıt reddedilir")
	check.call(EdinYedek.summary(R, full).contains("Seviye 9 · 41 galibiyet"), "yedek özeti")
	# yarım kalan yazma eski kaydı bozmaz
	var p := "user://yedek_yaz.json"; check.call(SaveStore.save(full, p) and SaveStore.load_save(p) == full and not FileAccess.file_exists(p + ".yeni"), "kayıt yan dosya üzerinden yazılır")

static func scene_test(tree: SceneTree, R: Dictionary, check: Callable) -> void:
	var Z = load("res://tests/test_zones.gd"); var sp := "user://yedek_test_save.json"; var m: Node = await Z._open(tree, "kiyi", 4, sp); var y = m.explore.yedek; m.save["stats"]["wins"] = 7.0
	y.open(); check.call(m.explore.menu != null and y.can_open(), "yedek ekranı açılır"); var t: String = y.text(); check.call(EdinYedek.decode(R, t)["save"]["stats"]["wins"] == 7.0, "yedek güncel ilerlemeyi taşır")
	var f := ProjectSettings.globalize_path("user://yedek_test.txt"); check.call(y.write_file(f, t) and not y.write_file("/yok/olmaz.txt", t), "dosyaya yazılır, yazılamazsa söylenir")
	m.save["stats"]["wins"] = 30.0; y._read(true, PackedStringArray([f])); check.call(m.explore.menu != null and m.save["stats"]["wins"] == 30.0, "dosya seçilince önce onay sorulur"); y._read(true, PackedStringArray(["/yok.txt"])); y.offer("bozuk"); check.call(m.save["stats"]["wins"] == 30.0, "bozuk yedek kayda dokunmaz")
	check.call(y.restore(EdinYedek.decode(R, t)["save"]) and SaveStore.load_save(sp)["stats"]["wins"] == 7.0, "geri yükleme kaydı değiştirir"); check.call(SaveStore.load_save(y.old_path())["stats"]["wins"] == 30.0, "önceki kayıt yedekte durur")
	y.restore(SaveStore.load_save(y.old_path())); check.call(SaveStore.load_save(sp)["stats"]["wins"] == 30.0 and SaveStore.load_save(y.old_path())["stats"]["wins"] == 7.0, "önceki kayda dönülür")
	m.explore.close_window(); print("SAVE_OUT=" + ProjectSettings.globalize_path(sp)); m.queue_free(); await tree.process_frame; print("  ✓ kayıt yedeği")
