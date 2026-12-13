# On-screen touch controls, drawn in code (no image files).
#   Left side:  floating joystick (move / steer + throttle in a car)
#   Right side: drag to look around
#   Buttons:    ATTACK, JUMP (BRAKE in car), RUN, context (ENTER/EXIT/EAT),
#               SIT, PHONE, SAVE; tap the weapon box to switch weapons
# Keyboard also works for testing on a PC:
#   WASD/arrows move, Shift run, Space jump/brake, Ctrl/left-click attack,
#   E enter/exit/eat, C sit, Q weapon, P phone, F5 save.
extends Control

const WD = preload("res://scripts/weapons.gd")

var player
var main
var blocked := false          # true while the phone is open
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
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font
	_layout()


func _s() -> float:
	var vs := get_viewport_rect().size
	if size != vs:
		size = vs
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
	var ctx: String = player.context_label() if player != null else ""
	var alive: bool = player != null and not player.is_dead()
	var heli: bool = driving and player.vehicle != null and player.vehicle.vtype == "heli"
	if heli:
		_set_btn("jump", Vector2(w - 120 * s, h - 260 * s), 58 * s, "UP", true)
		_set_btn("attack", Vector2(w - 120 * s, h - 110 * s), 58 * s, "DOWN", true)
	elif driving:
		_set_btn("jump", Vector2(w - 120 * s, h - 120 * s), 64 * s, "BRAKE", true)
		_set_btn("attack", Vector2(w - 270 * s, h - 90 * s), 50 * s, "FIRE", false)
	else:
		_set_btn("attack", Vector2(w - 120 * s, h - 120 * s), 64 * s, "PUNCH" if player != null and player.weapon in ["fist", "bat"] else "FIRE", alive)
		_set_btn("jump", Vector2(w - 270 * s, h - 90 * s), 50 * s, "JUMP", alive)
	_set_btn("run", Vector2(w - 110 * s, h - 275 * s), 44 * s, "RUN", alive and not driving)
	_set_btn("action", Vector2(w - 250 * s, h - 235 * s) if not heli else Vector2(w - 260 * s, h - 185 * s), 46 * s, ctx, ctx != "")
	_set_btn("sit", Vector2(w - 390 * s, h - 80 * s), 38 * s, "STAND" if sitting else "SIT", alive and not driving)
	_set_btn("save", Vector2(w - 60 * s, 60 * s), 36 * s, "SAVE", true)
	_set_btn("phone", Vector2(w - 60 * s, 150 * s), 36 * s, "PHONE", alive)


func _hit_btn(p: Vector2) -> String:
	for id in _btns:
		var b: Dictionary = _btns[id]
		if b.show and p.distance_to(b.pos) <= b.r * 1.15:
			return id
	return ""


func _joy_radius() -> float:
	return 90.0 * _s()


func _weapon_rect() -> Rect2:
	var s := _s()
	return Rect2(Vector2(20, 112) * s, Vector2(190, 46) * s)


func _input(event: InputEvent) -> void:
	if blocked:
		if event is InputEventScreenTouch and not event.pressed:
			_release(event.index)
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			var id := _hit_btn(event.position)
			if id == "" and _weapon_rect().has_point(event.position):
				id = "weapon"
				_btns[id] = {"pos": event.position, "r": 0.0, "label": "", "held": false, "show": false}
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
			_release(event.index)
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
			KEY_Q:
				_pressed["weapon"] = Time.get_ticks_msec()
			KEY_P:
				_pressed["phone"] = Time.get_ticks_msec()
			KEY_CTRL:
				_pressed["attack"] = Time.get_ticks_msec()
			KEY_F5:
				_pressed["save"] = Time.get_ticks_msec()


func _release(index: int) -> void:
	if _btn_touch.has(index):
		var bid: String = _btn_touch[index]
		if _btns.has(bid):
			_btns[bid].held = false
		_btn_touch.erase(index)
	if index == _joy_index:
		_joy_index = -1
	if index == _cam_index:
		_cam_index = -1


func release_all() -> void:
	for i in _btn_touch.keys():
		_release(i)
	_joy_index = -1
	_cam_index = -1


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
		"attack":
			return Input.is_physical_key_pressed(KEY_CTRL)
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

func _draw_hud(s: float) -> void:
	if player == null or main == null:
		return
	var x := 20.0 * s
	var y := 20.0 * s
	var bw := 190.0 * s
	draw_rect(Rect2(x, y, bw, 14 * s), Color(0, 0, 0, 0.45))
	draw_rect(Rect2(x, y, bw * player.health / 100.0, 14 * s), Color("e53935"))
	if player.armor > 0.0:
		draw_rect(Rect2(x, y + 18 * s, bw, 8 * s), Color(0, 0, 0, 0.45))
		draw_rect(Rect2(x, y + 18 * s, bw * player.armor / 100.0, 8 * s), Color("42a5f5"))
	var fs := int(26 * s)
	draw_string(_font, Vector2(x, y + 60 * s), "$%d" % main.money, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("7cff8a"))
	var wanted: int = main.npcs.wanted if main.npcs else 0
	for i in 5:
		var c := Vector2(x + 140 * s + i * 22 * s, y + 52 * s)
		_star(c, 9.0 * s, Color("ffd54f") if i < wanted else Color(1, 1, 1, 0.18))
	var r := _weapon_rect()
	draw_rect(r, Color(0, 0, 0, 0.4))
	var wn: String = WD.DATA[player.weapon].name
	var am: int = player.ammo.get(player.weapon, -1)
	var txt := wn if am < 0 else "%s  %d" % [wn, am]
	if main.cheats.get("inf_ammo", false) and am >= 0:
		txt = wn + "  inf"
	draw_string(_font, r.position + Vector2(12 * s, 31 * s), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, int(20 * s), Color.WHITE)
	draw_string(_font, r.position + Vector2(r.size.x - 22 * s, 31 * s), ">", HORIZONTAL_ALIGNMENT_LEFT, -1, int(20 * s), Color(1, 1, 1, 0.6))


func _star(c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI / 2.0 + i * PI / 5.0
		var rr := r if i % 2 == 0 else r * 0.45
		pts.append(c + Vector2(cos(a), sin(a)) * rr)
	draw_colored_polygon(pts, col)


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

	_draw_hud(s)

	if _toast_t > 0.0:
		var fs2 := int(24 * s)
		var tw2 := _font.get_string_size(_toast, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2).x
		var p := Vector2(size.x / 2.0, 60 * s)
		draw_rect(Rect2(p - Vector2(tw2 / 2.0 + 16 * s, fs2), Vector2(tw2 + 32 * s, fs2 * 1.6)), Color(0, 0, 0, 0.55))
		draw_string(_font, p + Vector2(-tw2 / 2.0, fs2 * 0.25), _toast, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, Color.WHITE)
