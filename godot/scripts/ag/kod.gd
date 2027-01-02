# Edin — Oda kodu (saf): aynı Wi-Fi'daki telefonun adresi 4 harfe sığar. Ağın ilk iki sayısını katılan telefon zaten bilir,
# kod yalnız son ikisini taşır; fazladan bir bit yanlış yazılan kodların çoğunu yakalar.
class_name EdinKod
extends RefCounted

const UZUNLUK := 4

static func temiz(t: String, harfler: String) -> String:
	var o := ""
	for c in t.strip_edges().replace("i", "İ").to_upper().replace("İ", "I"): if c in harfler: o += c
	return o

static func wifi(ip: String, harfler: String) -> String:
	var p := ip.split("."); if p.size() != 4: return ""
	var n := int(p[2]) * 256 + int(p[3]); n += 65536 * _denetim(n); var b := harfler.length(); var o := ""
	for i in UZUNLUK: o = harfler[n % b] + o; n /= b
	return o

## Dönen: katılınacak adres; kod geçersizse ""
static func adres(kod: String, benim_ip: String, harfler: String) -> String:
	if kod.length() != UZUNLUK: return ""
	var n := 0
	for c in kod:
		var i := harfler.find(c)
		if i < 0: return ""
		n = n * harfler.length() + i
	var y := n % 65536; if n / 65536 != _denetim(y): return ""
	var p := benim_ip.split("."); return "%s.%s.%d.%d" % [p[0], p[1], y / 256, y % 256] if p.size() == 4 else ""

static func _denetim(n: int) -> int: return (n / 256 * 7 + n % 256 * 3 + 5) / 3 % 2

static func ozel(ip: String) -> bool:
	var p := ip.split("."); if p.size() != 4: return false
	return ip.begins_with("192.168.") or ip.begins_with("10.") or (p[0] == "172" and int(p[1]) >= 16 and int(p[1]) <= 31)

## Bu cihazın yerel adresleri, Wi-Fi ve paylaşılan bağlantı önce. ag: IP.get_local_interfaces()
static func adresler(ag: Array) -> Array:
	var l := []
	for a in ag:
		var ad := (str(a.get("name", "")) + " " + str(a.get("friendly", ""))).to_lower(); var k := 1
		if ad.contains("wlan") or ad.contains("wi-fi") or ad.contains("wifi") or ad.begins_with("ap") or ad.begins_with("wl"): k = 0
		elif ad.contains("rmnet") or ad.contains("ccmni") or ad.contains("tun") or ad.contains("docker") or ad.contains("veth") or ad.contains("virtual"): k = 3
		for ip in a.get("addresses", []): if ozel(ip): l.append([k + (0 if str(ip).begins_with("192.168.") else 0.5), ip])
	l.sort(); return l.map(func(x): return x[1])
