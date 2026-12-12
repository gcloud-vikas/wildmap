# On-screen touch controls, drawn in code (no image files).
#   Left side:  floating joystick (move / steer + throttle in a car)
#   Right side: drag to look around
#   Buttons:    JUMP (BRAKE in car), RUN, ENTER/EXIT, SIT, SAVE
# Keyboard also works for testing on a PC:
#   WASD/arrows move, Shift run, Space jump/brake, E enter/exit, C sit, F5 save.
extends Control

var player
var test_move = null          # Vector2 override used by automated tests
var test_held := {}

var _btns := {}               # id -> {pos, r, label, held, show}
var _btn_touch := {}          # touch index -> button id
var _joy_index := -1
var _joy_center := Vector2.ZERO
var _joy_pos := Vector2.ZERO
var _cam_index := -1
var _cam_delta := Vector2.ZERO
var _pressed := {}            # id -> msec time of press
var _toast := ""
var _toast_t := 0.0
var _font: Font


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font
	_layout()


func _s() -> float:
	return size.y / 720.0


func _set_btn(id: String, pos: Vector2, r: float, label: String, show: bool) -> void:
	var held: bool = _btns[id].held if _btns.has(id) else false
	_btns[id] = {"pos": pos, "r": r, "label": label, "held": held and show, "show": show}


func _layout() -> void:
	var s := _s()
	var w := size.x
	var h := size.y
	var driving: bool = player != null and player.is_driving()
	var sitting: bool = player != null and player.is_sitting()
	var near_car: bool = player != null and not driving and player.nearest_vehicle() != null
	_set_btn("jump", Vector2(w - 115 * s, h - 115 * s), 64 * s, "BRAKE" if driving else "JUMP", true)
	_set_btn("run", Vector2(w - 265 * s, h - 85 * s), 46 * s, "RUN", not driving)
	_set_btn("action", Vector2(w - 115 * s, h - 270 * s), 48 * s, "EXIT" if driving else "ENTER", driving or near_car)
	_set_btn("sit", Vector2(w - 255 * s, h - 225 * s), 42 * s, "STAND" if sitting else "SIT", not driving)
	_set_btn("save", Vector2(w - 60 * s, 60 * s), 36 * s, "SAVE", true)


func _hit_btn(p: Vector2) -> String:
	for id in _btns:
		var b: Dictionary = _btns[id]
		if b.show and p.distance_to(b.pos) <= b.r * 1.15:
			return id
	return ""


func _joy_radius() -> float:
	return 90.0 * _s()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			var id := _hit_btn(event.position)
			if id != "":
				_btn_touch[event.index] = id
				_btns[id].held = true
				_pressed[id] = Time.get_ticks_msec()
			elif event.position.x < size.x * 0.45 and _joy_index == -1:
				_joy_index = event.index
				_joy_center = event.position
				_joy_pos = event.position
			elif _cam_index == -1:
				_cam_index = event.index
		else:
			if _btn_touch.has(event.index):
				var bid: String = _btn_touch[event.index]
				if _btns.has(bid):
					_btns[bid].held = false
				_btn_touch.erase(event.index)
			if event.index == _joy_index:
				_joy_index = -1
			if event.index == _cam_index:
				_cam_index = -1
	elif event is InputEventScreenDrag:
		if event.index == _joy_index:
			_joy_pos = event.position
		elif event.index == _cam_index:
			_cam_delta += event.relative
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_SPACE:
				_pressed["jump"] = Time.get_ticks_msec()
			KEY_E, KEY_F:
				_pressed["action"] = Time.get_ticks_msec()
			KEY_C:
				_pressed["sit"] = Time.get_ticks_msec()
			KEY_F5:
				_pressed["save"] = Time.get_ticks_msec()


# ---------------------------------------------------------------- queries

func get_move() -> Vector2:
	if test_move != null:
		return test_move
	var v := Vector2.ZERO
	if _joy_index != -1:
		v = ((_joy_pos - _joy_center) / _joy_radius()).limit_length(1.0)
		v.y = -v.y
	var k := Vector2(
		float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT))
		- float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)),
		float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP))
		- float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)))
	if k != Vector2.ZERO:
		v = k.normalized()
	return v


func is_held(id: String) -> bool:
	if test_held.get(id, false):
		return true
	if _btns.has(id) and _btns[id].held:
		return true
	match id:
		"run":
			return Input.is_physical_key_pressed(KEY_SHIFT)
		"jump":
			return Input.is_physical_key_pressed(KEY_SPACE)
	return false


func consume(id: String) -> bool:
	if _pressed.has(id):
		var age: int = Time.get_ticks_msec() - int(_pressed[id])
		_pressed.erase(id)
		return age < 400
	return false


func press(id: String) -> void:
	_pressed[id] = Time.get_ticks_msec()


func take_cam_delta() -> Vector2:
	var d := _cam_delta
	_cam_delta = Vector2.ZERO
	return d


func toast(text: String) -> void:
	_toast = text
	_toast_t = 2.0


# ---------------------------------------------------------------- drawing

func _process(delta: float) -> void:
	_layout()
	if _toast_t > 0.0:
		_toast_t -= delta
	queue_redraw()


func _draw() -> void:
	if size.y < 10.0:
		return
	var s := _s()
	var r := _joy_radius()
	var c := _joy_center if _joy_index != -1 else Vector2(170 * s, size.y - 170 * s)
	var k := _joy_pos if _joy_index != -1 else c
	var kd := (k - c).limit_length(r)
	draw_circle(c, r, Color(0, 0, 0, 0.22))
	draw_arc(c, r, 0, TAU, 40, Color(1, 1, 1, 0.45), 2.0 * s, true)
	draw_circle(c + kd, r * 0.42, Color(1, 1, 1, 0.45))

	for id in _btns:
		var b: Dictionary = _btns[id]
		if not b.show:
			continue
		var fill := Color(1, 1, 1, 0.35) if b.held else Color(0, 0, 0, 0.3)
		draw_circle(b.pos, b.r, fill)
		draw_arc(b.pos, b.r, 0, TAU, 40, Color(1, 1, 1, 0.6), 2.0 * s, true)
		var fs := int(20 * s) if b.r > 40 * s else int(16 * s)
		var tw := _font.get_string_size(b.label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(_font, b.pos + Vector2(-tw / 2.0, fs * 0.35), b.label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.95))

	if _toast_t > 0.0:
		var fs2 := int(24 * s)
		var tw2 := _font.get_string_size(_toast, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2).x
		var p := Vector2(size.x / 2.0, 60 * s)
		draw_rect(Rect2(p - Vector2(tw2 / 2.0 + 16 * s, fs2), Vector2(tw2 + 32 * s, fs2 * 1.6)), Color(0, 0, 0, 0.55))
		draw_string(_font, p + Vector2(-tw2 / 2.0, fs2 * 0.25), _toast, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, Color.WHITE)
