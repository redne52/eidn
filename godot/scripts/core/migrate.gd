# Edin — Kayıt geçişi: game/src/core/migrate.js portu. v1 (sürümsüz) → v2 (ejderha) → v3 (kadro + ruh çekirdekleri). İdempotent.
class_name EdinMigrate
extends RefCounted

const VERSION := 3

static func _map(R: Dictionary, id): return R.get("legacyMap", {}).get("creatures", {}).get(id, id)

## Güncel sürüme getirir; bozuk ya da gelecekten gelen kayıt → null. Girdiyi değiştirmez.
static func run(R: Dictionary, data):
	if not data is Dictionary: return null
	var v := int(data["version"]) if (data.get("version") is float or data.get("version") is int) else 1
	if v > VERSION: return null
	var s: Dictionary = data.duplicate(true); var cr = s.get("creature"); var has_c: bool = cr is Dictionary and cr.get("id")
	if v < 2:
		if has_c:
			var nid = _map(R, cr["id"])
			if nid != cr["id"]: cr["legacyId"] = cr["id"]
			cr["id"] = nid
		var eggs := []
		for e in (s["eggs"] if s.get("eggs") else []):
			var ns = _map(R, e["species"])
			if ns != e["species"]: e["legacySpecies"] = e["species"]; e["species"] = ns
			eggs.append(e)
		s["eggs"] = eggs; s["migratedFrom"] = v
	for k in ["food", "resources", "camps", "collection", "nodes"]: if not s.get(k) is Dictionary: s[k] = {}
	if not s.get("buffs") is Dictionary: s["buffs"] = {"atk": 0, "fights": 0}
	if has_c and not R["creatures"].has(cr["id"]): return null
	var EC := EdinCores.new(R); var d := EC.default_state()
	if v < 3:
		if s.get("seed") == null: s["seed"] = EdinCores.mix_seed(["v3", s["savedAt"] if s.get("savedAt") else 0, cr["id"] + EdinCores._s(cr["level"]) if cr is Dictionary else "", s["sekel"] if s.get("sekel") else 0]) % 2147483646 + 1
		if has_c:
			var c: Dictionary = cr.duplicate(true); c["uid"] = "c1"; c["mythic"] = cr["id"] in R["soulCores"]["mythicPool"]
			s["roster"] = [c]; s["activeUid"] = "c1"; s["charSeq"] = 2
		else: s["roster"] = []; s["activeUid"] = null; s["charSeq"] = 1
		s["cores"] = d["cores"]; s["pulls"] = d["pulls"]; s["opLog"] = []
		var keep := []
		for e in (s["eggs"] if s.get("eggs") else []):
			if e.get("hatched"): var p := EC.add_pending(s, {"species": _map(R, e["species"]), "grade": e["grade"], "mythic": false}, "egg"); p["eggUid"] = e["uid"]
			else: e["legacy"] = true; keep.append(e)
		s["eggs"] = keep
		if s.get("incubatingEggId") and not keep.any(func(e): return e["uid"] == s["incubatingEggId"]): s["incubatingEggId"] = keep[0]["uid"] if keep.size() > 0 else null
		var kp := maxi(0, int(floor(float(s["kaderPuani"] if s.get("kaderPuani") else 0)))); var K: Dictionary = R["soulCores"]["kaderMuhru"]; var per := int(K["pointsPer"])
		s["kaderMuhru"] = kp / per; s["pulls"]["pity"] = (kp % per) * int(K["pityPerLeftoverPoint"]); s["legacyKaderPuani"] = kp; s["kaderPuani"] = 0
		if not s.get("migratedFrom"): s["migratedFrom"] = v
		s["migratedToV3From"] = v
	if not s.get("roster") is Array: s["roster"] = []
	if not s.get("cores") is Dictionary: s["cores"] = d["cores"]
	if not s.get("pulls") is Dictionary: s["pulls"] = d["pulls"]
	if not (s.get("kaderMuhru") is float or s.get("kaderMuhru") is int): s["kaderMuhru"] = 0
	if not s.get("opLog") is Array: s["opLog"] = []
	for c in s["roster"]: if not R["creatures"].has(c["id"]): return null
	s["version"] = VERSION
	return s
