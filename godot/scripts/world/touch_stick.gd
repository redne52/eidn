# Edin — Sol alt köşedeki sanal joystick. Dokunmatikte çoklu dokunuşla çalışır (bir parmak yürürken
# diğeri düğmeye basabilir); dokunmatik olmayan cihazda fareyle denenebilir. Çıktı: value (-1..1).
extends Control

signal changed(v: Vector2)

@export var radius := 120.0      # joystick halkasının yarıçapı (piksel, tasarım çözünürlüğünde)
@export var dead_zone := 0.12

var value := Vector2.ZERO
var _finger := -2                # -2: boşta, -1: fare, >=0: dokunuş indeksi
var _origin := Vector2.ZERO      # parmağın ilk değdiği yer (joystick oraya taşınır)
var _knob := Vector2.ZERO

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_origin = _rest()

func _rest() -> Vector2:
	return global_position + Vector2(radius + 40, size.y - radius - 40)

func _input(e: InputEvent) -> void:
	if not is_visible_in_tree():
		if _finger != -2: _release()
		return
	if e is InputEventScreenTouch:
		if e.pressed and _finger == -2 and get_global_rect().has_point(e.position):
			_finger = e.index; _origin = e.position; _move(e.position)
			get_viewport().set_input_as_handled()
		elif not e.pressed and e.index == _finger:
			_release()
	elif e is InputEventScreenDrag and e.index == _finger:
		_move(e.position)
		get_viewport().set_input_as_handled()
	elif not DisplayServer.is_touchscreen_available():
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed and _finger == -2 and get_global_rect().has_point(e.position):
				_finger = -1; _origin = e.position; _move(e.position)
				get_viewport().set_input_as_handled()
			elif not e.pressed and _finger == -1:
				_release(); get_viewport().set_input_as_handled()
		elif e is InputEventMouseMotion and _finger == -1:
			_move(e.position)

func _move(p: Vector2) -> void:
	var d := (p - _origin).limit_length(radius)
	_knob = d
	var v := d / radius
	value = Vector2.ZERO if v.length() < dead_zone else v
	changed.emit(value)
	queue_redraw()

func _release() -> void:
	_finger = -2; _knob = Vector2.ZERO; value = Vector2.ZERO; _origin = _rest()
	changed.emit(value)
	queue_redraw()

func _draw() -> void:
	var c := _origin - global_position
	draw_circle(c, radius, Color(0, 0, 0, 0.22))
	draw_arc(c, radius, 0, TAU, 48, Color(1, 0.92, 0.75, 0.5), 3.0, true)
	draw_circle(c + _knob, radius * 0.42, Color(1, 0.92, 0.75, 0.55 if _finger != -2 else 0.35))
