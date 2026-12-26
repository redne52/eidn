# Edin — Çağın görünüşü: bölgenin kendi ışığını, göğünü ve sisini çağın rengine çeker (data/caglar.json → gorunum).
class_name EdinCagView
extends RefCounted

static func data() -> Dictionary: return JSON.parse_string(FileAccess.get_file_as_string("res://data/caglar.json"))
static func _lum(c: Array) -> float: return maxf(0.001, float(c[0]) * 0.3 + float(c[1]) * 0.59 + float(c[2]) * 0.11)
## Rengi, parlaklığını koruyarak t = [r, g, b, ağırlık] rengine çeker; k: ek parlaklık çarpanı
static func _mix(c: Array, t: Array, k := 1.0) -> Array:
	var l := _lum(c) / _lum(t); var o := []; for i in 3: o.append(lerpf(float(c[i]), float(t[i]) * l, float(t[3])) * k)
	return o
static func _mul(c: Array, m: Array) -> Array: return [c[0] * m[0], c[1] * m[1], c[2] * m[2]]

static func tinted(v: Dictionary, g: Dictionary, zone: String) -> Dictionary:
	var o := v.duplicate(true); var dim := func(k: String) -> float: var x := float(g.get(k, 1.0)); return sqrt(sqrt(x)) if zone == "derin" and x < 1.0 else x   # zaten karanlık bölge az kararır
	o["gunes"][2] = _mix(v["gunes"][2], g["gunes"]); o["gunes"][3] = float(v["gunes"][3]) * dim.call("isik")
	o["ortam"] = [_mix(v["ortam"][0], g["ortam_renk"]), float(v["ortam"][1]) * dim.call("ortam")]; o["dolgu"][0] = _mix(v["dolgu"][0], g["ortam_renk"])
	var sis: Array = g["sis"]; var s: Array = v["sis"][0]; var w := float(sis[3]) * (0.45 if zone == "derin" else 1.0)
	o["sis"] = [[lerpf(s[0], sis[0], w), lerpf(s[1], sis[1], w), lerpf(s[2], sis[2], w)], float(v["sis"][1]) * float(g["sis_kat"])]
	for k in v["gok"]: if v["gok"][k] is Array: o["gok"][k] = _mix(v["gok"][k], g["gok_renk"], dim.call("gok"))
	if not v["gok"].has("tepe"): o["gok"]["tepe"] = _mix([0.13, 0.26, 0.5], g["gok_renk"], dim.call("gok"))
	if g.has("yildiz"): o["gok"]["yildiz"] = maxf(float(v["gok"].get("yildiz", 0.0)), float(g["yildiz"]))
	if g.has("bulut_cok"): o["gok"]["bulut_cok"] = float(v["gok"].get("bulut_cok", 0.0)) + float(g["bulut_cok"])
	if g.has("zemin"): for k in o["arazi"]: if k.begins_with("ton"): o["arazi"][k] = _mul(o["arazi"][k], g["zemin"])
	if g.has("bitki"): for k in ["ot", "kuru", "yaprak"]: if o.has(k): o[k] = _mul(o[k], g["bitki"])
	for k in ["simsek", "kontur", "kontur_hedef"]: if g.has(k): o[k] = g[k]
	if g.has("hava") and o["hava"] == "": o["hava"] = g["hava"]
	if g.has("ruh_isigi") and not o.has("ruh_isigi"): o["ruh_isigi"] = g["ruh_isigi"]
	if g.has("alt"): o["alt"] = g["alt"]
	return o
