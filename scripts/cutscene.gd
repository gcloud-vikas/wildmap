# Short in-game "videos" for moments with people: cooking together, a TV
# night, the cinema, dinner with your partner's parents, a dinner date, a
# sleepover (goodnight, fade to black, morning), and dressing up. The real
# characters act them out in their own outfits, with a moving camera, black
# bars, captions and voices. Tap to skip. The world is paused meanwhile.
extends Node3D

const MB = preload("res://scripts/mesh_builder.gd")
const Humanoid = preload("res://scripts/humanoid.gd")
const SET := Vector3(-7000, 2, 7000)
const SIT := -0.88            # sitting pose: hips sit this far above the seat top

var main
var playing := false
var kind := ""
var _t := 0.0
var _len := 8.0
var _lines: Array = []
var _line := -1
var _actors: Array = []
var _cast: Array = []
var _cam: Camera3D
var _shots: Array = []      # [start_frac, from_pos, to_pos, look_at]
var _done: Callable
var _layer: CanvasLayer
var _caption: Label
var _fade: ColorRect
var _bars: Array = []
var _lights: Array = []
var _flicker: MeshInstance3D
var _prev_cam: Camera3D
var _beats: Array = []      # [frac, callable] things that happen during the scene
var _beat_i := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


static func face(dir: Vector3) -> float:
	return atan2(-dir.x, -dir.z)


# cast: [{look, female, name, id}] — cast[0] is you, cast[1] usually your partner.
# lines: [[speaker index or -1, text], ...]
func play(k: String, cast: Array, lines: Array, done: Callable = Callable()) -> void:
	if playing:
		_finish()
	kind = k
	_cast = cast
	_lines = lines
	_done = done
	_t = 0.0
	_line = -1
	_beat_i = 0
	_beats.clear()
	_shots.clear()
	_len = maxf(8.0, lines.size() * 2.8 + 1.5)
	playing = true
	global_position = SET
	_build_room()
	_stage()
	_ui()
	_prev_cam = get_viewport().get_camera_3d()
	_cam = Camera3D.new()
	_cam.fov = 55.0
	add_child(_cam)
	_cam.current = true
	if main != null:
		main.ui.visible = false
		get_tree().paused = true
		if main.diag != null:
			main.diag.log_event("scene " + k)
	_process(0.0)


func _ui() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 50
	add_child(_layer)
	var vs: Vector2 = get_viewport().get_visible_rect().size
	for top in [true, false]:
		var b := ColorRect.new()
		b.color = Color.BLACK
		b.size = Vector2(vs.x, vs.y * 0.11)
		b.position = Vector2(0, 0 if top else vs.y * 0.89)
		_layer.add_child(b)
		_bars.append(b)
	_caption = Label.new()
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_caption.size = Vector2(vs.x * 0.8, vs.y * 0.1)
	_caption.position = Vector2(vs.x * 0.1, vs.y * 0.775)
	_caption.add_theme_font_size_override("font_size", int(vs.y * 0.038))
	_caption.add_theme_color_override("font_outline_color", Color.BLACK)
	_caption.add_theme_constant_override("outline_size", 8)
	_layer.add_child(_caption)
	var skip := Label.new()
	skip.text = "tap to skip"
	skip.modulate = Color(1, 1, 1, 0.5)
	skip.position = Vector2(vs.x - 150, vs.y * 0.92)
	skip.add_theme_font_size_override("font_size", int(vs.y * 0.025))
	_layer.add_child(skip)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 1)
	_fade.size = vs
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_fade)


func _input(e: InputEvent) -> void:
	if not playing or _t < 0.8:
		return
	if (e is InputEventScreenTouch and e.pressed) or (e is InputEventMouseButton and e.pressed) or (e is InputEventKey and e.pressed):
		get_viewport().set_input_as_handled()
		_finish()


func _process(delta: float) -> void:
	if not playing:
		return
	_t += delta
	var f := clampf(_t / _len, 0.0, 1.0)
	# Fade in, and out at the end.
	var fade_out_start := _len - 0.7
	_fade.color.a = clampf(1.0 - _t / 0.6, 0.0, 1.0) if _t < fade_out_start else clampf((_t - fade_out_start) / 0.7, 0.0, 1.0)
	# Beats (actors moving, lights dimming...).
	while _beat_i < _beats.size() and f >= float(_beats[_beat_i][0]):
		_beats[_beat_i][1].call()
		_beat_i += 1
	# Captions + voices.
	if not _lines.is_empty():
		var li := mini(int(f * _lines.size() * 1.05), _lines.size() - 1)
		if li != _line:
			_line = li
			var ln: Array = _lines[li]
			var who: int = ln[0]
			var txt: String = ln[1]
			if who >= 0 and who < _cast.size():
				_caption.text = "%s: %s" % [_cast[who].name, txt]
				if who > 0 and main != null and main.voice != null:
					main.voice.say(txt, _cast[who].get("id", ""), _cast[who].female)
			else:
				_caption.text = txt
	# Camera.
	var shot: Array = _shots[0]
	for sh in _shots:
		if f >= float(sh[0]):
			shot = sh
	var s0: float = shot[0]
	var s1 := 1.0
	for sh in _shots:
		if float(sh[0]) > s0:
			s1 = float(sh[0])
			break
	var k := clampf((f - s0) / maxf(s1 - s0, 0.01), 0.0, 1.0)
	k = k * k * (3.0 - 2.0 * k)
	var pos: Vector3 = (shot[1] as Vector3).lerp(shot[2], k)
	_cam.global_position = SET + pos
	_cam.look_at(SET + (shot[3] as Vector3), Vector3.UP)
	for a in _actors:
		if is_instance_valid(a):
			a.animate(delta)
	if _flicker != null:
		var m: StandardMaterial3D = _flicker.material_override
		var c := Color.from_hsv(fmod(_t * 0.07, 1.0), 0.35, 0.75 + 0.25 * sin(_t * 9.0))
		m.albedo_color = c
		for l in _lights:
			if l.get_meta("tv", false):
				l.light_color = c
	if _t >= _len:
		_finish()


func _finish() -> void:
	if not playing:
		return
	playing = false
	if main != null:
		main.ui.visible = true
		get_tree().paused = false
		if main.voice != null:
			main.voice.stop()
	if _prev_cam != null and is_instance_valid(_prev_cam):
		_prev_cam.current = true
	for c in get_children():
		c.queue_free()
	_actors.clear()
	_lights.clear()
	_bars.clear()
	_flicker = null
	var cb := _done
	_done = Callable()
	if cb.is_valid():
		cb.call()


# ---------------------------------------------------------------- sets

var _mb: MB


func _box(c: Vector3, s: Vector3, col: Color, basis := Basis.IDENTITY) -> void:
	_mb.add_box(c, s, col, basis)


func _light(p: Vector3, col: Color, energy: float, rng: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = p
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng
	add_child(l)
	_lights.append(l)
	return l


func _build_room() -> void:
	_mb = MB.new()
	var wall := Color("efe6d8")
	var floor_c := Color("b08968")
	match kind:
		"cinema":
			wall = Color("2a1f3d")
			floor_c = Color("3b2a4a")
		"dinner_date":
			wall = Color("5d2e2e")
			floor_c = Color("4e342e")
		"night":
			wall = Color("cfd8dc")
			floor_c = Color("8d6e63")
	_box(Vector3(0, -0.05, 0), Vector3(12, 0.1, 12), floor_c)
	_box(Vector3(0, 3.2, 0), Vector3(12, 0.1, 12), wall.darkened(0.1))
	for sd in [[Vector3(0, 1.6, -6), Vector3(12, 3.2, 0.2)], [Vector3(0, 1.6, 6), Vector3(12, 3.2, 0.2)], [Vector3(-6, 1.6, 0), Vector3(0.2, 3.2, 12)], [Vector3(6, 1.6, 0), Vector3(0.2, 3.2, 12)]]:
		_box(sd[0], sd[1], wall)


func _end_room() -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _mb.build(MB.vc_material())
	add_child(mi)


func _actor(i: int, pos: Vector3, yaw: float, mode := "idle", overlay := "") -> Node3D:
	var hm = Humanoid.new()
	add_child(hm)
	var look: Dictionary = _cast[i].look if i < _cast.size() else {}
	hm.build(look)
	hm.position = pos
	hm.rotation.y = yaw
	hm.mode = mode
	if overlay != "":
		hm.hold(overlay)
	_actors.append(hm)
	return hm


func _screen(c: Vector3, size: Vector2, energy: float, rng: float) -> void:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var q := QuadMesh.new()
	q.size = size
	_flicker = MeshInstance3D.new()
	_flicker.mesh = q
	_flicker.material_override = m
	_flicker.position = c
	add_child(_flicker)
	var l := _light(c + Vector3(0, 0, 1.2), Color.WHITE, energy, rng)
	l.set_meta("tv", true)


func _stage() -> void:
	var you := 0
	var them := 1
	match kind:
		"cook":
			_box(Vector3(0, 0.45, -2.0), Vector3(3.4, 0.9, 0.8), Color("eceff1"))
			_box(Vector3(0, 0.92, -2.0), Vector3(3.4, 0.04, 0.8), Color("8d6e63"))
			_box(Vector3(0.6, 0.98, -2.0), Vector3(0.45, 0.1, 0.45), Color("37474f"))
			_box(Vector3(-0.7, 0.96, -1.9), Vector3(0.5, 0.04, 0.35), Color("a5d6a7"))
			_box(Vector3(-0.7, 1.0, -1.95), Vector3(0.12, 0.08, 0.12), Color("e53935"))
			_box(Vector3(1.6, 0.75, 1.8), Vector3(1.4, 0.06, 0.9), Color("6d4c41"))
			for z in [1.15, 2.45]:
				_box(Vector3(1.6, 0.45, z), Vector3(0.45, 0.06, 0.45), Color("4e342e"))
			_box(Vector3(1.4, 0.81, 1.8), Vector3(0.3, 0.04, 0.3), Color("fff8e1"))
			_box(Vector3(1.8, 0.81, 1.8), Vector3(0.3, 0.04, 0.3), Color("fff8e1"))
			_end_room()
			_light(Vector3(0, 2.8, -0.5), Color("fff3e0"), 1.6, 9.0)
			_light(Vector3(1.6, 2.6, 1.8), Color("ffe0b2"), 1.0, 6.0)
			var a := _actor(you, Vector3(-0.5, 0, -1.2), 0.0, "idle", "cook")
			var b := _actor(them, Vector3(0.6, 0, -1.2), 0.0, "idle", "cook")
			_shots = [[0.0, Vector3(2.8, 1.8, 0.4), Vector3(2.2, 1.75, 0.0), Vector3(0, 1.35, -1.4)],
				[0.3, Vector3(-2.6, 1.65, -0.2), Vector3(-2.1, 1.6, -0.4), Vector3(0.2, 1.35, -1.3)],
				[0.6, Vector3(-1.4, 1.5, 1.8), Vector3(-0.9, 1.45, 1.8), Vector3(1.6, 0.85, 1.8)]]
			_beats = [[0.45, func():
					b.clear()
					b.play("laugh", 1.4)],
				[0.6, func():
					a.position = Vector3(1.6, SIT + 0.48, 1.15)
					a.rotation.y = PI
					a.mode = "sit_bench"
					a.hold("eat")
					b.position = Vector3(1.6, SIT + 0.48, 2.45)
					b.rotation.y = 0.0
					b.mode = "sit_bench"
					b.hold("eat")]]
		"tv":
			_box(Vector3(0, 0.25, 1.5), Vector3(2.6, 0.5, 1.0), Color("1e88e5"))
			_box(Vector3(0, 0.7, 2.0), Vector3(2.6, 0.6, 0.25), Color("1565c0"))
			_box(Vector3(0, 0.3, -2.6), Vector3(2.0, 0.6, 0.6), Color("4e342e"))
			_box(Vector3(0, 1.35, -2.85), Vector3(2.0, 1.15, 0.08), Color("111111"))
			_box(Vector3(0, 0.2, 0.3), Vector3(1.0, 0.4, 0.6), Color("6d4c41"))
			_box(Vector3(0.2, 0.43, 0.3), Vector3(0.25, 0.06, 0.25), Color("ffcc80"))
			_end_room()
			_screen(Vector3(0, 1.35, -2.8), Vector2(1.85, 1.0), 1.4, 6.0)
			_light(Vector3(2.5, 2.4, 2.5), Color("ffcc80"), 0.4, 6.0)
			var a := _actor(you, Vector3(-0.45, SIT + 0.5, 1.4), 0.0, "sit_bench")
			var b := _actor(them, Vector3(0.45, SIT + 0.5, 1.4), 0.0, "sit_bench")
			_shots = [[0.0, Vector3(0, 1.35, -1.8), Vector3(0, 1.3, -1.3), Vector3(0, 1.0, 1.4)],
				[0.4, Vector3(-0.4, 2.1, 4.0), Vector3(0.3, 2.0, 3.7), Vector3(0, 1.2, -2.7)],
				[0.75, Vector3(2.6, 1.4, 0.4), Vector3(2.2, 1.35, 0.6), Vector3(0, 1.0, 1.4)]]
			_beats = [[0.3, func(): b.play("laugh", 1.5)], [0.55, func(): a.play("laugh", 1.2)],
				[0.75, func():
					b.rotation.y = 0.5
					b.position.x = 0.3
					b.hold("hug")]]
		"cinema":
			for row in 3:
				for sx in range(-4, 5):
					var sz := 1.0 + row * 1.1
					_box(Vector3(sx * 0.75, 0.22 + row * 0.25, sz), Vector3(0.65, 0.45, 0.6), Color("b71c1c"))
					_box(Vector3(sx * 0.75, 0.6 + row * 0.25, sz + 0.3), Vector3(0.65, 0.6, 0.12), Color("8e0000"))
			_box(Vector3(0, 1.7, -5.8), Vector3(8.0, 3.0, 0.05), Color("333333"))
			_end_room()
			_screen(Vector3(0, 1.75, -5.7), Vector2(7.6, 2.8), 2.2, 14.0)
			var a := _actor(you, Vector3(0.0, SIT + 0.7, 2.1), 0.0, "sit_bench", "eat")
			var b := _actor(them, Vector3(0.75, SIT + 0.7, 2.1), 0.0, "sit_bench")
			for i in 3:
				var ex := Humanoid.new()
				add_child(ex)
				ex.build(main.npcs._look("civ", -1, Vector3.ZERO) if main != null else {})
				ex.position = Vector3([-2.25, 2.25, 3.0][i], SIT + 0.45 + [0, 1, 0][i] * 0.25, [1.0, 2.1, 1.0][i])
				ex.mode = "sit_bench"
				_actors.append(ex)
			_shots = [[0.0, Vector3(0.4, 1.5, -1.4), Vector3(0.4, 1.45, -0.9), Vector3(0.4, 1.15, 2.1)],
				[0.45, Vector3(1.4, 2.6, 5.4), Vector3(0.8, 2.5, 5.0), Vector3(0, 1.6, -5.6)],
				[0.75, Vector3(-1.8, 1.5, 1.2), Vector3(-1.4, 1.45, 1.4), Vector3(0.4, 1.15, 2.1)]]
			_beats = [[0.35, func(): b.play("laugh", 1.4)], [0.7, func():
				b.rotation.y = 0.45
				b.hold("hold_hand")
				a.hold("hold_hand")]]
		"parents", "dinner_date":
			var fancy := kind == "dinner_date"
			_box(Vector3(0, 0.75, 0), Vector3(1.6, 0.06, 1.1), Color("fafafa") if fancy else Color("6d4c41"))
			_box(Vector3(0, 0.37, 0), Vector3(0.2, 0.74, 0.2), Color("3e2723"))
			for c in [[Vector3(-1.1, 0, 0), PI * 0.5], [Vector3(1.1, 0, 0), -PI * 0.5], [Vector3(0, 0, -0.85), 0.0], [Vector3(0, 0, 0.85), PI]]:
				_box(c[0] + Vector3(0, 0.45, 0), Vector3(0.45, 0.06, 0.45), Color("4e342e"))
			for pl in [Vector3(-0.5, 0.8, 0), Vector3(0.5, 0.8, 0), Vector3(0, 0.8, -0.35), Vector3(0, 0.8, 0.35)]:
				_box(pl, Vector3(0.26, 0.03, 0.26), Color("eeeeee"))
			if fancy:
				_box(Vector3(0, 0.88, 0), Vector3(0.05, 0.2, 0.05), Color("fff9c4"))
			else:
				_box(Vector3(0, 0.85, 0), Vector3(0.4, 0.12, 0.3), Color("ffb74d"))
			_end_room()
			_light(Vector3(0, 2.5, 0), Color("ffe0b2") if not fancy else Color("ffab91"), 1.4 if not fancy else 0.9, 7.0)
			if fancy:
				_light(Vector3(0, 1.1, 0), Color("ffcc80"), 0.8, 3.0)
			var a := _actor(you, Vector3(-1.1, SIT + 0.48, 0), -PI * 0.5, "sit_bench", "eat")
			var b := _actor(them, Vector3(1.1, SIT + 0.48, 0) if fancy else Vector3(0, SIT + 0.48, 0.85), PI * 0.5 if fancy else PI, "sit_bench")
			if not fancy:
				var m := _actor(2, Vector3(1.1, SIT + 0.48, 0), PI * 0.5, "sit_bench", "eat")
				var d := _actor(3, Vector3(0, SIT + 0.48, -0.85), 0.0, "sit_bench")
				_beats = [[0.3, func(): d.play("laugh", 1.6)], [0.55, func(): m.play("clap", 1.2)], [0.8, func():
					a.clear()
					a.play("laugh", 1.4)]]
			else:
				_beats = [[0.4, func(): b.play("laugh", 1.4)], [0.7, func():
					a.clear()
					b.clear()
					a.hold("hold_hand")
					b.hold("hold_hand")]]
			_shots = [[0.0, Vector3(-3.0, 2.1, 2.8), Vector3(-2.4, 2.0, 2.4), Vector3(0, 0.95, 0)],
				[0.35, Vector3(3.0, 1.6, -1.2), Vector3(2.7, 1.55, -0.9), Vector3(-1.1, 1.05, 0)],
				[0.7, Vector3(-0.3, 1.7, -2.8), Vector3(0.3, 1.65, -2.4), Vector3(0, 1.0, 0.5)]]
		"night":
			_box(Vector3(0, 0.3, 1.5), Vector3(2.0, 0.6, 2.3), Color("5d4037"))
			_box(Vector3(0, 0.62, 1.4), Vector3(1.94, 0.08, 2.0), Color("f48fb1"))
			_box(Vector3(0, 0.68, 2.45), Vector3(1.6, 0.12, 0.4), Color("ffffff"))
			_box(Vector3(0, 0.9, 2.75), Vector3(2.1, 1.2, 0.1), Color("4e342e"))
			_box(Vector3(1.4, 0.3, 2.5), Vector3(0.5, 0.6, 0.5), Color("6d4c41"))
			_box(Vector3(-2.5, 1.7, 5.85), Vector3(1.4, 1.2, 0.04), Color("1a237e"))
			_end_room()
			var lamp := _light(Vector3(1.4, 0.9, 2.4), Color("ffcc80"), 1.3, 5.0)
			var room := _light(Vector3(0, 2.6, 0), Color("fff3e0"), 0.8, 8.0)
			var a := _actor(you, Vector3(-0.42, 0.78, 0.55), 0.0)
			var b := _actor(them, Vector3(0.42, 0.78, 0.55), 0.0)
			for h in [a, b]:
				h.rotation = Vector3(PI * 0.5, 0, 0)
			# A blanket over both.
			var bl := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(1.9, 0.12, 1.3)
			bl.mesh = bm
			var blm := StandardMaterial3D.new()
			blm.albedo_color = Color("ec407a")
			bl.material_override = blm
			bl.position = Vector3(0, 0.95, 1.0)
			add_child(bl)
			_shots = [[0.0, Vector3(0, 2.7, -1.2), Vector3(0, 2.5, -0.7), Vector3(0, 0.8, 1.7)],
				[0.5, Vector3(-2.0, 1.7, 0.6), Vector3(-1.7, 1.6, 0.9), Vector3(0, 0.9, 2.0)]]
			_beats = [[0.45, func():
					room.light_energy = 0.1
					b.rotation = Vector3(PI * 0.5, 0, -0.3)], [0.75, func():
					lamp.light_energy = 0.15]]
		"dress":
			_box(Vector3(0, 1.1, -2.6), Vector3(1.2, 2.2, 0.06), Color("b3e5fc"))
			_box(Vector3(0, 1.1, -2.66), Vector3(1.4, 2.4, 0.04), Color("6d4c41"))
			_box(Vector3(-2.4, 1.1, -2.3), Vector3(1.6, 2.2, 0.8), Color("6d4c41"))
			_end_room()
			_light(Vector3(0, 2.7, -0.5), Color("ffffff"), 1.6, 9.0)
			var a := _actor(you, Vector3(0, 0, -1.4), PI)
			var b := _actor(them, Vector3(1.3, 0, -0.4), face(Vector3(-1.3, 0, -1.0)), "idle", "clap")
			_shots = [[0.0, Vector3(0, 1.7, 1.9), Vector3(0, 1.6, 1.3), Vector3(0, 1.25, -1.4)],
				[0.5, Vector3(-2.2, 1.7, 0.6), Vector3(-1.8, 1.6, 0.4), Vector3(0.3, 1.25, -1.0)]]
			_beats = [[0.2, func(): a.rotation.y = PI * 0.5], [0.35, func(): a.rotation.y = 0.0],
				[0.5, func(): a.rotation.y = -PI * 0.5], [0.65, func():
					a.rotation.y = PI
					a.play("wave", 1.0)]]
		_:
			_end_room()
			_light(Vector3(0, 2.6, 0), Color.WHITE, 1.2, 9.0)
			_actor(you, Vector3(-0.5, 0, 0), PI)
			_actor(them, Vector3(0.5, 0, 0), PI)
			_shots = [[0.0, Vector3(0, 1.7, -3.2), Vector3(0, 1.6, -2.6), Vector3(0, 1.3, 0)]]
