# Edin — Haftanın İnişi'nin sıralaması: skoru sunucuya yollar, listeyi okur (sunucu/src/index.js). Oyunu hiçbir zaman bekletmez:
# internet yoksa skor kayıtta durur, kapıya her dönüşte yeniden denenir. data/online.json → adres boşsa hiçbir istek yapılmaz.
extends Node

signal changed
var main
var sunucu := ""
var liste := {}            # tur -> sunucunun son yanıtı {hafta, ilk: [...], ben: null|{sira,...}, sayi, gecen: [...], gecen_ben}
var hata := ""
var _busy := {}
var _crown: Node3D

func setup(m) -> void:
	main = m; var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/online.json")); sunucu = d.get("adres", "") if d is Dictionary else ""
	if main.fast: return
	push(); if main.descent == null and sunucu != "" and (main.save.get("hafta") is Dictionary): fetch("tek"); fetch("cift")

func open_() -> bool: return sunucu != ""
func week() -> int: return EdinHafta.no(Time.get_unix_time_from_system())
func name_() -> String: return main.explore.birlik_ui.name_of_me()

## Yalnız bu telefonun bildiği anahtar; sıralamadaki yerimin sahibi benim
func secret() -> String:
	if not main.save.get("kimlik") is String or main.save["kimlik"].length() != 64: main.save["kimlik"] = Crypto.new().generate_random_bytes(32).hex_encode()
	return main.save["kimlik"]

func _url(path: String) -> String: return (sunucu.replace("ws", "http") if sunucu.begins_with("ws") else "https://" + sunucu) + path

func _ask(key: String, path: String, body, done: Callable) -> void:
	if sunucu == "" or _busy.get(key, false): return
	_busy[key] = true; var h := HTTPRequest.new(); h.timeout = 12.0; add_child(h)
	h.request_completed.connect(func(res: int, code: int, _hd, b: PackedByteArray):
		_busy[key] = false; h.queue_free(); var d = JSON.parse_string(b.get_string_from_utf8()) if res == HTTPRequest.RESULT_SUCCESS else null
		done.call(code if res == HTTPRequest.RESULT_SUCCESS else 0, d if d is Dictionary else {}))
	var hd := ["Content-Type: application/json", "Authorization: Bearer " + secret()]
	if h.request(_url(path), hd, HTTPClient.METHOD_POST if body != null else HTTPClient.METHOD_GET, JSON.stringify(body) if body != null else "") != OK: _busy[key] = false; h.queue_free(); done.call(0, {})

## Bekleyen skorları yollar
func push() -> void:
	if sunucu == "": return
	for k in EdinHafta.waiting(main.save): _push(k)

func _push(k: String) -> void:
	var w := int(main.save["hafta"]["no"]); var kat := int(main.save["hafta"][k]["kat"])
	_ask("yolla_" + k, "/hafta/%d/skor" % w, EdinHafta.payload(main.save, k, name_()), func(code: int, _d: Dictionary):
		if main.save.is_empty(): return
		if code == 200 or (code >= 400 and code < 500 and code != 429): EdinHafta.sent(main.save, w, k, kat); main.persist(); if code == 200: fetch(k))   # reddedilen skor yeniden denenmez

func fetch(k: String) -> void:
	_ask("oku_" + k, "/hafta/%d/%s" % [week(), k], null, func(code: int, d: Dictionary):
		hata = "" if code == 200 else ("Sıralamaya ulaşılamadı. İnternetini kontrol et." if code == 0 else "Sıralama şu an açılmıyor.")
		if code == 200 and d.get("ilk") is Array: liste[k] = d; _wear()
		changed.emit())

## Geçen haftanın ilk üçü bu hafta başında taç taşır: altın, gümüş, bronz
func crown_rank() -> int:
	var b := 0
	for k in liste: var r := int(liste[k].get("gecen_ben", 0)); if r > 0 and (b == 0 or r < b): b = r
	return b if b <= 3 else 0
func _wear() -> void:
	if main.descent != null: return
	if _crown: _crown.queue_free(); _crown = null
	var r := crown_rank(); if r == 0: return
	_crown = load("res://scripts/world/arkadas.gd").make_crown(Color(Rules.data["hafta"]["tac"][r - 1])); main.player.add_child(_crown); _crown.position.y = float(main.player.get_node("Model").target_height) + 0.12
