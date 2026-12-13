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
	if gear_q != "":
		var grng := EdinRng.new(777 + lv)
		for b in ["basmu_boynuz_migfer", "basmu_pul_gogus", "basmu_zehir_pence", "basmu_deri_bacak", "kulullu_yuzgec_kanat", "kulullu_pul_boyun", "kulullu_kilcik_kuyruk", "kulullu_inci_tilsim"]:
			var it := EdinGear.make_item(R, s, b, lv, gear_q, grng)
			EdinGear.add_item(R, s, it); EdinGear.equip(R, s, it["uid"])
	var cb := EdinCombat.new(R)
	s["creature"]["hp"] = EdinFightResult.new(R).max_hp(s)
	return s

func fight(lv: int, mid: String, mlv: int, cnt: int, skill: float, seed: int, gear_q := "") -> Dictionary:
	var save := new_save(lv, gear_q)
	var rng := EdinRng.new(seed)
	var fd := EdinField.new(R, save, "kiyi", rng)
	var P: Dictionary = R["field"]["player"]; var M: Dictionary = R["field"]["monster"]
	var keys := []
	for i in cnt:
		var k := "m%d" % i
		fd.engage(k, {"typeId": mid, "level": mlv, "isGuardian": false, "rare": false})
		keys.append(k)
	var st := {}
	for k in keys: st[k] = {"next": APPROACH + float(M["firstAttackDelay"]) + rng.range_f(0.0, float(M["attackInterval"]) * 0.5), "pending": null}
	var t := 0.0; var busy := APPROACH; var heavy_cd := 0.0; var dodge_cd := 0.0; var iframe_until := -1.0
	var sched = null   # bekleyen ağır vuruş / nefes: {at, kind, key}
	var oz := 0.0
	while t < 120.0:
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
		# bekleyen oyuncu vuruşu
		if sched != null and t >= sched["at"]:
			if sched["kind"] == "heavy": fd.player_attack(sched["key"] if fd.foes.has(sched["key"]) and not fd.foes[sched["key"]]["done"] else target, "heavy")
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
				s["pending"] = {"intent": intent, "at": t + (float(M["telegraphTime"]) if tele else float(M["biteWindup"])), "tele": tele,
					"dodge": tele and rng.chance(skill)}
			elif s["pending"] != null and t >= s["pending"]["at"]:
				var p: Dictionary = s["pending"]
				var hit := t > iframe_until
				fd.enemy_strike(k, p["intent"], hit)
				if not hit and p["tele"]: fd.dodged_telegraph(k)
				s["pending"] = null
				s["next"] = t + float(M["attackInterval"]) * rng.range_f(0.8, 1.2)
		if fd.player == null: continue
		# oyuncu: önce telgraftan kaçınma
		if t >= dodge_cd:
			for k in keys:
				if not fd.foes.has(k) or fd.foes[k]["done"]: continue   # ölen canavarın yarım saldırısı yok sayılır
				var s2: Dictionary = st.get(k, {})
				var p2 = s2.get("pending")
				if p2 != null and p2["tele"] and p2["dodge"] and p2["at"] - t <= float(P["iframeTime"]) * 0.8:
					iframe_until = t + float(P["iframeTime"]); dodge_cd = t + float(P["dodgeCooldown"])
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
			busy = t + float(P["heavyWindup"]) + float(P["heavyRecover"]); heavy_cd = t + float(P["heavyCooldown"])
		else:
			fd.player_attack(target, "quick")
			busy = t + float(P["quickInterval"])
	return {"win": false, "t": t, "hp": 0.0, "oz": 0.0}

func _choose(fd: EdinField, heavy_ok: bool) -> String:
	var best_next = null; var best_step := -1
	for p in fd.cb._chain_progress(fd.player):
		var seq: Array = p["chain"]["seq"]
		if p["step"] > best_step: best_step = p["step"]; best_next = seq[p["step"]]
	if best_next == "heavy" and heavy_ok: return "heavy"
	return "quick"

func max_hp(save: Dictionary) -> float:
	return EdinFightResult.new(R).max_hp(save)
