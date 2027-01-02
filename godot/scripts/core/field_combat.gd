# Edin — Saha savaşı çekirdeği (gerçek zamanlı). Saf mantık: düğüm/sahne yok.
# v2 savaş motorunu (combat.gd) DEĞİŞTİRMEDEN kullanır: her canavar için ayrı bir v2 savaş sözlüğü (b) tutulur,
# oyuncu dövüşçüsü hepsinde ORTAKTIR. Vuruş, zincir, Kan Ateşi, bitirici, karşı saldırı ve durum etkileri
# v2 fonksiyonlarıyla (_do_move, _do_finisher, _strike, _end_of_turn) hesaplanır; saha yalnız "ne zaman"ı belirler.
# Zamanlama sayıları rules.json → field. Canavar ölünce fight_result.finish() ile v2 zaferiyle aynı ödül verilir.
class_name EdinField
extends RefCounted

var R: Dictionary
var F: Dictionary
var cb: EdinCombat
var fr: EdinFightResult
var rng: EdinRng
var save: Dictionary
var zone_id: String
var player = null          # ortak v2 dövüşçüsü (ilk çatışmada kurulur)
var foes := {}             # anahtar -> {b, e, t0, counter_until, stunned_until, done}
var time := 0.0
var last_hit_t := -99.0
var _tick_acc := 0.0
var _dummy := {"hp": 0.0, "statuses": [], "guarding": false}
var dead := false
var hold := false          # iniş: dalga arasında dövüşçü (Kan Ateşi, süren güçler) korunur
var ortak := false          # Kan Kardeşi: arkadaş yanında; canı biten ejderha yenilmez, yere düşer
var down := false           # yerde: arkadaşı kaldırana ya da kat bitene kadar vuramaz, vurulmaz
var kardes := {}            # anahtar -> {n, t}: arkadaşın art arda hızlı vuruşları (Kardeş Zinciri)
var inis_rule := ""        # Yedi Kat: bu katın kuralı (öz çarpanı)
var pw: EdinPowers         # Efsanevi/Mistik eşya güçleri
var near := Callable()     # (anahtar, yarıçap) -> yakındaki savaşan canavarların anahtarları; sahne verir, yoksa hepsi yakın sayılır

func _init(rules: Dictionary, save_dict: Dictionary, zone: String, r: EdinRng) -> void:
	R = rules; F = rules["field"]; save = save_dict; zone_id = zone; rng = r
	cb = EdinCombat.new(rules); fr = EdinFightResult.new(rules); pw = EdinPowers.new(self)

## Bu canavarın yakınındaki, savaşta olan diğer canavarlar
func near_keys(key: String, radius: float) -> Array:
	return engaged_keys().filter(func(k): return k != key and (not near.is_valid() or near.call(key, k, radius)))

func breath_range() -> float: return float(F["player"]["breathRange"]) * pw.breath_range_mult()

# ---------------------------------------------------------------- çatışma
func _make_player() -> Dictionary:
	var c: Dictionary = save["creature"]
	var popts := {"kind": "creature", "id": c["id"], "level": int(c["level"]), "grade": c["grade"], "hp": c["hp"]}
	var bf: Dictionary = save.get("buffs", {"atk": 0, "fights": 0})
	if bf.get("fights", 0) > 0 and bf.get("atk", 0): popts["mods"] = {"atk": 1.0 + bf["atk"]}
	var p := cb.make_combatant(popts)
	if save.has("gear"): EdinGear.apply(R, p, save)   # Adım 4: ekipman bonusları
	var hm := EdinEtki.hp_mult(R, save); if hm != 1.0: p["maxHp"] = EdinCombat.jround(p["maxHp"] * hm); p["hp"] = minf(float(c["hp"]), p["maxHp"])
	return p

## Canavarı savaşa katar (fight_result.start ile aynı kurulum; oyuncu dövüşçüsü ortak). monster: {typeId, level, rare?, pos?}
func engage(key: String, monster: Dictionary) -> Dictionary:
	if foes.has(key) and not foes[key]["done"]: return foes[key]["b"]   # biten savaşın kaydı yeniden kullanılmaz (yeniden doğan canavar)
	if player == null: player = _make_player(); dead = false; pw.refresh()
	var tutorial: bool = not save["flags"].get("firstFightDone", false)
	var mods := {"hp": float(params(monster)["hpMult"]) * (float(R["birlik"]["can"]) if ortak else 1.0)}
	if tier(monster) != "monster" or monster.get("inis", false) or monster.has("mods"):   # bekçi/ara patron: make_combatant ek çarpanları türün kendi çarpanlarının YERİNE yazar, bu yüzden burada birleştirilir
		var own: Dictionary = cb.find_monster_def(monster["typeId"])["def"].get("mods", {}); var ex: Dictionary = monster.get("mods", {})
		for k in ["hp", "atk", "def", "cev", "krit", "blok"]:
			var v: float = float(own.get(k, 1.0)) * float(ex.get(k, 1.0)) * (mods["hp"] if k == "hp" else 1.0)
			if v != 1.0: mods[k] = v
	var enemy := cb.make_combatant({"kind": "guardian" if monster.get("isGuardian", false) else "monster", "id": monster["typeId"], "level": int(monster["level"]), "mods": mods})
	if monster.has("name"): enemy["name"] = monster["name"]
	save["stats"]["fights"] = int(save["stats"].get("fights", 0)) + 1
	var b := cb.start_battle(player, enemy, {"rng": rng, "tutorial": tutorial, "belt": fr.belt_map(save)})
	b["monster"] = monster
	foes[key] = {"b": b, "e": enemy, "t0": time, "counter_until": -1.0, "stunned_until": -1.0, "done": false}
	return b

## Canavarın sınıfı: "monster", "miniboss", "guardian" ya da "kan" (kan davalı: rules.kan.saha); saha değerleri field.monster üstüne o sınıfınki yazılarak bulunur
static func tier(m: Dictionary) -> String: return "kan" if m.get("kan", false) else "guardian" if m.get("isGuardian", false) else ("miniboss" if m.has("miniId") else "monster")
func params(m: Dictionary) -> Dictionary: return tier_params(R, tier(m))
static func tier_params(rules: Dictionary, t: String) -> Dictionary:
	var d: Dictionary = rules["field"]["monster"]
	if t != "monster": d = d.duplicate(); d.merge(rules["kan"]["saha"] if t == "kan" else rules["field"][t], true)
	return d

## Bekçi ya da ara patron öfkeli mi (canı ai.guardianRageBelowHp altında)
func raged(key: String) -> bool:
	if not foes.has(key) or tier(foes[key]["b"]["monster"]) == "monster": return false
	if foes[key]["b"]["monster"].get("haftalik", "") == "ofke": return true   # Kâtibin Listesi: öfkeli başlayan patron
	var e: Dictionary = foes[key]["e"]; return e["hp"] < e["maxHp"] * float(R["ai"]["guardianRageBelowHp"])

func attack_interval(key: String) -> float:
	var p := params(foes[key]["b"]["monster"]); return float(p["attackInterval"]) * (float(p["rageIntervalMult"]) if raged(key) else 1.0) * float(foes[key]["b"]["monster"].get("aralik", 1.0))

## Telgraflı saldırının biçimi (field.patterns): bitirici ve öfke kalıpları ayrı seçilir
func pick_pattern(key: String, intent: String) -> Dictionary:
	var m: Dictionary = foes[key]["b"]["monster"]; var F2: Dictionary = F["patterns"]; var M: Dictionary = params(m)
	var list: Array = F2.get(m.get("miniId", m["typeId"]), F2.get(m["typeId"], [])); var pool := []; var w := 0.0
	var fin := intent == "finisher" and list.any(func(p): return p.get("bitirici", false))
	var age := 0 if m.get("inis", false) else EdinAge.n(save)   # bekçilerin çağ saldırıları
	for p in list:
		if int(p.get("cag", 0)) > age: continue
		if bool(p.get("bitirici", false)) != fin or (p.get("ofke", false) and not raged(key)): continue
		pool.append(p); w += float(p["agirlik"])
	if pool.is_empty(): return {"sekil": "cizgi", "boy": M["telegraphLength"], "en": M["telegraphWidth"], "sure": M["telegraphTime"], "atil": M["lungeDistance"]}
	var x := rng.next() * w
	for p in pool: x -= float(p["agirlik"]); if x <= 0.0: return p
	return pool[-1]

func engaged_keys() -> Array:
	return foes.keys().filter(func(k): return not foes[k]["done"])

func in_fight() -> bool: return player != null and not engaged_keys().is_empty()

## Canavar yuvasına döndü (oyuncu kaçtı): savaş ödülsüz kapanır, canavarın canı dolar.
func disengage(key: String) -> void:
	if foes.has(key): foes.erase(key)
	_maybe_close()

func _maybe_close() -> void:
	if engaged_keys().is_empty() and player != null:
		save["creature"]["hp"] = max(1.0, EdinCombat.jround(player["hp"])) if player["hp"] > 0 else save["creature"]["hp"]
		foes.clear(); if hold and (player["hp"] > 0 or down): return
		player = null; last_hit_t = -99.0

func _turn_of(f: Dictionary) -> int:
	return int(floor((time - f["t0"]) / float(F["secondsPerTurn"]))) + 1

# ---------------------------------------------------------------- oyuncu eylemleri
## Hızlı ya da ağır vuruş. Karşı saldırı penceresi açıksa vuruş v2 karşı saldırısı olur.
func player_attack(key: String, move: String) -> Array:
	var events := []
	if not foes.has(key) or foes[key]["done"] or dead: return events
	var f: Dictionary = foes[key]; var b: Dictionary = f["b"]; var e: Dictionary = f["e"]
	b["turn"] = _turn_of(f)
	if time - last_hit_t > float(F["player"]["chainWindowSec"]): player["history"] = []
	last_hit_t = time; var hp0: float = e["hp"]; var pm := pw.out_mult(e, false, move if time > f["counter_until"] else "")
	var bag := move == "heavy" and kardes_ready(key); if bag: pm += float(R["birlik"]["zincir"]["bonus"])
	if time <= f["counter_until"]:
		f["counter_until"] = -1.0
		var cn: Dictionary = R["combat2"]["counter"]
		events.append({"type": "counter", "by": "player", "against": "heavy"})
		var ev: Dictionary = cb._strike(b, player, e, {"move": "counter", "mult": cn["strikeMult"], "undodgeable": true, "name": EdinCombat.MOVE_NAMES["counter"]}, events)
		cb._add_points(b, player, cn["points"], events)
		if ev["result"] != "dodge" and e["hp"] > 0 and rng.chance(cn["stunChance"]):
			cb._add_status(e, "sersem", R["statusEffects"]["sersem"]["turns"])
			events.append({"type": "status", "on": "enemy", "status": "sersem", "turns": R["statusEffects"]["sersem"]["turns"]})
	else:
		cb._do_move(b, player, move, events)
	EdinPowers.scale(events, "player", e, hp0, pm, pw.e("krit_hasar")); pw.after_attack(key, move, events)
	if bag and events.any(func(v): return v["type"] == "hit" and v["by"] == "player" and v["result"] != "dodge"):
		kardes.erase(key); cb._add_points(b, player, int(R["birlik"]["zincir"]["puan"]), events); events.append({"type": "kardes"})
	_tag(events, key); _after_others(key, events)
	_after(key, events)
	return events

## Savaşta kemerden eşya (v2 _use_item; tur harcamaz, bekleme süresini sahne tutar). Bütün düşman savaşlarının kemer
## kopyası ve kayıt birlikte güncellenir: canavar ölünce finish() aynı eşyayı ikinci kez düşmez.
## pocket: dokunulan cep; aynı eşya birkaç cepteyse o cep eksilir.
func use_item(item_id: String, pocket := -1) -> Array:
	var keys := engaged_keys()
	if player == null or down or keys.is_empty() or pw.et.has("iksir_yok"): return []
	var b: Dictionary = foes[keys[0]]["b"]
	if int(b["belt"].get(item_id, 0)) <= 0: return []
	var ev := []; cb._use_item(b, player, item_id, ev); _tag(ev, keys[0])
	if item_id == "can_iksiri" and pw.e("iksir") > 0.0: cb._heal(b, player, player["maxHp"] * 0.35 * pw.e("iksir"), item_id, ev); _tag(ev, keys[0])
	for k in foes: foes[k]["b"]["belt"] = (b["belt"] as Dictionary).duplicate()
	var old: Array = (save["belt"] as Array).duplicate(true); fr._sync_belt_after(save, b)
	if pocket >= 0 and pocket < old.size() and old[pocket] and old[pocket]["itemId"] == item_id:
		old[pocket]["count"] = int(old[pocket]["count"]) - 1
		for i in old.size(): save["belt"][i] = old[i] if old[i] and int(old[i]["count"]) > 0 else null
	return ev

## Sıradaki hamle ipucu: bir zinciri tamamlayacak hamle 1.0, üçlü zincirin ortasındaki hamle 0.45 parlar. Zincir penceresi
## kapandıysa boş döner. Hesap v2 zincir ilerlemesinden okunur, savaşı etkilemez.
func chain_hint() -> Dictionary:
	var out := {}
	if player == null or down or not in_fight() or time - last_hit_t > float(F["player"]["chainWindowSec"]): return out
	for p in cb._chain_progress(player):
		var seq: Array = p["chain"]["seq"]; var st: int = p["step"]
		if st > 0: out[seq[st]] = maxf(float(out.get(seq[st], 0.0)), 1.0 if st == seq.size() - 1 else 0.45)
	return out

func can_breathe() -> bool:
	return player != null and not down and player["points"] >= int(R["combat2"]["moves"]["finisher"]["minPoints"])

## Ejder Nefesi: ana hedefe v2 bitiricisi; konideki diğer canavarlara aynı bitirici çarpanıyla × breathSplashMult.
func player_breath(main_key: String, others: Array) -> Array:
	var events := []
	if not can_breathe() or not foes.has(main_key) or foes[main_key]["done"]: return events
	var f: Dictionary = foes[main_key]; var b: Dictionary = f["b"]
	b["turn"] = _turn_of(f)
	var pts = player["points"]
	var fin = player["skills"]["finisher"] if player["skills"]["finisher"] else {"name": "Bitirici", "effect": {}}
	var fe: Dictionary = fin.get("effect", {}) if fin.get("effect") else {}
	var k: Dictionary = R["combat2"]
	var mult: float = k["finisherBase"] + (k["finisherPerPoint"] + (fe.get("perPointBonus", 0) if fe.get("perPointBonus") else 0)) * pts
	var hp0: float = f["e"]["hp"]; var pm := pw.out_mult(f["e"], true)
	cb._do_finisher(b, player, events); EdinPowers.scale(events, "player", f["e"], hp0, pm, pw.e("krit_hasar"))
	pw.after_breath(events); _tag(events, main_key)
	last_hit_t = time
	_after(main_key, events)
	for ok in others:
		if ok == main_key or not foes.has(ok) or foes[ok]["done"]: continue
		var f2: Dictionary = foes[ok]; var b2: Dictionary = f2["b"]
		b2["turn"] = _turn_of(f2)
		var ev2 := []; var hp2: float = f2["e"]["hp"]; var pm2 := pw.out_mult(f2["e"], true)
		cb._strike(b2, player, f2["e"], {"move": "finisher", "mult": mult * float(F["player"]["breathSplashMult"]), "undodgeable": true,
			"forceCrit": bool(fe.get("critAtMax", false) and pts >= k["maxPoints"]), "name": fin["name"]}, ev2)
		EdinPowers.scale(ev2, "player", f2["e"], hp2, pm2, pw.e("krit_hasar"))
		_tag(ev2, ok)
		_after(ok, ev2)
		events.append_array(ev2)
	pw.note_breath(events)
	return events

## Oyuncu telgraflı saldırıdan zamanında kaçındı: o canavara karşı saldırı penceresi açılır.
func dodged_telegraph(key: String) -> Array:
	var events := []
	if not foes.has(key) or foes[key]["done"] or player == null or down: return events
	foes[key]["counter_until"] = time + float(F["player"]["counterWindowSec"])
	pw.on_dodge(key, events); _tag(events, key); _after(key, events)
	return events

# ---------------------------------------------------------------- canavar eylemleri
## Canavarın sıradaki saldırısı (v2 _plan_enemy ile aynı kurallar): "quick", "heavy" (telgraflı) ya da "finisher" (telgraflı)
func enemy_intent(key: String) -> String:
	var e: Dictionary = foes[key]["e"]; var b: Dictionary = foes[key]["b"]; var k: Dictionary = R["combat2"]
	var at = k["enemy"]["finisherAt"]["guardian" if e["kind"] == "guardian" else "monster"]
	if e["points"] >= at: return "finisher"
	var tc: float = k["telegraphChanceTutorial"] if b["tutorial"] else k["telegraphChance"]
	if tier(b["monster"]) != "monster": tc = float(params(b["monster"])["telegraphChance"])
	return "heavy" if rng.chance(tc) else "quick"

## Sersem canavar bir saldırısını kaçırır (v2'de sırasını kaybeder). true: saldırabilir.
func enemy_ready(key: String) -> bool:
	var f: Dictionary = foes[key]
	if time < f["stunned_until"]: return false
	if cb._status(f["e"], "sersem"):
		cb._remove_status(f["e"], "sersem")
		f["stunned_until"] = time + float(F["secondsPerTurn"])
		return false
	return true

## Patronun uyarılı vuruş çarpanı. Aynı patrona art arda mercyAfterLosses yenilgiden sonra her yenilgide mercyStep azalır (en az 1);
## patron yenilince sıfırlanır. Sayaç kayıtta kesif.yenilgi içindedir.
func _warned_mult(m: Dictionary, intent: String) -> float:
	if tier(m) == "monster": return 1.0
	var p := params(m); var k := float(p.get("finisherAtkMult" if intent == "finisher" else "telegraphAtkMult", 1.0))
	return maxf(1.0, k - float(p["mercyStep"]) * maxi(0, _losses_to(m) - int(p["mercyAfterLosses"]) + 1))

static func boss_id(m: Dictionary) -> String: return m.get("miniId", m["typeId"])
func _losses_to(m: Dictionary) -> int: return int(save.get("kesif", {}).get("yenilgi", {}).get(boss_id(m), 0))
func _count_loss(m: Dictionary, lost: bool) -> void:
	if tier(m) == "monster": return
	var d: Dictionary = save.get_or_add("kesif", {}).get_or_add("yenilgi", {})
	if lost: d[boss_id(m)] = _losses_to(m) + 1
	else: d.erase(boss_id(m))

## Saldırı isabet anı. hit=false: oyuncu kaçındı/alandan çıktı (hasar yok).
func enemy_strike(key: String, intent: String, hit: bool) -> Array:
	var events := []
	if not foes.has(key) or foes[key]["done"] or dead: return events
	var f: Dictionary = foes[key]; var b: Dictionary = f["b"]; var e: Dictionary = f["e"]
	b["turn"] = _turn_of(f)
	if not hit:
		events.append({"type": "hit", "by": "enemy", "move": intent, "result": "dodge", "dmg": 0, "field": true, "key": key})
		if intent == "finisher":  # boşa giden bitirici de puanları harcar
			e["points"] = 0; e["history"] = []
		return events
	# yerde uyarı veren saldırıdan kaçılmadıysa patron daha sert vurur (field.guardian/miniboss: telegraphAtkMult, bitiricide finisherAtkMult). v2 formülü
	# aynı kalır; yalnız bu vuruş süresince saldırı özelliği çarpılır.
	var atk: float = e["stats"]["atk"]; var hp0: float = player["hp"]; var tm := pw.taken_mult()
	if intent != "quick": e["stats"]["atk"] = atk * _warned_mult(b["monster"], intent)
	if intent == "finisher" and e["points"] >= 1: cb._do_finisher(b, e, events)
	else: cb._do_move(b, e, "heavy" if intent == "heavy" else "quick", events)
	e["stats"]["atk"] = atk
	EdinPowers.scale(events, "enemy", player, hp0, tm); pw.after_taken(key, events)
	_tag(events, key)
	_after(key, events)
	return events

# ---------------------------------------------------------------- zaman
## Ortam vuruşu (iniş kuralı Yıldırım): en yüksek canın payı kadar hasar; kaçınma sahnede denetlenir
func hazard(frac: float) -> Array:
	var ks := engaged_keys(); if player == null or ks.is_empty() or dead: return []
	var d := maxf(1.0, EdinCombat.jround(player["maxHp"] * frac * maxf(0.2, 1.0 + pw.e("alinan")))); player["hp"] = maxf(0.0, player["hp"] - d)
	var ev := [{"type": "hit", "by": "enemy", "move": "heavy", "result": "normal", "dmg": d, "key": ks[0], "ortam": true}]; _check_player(ks[0], ev); return ev

## Ortam vuruşu canavara (Fırtına Çağı'nın yıldırımı)
func hazard_foe(key: String, frac: float) -> Array:
	if player == null or not foes.has(key) or foes[key]["done"]: return []
	var e: Dictionary = foes[key]["e"]; var d := maxf(1.0, EdinCombat.jround(float(e["maxHp"]) * frac)); e["hp"] = maxf(0.0, float(e["hp"]) - d)
	var ev := [{"type": "power", "id": "yildirim", "dmg": d, "key": key}]; _after(key, ev); return ev

## Canavar kendi hatasıyla sersemler (kayaya çarpan boğa): bu süre kımıldamaz ve saldırmaz
func stun(key: String, sec: float) -> void: if foes.has(key): foes[key]["stunned_until"] = maxf(float(foes[key]["stunned_until"]), time + sec)

func frozen(key: String) -> bool: return foes.has(key) and time < float(foes[key]["stunned_until"])

## Durum etkileri her secondsPerTurn saniyede bir işler (v2 tur sonu; oyuncu için tek kez).
func tick(dt: float) -> Array:
	var events := []
	time += dt
	if player == null: return events
	for ev in pw.step_echo(): events.append(ev); _after(ev["key"], events); if player == null: return events
	_tick_acc += dt
	var spt := float(F["secondsPerTurn"])
	while _tick_acc >= spt:
		_tick_acc -= spt
		var keys := engaged_keys()
		if keys.is_empty(): break
		var first: Dictionary = foes[keys[0]]
		var pev := []
		if not down: cb._end_of_turn({"turn": _turn_of(first), "player": player, "enemy": _dummy}, pev)
		_check_player(keys[0], pev); _tag(pev, keys[0]); events.append_array(pev)          # oyuncu zehirden ölebilir: savaş burada biter
		if player == null: break
		for key in keys:
			if player == null or not foes.has(key): break   # ölüm ya da son canavar: liste kapandı
			var f: Dictionary = foes[key]
			var fev := []
			cb._end_of_turn({"turn": _turn_of(f), "player": _dummy, "enemy": f["e"]}, fev)
			_tag(fev, key); events.append_array(fev)
			var kev := []; _after(key, kev); events.append_array(kev.filter(func(x): return x["type"] == "power"))
	return events

static func _tag(events: Array, key: String) -> void:
	for ev in events: if not ev.has("key"): ev["key"] = key

# ---------------------------------------------------------------- sonuç
var results := []   # tamamlanan savaşların fight_result sonuçları (sahne okur ve boşaltır)

## Gücün hedef dışında vurduğu canavarlar (kapı pençesi)
func _after_others(key: String, events: Array) -> void:
	var ks := {}
	for ev in events: if ev["type"] == "power" and ev.has("dmg") and ev["key"] != key: ks[ev["key"]] = true
	for k in ks: if foes.has(k): _after(k, events)

func _after(key: String, events: Array) -> void:
	var f: Dictionary = foes[key]
	if f["done"]: return
	if f["e"]["hp"] <= 0:
		f["done"] = true; pw.on_kill(key, events)
		var b: Dictionary = f["b"]
		b["over"] = true; b["winner"] = "player"
		events.append({"type": "end", "winner": "player", "key": key}); _count_loss(b["monster"], false)
		var deep: bool = b["monster"].get("inis", false)
		var res := EdinDescent.kill(R, save, b, inis_rule) if deep else fr.finish(save, b, zone_id, rng)
		res["key"] = key
		if not deep: res["muhur"] = EdinAge.on_win(R, save, b["monster"], res)
		if not deep: res["kan"] = EdinFeud.on_win(R, save, zone_id, b["monster"]); res["hafta"] = EdinScribe.weekly_win(R, save, b["monster"])
		res["gear"] = EdinGear.roll_drop(R, save, b["monster"], rng) if save.has("gear") and not (deep and b["monster"]["sinif"] == "") else null   # Adım 4: ganimet (kayda sahne ekler)
		results.append(res)
		_maybe_close()
		return
	_check_player(key, events)

func _check_player(key: String, events: Array) -> void:
	if player == null or player["hp"] > 0 or dead: return
	if pw.revive(events): return
	dead = true
	if ortak: down = true; player["hp"] = 0.0; player["statuses"] = []; events.append({"type": "dustu"}); return
	_lose(key)

func _lose(key: String) -> void:
	var b: Dictionary = foes[key]["b"]
	b["over"] = true; b["winner"] = "enemy"; _count_loss(b["monster"], true)
	var res := EdinDescent.fail(R, save) if b["monster"].get("inis", false) else fr.finish(save, b, zone_id, rng)   # yenilgi bir kez işlenir (öz kaybı, kapıya dönüş)
	res["key"] = key
	if not b["monster"].get("inis", false): res["kan"] = EdinFeud.on_loss(R, save, zone_id, b["monster"], float(res.get("lost", 0)))
	results.append(res)
	player = null; foes.clear(); last_hit_t = -99.0

# ---------------------------------------------------------------- Kan Kardeşi (iki kişilik iniş; sahnesi world/birlik.gd)
## Arkadaş bu canavara vurdu: canından payı düşer (frac: canavarın en yüksek canının payı). Ölürse ödülü bana da gelir.
func ally_hit(key: String, frac: float) -> Array:
	var ev := []; if player == null or not foes.has(key) or foes[key]["done"] or frac <= 0.0: return ev
	var e: Dictionary = foes[key]["e"]; e["hp"] = maxf(0.0, float(e["hp"]) - float(e["maxHp"]) * frac)
	if e["hp"] > 0 and e["hp"] < 0.5: e["hp"] = 0.0   # yüzde çevriminin artığı
	_after(key, ev); return ev

## Arkadaşın hamlesi: art arda hızlı vuruşları canavarı Kardeş Zinciri'ne açar, Ağır'ı kapatır. true: şimdi hazır oldu
func ally_move(key: String, move: String) -> bool:
	if move != "quick": kardes.erase(key); return false
	var k: Dictionary = kardes.get(key, {"n": 0, "t": -99.0}); if time - float(k["t"]) > float(R["birlik"]["zincir"]["pencereSn"]): k = {"n": 0, "t": 0.0}
	k["n"] = int(k["n"]) + 1; k["t"] = time; kardes[key] = k; return k["n"] == int(R["birlik"]["zincir"]["hizli"])

func kardes_ready(key: String) -> bool:
	return ortak and kardes.has(key) and int(kardes[key]["n"]) >= int(R["birlik"]["zincir"]["hizli"]) and time - float(kardes[key]["t"]) <= float(R["birlik"]["zincir"]["pencereSn"])

## Canavar bana değil arkadaşıma saldırdı: v2 puanı yine de işler ki sırası gelince bitiricisini yapsın
func enemy_away(key: String, intent: String) -> void:
	if not foes.has(key) or foes[key]["done"]: return
	var e: Dictionary = foes[key]["e"]
	if intent == "finisher": e["points"] = 0; e["history"] = []
	else: cb._add_points(foes[key]["b"], e, int(R["combat2"]["moves"]["heavy" if intent == "heavy" else "quick"]["points"]), [])

## Yerden kalkar (arkadaşı kaldırdı ya da kat bitti)
func rise(frac: float) -> void:
	if not down or player == null: return
	down = false; dead = false; player["hp"] = maxf(1.0, EdinCombat.jround(float(player["maxHp"]) * frac))

## İkisi de yerde: iniş biter
func fall() -> void:
	if not down: return
	down = false; ortak = false; var ks := engaged_keys()
	if not ks.is_empty(): _lose(ks[0]); return
	var res := EdinDescent.fail(R, save); res["key"] = ""; results.append(res); player = null; foes.clear()

## Arkadaş ayrıldı: kalan canavarların canı tek kişiye göre küçülür, iniş sürer
func alone() -> void:
	if not ortak: return
	ortak = false; kardes = {}
	for k in foes: var e: Dictionary = foes[k]["e"]; e["maxHp"] = maxf(1.0, float(e["maxHp"]) / float(R["birlik"]["can"])); e["hp"] = float(e["hp"]) / float(R["birlik"]["can"])
