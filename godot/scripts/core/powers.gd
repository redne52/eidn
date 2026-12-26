# Edin — Eşya güçleri (Efsanevi ve Mistik). Saf mantık: düğüm/sahne yok. Sayılar rules.json → gear.powers.
# v2 vuruşu olduğu gibi hesaplanır; güç, sonucun ÜSTÜNE eklenir (combat.gd değişmez) ve zar tüketmez: güçsüz takımda
# saha savaşı eskisiyle birebir aynı kalır. Aynı anda en çok gear.maxPowers güç çalışır.
# Me levhaları ve iniş kutları da burada işler (et: EdinEtki.total); olay kimlikleri "me:<levha>".
# Sahneye {"type": "power", "id", "key", "dmg"?} olayları gider.
class_name EdinPowers
extends RefCounted

var f: EdinField
var P: Dictionary
var on := {}                # çalışan güçler: kimlik -> sayıları
var heavies := 0
var storm_until := -1.0     # Fırtına Adımı
var moon_until := -1.0      # Hilal
var guard_until := -1.0     # Kraliçe'nin Pulları
var guard_ready := -1.0
var et := {}                # Me levhaları + iniş kutları/bedelleri (EdinEtki)
var quicks := 0
var brace_until := -1.0     # Kale: Ağır hazırlığı
var echo := {}              # Alev: {at, dmg: {anahtar: hasar}}

func e(k: String) -> float: return float(et.get(k, 0.0))

func _init(field: EdinField) -> void:
	f = field; P = field.R["gear"]["powers"]

func refresh() -> void:
	et = EdinEtki.total(f.R, f.save); quicks = 0; brace_until = -1.0; echo = {}
	on = {}; heavies = 0; storm_until = -1.0; moon_until = -1.0; guard_until = -1.0
	for id in EdinGear.active_powers(f.R, f.save): on[id] = P[id]

## Güç açıklaması: {alan} sayı, {alan%} yüzde
static func text(R: Dictionary, id: String) -> String:
	var d: Dictionary = R["gear"]["powers"][id]; var t: String = d["text"]
	for k in d:
		if d[k] is float or d[k] is int: t = t.replace("{%s%%}" % k, str(roundi(float(d[k]) * 100.0))).replace("{%s}" % k, String.num(float(d[k]), 1).trim_suffix(".0").replace(".", ","))
	return t

## Şu an süren güç ("" yok)
func running() -> String:
	if f.player == null: return ""
	for x in [["kralice_pul", guard_until], ["uridimmu_hilal", moon_until], ["firtina_adimi", storm_until]]: if on.has(x[0]) and f.time <= x[1]: return x[0]
	return ""

func breath_range_mult() -> float: return float(on["usumgallu_tac"]["range"]) if on.has("usumgallu_tac") else 1.0

# ---------------------------------------------------------------- hasar çarpanları
## Oyuncunun vuruş çarpanı (vuruştan önce okunur)
func out_mult(foe: Dictionary, breath := false, move := "") -> float:
	var m := 1.0
	if on.has("kor_zinciri") and move != "" and f.cb._completing_chain(f.player, move) != null: m += float(on["kor_zinciri"]["bonus"])
	if on.has("avci") and foe["hp"] < foe["maxHp"] * float(on["avci"]["below"]): m += float(on["avci"]["bonus"])
	if on.has("firtina_adimi") and f.time <= storm_until: m += float(on["firtina_adimi"]["bonus"])
	if on.has("uridimmu_hilal") and f.time <= moon_until: m += float(on["uridimmu_hilal"]["bonus"])
	if on.has("kralice_pul") and f.time <= guard_until: m += float(on["kralice_pul"]["bonus"])
	if breath and on.has("usumgallu_tac"): m += float(on["usumgallu_tac"]["bonus"])
	if et.is_empty(): return m
	m += e("hasar") + e("yara") * (1.0 - clampf(f.player["hp"] / f.player["maxHp"], 0.0, 1.0))
	if foe["hp"] >= foe["maxHp"]: m += e("ilk_vurus")
	if breath: m += e("nefes")
	elif move == "heavy": m += e("agir")
	elif move == "quick" and quicks % 3 == 2: m += e("uc_vurus")
	if et.has("zincir") and move != "" and f.cb._completing_chain(f.player, move) != null: m += e("zincir")
	return maxf(0.2, m)

## Ağır saldırıya hazırlanma (Kale), kaçınma ve iksir ayarları: sahne ve bot okur
func brace(sec: float) -> void: brace_until = f.time + sec
func dodge_cooldown() -> float: return float(f.F["player"]["dodgeCooldown"]) * clampf(1.0 - _live("kacin_hiz"), 0.3, 2.0)
func extra_dodges() -> int: return int(_live("kacin_hak"))
func potion_cooldown() -> float: return float(f.F["world"]["itemCooldownSec"]) * clampf(1.0 - _live("iksir_hiz"), 0.3, 1.0)
func heavy_reset(events: Array) -> bool:
	return e("krit_agir") > 0.0 and events.any(func(v): return v["type"] == "hit" and v["by"] == "player" and v["result"] == "crit")
func _live(k: String) -> float: return e(k) if f.player != null else float(EdinEtki.total(f.R, f.save).get(k, 0.0))

## by tarafının olaylardaki vuruşlarını çarpar; kurbanın canını vuruş öncesi candan (hp0) yeniden hesaplar
static func scale(events: Array, by: String, victim: Dictionary, hp0: float, m: float, crit := 0.0) -> void:
	if m == 1.0 and crit == 0.0: return
	var sum := 0.0
	for ev in events:
		if ev["type"] == "hit" and ev["by"] == by and ev["dmg"] > 0: ev["dmg"] = maxf(1.0, EdinCombat.jround(ev["dmg"] * m * (1.0 + crit if ev["result"] == "crit" else 1.0))); sum += ev["dmg"]
	if sum > 0.0: victim["hp"] = maxf(0.0, hp0 - sum)

# ---------------------------------------------------------------- tetikleyiciler
func _hurt(id: String, key: String, dmg: float, events: Array) -> void:
	var e: Dictionary = f.foes[key]["e"]
	if f.foes[key]["done"] or e["hp"] <= 0: return
	var d := maxf(1.0, EdinCombat.jround(dmg)); e["hp"] = maxf(0.0, e["hp"] - d)
	events.append({"type": "power", "id": id, "key": key, "dmg": d})

func _atk_hit(key: String, mult: float) -> float:
	return EdinCombat.base_damage(f.cb.eff_atk(f.player, f.foes[key]["b"]), f.foes[key]["e"]["stats"]["def"]) * mult

func _poison(key: String, val: float, events: Array) -> void:
	var e: Dictionary = f.foes[key]["e"]
	if f.foes[key]["done"] or e["hp"] <= 0: return
	var old = f.cb._status(e, "zehir"); var t := int(on["basmu_dis"]["turns"])
	f.cb._add_status(e, "zehir", t, maxf(val, float(old["value"]) if old and old["value"] else 0.0))
	events.append({"type": "power", "id": "basmu_dis", "key": key})

## Oyuncunun vuruşundan sonra (hedefin ölümü henüz işlenmedi)
func after_attack(key: String, move: String, events: Array) -> void:
	if move == "quick" and events.any(func(v): return v["type"] == "hit" and v["by"] == "player" and v["result"] != "dodge"): quicks += 1
	if on.is_empty(): return
	var landed := false; var crit := false; var chain := false
	for ev in events:
		if ev["type"] == "hit" and ev["by"] == "player" and ev["result"] != "dodge": landed = true; crit = crit or ev["result"] == "crit"
		if ev["type"] == "combo" and ev["by"] == "player": chain = true
	if not landed: return
	if crit and on.has("kan_tasi") and f.player["hp"] > 0 and f.player["hp"] < f.player["maxHp"]:
		var h: float = minf(EdinCombat.jround(f.player["maxHp"] * float(on["kan_tasi"]["heal"])), f.player["maxHp"] - f.player["hp"]); f.player["hp"] += h
		events.append({"type": "heal", "on": "player", "amount": h, "source": "kan_tasi"})
	if chain and on.has("kor_zinciri"):
		f.cb._add_points(f.foes[key]["b"], f.player, int(on["kor_zinciri"]["points"]), events); events.append({"type": "power", "id": "kor_zinciri", "key": key})
	if move != "heavy": return
	if on.has("basmu_dis"): _poison(key, maxf(1.0, EdinCombat.jround(f.cb.eff_atk(f.player, f.foes[key]["b"]) * float(on["basmu_dis"]["perTurn"]))), events)
	if on.has("lahmu_kapi"):
		heavies += 1
		if heavies % int(on["lahmu_kapi"]["every"]) == 0:
			for k in [key] + f.near_keys(key, float(on["lahmu_kapi"]["radius"])):
				_hurt("lahmu_kapi", k, _atk_hit(k, float(on["lahmu_kapi"]["mult"])), events)

## Nefesten sonra: Ušumgallu'nun Tacı can yakar (öldürmez)
func after_breath(events: Array) -> void:
	if not on.has("usumgallu_tac") or f.player == null: return
	var c: float = minf(f.player["hp"] - 1.0, EdinCombat.jround(f.player["maxHp"] * float(on["usumgallu_tac"]["cost"])))
	if c > 0.0: f.player["hp"] -= c; events.append({"type": "power", "id": "usumgallu_tac", "on": "player", "dmg": c})

## Uyarılı saldırıdan tam zamanında kaçınıldı
func on_dodge(key: String, events: Array) -> void:
	if e("dondur") > 0.0: f.foes[key]["stunned_until"] = maxf(f.foes[key]["stunned_until"], f.time + e("dondur")); events.append({"type": "power", "id": "me:golge", "key": key})
	if on.has("firtina_adimi"): storm_until = f.time + float(on["firtina_adimi"]["sec"]); events.append({"type": "power", "id": "firtina_adimi", "on": "player"})
	if on.has("anzu_kanat"): _hurt("anzu_kanat", key, _atk_hit(key, float(on["anzu_kanat"]["mult"])), events)

func taken_mult() -> float:
	var m := float(on["kralice_pul"]["taken"]) if on.has("kralice_pul") and f.time <= guard_until else 1.0
	return m if et.is_empty() else m * maxf(0.2, 1.0 + e("alinan")) * (maxf(0.1, 1.0 - e("agir_zirh")) if f.time <= brace_until else 1.0)

## Alev Me'si: nefesin verdiği hasarın bir kısmı kısa süre sonra yeniden iner (EdinField.tick çağırır)
func note_breath(events: Array) -> void:
	if e("yanki") <= 0.0: return
	var d := {}
	for ev in events: if ev["type"] == "hit" and ev["by"] == "player" and ev["dmg"] > 0: d[ev["key"]] = float(d.get(ev["key"], 0.0)) + ev["dmg"] * e("yanki")
	echo = {"at": f.time + 0.6, "dmg": d}
func step_echo() -> Array:
	var out := []
	if echo.is_empty() or f.time < echo["at"]: return out
	var d: Dictionary = echo["dmg"]; echo = {}
	for k in d: if f.foes.has(k): _hurt("me:alev", k, d[k], out)
	return out

## Canavarın isabet eden vuruşundan sonra (oyuncunun ölümü henüz işlenmedi)
func after_taken(key: String, events: Array) -> void:
	if on.is_empty(): return
	var got := 0.0; var blocked := false
	for ev in events: if ev["type"] == "hit" and ev["by"] == "enemy" and ev["result"] != "dodge": got += ev["dmg"]; blocked = blocked or ev["result"] == "block"
	if blocked and on.has("uridimmu_hilal"): moon_until = f.time + float(on["uridimmu_hilal"]["sec"]); events.append({"type": "power", "id": "uridimmu_hilal", "on": "player"})
	if got > 0.0 and on.has("diken"): _hurt("diken", key, got * float(on["diken"]["reflect"]), events)
	if on.has("kralice_pul") and f.player["hp"] > 0 and f.player["hp"] < f.player["maxHp"] * float(on["kralice_pul"]["below"]) and f.time >= guard_ready:
		guard_until = f.time + float(on["kralice_pul"]["sec"]); guard_ready = f.time + float(on["kralice_pul"]["cooldown"]); events.append({"type": "power", "id": "kralice_pul", "on": "player"})

## Düşman öldü: zehri yanındakilere sıçrar
func on_kill(key: String, events: Array) -> void:
	if e("olum_can") > 0.0 and f.player["hp"] > 0 and f.player["hp"] < f.player["maxHp"]:
		var h: float = minf(EdinCombat.jround(f.player["maxHp"] * e("olum_can")), f.player["maxHp"] - f.player["hp"]); f.player["hp"] += h; events.append({"type": "heal", "on": "player", "amount": h, "source": "me"})
	if e("olum_puan") > 0.0: f.cb._add_points(f.foes[key]["b"], f.player, int(e("olum_puan")), events)
	if not on.has("basmu_dis"): return
	var z = f.cb._status(f.foes[key]["e"], "zehir")
	if z: for k in f.near_keys(key, float(on["basmu_dis"]["radius"])): _poison(k, float(z["value"]), events)

## Yenilgi anı: İnanna bir kez kaldırır. Hak kayıtta tutulur, kapıda yenilenir (EdinGear.rest)
func revive(events: Array) -> bool:
	if not on.has("inanna") or f.save["gear"].get("inannaUsed", false): return false
	f.save["gear"]["inannaUsed"] = true; f.player["hp"] = maxf(1.0, EdinCombat.jround(f.player["maxHp"] * float(on["inanna"]["hp"])))
	f.player["statuses"] = f.player["statuses"].filter(func(s): return s["id"] == "bandaj")
	events.append({"type": "power", "id": "inanna", "on": "player"}); return true
