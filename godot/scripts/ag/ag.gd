# Edin — İki telefon arasındaki bağlantı (autoload "Ag"; sahne yeniden yüklenirken açık kalır). İki yol, aynı ileti biçimi:
#   wifi     : odayı kuran telefon kapı açar, arkadaşı doğrudan bağlanır. Sunucu ve internet gerekmez.
#   internet : ikisi de sunucuya (sunucu/, Cloudflare Worker) bağlanır; sunucu yalnız iletileri birbirine aktarır.
# Oyun bilmez, yalnız taşır: iletiler sözlüktür (t = tür). Oyun tarafı world/birlik.gd ve world/birlik_ui.gd'dedir.
class_name EdinAg
extends Node

signal degisti                      # durum ya da arkadaş bilgisi değişti
signal geldi(m: Dictionary)
signal koptu(neden: String)

static var it: EdinAg = null
var durum := ""                     # "" kapalı · "bekliyor" oda açık, arkadaş yok · "baglaniyor" · "bagli"
var kurucu := false
var internet := false
var kod := ""
var es := {}                        # arkadaşın tanıtımı (selam); boşsa henüz gelmedi
var selam := {}                     # benim tanıtımım
var N: Dictionary                   # rules.birlik.ag
var ws: WebSocketPeer = null
var srv: TCPServer = null
var _son := 0.0                     # son iletinin zamanı
var _ping := 0.0
var _t := 0.0
var _basla := 0.0
var _adaylar := []                  # denenecek adresler (telefonun birden çok ağı olabilir)
var gecikme := 0.0                  # testler: gelen iletileri bu kadar saniye bekletir
var sayac := [0, 0]                 # gönderilen ileti ve bayt (ölçüm)
var _kuyruk := []

func _ready() -> void: it = self; process_mode = Node.PROCESS_MODE_ALWAYS; N = get_node("/root/Rules").data["birlik"]["ag"]

func bagli() -> bool: return durum == "bagli" and not es.is_empty()

# ---------------------------------------------------------------- oda kur, katıl, kapat
## Aynı Wi-Fi: dönen "" ya da neden kurulamadığı
func kur_wifi(ben: Dictionary, ip := "") -> String:
	kapat(); if ip == "": var l := EdinKod.adresler(IP.get_local_interfaces()); ip = l[0] if not l.is_empty() else ""
	if ip == "": return "Telefon bir Wi-Fi ağına bağlı değil."
	srv = TCPServer.new(); if srv.listen(int(N["port"])) != OK: srv = null; return "Oda açılamadı. Oyunu kapatıp yeniden aç."
	selam = ben; kurucu = true; internet = false; kod = EdinKod.wifi(ip, N["harfler"]); _yeni("bekliyor"); return ""

func katil_wifi(ben: Dictionary, k: String, ip := "") -> String:
	kapat(); _adaylar = []
	for b in ([ip] if ip != "" else EdinKod.adresler(IP.get_local_interfaces())): var a := EdinKod.adres(k, b, N["harfler"]); if a != "" and not a in _adaylar: _adaylar.append(a)
	if _adaylar.is_empty(): return "Telefon bir Wi-Fi ağına bağlı değil." if ip == "" and EdinKod.adresler(IP.get_local_interfaces()).is_empty() else "Bu kod yanlış. Arkadaşının ekranındaki kodu yaz."
	selam = ben; kurucu = false; internet = false; kod = k; _sonraki(); return ""

func _sonraki() -> void: _ac("ws://%s:%d" % [_adaylar.pop_front(), int(N["port"])])

func kur_internet(ben: Dictionary, sunucu: String) -> void: kapat(); selam = ben; kurucu = true; internet = true; _ac(_url(sunucu) + "/kur")
func katil_internet(ben: Dictionary, sunucu: String, k: String) -> void: kapat(); selam = ben; kurucu = false; internet = true; kod = k; _ac(_url(sunucu) + "/katil/" + k)
static func _url(s: String) -> String: return s if s.begins_with("ws") else "wss://" + s

func _ac(url: String) -> void:
	ws = _peer(); _basla = _t
	if ws.connect_to_url(url) != OK: _bitti("Bağlanılamadı."); return
	_yeni("baglaniyor")

static func _peer() -> WebSocketPeer: var w := WebSocketPeer.new(); w.inbound_buffer_size = 1 << 18; w.outbound_buffer_size = 1 << 18; w.max_queued_packets = 4096; return w

func _yeni(d: String) -> void: durum = d; _son = _t; degisti.emit()

## Bağlantıyı kapatır; arkadaşa haber gider. Sinyal göndermez (kapatan zaten bilir).
func kapat() -> void:
	if ws and ws.get_ready_state() == WebSocketPeer.STATE_OPEN: ws.send(var_to_bytes({"t": "cikti"})); ws.poll(); ws.close()
	if srv: srv.stop()
	var vardi := durum != ""; ws = null; srv = null; durum = ""; es = {}; kod = ""; _kuyruk = []; _adaylar = []
	if vardi: degisti.emit()

func _bitti(neden: String) -> void:
	var b := durum; kapat(); if b != "": koptu.emit(neden)

# ---------------------------------------------------------------- iletiler
func yolla(m: Dictionary) -> void:
	if ws and ws.get_ready_state() == WebSocketPeer.STATE_OPEN: var b := var_to_bytes(m); ws.send(b); _ping = _t; sayac[0] += 1; sayac[1] += b.size()

func _process(dt: float) -> void:
	_t += dt / maxf(0.01, Engine.time_scale)   # vuruş duraklaması ve ağır çekim ağı etkilemez
	if srv and ws == null and srv.is_connection_available():
		ws = _peer(); if ws.accept_stream(srv.take_connection()) != OK: ws = null
		else: _basla = _t
	elif srv and ws != null and srv.is_connection_available(): srv.take_connection().disconnect_from_host()   # oda iki kişilik
	if ws == null: return
	ws.poll(); var s := ws.get_ready_state()
	if s == WebSocketPeer.STATE_OPEN:
		if durum in ["baglaniyor", "bekliyor"] and not internet: _tanis()
		while ws != null and ws.get_available_packet_count() > 0:
			var p := ws.get_packet(); _son = maxf(_son, _t)
			if ws.was_string_packet(): _sunucu(p.get_string_from_utf8())
			elif gecikme > 0.0: _kuyruk.append([_t + gecikme, p])
			else: _al(p)
		while not _kuyruk.is_empty() and _kuyruk[0][0] <= _t: _al(_kuyruk.pop_front()[1])
		if ws == null: return
		if _t - _ping > 2.0: yolla({"t": "ping"})
		if durum == "bagli" and _t - _son > float(N["sessizSn"]): _bitti("Arkadaşının bağlantısı koptu.")
	elif s == WebSocketPeer.STATE_CLOSED:
		var c := ws.get_close_code(); ws = null
		if kurucu and not internet and durum == "bekliyor": return   # yarım kalan bir deneme; oda açık kalır
		if durum == "baglaniyor" and not _adaylar.is_empty(): _sonraki(); return
		_bitti({4001: "Böyle bir oda yok. Kodu arkadaşından yeniden iste.", 4002: "Bu oda dolu.", 4003: "Oda uzun süre boş kaldı ve kapandı."}.get(c, "Arkadaşının bağlantısı koptu." if durum == "bagli" else ("Sunucuya ulaşılamadı. İnternetini kontrol et." if internet else "Odaya ulaşılamadı. İki telefon aynı Wi-Fi'da mı?")))
	elif s == WebSocketPeer.STATE_CONNECTING and _t - _basla > float(N["beklemeSn"]) * (0.4 if not _adaylar.is_empty() else 1.0):
		ws = null
		if kurucu and not internet: return
		if not _adaylar.is_empty(): _sonraki()
		else: _bitti("Odaya ulaşılamadı. İki telefon aynı Wi-Fi'da mı?" if not internet else "Sunucuya ulaşılamadı. İnternetini kontrol et.")

func _tanis() -> void: ws.set_no_delay(true); durum = "bagli"; _son = _t; yolla(selam.merged({"t": "selam"}, true))

## Sunucunun kendi sözleri yazıdır: oda kodu, arkadaş geldi, arkadaş gitti
func _sunucu(t: String) -> void:
	var m = JSON.parse_string(t); if not internet or not m is Dictionary: return
	match m.get("t", ""):
		"oda": kod = str(m.get("kod", "")); _yeni("bekliyor")
		"hazir": _tanis()
		"gitti": _bitti("Arkadaşının bağlantısı koptu.")
		"hata": _bitti({"yok": "Böyle bir oda yok. Kodu arkadaşından yeniden iste.", "dolu": "Bu oda dolu.", "bos": "Oda uzun süre boş kaldı ve kapandı."}.get(m.get("neden", ""), "Sunucu odayı kapattı."))

func _al(p: PackedByteArray) -> void:
	var m = bytes_to_var(p); if not m is Dictionary or not m.get("t") is String: return   # nesne çözülmez: yalnız veri
	match m["t"]:
		"ping": return
		"yukle": _son = _t + float(N["yukleSn"]); return   # arkadaşın sahnesi yükleniyor: bu süre sessiz kalabilir
		"cikti": _bitti("Arkadaşın ayrıldı."); return
		"selam":
			if m.get("surum") != selam.get("surum"): _bitti("Oyun sürümleriniz farklı. İkiniz de en yeni sürümü kurun."); return
			es = m; degisti.emit(); return
	if not es.is_empty(): geldi.emit(m)
