# Edin — Saha savaşı botu (simülasyon ve testler için). Oyundaki çekirdeği (EdinField) kullanır; hareketi
# sabit gecikmelerle basitleştirir: herkes menzilde, yaklaşma ve kaçınma sonrası dönüş süreleri sabittir.
# Bot zincirleri tamamlar, Kan Ateşi dolunca nefes kullanır, telgrafların "beceri" oranında kaçınır.
class_name EdinFieldBot
extends RefCounted

const DT := 0.05
const APPROACH := 1.0      # savaş başında yaklaşma (sn)
const REAPPROACH := 0.3    # kaçınmadan sonra hedefe dönüş (sn)

var R: Dictionary
var tpl: Dictionary

func _init(rules: Dictionary, new_game_tpl: Dictionary) -> void:
	R = rules; tpl = new_game_tpl

## gear_q: "" ekipmansız; aksi hâlde 8 yuvanın hepsi bu kalitede, ejderhanın seviyesinde (Kıyı eşyaları)
func new_save(lv: int, gear_q := "") -> Dictionary:
	var s: Dictionary = tpl.duplicate(true)
	s["creature"]["level"] = lv
	s["flags"]["firstFightDone"] = true
	if gear_q != "":   # "kizil:anzu_kanat+basmu_dis": tam Mistik takım, yalnız bu güçlerle
		var want := Array(gear_q.get_slice(":", 1).split("+", false)) if ":" in gear_q else []; gear_q = gear_q.get_slice(":", 0)
		var grng := EdinRng.new(777 + lv)
		for b in ["basmu_boynuz_migfer", "basmu_pul_gogus", "basmu_zehir_pence", "basmu_deri_bacak", "kulullu_yuzgec_kanat", "kulullu_pul_boyun", "kulullu_kilcik_kuyruk", "kulullu_inci_tilsim"]:
			var it := EdinGear.make_item(R, s, b, lv, gear_q, grng)
			it["guc"] = ""; var P: Dictionary = R["gear"]["powers"]
			for w in want:
				if it["slot"] == (R["gear"]["bases"][P[w]["base"]]["slot"] if P[w].has("base") else P[w]["slots"][0]): it["guc"] = w; want.erase(w); break
			EdinGear.add_item(R, s, it); EdinGear.equip(R, s, it["uid"])
	var cb := EdinCombat.new(R)
	s["creature"]["hp"] = EdinFightResult.new(R).max_hp(s)
	return s

func fight(lv: int, mid: String, mlv: int, cnt: int, skill: float, seed: int, gear_q := "") -> Dictionary:
	var list := []
	for i in cnt: list.append({"typeId": mid, "level": mlv, "isGuardian": false, "rare": false})
	var save := new_save(lv, gear_q); save["belt"] = [null, null, null]   # canavar dengesi iksirsiz ölçülür
	return fight_list(save, list, skill, seed)

## Bekçi ya da ara patron (id) savaşı; kemerde belt kadar can iksiri vardır (bot canı %45'in altında içer)
func fight_boss(lv: int, id: String, skill: float, seed: int, gear_q := "", potions := 2) -> Dictionary:
	var save := new_save(lv, gear_q); save["belt"] = [{"itemId": "can_iksiri", "count": potions} if potions > 0 else null, null, null]
	return fight_list(save, [boss(id)], skill, seed)

func boss(id: String) -> Dictionary:
	for z in R["zones"]: if z["guardian"]["id"] == id: return {"typeId": id, "level": int(z["guardian"]["level"]), "isGuardian": true, "rare": false}
	var d: Dictionary = R["field"]["minibosses"][id]
	return {"typeId": d["type"], "miniId": id, "name": d["name"], "level": int(d["level"]), "isGuardian": false, "rare": true, "mods": d["mods"], "minQuality": d["minQuality"]}

func fight_list(save: Dictionary, monsters: Array, skill: float, seed: int, zone := "kiyi", rule := "") -> Dictionary:
	var rng := EdinRng.new(seed)
	var fd := EdinField.new(R, save, zone, rng); fd.inis_rule = rule
	var P: Dictionary = R["field"]["player"]; var M: Dictionary = R["field"]["monster"]
	var keys := []; var drink := 0.0
	for i in monsters.size():
		var k := "m%d" % i
		fd.engage(k, monsters[i]); keys.append(k)
	var cap := 120.0 if EdinField.tier(monsters[0]) == "monster" else 300.0
	var st := {}
	for k in keys: st[k] = {"next": APPROACH + float(M["firstAttackDelay"]) + rng.range_f(0.0, float(M["attackInterval"]) * 0.5), "pending": null}
	var t := 0.0; var busy := APPROACH; var heavy_cd := 0.0; var dodge_cd := 0.0; var dodge2 := 0.0; var iframe_until := -1.0
	var sched = null   # bekleyen ağır vuruş / nefes: {at, kind, key}
	var oz := 0.0
	while t < cap:
		t += DT
		fd.tick(DT)
		for res in fd.results: if res["winner"] == "player": oz += res["oz"]
		var died := false
		for res in fd.results: if res["winner"] == "enemy": died = true
		fd.results.clear()
		if died: return {"win": false, "t": t, "hp": 0.0, "oz": 0.0}
		var alive := fd.engaged_keys()
		if alive.is_empty(): return {"win": true, "t": t, "hp": save["creature"]["hp"] / max_hp(save), "oz": oz}
		var target: String = alive[0]
		if t >= drink and fd.player["hp"] < fd.player["maxHp"] * 0.45 and EdinCamp.belt_count(save, "can_iksiri") > 0: fd.use_item("can_iksiri"); drink = t + fd.pw.potion_cooldown()
		# bekleyen oyuncu vuruşu
		if sched != null and t >= sched["at"]:
			if sched["kind"] == "heavy": 
				if fd.pw.heavy_reset(fd.player_attack(sched["key"] if fd.foes.has(sched["key"]) and not fd.foes[sched["key"]]["done"] else target, "heavy")): heavy_cd = 0.0
			else: fd.player_breath(target, alive)
			sched = null
		# canavarlar
		for k in keys:
			if not fd.foes.has(k) or fd.foes[k]["done"]: continue
			var s: Dictionary = st[k]
			if s["pending"] == null and t >= s["next"]:
				if not fd.enemy_ready(k): s["next"] = t + 0.5; continue
				var intent := fd.enemy_intent(k)
				var tele := intent != "quick"
				var pt: Dictionary = fd.pick_pattern(k, intent) if tele else {}
				s["pending"] = {"intent": intent, "devam": pt.get("devam"), "at": t + (float(pt["sure"]) if tele else float(fd.params(fd.foes[k]["b"]["monster"])["biteWindup"])), "tele": tele,
					"dodge": tele and rng.chance(skill)}
			elif s["pending"] != null and t >= s["pending"]["at"]:
				var p: Dictionary = s["pending"]
				var hit := t > iframe_until
				fd.enemy_strike(k, p["intent"], hit)
				if not hit and p["tele"]: fd.dodged_telegraph(k)
				s["pending"] = {"intent": p["intent"], "devam": null, "at": t + float(p["devam"]["sure"]), "tele": true, "dodge": rng.chance(skill)} if p["devam"] != null and fd.foes.has(k) else null   # çağ saldırısı: hemen ikincisi
				if fd.foes.has(k): s["next"] = t + fd.attack_interval(k) * rng.range_f(0.8, 1.2)
		if fd.player == null: continue
		# oyuncu: önce telgraftan kaçınma
		if t >= dodge_cd or (fd.pw.extra_dodges() > 0 and t >= dodge2):
			for k in keys:
				if not fd.foes.has(k) or fd.foes[k]["done"]: continue   # ölen canavarın yarım saldırısı yok sayılır
				var s2: Dictionary = st.get(k, {})
				var p2 = s2.get("pending")
				if p2 != null and p2["tele"] and p2["dodge"] and p2["at"] - t <= float(P["iframeTime"]) * 0.8:
					iframe_until = t + float(P["iframeTime"])
					if t >= dodge_cd: dodge_cd = t + fd.pw.dodge_cooldown()
					else: dodge2 = t + fd.pw.dodge_cooldown() * 2.0
					busy = max(busy, t + float(P["dodgeTime"]) + REAPPROACH); sched = null
					break
		if t < busy or sched != null: continue
		var pts: int = int(fd.player["points"])
		if fd.can_breathe() and pts >= int(R["combat2"]["maxPoints"]):
			sched = {"at": t + float(P["breathWindup"]), "kind": "breath", "key": target}
			busy = t + float(P["breathWindup"]) + 0.3
			continue
		var move := _choose(fd, t >= heavy_cd)
		if move == "heavy":
			sched = {"at": t + float(P["heavyWindup"]), "kind": "heavy", "key": target}
			busy = t + float(P["heavyWindup"]) + float(P["heavyRecover"]); heavy_cd = t + float(P["heavyCooldown"]); fd.pw.brace(float(P["heavyWindup"]) + 0.1)
		else:
			if fd.pw.heavy_reset(fd.player_attack(target, "quick")): heavy_cd = 0.0
			busy = t + float(P["quickInterval"])
	return {"win": false, "t": t, "hp": 0.0, "oz": 0.0}

## Yedi Kat'ın bir katı (inis_sim.gd ve testler). {win, t, oz}: dalgalar art arda; ortam vuruşları yaklaşık sayılır
func fight_floor(save: Dictionary, p: Dictionary, skill: float, seed: int) -> Dictionary:
	var t := 0.0; var waves: Array = p["dalgalar"]; var i := 0; var K: Dictionary = R["inis"]["kurallar"][p["kural"]]; var rng := EdinRng.new(seed + 5)
	while i < waves.size() or (p["tur"] == "dayan" and t < float(p["sure"])):
		var w: Array = waves[0] if p["tur"] == "dayan" else waves[i]; i += 1
		if p["tur"] == "dayan" and t >= float(p["sure"]): break
		var r := fight_list(save, w.map(func(m): return m.duplicate(true)), skill, seed + i * 13, "derin", p["kural"]); t += r["t"] + float(R["inis"]["dalga"]["ara"])
		if not r["win"]: return {"win": false, "t": t}
		if K.has("hasar"): for k in int(r["t"] / float(K["aralik"])): if rng.chance((1.0 - skill) * 0.5): save["creature"]["hp"] = maxf(1.0, float(save["creature"]["hp"]) - max_hp(save) * float(K["hasar"]))
	return {"win": true, "t": t}

func _choose(fd: EdinField, heavy_ok: bool) -> String:
	var best_next = null; var best_step := -1
	for p in fd.cb._chain_progress(fd.player):
		var seq: Array = p["chain"]["seq"]
		if p["step"] > best_step: best_step = p["step"]; best_next = seq[p["step"]]
	if best_next == "heavy" and heavy_ok: return "heavy"
	return "quick"

func max_hp(save: Dictionary) -> float:
	return EdinFightResult.new(R).max_hp(save)
