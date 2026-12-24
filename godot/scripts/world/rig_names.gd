# Edin — Three.js kemik adını Godot adına çevirir ('tripoRoot' <- GLB 'tripo::Root' -> Godot 'tripo__Root').
class_name EdinDragonRigNames
extends RefCounted

static func godot_name(s: String) -> String:
	return "tripo__" + s.substr(5) if s.begins_with("tripo") else s
