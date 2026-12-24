# Edin — Dokunmatik eylem düğmesi. Normal Button fareyi yalnız ilk parmaktan alır; bu düğme her parmağa
# (joystick basılıyken ikinci parmağa da) tepki verir. Dokunmatik olmayan cihazda fareyle çalışır.
extends Button

signal tapped
signal released
var held := false      # basılı tutuluyor mu (Saldır'da otomatik seri)
var _finger := -2

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE   # çift tetiklemeyi önler: girdi yalnız _input'tan gelir
	focus_mode = Control.FOCUS_NONE

func _input(e: InputEvent) -> void:
	if not is_visible_in_tree() or disabled:
		if held: held = false; _finger = -2; released.emit()
		return
	if held and ((e is InputEventScreenTouch and not e.pressed and e.index == _finger) or \
			(e is InputEventMouseButton and not e.pressed and e.button_index == MOUSE_BUTTON_LEFT and _finger == -1)):
		held = false; _finger = -2; released.emit()
		return
	var hit := false
	if e is InputEventScreenTouch and e.pressed:
		hit = get_global_rect().has_point(e.position)
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT \
			and not DisplayServer.is_touchscreen_available():
		hit = get_global_rect().has_point(e.position)
	if not hit: return
	held = true; _finger = e.index if e is InputEventScreenTouch else -1
	get_viewport().set_input_as_handled()
	var tw := create_tween()
	scale = Vector2(0.92, 0.92); pivot_offset = size / 2
	tw.tween_property(self, "scale", Vector2.ONE, 0.12)
	tapped.emit()
