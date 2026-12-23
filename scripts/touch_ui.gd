# On-screen touch controls, drawn in code (no image files).
#   Left side:  floating joystick (move / steer + throttle in a car)
#   Right side: drag to look around
#   Buttons:    ATTACK, JUMP (BRAKE in car), RUN, context (ENTER/EXIT/EAT),
#               SIT, PHONE, SAVE; tap the weapon box to switch weapons
# Keyboard also works for testing on a PC:
#   WASD/arrows move, Shift run, Space jump/brake, Ctrl/left-click attack,
#   E enter/exit/eat, C sit, Q weapon, P phone, F5 save.
extends Control
const Vix := preload("res://scripts/vix.gd")

const WD = preload("res://scripts/weapons.gd")

var player
var main
var blocked := false          # true while the phone or a dialog is open
var size_mul := 1.0           # button size setting
var drive_buttons := false    # driving with arrow + gas/brake buttons instead of the joystick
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
	if id != "save" and id != "phone" and id != "radio":
		r *= size_mul
		pos = Vector2(size.x, size.y) - (Vector2(size.x, size.y) - pos) * size_mul
	_btns[id] = {"pos": pos, "r": r, "label": label, "held": held and show, "show": show}


func _layout() -> void:
	var s := _s()
	var w := size.x
	var h := size.y
	var riding: bool = player != null and player.is_driving() and player.passenger
	var driving: bool = player != null and player.is_driving() and not riding
	var sitting: bool = player != null and player.is_sitting()
	var acts: Array = player.context_actions() if player != null else []
	var ctx: String = acts[0][0] if acts.size() > 0 else ""
	var alive: bool = player != null and not player.is_dead()
	var heli: bool = driving and player.vehicle != null and player.vehicle.vtype == "heli"
	if heli:
		_set_btn("jump", Vector2(w - 120 * s, h - 260 * s), 58 * s, "UP", true)
		_set_btn("attack", Vector2(w - 120 * s, h - 110 * s), 58 * s, "DOWN", true)
	elif driving and drive_buttons:
		_set_btn("gas", Vector2(w - 120 * s, h - 120 * s), 66 * s, "GAS", true)
		_set_btn("brake", Vector2(w - 265 * s, h - 95 * s), 54 * s, "BRAKE", true)
		_set_btn("jump", Vector2(w - 380 * s, h - 70 * s), 36 * s, "HAND", true)
		_set_btn("attack", Vector2(w - 270 * s, h - 90 * s), 50 * s, "FIRE", false)
	elif driving:
		_set_btn("jump", Vector2(w - 120 * s, h - 120 * s), 64 * s, "BRAKE", true)
		_set_btn("attack", Vector2(w - 270 * s, h - 90 * s), 50 * s, "FIRE", false)
	else:
		_set_btn("attack", Vector2(w - 120 * s, h - 120 * s), 64 * s, "PUNCH" if player != null and player.weapon in ["fist", "bat"] else "FIRE", alive)
		_set_btn("jump", Vector2(w - 270 * s, h - 90 * s), 50 * s, "JUMP", alive)
	var arrows: bool = driving and drive_buttons
	_set_btn("left", Vector2(110 * s, h - 110 * s), 60 * s, "<", arrows)
	_set_btn("right", Vector2(260 * s, h - 110 * s), 60 * s, ">", arrows)
	if not (driving and drive_buttons) and _btns.has("gas"):
		_set_btn("gas", Vector2.ZERO, 0.0, "", false)
		_set_btn("brake", Vector2.ZERO, 0.0, "", false)
	if riding:
		_set_btn("attack", Vector2.ZERO, 0.0, "", false)
		_set_btn("jump", Vector2.ZERO, 0.0, "", false)
	var swimming: bool = player != null and player.is_swimming()
	_set_btn("run", Vector2(w - 110 * s, h - 275 * s), 44 * s, "FAST" if swimming else "RUN", alive and not driving and not riding)
	_set_btn("horn", Vector2(w - 110 * s, h - 275 * s), 40 * s, "HORN", driving and not heli)
	_set_btn("action", Vector2(w - 250 * s, h - 235 * s) if not heli else Vector2(w - 260 * s, h - 185 * s), 46 * s, ctx, ctx != "")
	# More things you can do here get their own buttons, in a row to the left.
	for k in [1, 2]:
		var lbl: String = acts[k][0] if acts.size() > k else ""
		_set_btn("action%d" % (k + 1), Vector2(w - 250 * s - 118 * s * k, h - 235 * s) if not heli else Vector2(w - 260 * s - 118 * s * k, h - 185 * s), 46 * s, lbl, lbl != "")
	_set_btn("sit", Vector2(w - 390 * s, h - 80 * s), 38 * s, "STAND" if sitting else "SIT", alive and not driving and not riding)
	_set_btn("save", Vector2(w - 60 * s, 60 * s), 36 * s, "MENU", true)
	_set_btn("phone", Vector2(w - 60 * s, 150 * s), 36 * s, "PHONE", alive)
	_set_btn("radio", Vector2(w - 60 * s, 240 * s), 32 * s, "RADIO", (driving or riding) and not heli)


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
			KEY_F5, KEY_M:
				_pressed["save"] = Time.get_ticks_msec()     # (the MENU button)
			KEY_TAB:
				_pressed["phone"] = Time.get_ticks_msec()
			KEY_H:
				_pressed["horn"] = Time.get_ticks_msec()
			KEY_R:
				_pressed["radio"] = Time.get_ticks_msec()
			KEY_F11:
				# desktop: full screen on / off
				var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)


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
	if drive_buttons and player != null and player.is_driving():
		v = Vector2(float(is_held("right")) - float(is_held("left")), float(is_held("gas")) - float(is_held("brake")))
	elif _joy_index != -1:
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
		"brake":
			return Input.is_physical_key_pressed(KEY_B) or (player != null and player.is_driving() and Input.is_physical_key_pressed(KEY_SPACE))
		"gas":
			return player != null and player.is_driving() and (Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP))
		"left":
			return player != null and player.is_driving() and (Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT))
		"right":
			return player != null and player.is_driving() and (Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT))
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
	# Money: the Vix coin, then the amount
	Vix.draw_coin(self, Vector2(x + 17 * s, y + 51 * s), 19.0 * s)
	var mtxt := Vix.amount(main.money)
	draw_string(_font, Vector2(x + 42 * s, y + 60 * s), mtxt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("7cff8a"))
	var mw: float = _font.get_string_size(mtxt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var wanted: int = main.npcs.wanted if main.npcs else 0
	for i in 5:
		var c := Vector2(maxf(x + 140 * s, x + 42 * s + mw + 20 * s) + i * 22 * s, y + 52 * s)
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
	_draw_minimap(s)
	# Lock-on brackets on whoever the aim assist has picked.
	var at = player.get("aim_target")
	if at != null and is_instance_valid(at) and player.human.overlay.begins_with("aim") and main.cam_rig != null:
		var wp: Vector3 = at.global_position + Vector3.UP * 1.1
		var cam3: Camera3D = main.cam_rig.cam
		if not cam3.is_position_behind(wp):
			var sp: Vector2 = cam3.unproject_position(wp)
			var hb := 18.0 * s
			var col := Color(1, 0.25, 0.2, 0.9)
			for cx in [-1.0, 1.0]:
				for cy in [-1.0, 1.0]:
					var c0 := sp + Vector2(cx, cy) * hb
					draw_line(c0, c0 - Vector2(cx * hb * 0.5, 0), col, 3.0 * s)
					draw_line(c0, c0 - Vector2(0, cy * hb * 0.5), col, 3.0 * s)
	# Red marker at the screen edge pointing to whoever just hit you.
	var hit_age: float = Time.get_ticks_msec() / 1000.0 - player.last_hit_t
	if player.last_hit_from != null and hit_age < 1.8:
		var dv: Vector3 = player.last_hit_from - player.global_position
		var sdir := Vector2(dv.x, dv.z).rotated(main.cam_rig.yaw).normalized()
		var cc := size * 0.5
		var rad := minf(size.x, size.y) * 0.36
		var tipp := cc + sdir * (rad + 26 * s)
		var sd3 := Vector2(-sdir.y, sdir.x)
		var al := clampf(1.8 - hit_age, 0.0, 1.0)
		draw_colored_polygon(PackedVector2Array([tipp, cc + sdir * rad + sd3 * 30 * s, cc + sdir * rad - sd3 * 30 * s]), Color(1, 0.1, 0.1, 0.8 * al))
	var y2 := 400.0 * s
	if main.settings != null and main.settings.needs:
		var starving: bool = main.life.hunger <= 0.0 and int(Time.get_ticks_msec() / 400) % 2 == 0
		var needs: Array = [["Food" if not starving else "Food - EAT!", maxf(main.life.hunger, 4.0 if starving else 0.0), Color("ff1744") if starving else Color("f39c12")], ["Energy", main.life.energy, Color("9b59b6")]]
		if main.life.bladder >= 60.0:
			needs.append(["Toilet!" if main.life.bladder >= 95.0 else "Toilet", main.life.bladder, Color("29b6f6")])
		for nd in needs:
			draw_rect(Rect2(Vector2(20 * s, y2), Vector2(120 * s, 8 * s)), Color(0, 0, 0, 0.45))
			draw_rect(Rect2(Vector2(20 * s, y2), Vector2(120 * s * nd[1] / 100.0, 8 * s)), nd[2])
			draw_string(_font, Vector2(146 * s, y2 + 9 * s), nd[0], HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * s), Color(1, 1, 1, 0.8))
			y2 += 16 * s
	if main.settings != null and main.settings.fuel and player.is_driving() and player.vehicle.get("fuel") != null:
		var fu: float = player.vehicle.fuel
		draw_rect(Rect2(Vector2(20 * s, y2), Vector2(120 * s, 8 * s)), Color(0, 0, 0, 0.45))
		draw_rect(Rect2(Vector2(20 * s, y2), Vector2(120 * s * fu / 100.0, 8 * s)), Color("e53935") if fu < 20.0 else Color("fdd835"))
		draw_string(_font, Vector2(146 * s, y2 + 9 * s), "Fuel", HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * s), Color(1, 1, 1, 0.8))
		y2 += 16 * s
	if main.jobs != null and main.jobs.active != "":
		var st: String = main.jobs.status_text()
		var jfs := int(18 * s)
		var jw := _font.get_string_size(st, HORIZONTAL_ALIGNMENT_LEFT, -1, jfs).x
		draw_rect(Rect2(Vector2(size.x / 2.0 - jw / 2.0 - 12 * s, size.y - 52 * s), Vector2(jw + 24 * s, 34 * s)), Color(0, 0, 0, 0.5))
		draw_string(_font, Vector2(size.x / 2.0 - jw / 2.0, size.y - 29 * s), st, HORIZONTAL_ALIGNMENT_LEFT, -1, jfs, Color("ffd23f"))
	if main.story != null and main.story.active != "":
		var st2: String = main.story.status_text()
		var sfs := int(18 * s)
		var sw := _font.get_string_size(st2, HORIZONTAL_ALIGNMENT_LEFT, -1, sfs).x
		var sy := size.y - (90 * s if main.jobs.active != "" else 52 * s)
		draw_rect(Rect2(Vector2(size.x / 2.0 - sw / 2.0 - 12 * s, sy), Vector2(sw + 24 * s, 34 * s)), Color(0.15, 0.0, 0.25, 0.6))
		draw_string(_font, Vector2(size.x / 2.0 - sw / 2.0, sy + 23 * s), st2, HORIZONTAL_ALIGNMENT_LEFT, -1, sfs, Color("e1bee7"))
	if main.settings != null and main.settings.show_fps:
		draw_string(_font, Vector2(size.x - 220 * s, 24 * s), "%d FPS" % Engine.get_frames_per_second(), HORIZONTAL_ALIGNMENT_LEFT, -1, int(16 * s), Color.WHITE)


const MINI_RANGE := 220.0   # metres from the centre to the minimap edge


# Minimap: turns with the camera (straight up = the way you're looking),
# shows streets, roads, your arrow, the GPS route and the destination.
func _draw_minimap(s: float) -> void:
	if main == null or main.terrain == null:
		return
	var rect := Rect2(Vector2(20, 172) * s, Vector2(190, 190) * s)
	if _mini == null:
		_mini = Control.new()
		_mini.clip_contents = true
		_mini.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_mini.draw.connect(func(): _paint_minimap(_mini, _s()))
		add_child(_mini)
		move_child(_mini, 0)
	_mini.position = rect.position
	_mini.size = rect.size
	_mini.queue_redraw()
	var nav = main.nav
	if nav != null and nav.destination != null:
		draw_string(_font, Vector2(rect.position.x, rect.end.y + 22 * s), "Destination  " + nav.distance_text(), HORIZONTAL_ALIGNMENT_LEFT, -1, int(17 * s), Color("ff9fe0"))
		# Turn-by-turn, top centre of the screen.
		var nt: Array = nav.next_turn()
		if not nt.is_empty():
			var txt: String = nt[0] if nt[0] == "Straight on" else "%s in %d m" % [nt[0], snappedi(int(nt[1]), 10)]
			var tw := _font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, int(26 * s)).x
			var bx := Rect2(Vector2(size.x * 0.5 - tw * 0.5 - 50 * s, 18 * s), Vector2(tw + 70 * s, 46 * s))
			draw_rect(bx, Color(0.1, 0.1, 0.1, 0.7))
			var ac := Vector2(bx.position.x + 26 * s, bx.position.y + 23 * s)
			var ad := Vector2(0, -1)
			if nt[0].ends_with("right"):
				ad = Vector2(1, 0) if nt[0].begins_with("Turn") else Vector2(0.7, -0.7)
			elif nt[0].ends_with("left"):
				ad = Vector2(-1, 0) if nt[0].begins_with("Turn") else Vector2(-0.7, -0.7)
			var sd2 := Vector2(-ad.y, ad.x)
			draw_colored_polygon(PackedVector2Array([ac + ad * 14 * s, ac + sd2 * 10 * s, ac - sd2 * 10 * s]), Color("ff3fbf"))
			draw_string(_font, Vector2(bx.position.x + 48 * s, bx.position.y + 32 * s), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, int(26 * s), Color.WHITE)



var _mini: Control = null


func _paint_minimap(cv: Control, s: float) -> void:
	if main == null or main.terrain == null:
		return
	var rect := Rect2(Vector2.ZERO, cv.size)
	var c := rect.get_center()
	var k: float = (rect.size.x * 0.5) / MINI_RANGE
	var pp: Vector3 = player.global_position
	var yaw: float = main.cam_rig.yaw
	var poly := PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)])
	# The ground itself: grass, sand, snow, rock, hills (shaded), rivers and
	# the sea, from the loaded terrain chunks; the city in grey.
	cv.draw_rect(rect, Color("2c5a8c"))
	cv.draw_set_transform(c - (Vector2(pp.x, pp.z) * k).rotated(yaw), yaw, Vector2(k, k))
	var cs: float = main.world.city_half()
	if absf(pp.x) < cs + MINI_RANGE * 1.5 and absf(pp.z) < cs + MINI_RANGE * 1.5:
		cv.draw_rect(Rect2(-cs, -cs, cs * 2.0, cs * 2.0), Color("8a8a86"))
	var tt = main.terrain
	var tk := Vector2i(floori(pp.x / tt.CHUNK), floori(pp.z / tt.CHUNK))
	for dx in range(-3, 4):
		for dz in range(-3, 4):
			var kk := tk + Vector2i(dx, dz)
			var tl = tt.map_tiles.get(kk, null)
			if tl == null:
				continue
			if tl[2] == null:
				var img := Image.create_from_data(int(tl[0]), int(tl[0]), false, Image.FORMAT_RGB8, tl[1])
				tl[2] = ImageTexture.create_from_image(img)
			var n: int = tl[0]
			var stp: float = tt.CHUNK / float(n - 1)
			# Pixels sit on the vertices: half a step out on each side.
			cv.draw_texture_rect(tl[2], Rect2(kk.x * tt.CHUNK - stp * 0.5, kk.y * tt.CHUNK - stp * 0.5, tt.CHUNK + stp, tt.CHUNK + stp), false)
	# Village houses and other buildings outside the city.
	for dx in range(-3, 4):
		for dz in range(-3, 4):
			for hi in tt._house_grid.get(tk + Vector2i(dx, dz), []):
				var hd: Array = tt.houses[hi]
				var hp3: Vector3 = hd[0]
				var hs3: Vector3 = hd[3]
				var hb := Transform2D(-float(hd[1]), Vector2(hp3.x, hp3.z))
				cv.draw_set_transform_matrix(Transform2D(yaw, c - (Vector2(pp.x, pp.z) * k).rotated(yaw)) * Transform2D(0.0, Vector2(k, k), 0.0, Vector2.ZERO) * hb)
				cv.draw_rect(Rect2(-hs3.x * 0.5, -hs3.z * 0.5, hs3.x, hs3.z), Color("5d4037"))
	cv.draw_set_transform_matrix(Transform2D.IDENTITY)
	# Trees (dark green), rocks (grey), cacti and bushes (small).
	for dx in range(-2, 3):
		for dz in range(-2, 3):
			for m in tt.map_marks.get(tk + Vector2i(dx, dz), []):
				var mp2: Vector2 = c + Vector2(m.x - pp.x, m.z - pp.z).rotated(yaw) * k
				if not rect.has_point(mp2):
					continue
				var kind := int(m.y)
				cv.draw_circle(mp2, (2.6 if kind == 0 else (2.2 if kind == 1 else 1.4)) * s, [Color("1b4d1e"), Color("6e6a64"), Color("33691e")][kind])
	var to_s := func(p: Vector3) -> Vector2:
		return c + Vector2(p.x - pp.x, p.z - pp.z).rotated(yaw) * k
	var road_col := Color(0.78, 0.78, 0.74, 0.9)
	var lines: Array = []
	# City streets.
	var w = main.world
	var ch: float = w.city_half()
	if absf(pp.x) < ch + MINI_RANGE * 1.5 and absf(pp.z) < ch + MINI_RANGE * 1.5:
		for i in w.BLOCKS + 1:
			var rc: float = w._road_center(i)
			lines.append([Vector3(rc, 0, -ch), Vector3(rc, 0, ch)])
			lines.append([Vector3(-ch, 0, rc), Vector3(ch, 0, rc)])
	# Island roads near the player.
	var t = main.terrain
	var ck := Vector2i(floori(pp.x / t.CHUNK), floori(pp.z / t.CHUNK))
	var seen := {}
	for dx in range(-3, 4):
		for dz in range(-3, 4):
			for idx in t._road_grid.get(ck + Vector2i(dx, dz), []):
				if not seen.has(idx):
					seen[idx] = true
					lines.append(t.roads[idx])
	for ln in lines:
		var seg := PackedVector2Array([to_s.call(ln[0]), to_s.call(ln[1])])
		for part in Geometry2D.intersect_polyline_with_polygon(seg, poly):
			cv.draw_polyline(part, road_col, 5.0 * s)
	# Route.
	var nav = main.nav
	if nav != null and nav.destination != null and nav.route.size() > 1:
		var pts := PackedVector2Array()
		for rp in nav.route:
			pts.append(to_s.call(rp))
		for part in Geometry2D.intersect_polyline_with_polygon(pts, poly):
			cv.draw_polyline(part, Color("ff3fbf"), 4.0 * s)
		var dp: Vector2 = to_s.call(nav.destination)
		var inside := rect.grow(-6 * s).has_point(dp)
		if not inside:
			var dir := (dp - c).normalized()
			var lim := rect.size.x * 0.5 - 8 * s
			dp = c + dir * minf(lim / maxf(absf(dir.x), absf(dir.y)), (dp - c).length())
		cv.draw_circle(dp, 7 * s, Color("ff3fbf"))
		cv.draw_circle(dp, 3 * s, Color.WHITE)
	# Nearby places (homes, shops, food, hospital, police, garage).
	for mk in main.life.map_markers():
		var mp: Vector2 = to_s.call(mk[0])
		if not rect.grow(-6 * s).has_point(mp):
			continue
		cv.draw_circle(mp, (3.0 if mk[3] == "food" else 6.0) * s, mk[2])
		if mk[3] != "food":
			cv.draw_string(_font, mp + Vector2(-4, 4) * s, String(mk[1]).substr(0, 1), HORIZONTAL_ALIGNMENT_LEFT, -1, int(10 * s), Color.BLACK if mk[3] == "home" else Color.WHITE)
	# North marker.
	var north := c + Vector2(0, -1).rotated(yaw) * (rect.size.x * 0.5 - 10 * s)
	cv.draw_circle(north, 9 * s, Color(0, 0, 0, 0.6))
	cv.draw_string(_font, north + Vector2(-5, 5) * s, "N", HORIZONTAL_ALIGNMENT_LEFT, -1, int(14 * s), Color.WHITE)
	# Player arrow.
	# Where the last shot at you came from (red, for a few seconds).
	var now := Time.get_ticks_msec() / 1000.0
	if player.last_hit_from != null and now - player.last_hit_t < 6.0:
		var hp: Vector2 = to_s.call(player.last_hit_from)
		if not rect.grow(-6 * s).has_point(hp):
			var hd := (hp - c).normalized()
			hp = c + hd * (rect.size.x * 0.5 - 8 * s) / maxf(absf(hd.x), absf(hd.y))
		cv.draw_circle(hp, 8 * s, Color(1, 0, 0, 0.6 + 0.4 * sin(now * 12.0)))
		cv.draw_circle(hp, 3 * s, Color.WHITE)
	var f: float = player.heading()
	var fd := Vector2(-sin(f), -cos(f)).rotated(yaw)
	var side := Vector2(-fd.y, fd.x)
	var tip := c + fd * 11 * s
	cv.draw_colored_polygon(PackedVector2Array([tip, c - fd * 7 * s + side * 7 * s, c - fd * 3 * s, c - fd * 7 * s - side * 7 * s]), Color("ffeb3b"))
	cv.draw_rect(rect, Color(1, 1, 1, 0.5), false, 2.0 * s)


func _star(c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI / 2.0 + i * PI / 5.0
		var rr := r if i % 2 == 0 else r * 0.45
		pts.append(c + Vector2(cos(a), sin(a)) * rr)
	draw_colored_polygon(pts, col)


var _lay_t := 0.0


func _process(delta: float) -> void:
	_lay_t -= delta
	if _lay_t <= 0.0 or _btn_touch.size() > 0:
		_lay_t = 0.12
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
	if not (drive_buttons and player != null and player.is_driving()):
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
		if b.label == "<" or b.label == ">":
			var dx: float = b.r * 0.45 * (-1.0 if b.label == "<" else 1.0)
			draw_colored_polygon(PackedVector2Array([b.pos + Vector2(dx, 0), b.pos + Vector2(-dx * 0.7, -b.r * 0.45), b.pos + Vector2(-dx * 0.7, b.r * 0.45)]), Color(1, 1, 1, 0.9))
			continue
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
