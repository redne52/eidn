# Edin — Saha savaşı denge simülasyonu (başsız). Bot: scripts/core/field_bot.gd (testler de kullanır).
#   godot --headless --path godot -s res://tools/field_sim.gd -- [savaş sayısı=1000] [beceri=0.75] [monster.hpMult=2 ...]
# Ek argümanlar rules.json field değerlerini yalnız bu çalıştırma için değiştirir (deneme amaçlı).
# Hedefler (Adım 3 planı): aynı seviyede tek Başmu ≥ %95 zafer; 3'lü sürü %70–85; savaş 10–25 sn.
extends SceneTree

const WALK_BETWEEN := 15.0 # iki savaş arası yürüme (öz/dakika hesabı için, sn)
const V2_TURN_SEC := 3.0   # v2 sıra tabanlı savaşta bir turun ortalama süresi (karşılaştırma varsayımı)

var R: Dictionary
var bot: EdinFieldBot

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var n := int(args[0]) if args.size() > 0 else 1000
	var skill := float(args[1]) if args.size() > 1 else 0.75
	R = load("res://scripts/core/rules.gd").new().data
	for a in args.slice(2):
		var kv: PackedStringArray = a.split("=")
		var path: PackedStringArray = kv[0].split(".")
		R["field"][path[0]][path[1]] = float(kv[1])
		print("  deneme: field.%s = %s" % [kv[0], kv[1]])
	bot = EdinFieldBot.new(R, JSON.parse_string(FileAccess.get_file_as_string("res://data/new_game.json"))["ejder_ates"])
	print("Saha savaşı simülasyonu — %d savaş/senaryo, kaçınma becerisi %.0f%%" % [n, skill * 100])
	print("senaryo                         | zafer | süre ort (10.-90.)   | kalan can | öz/dk saha | öz/dk v2")
	for lv in [1, 2, 3]:
		for cnt in [1, 2, 3]:
			_scenario("Sv%d ejderha vs %d× Başmu Sv%d" % [lv, cnt, lv], lv, "basmu", lv, cnt, n, skill)
	_scenario("Sv2 ejderha vs 1× Yabani Kulullu Sv3", 2, "kulullu_yabani", 3, 1, n, skill)
	_scenario("Sv1 ejderha vs 2× Başmu Sv2 (zor)", 1, "basmu", 2, 2, n, skill)
	print("— ekipmanla (8 yuva, ejderhanın seviyesinde) —")
	for q in ["gri", "mavi", "altin"]:
		_scenario("Sv3 + tam %s takım vs 3× Başmu Sv3" % q, 3, "basmu", 3, 3, n, skill, q)
	quit()

func _scenario(title: String, lv: int, mid: String, mlv: int, cnt: int, n: int, skill: float, gear_q := "") -> void:
	var wins := 0; var durs := []; var hp_left := 0.0; var oz := 0.0; var t_total := 0.0
	for i in n:
		var r := bot.fight(lv, mid, mlv, cnt, skill, 1000 + i, gear_q)
		if r["win"]: wins += 1; hp_left += r["hp"]; oz += r["oz"]
		durs.append(r["t"]); t_total += r["t"] + WALK_BETWEEN
	durs.sort()
	var mean := 0.0
	for d in durs: mean += d
	mean /= n
	var v2 := _v2_reference(lv, mid, mlv, n)
	print("%-31s | %4.0f%% | %5.1f sn (%4.1f–%4.1f) | %7.0f%% | %10.1f | %8.1f" % [title, 100.0 * wins / n, mean,
		durs[int(n * 0.1)], durs[int(n * 0.9)], 100.0 * hp_left / max(1, wins), oz / (t_total / 60.0), v2])

## v2 karşılaştırması: aynı canavara karşı sıra tabanlı savaş (auto_choice), tur başına V2_TURN_SEC saniye.
func _v2_reference(lv: int, mid: String, mlv: int, n: int) -> float:
	var oz := 0.0; var t := 0.0
	var m := mini(n, 300)
	for i in m:
		var save := bot.new_save(lv)
		var fr := EdinFightResult.new(R); var rng := EdinRng.new(5000 + i)
		var b := fr.start(save, {"typeId": mid, "level": mlv, "isGuardian": false, "rare": false}, rng)
		var turns := 0
		while not b["over"] and turns < 60:
			fr.cb.play_turn(b, null); turns += 1
		var res := fr.finish(save, b, "kiyi", rng)
		oz += res["oz"]; t += turns * V2_TURN_SEC + WALK_BETWEEN
	return oz / (t / 60.0)

