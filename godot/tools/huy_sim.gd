# Edin — Canavar huylarının dengesi: gerçek sahnede otomatik oyuncu her türle huylu ve huysuz dövüşür; süre ve can kaybı ölçülür.
# Çalıştırma: godot --headless --fixed-fps 30 -s res://tools/huy_sim.gd -- <kiyi|bozkir|derin> [savaş=16] [kaçınma=0.5]
extends SceneTree
const KIND := {"kiyi": [["kulullu_yabani", 3]], "bozkir": [["ugallu_yabani", 7], ["kusarikku_yabani", 8]], "derin": [["girtablullu_yabani", 12]]}
func _initialize() -> void: go.call_deferred()
func go() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args(); var zone: String = a[0]; var n := int(a[1]) if a.size() > 1 else 16; var skill := float(a[2]) if a.size() > 2 else 0.5
	var R: Dictionary = root.get_node("Rules").data; var s: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/new_game.json"))["ejder_ates"]; EdinGear.ensure(s); EdinCamp.ensure(s)
	var lv: int = KIND[zone][0][1]; s["creature"]["level"] = lv; s["unlockedZones"] = ["kiyi", "bozkir", "derin"]; s["location"] = {"zoneId": zone, "x": 40.0, "z": 74.0} if zone != "kiyi" else "gate"; s["flags"]["firstFightDone"] = true
	var rng := EdinRng.new(5); for sl in R["gear"]["slots"]:
		for b in R["gear"]["bases"]: if R["gear"]["bases"][b]["slot"] == sl: EdinGear.add_item(R, s, EdinGear.make_item(R, s, b, lv, "yesil", rng)); break
	EdinGear.equip_best(R, s)
	var sp := "user://huy_sim_%s.json" % zone; SaveStore.save(s, sp); var m: Node = load("res://scenes/main.tscn").instantiate(); m.fast = true; m.save_path = sp; root.add_child(m); await process_frame; await process_frame
	var fc = m.field_ctl; seed(7)
	for k in KIND[zone]:
		var all: Array = m.enemies.filter(func(e): return e.type_id == k[0] and not e.boss and e.kan.is_empty())
		for on in [false, true]:
			var T := 0.0; var loss := 0.0; var crash := 0; var charge := 0; var won := 0
			for i in n:
				var e = all[i % all.size()]
				for x in m.enemies: if fc.engaged(x): fc.disengage(x)
				for x in m.enemies: if x != e: x.kill(); x.respawn_left = 1e9
				e.alive = true; e.visible = true; e.state = "idle"; e.position = e.home; e.level = k[1]; e.pending = {}; e.hp_frac = 1.0; e.calm_until = -99.0; e.huy = load("res://scripts/world/huy.gd").of(e) if on else null
				var ang := i * 2.4; m.player.global_position = m.world.resolve(e.home + Vector3(cos(ang), 0, sin(ang)) * 6.0, 0.7); m.save["creature"]["hp"] = 1e6; fc.contact_t = fc.now(); fc.engage(e)
				var t0: float = fc.now(); var last: float = fc.field.player["hp"]; var mx: float = fc.field.player["maxHp"]; var plan := {}; var froze := false
				while fc.now() - t0 < 60.0 and e.alive and fc.field.player != null:
					fc.held_quick = true; if fc.now() >= fc.heavy_cd_until and randf() < 0.05: fc.press("heavy")
					if e.state == "windup" and e.pending.get("tele", false):
						if plan.get("at") != e.pending["at"]: plan = {"at": e.pending["at"], "do": randf() < skill}; charge += int(e.pending["p"]["sekil"] == "cizgi")
						if plan["do"] and e.pending["at"] - fc.now() < 0.2: plan["do"] = false; fc.press("dodge")
					await process_frame
					if fc.field.player == null: break
					var f: bool = fc.field.frozen(e.key); if f and not froze and e.huy and e.huy.tur == "hucum": crash += 1
					froze = f; var hp: float = fc.field.player["hp"]; loss += maxf(0.0, last - hp) / mx; fc.field.player["hp"] = mx; last = mx
				T += fc.now() - t0; won += int(not e.alive or e.state == "dying")
			print("%-20s %s  süre %4.1f sn   can kaybı %%%3.0f   bitti %d/%d%s" % [k[0], "huylu " if on else "huysuz", T / n, loss / n * 100.0, won, n, "   hücum %d, sersem %d" % [charge, crash] if k[0].begins_with("kusar") else ""])
	m.queue_free(); await process_frame; quit()
