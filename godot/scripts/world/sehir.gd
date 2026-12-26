# Edin — Kapı Şehri'nin sahnesi (yalnız Kıyı): kapı avlusunun dört arsası, yapı pencereleri, avluda gezen yaratıklar, şehirliler.
# Kurallar ve bedeller saf EdinCity'dedir. Her seviyenin görüntüsü bir öncekinin üstüne eklenir: assets/props/sehir_<yapı>_<seviye>.glb.
extends Node

const ARSA := {"ocak": Vector2(139, 204), "katip": Vector2(101, 204), "bahce": Vector2(101, 218), "avlu": Vector2(139, 218)}
const HARABE := {"ocak": "harabe_a", "katip": "harabe_c", "bahce": "harabe_b", "avlu": "harabe_a"}
const SUS := [[3, "sancak", [113.0, 196.0]], [3, "sancak", [127.0, 196.0]], [5, "lamba", [112.5, 206.5]], [5, "lamba", [127.5, 206.5]], [7, "sancak", [112.0, 186.0]], [7, "sancak", [128.0, 186.0]], [9, "lamba", [112.5, 190.5]], [9, "lamba", [127.5, 190.5]], [12, "sancak", [112.0, 176.0]], [12, "sancak", [128.0, 176.0]]]
const YOL := [[120, 196], [114, 201], [126, 201], [109, 206], [131, 205], [114, 214], [126, 214], [118, 207], [123, 209], [120, 188]]
var main
var x                      # explore.gd
var R: Dictionary
var lots := {}             # kimlik: {node, tag, item, at, yaw}
var deco := {}             # dikilen süslerin sırası
var halk := []             # {n, to, wait, faz}
var pets := []             # {n, m, to, wait}
var _t := 0.0

func setup(m) -> void:
	main = m; x = m.explore; R = Rules.data; EdinCity.ensure(m.save)
	for id in ARSA:
		var a: Vector2 = ARSA[id]; var at: Vector3 = m.world.on_ground([a.x, a.y]); var side := 1.0 if a.x < 120.0 else -1.0
		var L := {"at": at, "yaw": side * PI / 2, "node": Node3D.new()}; m.world.add_child(L["node"]); L["node"].position = at; L["node"].rotation.y = L["yaw"]
		var f: Vector3 = m.world.resolve(at + Vector3(side * 5.4, 0, 0), 0.6); L["item"] = {"kind": "yapi", "id": id, "pos": f, "r": float(R["field"]["world"]["interactRadius"]) + 0.6, "node": null}; x.items.append(L["item"])
		var t: Label3D = x._name_tag(""); t.modulate = EdinUi.KREM; t.position = at + Vector3(side * 3.6, 3.1, 0); t.visibility_range_end = 26.0; m.world.add_child(t); L["tag"] = t; lots[id] = L
		_look(id, false)
	refresh()

# ---------------------------------------------------------------- görünüş
func _part(id: String, name: String, grow: bool) -> void:
	var s := EdinKiyiWorld.model_scene(name); if s == null: return
	var n: Node3D = s.instantiate(); EdinMaterials.apply(n); lots[id]["node"].add_child(n)
	for mi in n.find_children("*", "MeshInstance3D", true, false): mi.visibility_range_end = 110.0
	if grow: n.scale = Vector3(1, 0.05, 1); n.create_tween().tween_property(n, "scale", Vector3.ONE, 0.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _look(id: String, grow: bool) -> void:
	if main.fast: return
	var l := EdinCity.level(main.save, id); var root: Node3D = lots[id]["node"]
	if l == 0: _part(id, HARABE[id], false); return
	if grow: if l == 1: for c in root.get_children(): c.queue_free()
	for i in range(l if grow else 1, l + 1): _part(id, "sehir_%s_%d" % [id, i], grow)
	if id == "ocak" and not root.has_meta("ates"): root.set_meta("ates", true); main.world.add_fire(lots[id]["at"] + Basis(Vector3.UP, lots[id]["yaw"]) * Vector3(-1.7, 0.55, -0.7), 0.5, 7.0)
	if id == "bahce" and l >= 3 and not root.has_meta("isik"): root.set_meta("isik", true); main.world._glow(lots[id]["at"] + Basis(Vector3.UP, lots[id]["yaw"]) * Vector3(0, 1.4, -1.9), Color(0.35, 0.8, 1.0), 6.0, 1.4)

## Tabelalar, süsler, şehirliler ve avludaki yaratıklar
func refresh() -> void:
	var open := EdinCity.unlocked(R, main.save); var tot := EdinCity.total(main.save)
	for id in lots:
		var t: Label3D = lots[id]["tag"]; var can := EdinCity.why_not(R, main.save, id) == ""; t.visible = open
		t.text = EdinCity.C(R)["yapilar"][id]["ad"] + ("\nkurulabilir" if can and EdinCity.level(main.save, id) == 0 else ("\nyükseltilebilir" if can else "")); t.modulate = EdinUi.ALTIN if can else EdinUi.KREM
	if main.fast: return
	for i in SUS.size():
		if tot < int(SUS[i][0]) or deco.has(i): continue
		var p: Vector3 = main.world.on_ground(SUS[i][2]); deco[i] = x._model(SUS[i][1], p, 0.0); if SUS[i][1] == "lamba" and i % 2 == 0: main.world._glow(p + Vector3(0, 2.6, 0), Color(0.4, 0.68, 1.0), 7.5, 1.5)
	while halk.size() < mini(tot, 6):
		var n: Node3D = x._model("sehir_halk_" + "abc"[halk.size() % 3], _spot(halk.size() * 3), 0.0); if n == null: break
		halk.append({"n": n, "to": n.position, "wait": randf() * 3.0, "faz": randf() * 9.0})
	var want := EdinCity.residents(R, main.save).slice(0, 4).map(func(c): return c["id"])
	if pets.map(func(p): return p["id"]) != want:
		for p in pets: p["n"].queue_free()
		pets = []
		for id in want:
			var m := Node3D.new(); m.set_script(load("res://scripts/world/dragon_model.gd")); m.creature_id = id; main.world.add_child(m); m.scale = Vector3.ONE * clampf(1.5 / float(m.target_height), 0.4, 0.8)
			m.position = _pen(); pets.append({"id": id, "n": m, "to": _pen(), "wait": randf() * 4.0})

func _spot(i: int) -> Vector3: var p: Array = YOL[i % YOL.size()]; return main.world.resolve(main.world.on_ground(p) + Vector3(randf_range(-1.2, 1.2), 0, randf_range(-1.2, 1.2)), 0.5)
func _pen() -> Vector3: var c: Vector3 = lots["avlu"]["at"]; var p := c + Vector3(randf_range(-2.2, 2.2), 0, randf_range(-2.2, 2.2)); p.y = main.world.height_at(p.x, p.z) + 0.06; return p

func _process(dt: float) -> void:
	if halk.is_empty() and pets.is_empty() or main.save.is_empty() or main.player.global_position.distance_to(main.gate_pos) > 70.0: return
	_t += dt
	for h in halk: _walk(h, dt, 1.15, false)
	for p in pets: _walk(p, dt, 0.8, true)

func _walk(h: Dictionary, dt: float, v: float, pet: bool) -> void:
	var n: Node3D = h["n"]; var d := Vector3(h["to"].x - n.position.x, 0, h["to"].z - n.position.z)
	if d.length() < 0.25:
		h["wait"] -= dt; if pet: n.walk(0.0)
		else: n.rotation.z = lerpf(n.rotation.z, 0.0, dt * 6.0)
		if h["wait"] <= 0.0: h["wait"] = randf_range(2.0, 6.0); h["to"] = _pen() if pet else _spot(randi())
		return
	n.rotation.y = lerp_angle(n.rotation.y, atan2(d.x, d.z), minf(1.0, dt * 5.0)); var q := n.position + d.normalized() * v * dt
	if pet: q.y = main.world.height_at(q.x, q.z) + 0.06; n.position = q; n.walk(0.35); return
	q = main.world.resolve(q, 0.4); if q.distance_to(n.position) < v * dt * 0.3: h["to"] = n.position   # yapıya takıldı: başka yere döner
	q.y += absf(sin(_t * 6.0 + h["faz"])) * 0.045; n.position = q; n.rotation.z = sin(_t * 6.0 + h["faz"]) * 0.035

# ---------------------------------------------------------------- etkileşim (explore.gd sorar)
func label(id: String) -> String:
	if not EdinCity.unlocked(R, main.save): return ""
	if id == "bahce" and EdinCity.batches(R, main.save) > 0: return "Ürünü topla"
	return EdinCity.C(R)["yapilar"][id]["ad"]

func use(id: String) -> void:
	if id == "bahce" and EdinCity.batches(R, main.save) > 0: _harvest()
	else: open(id)

func _harvest() -> void:
	var got := EdinCity.harvest(R, main.save); var l := []
	for k in got: l.append("%d %s" % [got[k], (R["items"][k] if R["items"].has(k) else R["resources"]["types"][k])["name"].to_lower()])
	main.sfx("al"); x.say("Bahçeden: " + ", ".join(l) if not l.is_empty() else "Torban dolu, ürün boşa gitti.", Color(0.7, 1.0, 0.6), 3.0); main.persist(); main._refresh_hud(); refresh()

func _line(v: Container, t: String, size: int, col: Color) -> Label:
	var l := EdinUi.label(t, size, col); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; v.add_child(l); return l
func _gap(v: Container) -> void: var c := Control.new(); c.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(c)
func _btn(v: Container, t: String, f: Callable, off := false) -> Button:
	var b := EdinUi.button(t, Vector2(420, 60), 23); b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; b.disabled = off; b.pressed.connect(f); v.add_child(b); return b

func open(id: String) -> void:
	var Y: Dictionary = EdinCity.C(R)["yapilar"][id]; var l := EdinCity.level(main.save, id); var v: VBoxContainer = x.open_window(Y["ad"], Vector2(780, 580))
	_line(v, "Kapı Şehri: %s   %d / 12" % [EdinCity.rank(R, main.save), EdinCity.total(main.save)], 19, EdinUi.SOLUK)
	if l > 0: _line(v, "%d. seviye" % l, 19, EdinUi.ALTIN); _line(v, EdinCity.text(R, id, l), 23, EdinUi.KREM)
	if l < 3: _line(v, "Kurulunca" if l == 0 else "%d. seviyede" % (l + 1), 19, EdinUi.ALTIN); _line(v, EdinCity.text(R, id, l + 1), 23, Color(0.7, 1.0, 0.65))
	_gap(v)
	if l > 0:
		match id:
			"ocak": _btn(v, "Eşya gücünü değiştir", open_powers)
			"katip": _hunts(v)
			"bahce": var left := float(Y["sure"]) - fmod(float(main.save.get("clock", 0.0)) - float(main.save["sehir"]["hasat"]), float(Y["sure"])); _line(v, "Sıradaki ürün: %d dakika" % maxi(1, ceili(left / 60.0)), 20, EdinUi.SOLUK)
			"avlu": var rs := EdinCity.residents(R, main.save); _line(v, "Avluda: " + ", ".join(rs.map(func(c): return R["creatures"][c["id"]]["name"])) if not rs.is_empty() else "Avlu boş. Ruh çekirdeği açarak kan bağına yaratık kat.", 20, EdinUi.SOLUK)
	if l < 3:
		var c := EdinCity.cost(R, main.save, id); var why := EdinCity.why_not(R, main.save, id); var m: int = int(EdinGear.ensure(main.save)["materials"].get("bronz", 0))
		_line(v, why if why != "" else "Sende: %d şekel, %d bronz" % [int(main.save["sekel"]), m], 19, Color(1.0, 0.72, 0.55) if why != "" else EdinUi.SOLUK).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_btn(v, "%s   %d şekel, %d bronz" % ["Kur" if l == 0 else "Yükselt", int(c["sekel"]), int(c["bronz"])], build.bind(id), why != "")

func build(id: String) -> void:
	var r0 := EdinCity.rank(R, main.save); if not EdinCity.build(R, main.save, id): return
	x.close_window(); main.persist(); _look(id, true); main._refresh_hud(); refresh(); main.sfx("carpma_yer"); main.buzz(60); var at: Vector3 = lots[id]["at"]
	if not main.fast:
		main.cam.shake(0.25); for i in 6: EdinFx.dust(main, at + Vector3(cos(i * TAU / 6), 0.1, sin(i * TAU / 6)) * 4.0, 9, 2.0)
		EdinFx.ring(main, at, Color(1.0, 0.82, 0.4, 0.9), 1.0, 12.0, 0.9)
	var l := EdinCity.level(main.save, id); var r1 := EdinCity.rank(R, main.save); main.sfx("seviye")
	main.news(EdinCity.C(R)["yapilar"][id]["ad"], ("Kuruldu" if l == 1 else "%d. seviye" % l) + ("   Kapı artık bir %s" % r1.to_lower() if r1 != r0 and r1 != "Edin" else ("   Edin yeniden ayakta" if r1 != r0 else "")), EdinUi.ALTIN)

## Kâtip Evi: günde bir av değiştirilebilir
func _hunts(v: Container) -> void:
	var l: Dictionary = main.save["liste"]
	for i in l["avlar"].size():
		var a: Dictionary = l["avlar"][i]; var h := HBoxContainer.new(); v.add_child(h); var t := EdinUi.label(EdinUi.monster_name(EdinScribe.text(R, a)), 20, EdinUi.SOLUK if EdinScribe.done(a) else EdinUi.KREM); t.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(t)
		if EdinCity.can_swap_hunt(main.save, i): var b := EdinUi.button("Değiştir", Vector2(150, 46), 19); h.add_child(b); b.pressed.connect(_swap_hunt.bind(i))

## Demirci Ocağı: Efsanevi eşyanın gücünü sıradakiyle değiştirir
func open_powers() -> void:
	var c: Dictionary = EdinCity.C(R)["yapilar"]["ocak"]["degistir"]; var v: VBoxContainer = x.open_window("GÜÇ DEĞİŞTİR", Vector2(860, 600)); _line(v, "Her değişim %d şekel ve %d bronz. Mistik eşyanın gücü değişmez." % [int(c["sekel"]), int(c["bronz"])], 19, EdinUi.SOLUK)
	var sc := ScrollContainer.new(); sc.size_flags_vertical = Control.SIZE_EXPAND_FILL; sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; v.add_child(sc); var b := VBoxContainer.new(); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b.add_theme_constant_override("separation", 14); sc.add_child(b); var n := 0
	for it in EdinGear.ensure(main.save)["items"]:
		var p := EdinCity.next_power(R, it); if p == "": continue
		n += 1; var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 12); b.add_child(h); var w := VBoxContainer.new(); w.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(w); var P: Dictionary = R["gear"]["powers"]
		w.add_child(EdinUi.label(EdinGear.display_name(it), 21, Color(R["gear"]["qualities"][it["quality"]]["color"]))); _line(w, "%s  →  %s" % [P[it["guc"]]["name"], P[p]["name"]], 19, EdinUi.KREM); _line(w, EdinPowers.text(R, p), 17, EdinUi.SOLUK)
		var y := EdinUi.button("Değiştir", Vector2(160, 54), 20); y.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(y); y.pressed.connect(_swap_power.bind(it["uid"]))
	if n == 0: _line(b, "Gücü değiştirilebilecek Efsanevi eşyan yok.", 21, EdinUi.KREM)

func _swap_power(uid: String) -> void:
	var why := EdinCity.swap_power(R, main.save, uid); if why != "": x.say(why, Color(1, 0.7, 0.5)); return
	main.sfx("mistik"); main.persist(); main.refresh_gear_visuals(); main._refresh_hud(); open_powers()

func _swap_hunt(i: int) -> void:
	if EdinCity.swap_hunt(R, main.save, i): main.sfx("al"); main.persist(); main._refresh_hud(); open("katip")
