# Edin — Ses yöneticisi: efekt havuzu, ortam (rüzgâr, nehir, ateş), keşif/savaş müziği arası yumuşak geçiş.
extends Node

var main
var pool: Array[AudioStreamPlayer] = []
var loops := {}
var _i := 0
var _last := {}
var battle_k := 0.0
var boss_k := 0.0
var wind := "ruzgar"; var music := "muzik_kesif"; var wind_g := 0.30   # bölgeye göre (data/bolgeler.json)
var _near := {"nehir": 0.0, "ates": 0.0}
var _acc := 0.0
static var _cache := {}
const VOL := {"savur": -9.0, "tik": -10.0, "adim_kum": -19.0, "adim_tas": -20.0, "kacin": -7.0, "uyari": -5.0, "vurus_normal": -4.0, "vurus_agir": -2.0, "vurus_kritik": -1.0, "topla": -8.0, "ye": -8.0, "yaralan": -4.0, "kanat": -14.0, "gok_gurultusu": -9.0, "kukreme": -2.0, "carpma_yer": -3.0, "patlama": -4.0, "yildirim": -3.0, "cekirdek": -3.0, "ol_buyuk": -2.0}

static func st(n: String) -> AudioStream:
	if not _cache.has(n): var p := "res://assets/ses/%s.ogg" % n; _cache[n] = load(p) if ResourceLoader.exists(p) else null
	return _cache[n]

func setup(m) -> void:
	main = m
	for i in 12: var p := AudioStreamPlayer.new(); add_child(p); pool.append(p)
	var V: Dictionary = m.world.V; wind = V["ruzgar"]; music = V["muzik"]; wind_g = float(V["ruzgar_guc"])
	for n in [wind, "nehir", "ates", music, "muzik_savas", "muzik_patron"]:
		var s = st(n)
		if s == null: continue
		if s is AudioStreamOggVorbis: s.loop = true
		var p := AudioStreamPlayer.new(); p.stream = s; p.volume_db = -80.0; add_child(p); loops[n] = p
		if not main.fast: p.play()

func play(n: String, pitch := 1.0, db := 0.0) -> void:
	var s = st(n); var now := Time.get_ticks_msec()
	if s == null or main.fast or EdinSettings.g("ses") <= 0.01 or now - int(_last.get(n, -999)) < 45: return
	_last[n] = now; _i = (_i + 1) % pool.size(); var p := pool[_i]
	p.stream = s; p.pitch_scale = pitch; p.volume_db = float(VOL.get(n, -5.0)) + db + linear_to_db(EdinSettings.g("ses")); p.play()

func _process(dt: float) -> void:
	if main.fast or main.world == null: return
	_acc += dt
	if _acc > 0.4:
		_acc = 0.0; var q: Vector3 = main.player.global_position; var w: EdinKiyiWorld = main.world; var wet := 0.0; var wl := float(w.bake["water"]) if not w.dry else -99.0
		for i in 8: for d in [5.0, 13.0]: if w.height_at(q.x + cos(i * TAU / 8) * d, q.z + sin(i * TAU / 8) * d) < wl: wet += 0.14 if d < 6.0 else 0.09
		_near["nehir"] = clampf(wet, 0.0, 1.0); var f := 99.0
		for l in w.lights: f = minf(f, (l[0] as Node3D).global_position.distance_to(q))
		_near["ates"] = clampf(1.0 - (f - 2.0) / 11.0, 0.0, 1.0)
	battle_k = move_toward(battle_k, 1.0 if main.field_ctl and main.field_ctl.in_fight() else 0.0, dt * (1.4 if main.field_ctl and main.field_ctl.in_fight() else 0.35))
	var s: float = EdinSettings.g("ses"); var m: float = EdinSettings.g("muzik")
	var bt: bool = main.field_ctl != null and main.field_ctl.target != null and is_instance_valid(main.field_ctl.target) and main.field_ctl.target.boss and main.field_ctl.in_fight(); boss_k = move_toward(boss_k, 1.0 if bt else 0.0, dt * 0.8)
	var tgt := {wind: wind_g * s, "nehir": 0.42 * _near["nehir"] * s, "ates": 0.5 * _near["ates"] * s, music: 0.55 * m * (1.0 - battle_k), "muzik_savas": 0.60 * m * battle_k * (1.0 - boss_k), "muzik_patron": 0.66 * m * battle_k * boss_k}
	for n in loops: var p: AudioStreamPlayer = loops[n]; var v := db_to_linear(p.volume_db); p.volume_db = linear_to_db(maxf(0.0001, lerpf(v, tgt[n], minf(1.0, dt * 3.0))))
