# Short in-game "videos" for moments with people: cooking together, a TV
# night, the cinema, dinner with your partner's parents, a dinner date, a
# sleepover (goodnight, fade to black, morning), and dressing up. The real
# characters act them out in their own outfits, with a moving camera, black
# bars, captions and voices. Tap to skip. The world is paused meanwhile.
extends Node3D
const Words = preload("res://scripts/words.gd")

const MB = preload("res://scripts/mesh_builder.gd")
const SD = preload("res://scripts/scenes_data.gd")
const Humanoid = preload("res://scripts/humanoid.gd")
const SET := Vector3(-7000, 2, 7000)
const SIT := -0.88            # sitting pose: hips sit this far above the seat top

var main
var playing := false
var kind := ""
var last_kind := ""          # the last scene asked for (also when skipped)
var _t := 0.0
var _len := 8.0
var _hold := 0.0      # seconds the scene has waited for a line to finish being said
const VoiceScript = preload("res://scripts/voice.gd")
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
var skip_all := false          # tests: scenes finish at once


func play(k: String, cast: Array, lines: Array, done: Callable = Callable()) -> void:
	last_kind = k
	if skip_all:
		if done.is_valid():
			done.call()
		return
	if playing:
		_finish()
	was_skipped = false
	kind = k
	_cast = cast
	# Bedtime scenes: everyone in their sleepwear.
	if k in ["night", "love"] and main != null and main.people != null:
		_cast = []
		for c in cast:
			var c2: Dictionary = c.duplicate()
			c2["look"] = main.people.sleep_look(c.look, String(c.get("id", "")))
			_cast.append(c2)
	_lines = lines
	_done = done
	_t = 0.0
	_line = -1
	_beat_i = 0
	_beats.clear()
	_shots.clear()
	# Long enough for every line to be heard: each line gets an equal slice of
	# the scene, so the slice must fit the longest-to-say line (capped, and a
	# line still being spoken holds the scene a moment: see _process).
	var slice := 2.8
	_vo_lines.clear()
	for ln in lines:
		var w: int = ln[0]
		var vid := ""
		var key := ""
		if w >= 0 and w < _cast.size():
			vid = VoiceScript.voice_id(_cast[w])
			key = _voice_key(ln)
		_vo_lines.append([vid, key])
		var clip := VoiceScript.clip_length(vid, key)
		if clip > 0.0:
			slice = maxf(slice, minf(clip + 0.45, 11.0))      # an acted line is never cut
		else:
			slice = maxf(slice, minf(VoiceScript.estimate(String(ln[1])) + 0.3, 5.5))
	_len = maxf(8.0, lines.size() * slice + 1.5)
	_hold = 0.0
	playing = true
	global_position = SET
	_props.clear()
	_spec = SD.SCENES.get(k, {})
	var time := "indoor"
	if not _spec.is_empty() and not _spec.has("bespoke"):
		time = _spec.get("time", "day")
		_generic()
	else:
		if _spec.has("bespoke"):
			kind = _spec.bespoke
		_build_room()
		_stage()
	_ui()
	_prev_cam = get_viewport().get_camera_3d()
	_cam = Camera3D.new()
	_cam.fov = 55.0
	_cam.environment = _environment(time)
	add_child(_cam)
	_cam.current = true
	_sun_was = main.sky.sun.visible if main != null else true
	if main != null:
		main.sky.sun.visible = false
	_sun = DirectionalLight3D.new()
	_sun_setup(time)
	add_child(_sun)
	if _spec.get("music", false) and main != null and main.audio != null:
		main.audio.scene_music(true)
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
	skip.text = "tap to skip" if OS.has_feature("mobile") else "click to skip"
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
		was_skipped = true
		_finish()


var was_skipped := false
var _vo_lines: Array = []      # per line: [recorded voice id, line key] (see voice.gd)


# The key of a line's recording: the line as written in the scene (kept as the
# third item by people.gd) with the player's gender words filled in.
func _voice_key(ln: Array) -> String:
	var t: String = String(ln[2]) if ln.size() > 2 else String(ln[1])
	var fem := false
	if main != null and main.avatar != null:
		fem = main.avatar.is_female()
	return Words.fill(t, "{name}", fem)


func _process(delta: float) -> void:
	if not playing:
		return
	_t += delta
	# Don't move on to the next line (or end) while this one is still being
	# said: the voice was cut off mid-sentence. Waits at most 6 s per line.
	if not _lines.is_empty() and _line >= 0 and main != null and main.voice != null and main.voice.speaking() and _hold < 6.0:
		var nxt := mini(int(clampf(_t / _len, 0.0, 1.0) * _lines.size() * 1.05), _lines.size() - 1)
		if nxt != _line or _t >= _len:
			_t -= delta
			_hold += delta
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
			_hold = 0.0
			var ln: Array = _lines[li]
			var who: int = ln[0]
			var txt: String = ln[1]
			# Words that fit your character ({him}, {Bro}, {sibling}...).
			if main != null and main.profile != null and main.avatar != null:
				txt = Words.fill(txt, main.profile.player_name, main.avatar.is_female())
			if who >= 0 and who < _cast.size():
				var nm: String = _cast[who].name if _cast[who].name != "" else ("Kid" if _cast[who].get("kid", false) else "")
				_caption.text = ("%s: %s" % [nm, txt]) if nm != "" else txt
				if main != null and main.voice != null:
					# The acted recording if there is one, else the phone's voice.
					# (cast 0 is you: your own lines are spoken too, in your voice)
					var vo: Array = _vo_lines[li] if li < _vo_lines.size() else ["", ""]
					if main.voice.play_line(vo[0], vo[1]) <= 0.0:
						main.voice.say(txt, "player" if who == 0 else String(_cast[who].get("id", "")), _cast[who].female)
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
	# Actors walking to a spot.
	for a in _moving.keys():
		if not is_instance_valid(a):
			_moving.erase(a)
			continue
		var tgt: Vector3 = _moving[a]
		var d: Vector3 = tgt - a.position
		d.y = 0.0
		if d.length() < 0.05:
			a.mode = "idle"
			_moving.erase(a)
		else:
			a.mode = "walk"
			a.rotation.y = lerp_angle(a.rotation.y, atan2(-d.x, -d.z), 1.0 - exp(-10.0 * delta))
			a.position += d.normalized() * minf(d.length(), 1.3 * delta)
	if _rain != null:
		_rain.global_position = _cam.global_position + Vector3(0, 6, 0)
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
	if main != null:
		main.sky.sun.visible = _sun_was
		if main.audio != null:
			main.audio.scene_music(false)
	_props.clear()
	_moving.clear()
	_doors.clear()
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


# A soft cloth sheet over the bed (the birth scene): from her waist up over her
# raised knees, then hanging down at the foot end and over both sides of the
# mattress, with gentle folds and smooth shading (both sides drawn).
func _soft_sheet(mb, col: Color) -> void:
	# The sheet's centre line from the waist to the floor end, as (z, y).
	var path := [Vector2(0.78, 0.71), Vector2(0.45, 0.86), Vector2(0.05, 1.05), Vector2(-0.3, 0.98), Vector2(-0.47, 0.88), Vector2(-0.52, 0.62), Vector2(-0.53, 0.4)]
	var nu := 28
	var nv := 30
	var P: Array = []
	for i in nu + 1:
		var u := lerpf(-1.0, 1.0, float(i) / nu)
		var row: Array = []
		for j in nv + 1:
			var t := float(j) / nv * (path.size() - 1)
			var k := mini(int(t), path.size() - 2)
			var f := t - k
			var a: Vector2 = path[maxi(k - 1, 0)]
			var b: Vector2 = path[k]
			var c: Vector2 = path[k + 1]
			var d: Vector2 = path[mini(k + 2, path.size() - 1)]
			var q: Vector2 = 0.5 * ((2.0 * b) + (-a + c) * f + (2.0 * a - 5.0 * b + 4.0 * c - d) * f * f + (-a + 3.0 * b - 3.0 * c + d) * f * f * f)
			var x := u * 0.56
			var lift := maxf(q.y - 0.63, 0.0)
			var y := 0.63 + lift * pow(maxf(1.0 - u * u, 0.0), 0.55)
			if q.y < 0.63:
				y = q.y         # the part hanging at the foot end
			# over the sides of the mattress it falls straight down
			var au := absf(u)
			if au > 0.86:
				var s := (au - 0.86) / 0.14
				x = signf(u) * (0.56 + 0.04 * s)
				y = minf(y, 0.63) - 0.22 * s
			# soft folds, more where the cloth hangs
			var fold := 0.010 + 0.012 * clampf((0.9 - y) * 3.0, 0.0, 1.0)
			x += fold * 0.6 * sin(float(j) * 0.9 + u * 3.0)
			y += fold * sin(u * 17.0 + float(j) * 0.35)
			row.append(Vector3(x, y, q.x))
		P.append(row)
	var N: Array = []
	for i in nu + 1:
		var nrow: Array = []
		for j in nv + 1:
			var du: Vector3 = P[mini(i + 1, nu)][j] - P[maxi(i - 1, 0)][j]
			var dv: Vector3 = P[i][mini(j + 1, nv)] - P[i][maxi(j - 1, 0)]
			nrow.append(du.cross(dv).normalized())
		N.append(nrow)
	var lin := col.srgb_to_linear()
	var lin_in := col.darkened(0.15).srgb_to_linear()
	for i in nu:
		for j in nv:
			for tri in [[[i, j], [i + 1, j], [i + 1, j + 1]], [[i, j], [i + 1, j + 1], [i, j + 1]]]:
				# outside, then inside (normals flipped, a few mm under)
				for side in 2:
					var sg := 1.0 if side == 0 else -1.0
					var pts: Array = []
					var ns: Array = []
					for ij in tri:
						var n: Vector3 = N[ij[0]][ij[1]] * sg
						ns.append(n)
						pts.append(P[ij[0]][ij[1]] + (Vector3.ZERO if side == 0 else n * 0.004))
					var avg: Vector3 = ns[0] + ns[1] + ns[2]
					# Godot front faces: clockwise seen from the side the normal points to
					if (pts[1] - pts[0]).cross(pts[2] - pts[0]).dot(avg) > 0.0:
						var tp = pts[1]
						pts[1] = pts[2]
						pts[2] = tp
						var tn = ns[1]
						ns[1] = ns[2]
						ns[2] = tn
					for q in 3:
						mb.verts.append(pts[q])
						mb.norms.append(ns[q])
						mb.cols.append(lin if side == 0 else lin_in)


# Four legs under a raised slab (a table or a bench) so nothing floats.
func _legs(c: Vector3, s: Vector3, col: Color) -> void:
	var h: float = c.y - s.y * 0.5
	if h <= 0.02:
		return
	var w := minf(0.06, minf(s.x, s.z) * 0.2)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_box(Vector3(c.x + sx * (s.x * 0.5 - w), h * 0.5, c.z + sz * (s.z * 0.5 - w)), Vector3(w, h, w), col)


# A chair facing -z: seat, four legs and a back rest behind (at +z).
func _chair(c: Vector3, col: Color) -> void:
	var sz := Vector3(0.45, 0.05, 0.45)
	c.y = 0.45 - sz.y * 0.5       # seat top at 0.45 m
	_box(c, sz, col)
	_legs(c, sz, col.darkened(0.12))
	_box(Vector3(c.x, c.y + 0.25, c.z + 0.2), Vector3(0.45, 0.45, 0.04), col)


# A stool or chair seat with a solid base under it.
func _stool(c: Vector3, s: Vector3, col: Color) -> void:
	c.y = 0.45 - s.y * 0.5        # seat top at 0.45 m, where sitting people sit
	_box(c, s, col)
	var h: float = c.y - s.y * 0.5
	_box(Vector3(c.x, h * 0.5, c.z), Vector3(s.x * 0.35, h, s.z * 0.35), col.darkened(0.25))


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
	hm.set_meta("cast_i", i)
	if i < _cast.size() and _cast[i].get("kid", false):
		hm.scale = Vector3.ONE * 0.68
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
			_legs(Vector3(1.6, 0.75, 1.8), Vector3(1.4, 0.06, 0.9), Color("5d4037"))
			for z in [1.15, 2.45]:
				_stool(Vector3(1.6, 0.45, z), Vector3(0.45, 0.06, 0.45), Color("4e342e"))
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
				_stool(c[0] + Vector3(0, 0.45, 0), Vector3(0.45, 0.06, 0.45), Color("4e342e"))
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
			var b := _actor(them, Vector3(1.1, SIT + 0.48, 0) if fancy else Vector3(0, SIT + 0.48, 0.85), PI * 0.5 if fancy else 0.0, "sit_bench")
			if not fancy:
				var m := _actor(2, Vector3(1.1, SIT + 0.48, 0), PI * 0.5, "sit_bench", "eat")
				var d := _actor(3, Vector3(0, SIT + 0.48, -0.85), PI, "sit_bench")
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
					# Turn towards each other, close, and settle in.
					a.basis = Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.UP, deg_to_rad(-40.0))
					b.basis = Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.UP, deg_to_rad(40.0))
					a.position.x += 0.22
					b.position.x -= 0.22], [0.75, func():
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


# ---------------------------------------------------------------- generic scenes (scenes_data.gd)

var _spec: Dictionary = {}
var _props: Array = []
var _moving := {}
var _doors: Array = []       # hinged doors in the set (beat "door": Vector2(index, degrees))
var _sun: DirectionalLight3D
var _sun_was := true
var _rain: CPUParticles3D
var _main_light: OmniLight3D
var _flash_light: OmniLight3D


func _environment(time: String) -> Environment:
	var e := Environment.new()
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	if time == "indoor":
		e.background_mode = Environment.BG_COLOR
		e.background_color = Color("101014")
		e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		e.ambient_light_color = Color("fff1e0")
		e.ambient_light_energy = 0.45
		return e
	var sky := Sky.new()
	var m := ProceduralSkyMaterial.new()
	var preset: Array = {
		"day": [Color("3a78d6"), Color("b5d3ef"), Color("8fa77a"), 0.6],
		"sunset": [Color("2c2f6b"), Color("ff9a5c"), Color("3a2a2a"), 0.45],
		"night": [Color("04060f"), Color("13203a"), Color("05070a"), 0.22],
		"storm": [Color("1c2129"), Color("3b4350"), Color("111418"), 0.25],
		"overcast": [Color("6b7480"), Color("a3abb5"), Color("4a4f55"), 0.6],
	}.get(time, [Color("3a78d6"), Color("b5d3ef"), Color("8fa77a"), 0.6])
	m.sky_top_color = preset[0]
	m.sky_horizon_color = preset[1]
	m.ground_horizon_color = preset[1]
	m.ground_bottom_color = preset[2]
	sky.sky_material = m
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = preset[3] * 1.6
	return e


func _sun_setup(time: String) -> void:
	match time:
		"day":
			_sun.light_energy = 1.1
			_sun.rotation = Vector3(deg_to_rad(-55), deg_to_rad(30), 0)
		"sunset":
			_sun.light_energy = 0.9
			_sun.light_color = Color("ffb37a")
			_sun.rotation = Vector3(deg_to_rad(-12), deg_to_rad(160), 0)
		"night":
			_sun.light_energy = 0.15
			_sun.light_color = Color("9fb4ff")
			_sun.rotation = Vector3(deg_to_rad(-50), deg_to_rad(-40), 0)
		"overcast":
			_sun.light_energy = 0.85
			_sun.light_color = Color("d8dee6")
			_sun.rotation = Vector3(deg_to_rad(-45), deg_to_rad(200), 0)
		"storm":
			_sun.light_energy = 0.25
			_sun.light_color = Color("aab4c8")
			_sun.rotation = Vector3(deg_to_rad(-60), 0, 0)
		_:
			_sun.light_energy = 0.0
			_sun.visible = false


const HATS_OFF_SETS := ["airport", "bedroom", "cabin", "cell", "cinema", "flat", "games", "gym", "hospital", "newsroom", "office", "plane", "restroom", "sofa", "spa", "washroom", "yoga"]


# cast tokens are resolved by people.scene(); here cast[i] is ready to use.
func _generic() -> void:
	var sp := _spec
	_mb = MB.new()
	_build_set(String(sp.set), String(sp.time))
	for pr in sp.get("props", []):
		_prop(pr[0], pr[1])
	var mi := MeshInstance3D.new()
	mi.mesh = _mb.build(MB.vc_material())
	add_child(mi)
	# Washroom (shower, bath): clothes off, a white towel round the hips;
	# women also a towel band round the chest. Barefoot, no accessories.
	for i in sp.get("swim", []):
		if i < _cast.size():
			var lk: Dictionary = _cast[i].look.duplicate()
			lk.erase("garments")
			var skw: Color = lk.get("skin", Color("d9a77e"))
			lk["top"] = 9
			lk["shirt"] = Color("f5f5f5") if _cast[i].female else skw
			lk["pattern"] = 0
			lk["bottom"] = 5
			lk["pants"] = Color("f5f5f5")
			lk["shoe"] = 2
			lk["shoes"] = skw
			lk["hat"] = 0
			lk["glasses"] = 0
			lk["acc"] = {}
			lk["towel_wrap"] = true
			_cast[i] = {"look": lk, "female": _cast[i].female, "name": _cast[i].name, "id": _cast[i].get("id", "")}
	# Spa massage: lying face down, back bare, a towel round the hips
	# (the front is against the table; nothing else shows).
	for i in sp.get("massage", []):
		if i < _cast.size():
			var lm: Dictionary = _cast[i].look.duplicate()
			lm.erase("garments")
			var sk: Color = lm.get("skin", Color("d9a77e"))
			lm["top"] = 9
			lm["shirt"] = sk
			lm["pattern"] = 0
			lm["bottom"] = 5
			lm["pants"] = sk
			lm["shoe"] = 2
			lm["shoes"] = sk
			lm["hat"] = 0
			lm["glasses"] = 0
			lm["acc"] = {}
			lm["towel_wrap"] = true
			_cast[i] = {"look": lm, "female": _cast[i].female, "name": _cast[i].name, "id": _cast[i].get("id", "")}
	# Patients: men shirtless, women in a hospital gown; "bandaged" adds the
	# dressing after an operation. Needleworks pieces come off.
	for key in ["patient", "bandaged"]:
		for i in sp.get(key, []):
			if i < _cast.size():
				var lp: Dictionary = _cast[i].look.duplicate()
				lp.erase("garments")
				if _cast[i].female:
					# Women: a surgical drape band across the chest (no gown), so
					# the shoulders and the wound above it are bare.
					lp["top"] = 9
					lp["shirt"] = Color("b3e5fc")
					lp["pattern"] = 0
				else:
					lp["top"] = 9
				lp["hat"] = 0
				lp["glasses"] = 0
				if key == "patient":
					lp["wound"] = true
				if key == "bandaged":
					lp["bandage"] = true
				_cast[i] = {"look": lp, "female": _cast[i].female, "name": _cast[i].name, "id": _cast[i].get("id", "")}
	# Indoors (homes, hospital, office, plane...) people take their hats off.
	if String(sp.set) in HATS_OFF_SETS:
		for i in _cast.size():
			if int(_cast[i].look.get("hat", 0)) != 0:
				var lh: Dictionary = _cast[i].look.duplicate()
				lh["hat"] = 0
				_cast[i] = {"look": lh, "female": _cast[i].female, "name": _cast[i].name, "id": _cast[i].get("id", "")}
	# Per-scene clothing changes, e.g. top lifted for a scan.
	var lo: Dictionary = sp.get("look_over", {})
	for ci in lo:
		var ii: int = int(ci)
		if ii < _cast.size():
			var lk2: Dictionary = _cast[ii].look.duplicate()
			lk2.merge(lo[ci], true)
			_cast[ii] = {"look": lk2, "female": _cast[ii].female, "name": _cast[ii].name, "id": _cast[ii].get("id", "")}
	for a in sp.get("actors", []):
		var idx: int = a[0]
		var pos: Vector3 = a[1]
		var mode: String = a[3]
		var hm := _actor(idx, pos, deg_to_rad(float(a[2])), "idle", a[4])
		_set_mode(hm, mode, pos)
	for sh in sp.get("shots", []):
		_shots.append(sh)
	if _shots.is_empty():
		_shots = [[0.0, Vector3(0, 1.6, 3.0), Vector3(0, 1.5, 2.4), Vector3(0, 1.2, 0)]]
	for b in sp.get("beats", []):
		var who: int = b[1]
		var act: String = b[2]
		var arg = b[3]
		_beats.append([float(b[0]), func(): _beat(who, act, arg)])
	_beats.sort_custom(func(x, y): return x[0] < y[0])
	if sp.get("confetti", false):
		pass


func _set_mode(hm: Node3D, mode: String, pos: Vector3) -> void:
	match mode:
		"sit":
			hm.mode = "sit_bench"
			hm.position = pos + Vector3(0, 0.48 + SIT, 0)
		"sit_low":
			hm.mode = "sit_ground"
		"bath":
			hm.mode = "sit_ground"
			hm.position = pos + Vector3(0, 0.12, 0)
		"lie":
			hm.mode = "idle"
			hm.rotation = Vector3(PI * 0.5, 0, 0)
		"lie_down":
			# Face down (massage table), head towards -Z.
			hm.mode = "idle"
			hm.rotation = Vector3(-PI * 0.5, 0, 0)
		"walk":
			hm.mode = "walk"
		_:
			hm.mode = mode


func _beat(who: int, act: String, arg) -> void:
	var hm: Node3D = null
	if who >= 0:
		for a in _actors:
			if a.get_meta("cast_i", -1) == who:
				hm = a
				break
		if hm == null:
			return
	match act:
		"play":
			hm.play(arg, 1.6)
		"hold":
			hm.hold(arg)
		"clear":
			hm.clear()
		"move":
			hm.position += arg
		"move_to":
			_moving[hm] = arg
		"bounce":
			# Trampoline: up and down arg times.
			var y0: float = hm.position.y
			var twb := create_tween().set_loops(int(arg))
			twb.tween_property(hm, "position:y", y0 + 0.9, 0.32).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			twb.tween_property(hm, "position:y", y0, 0.32).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		"hide":
			hm.visible = false
			_moving.erase(hm)
		"show":
			hm.visible = true
		"place":
			_moving.erase(hm)
			hm.position = arg
			hm.mode = "idle"
		"sound":
			if main != null and main.audio != null:
				main.audio.ui(String(arg), -2.0)
		"door":
			# arg Vector2(door index, degrees): swing it open / shut.
			var di := int(arg.x)
			if di < _doors.size() and is_instance_valid(_doors[di]):
				var twd := create_tween()
				twd.tween_property(_doors[di], "rotation:y", deg_to_rad(arg.y), 0.45).set_trans(Tween.TRANS_SINE)
		"turn":
			hm.rotation.y = deg_to_rad(float(arg))
		"turn_lie":
			hm.rotation.z = deg_to_rad(float(arg))
		"roll":
			# Lying on the back, roll onto one side by arg degrees about the
			# body's own head-to-toe line (negative = face +X, positive = face -X).
			hm.basis = Basis(Vector3.UP, hm.rotation.y) * Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.UP, deg_to_rad(float(arg)))
		"mode":
			if String(arg) == "lie":
				# Falls down where they stand (on the ground, on their back).
				_moving.erase(hm)
				hm.mode = "idle"
				hm.clear()
				hm.rotation = Vector3(PI * 0.5, hm.rotation.y, 0)
				hm.position.y += 0.15
				return
			hm.mode = arg
			if arg == "idle":
				hm.position.y = 0.0 if hm.position.y < 0.3 else hm.position.y
		"prop_to":
			if not _props.is_empty():
				var tw := create_tween()
				tw.tween_property(_props[0], "position", arg, 0.6)
		"prop_drive":
			# Drive the first prop (a boat) to arg, facing where it goes.
			if not _props.is_empty():
				var pr: Node3D = _props[0]
				var d: Vector3 = arg - pr.position
				pr.rotation.y = atan2(-d.x, -d.z)
				var twd := create_tween()
				twd.tween_property(pr, "position", arg, 5.0).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		"prop_hide":
			if not _props.is_empty():
				_props[0].visible = false
		"prop_hop":
			if not _props.is_empty():
				var tw2 := create_tween().set_loops(4)
				var p0: Vector3 = _props[0].position
				tw2.tween_property(_props[0], "position", p0 + Vector3(0, 0.25, 0), 0.15)
				tw2.tween_property(_props[0], "position", p0, 0.15)
		"dim":
			if _main_light != null:
				_main_light.light_energy = float(arg)
			for l in _lights:
				if l != _main_light and not l.get_meta("tv", false):
					l.light_energy *= 0.4
		"flash":
			if _flash_light == null:
				_flash_light = _light(Vector3(0, 12, 0), Color("dfe8ff"), 0.0, 60.0)
			var tw3 := create_tween()
			tw3.tween_property(_flash_light, "light_energy", 6.0, 0.05)
			tw3.tween_property(_flash_light, "light_energy", 0.0, 0.35)
		"confetti", "erupt":
			var pt := CPUParticles3D.new()
			pt.amount = 120 if act == "confetti" else 60
			pt.lifetime = 2.5 if act == "confetti" else 1.6
			pt.one_shot = true
			pt.explosiveness = 0.9
			pt.direction = Vector3(0, 1, 0)
			pt.spread = 60.0 if act == "confetti" else 25.0
			pt.initial_velocity_min = 3.0
			pt.initial_velocity_max = 6.0
			pt.gravity = Vector3(0, -3.0 if act == "confetti" else -8.0, 0)
			var q := BoxMesh.new()
			q.size = Vector3(0.06, 0.06, 0.01) if act == "confetti" else Vector3(0.08, 0.08, 0.08)
			var m := StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.vertex_color_use_as_albedo = true
			q.material = m
			pt.mesh = q
			if act == "confetti":
				var g := Gradient.new()
				g.colors = PackedColorArray([Color("ff4081"), Color("ffeb3b"), Color("40c4ff"), Color("69f0ae")])
				g.offsets = PackedFloat32Array([0.0, 0.33, 0.66, 1.0])
				pt.color_initial_ramp = g
				pt.position = Vector3(0, 2.6, -1.2)
			else:
				pt.color = Color("fff3e0")
				pt.position = (_props[0].position if not _props.is_empty() else Vector3.ZERO) + Vector3(0, 0.25, 0)
			add_child(pt)
			pt.emitting = true
		"candles_out":
			for l in _lights:
				if l.get_meta("candle", false):
					l.light_energy = 0.0


# A thing in the scene (first prop can be moved / hidden by beats).
func _prop(name: String, pos: Vector3) -> void:
	var mb := MB.new()
	match name:
		"gift_box":
			mb.add_box(Vector3.ZERO, Vector3(0.3, 0.22, 0.3), Color("e91e63"))
			mb.add_box(Vector3(0, 0.0, 0), Vector3(0.31, 0.23, 0.06), Color("ffd54f"))
			mb.add_box(Vector3(0, 0.0, 0), Vector3(0.06, 0.23, 0.31), Color("ffd54f"))
			mb.add_box(Vector3(0, 0.14, 0), Vector3(0.14, 0.06, 0.14), Color("ffd54f"))
		"ring_box":
			mb.add_box(Vector3.ZERO, Vector3(0.12, 0.08, 0.1), Color("880e4f"))
			mb.add_box(Vector3(0, 0.07, -0.03), Vector3(0.06, 0.06, 0.02), Color("ffd700"))
		"car":
			mb.add_box(Vector3(0, 0.55, 0), Vector3(1.9, 0.6, 4.2), Color("d32f2f"))
			mb.add_box(Vector3(0, 1.05, -0.2), Vector3(1.6, 0.5, 2.0), Color("b71c1c"))
			mb.add_box(Vector3(0, 1.08, 0.82), Vector3(1.5, 0.42, 0.05), Color("90caf9"))
			for wx in [-0.95, 0.95]:
				for wz in [-1.35, 1.35]:
					mb.add_box(Vector3(wx, 0.35, wz), Vector3(0.3, 0.7, 0.7), Color("212121"))
		"podium":
			mb.add_box(Vector3(0, 0.45, 0), Vector3(1.0, 0.9, 1.0), Color("ffd54f"))
			mb.add_box(Vector3(-1.1, 0.3, 0), Vector3(1.0, 0.6, 1.0), Color("cfd8dc"))
			mb.add_box(Vector3(1.1, 0.2, 0), Vector3(1.0, 0.4, 1.0), Color("bc8f6a"))
		"trophy":
			mb.add_box(Vector3(0, 0.0, 0), Vector3(0.18, 0.05, 0.18), Color("5d4037"))
			mb.add_box(Vector3(0, 0.15, 0), Vector3(0.06, 0.25, 0.06), Color("ffd700"))
			mb.add_box(Vector3(0, 0.36, 0), Vector3(0.24, 0.2, 0.24), Color("ffd700"))
		"cheque":
			mb.add_box(Vector3.ZERO, Vector3(1.2, 0.5, 0.03), Color("fffde7"))
			mb.add_box(Vector3(0, 0.1, 0.02), Vector3(0.9, 0.06, 0.01), Color("2e7d32"))
		"flag":
			mb.add_box(Vector3(0, 1.0, 0), Vector3(0.05, 2.0, 0.05), Color("9e9e9e"))
			mb.add_box(Vector3(0.35, 1.75, 0), Vector3(0.7, 0.45, 0.02), Color("e53935"))
		"baby":
			# A newborn, always wrapped up in a blanket.
			mb.add_box(Vector3(0, 0, 0), Vector3(0.22, 0.16, 0.42), Color("fff9c4"))
			mb.add_box(Vector3(0, 0.03, 0.2), Vector3(0.24, 0.18, 0.1), Color("fff59d"))
			mb.add_box(Vector3(0, 0.06, 0.24), Vector3(0.12, 0.11, 0.1), Color("f1c7a5"))
		"tub_bath":
			# Baby bath: a little tub full of bubbles, only the head and a hand peek out.
			mb.add_box(Vector3(0, 0.45, 0), Vector3(0.7, 0.25, 0.45), Color("81d4fa"))
			mb.add_box(Vector3(0, 0.16, 0), Vector3(0.6, 0.32, 0.4), Color("eceff1"))
			for k in 9:
				mb.add_box(Vector3(-0.24 + (k % 3) * 0.24, 0.6 + (k % 2) * 0.03, -0.12 + int(k / 3) * 0.12), Vector3(0.2, 0.1, 0.14), Color("fafafa"))
			mb.add_box(Vector3(0.12, 0.7, 0.0), Vector3(0.12, 0.11, 0.11), Color("f1c7a5"))
			mb.add_box(Vector3(-0.12, 0.66, 0.08), Vector3(0.05, 0.05, 0.05), Color("f1c7a5"))
		"changing":
			# Changing table with the baby lying on the mat in a onesie.
			mb.add_box(Vector3(0, 0.45, 0), Vector3(1.0, 0.9, 0.6), Color("fafafa"))
			mb.add_box(Vector3(0, 0.93, 0), Vector3(0.8, 0.06, 0.5), Color("b2dfdb"))
			mb.add_box(Vector3(0, 1.02, 0.02), Vector3(0.34, 0.1, 0.16), Color("ffe082"))
			mb.add_box(Vector3(0.22, 1.02, 0.02), Vector3(0.11, 0.1, 0.11), Color("f1c7a5"))
			mb.add_box(Vector3(-0.22, 1.0, -0.04), Vector3(0.1, 0.06, 0.05), Color("ffe082"))
			mb.add_box(Vector3(-0.22, 1.0, 0.08), Vector3(0.1, 0.06, 0.05), Color("ffe082"))
			mb.add_box(Vector3(-0.38, 0.98, -0.2), Vector3(0.12, 0.06, 0.12), Color("ffffff"))
		"newborn":
			# Just born: rosy-red face, wrapped straight away in a soft towel.
			mb.add_box(Vector3(0, 0, 0), Vector3(0.22, 0.16, 0.4), Color("fafafa"))
			mb.add_box(Vector3(0, 0.03, 0.19), Vector3(0.24, 0.18, 0.1), Color("eeeeee"))
			mb.add_box(Vector3(0, 0.06, 0.23), Vector3(0.12, 0.11, 0.1), Color("e8907a"))
		"birth_set":
			# A sheet draped over her raised knees (nothing shown), a side table with
			# a basin and towels, and a little warming cot.
			_soft_sheet(mb, Color("b3e5fc"))
			mb.add_box(Vector3(1.35, 0.45, -0.35), Vector3(0.6, 0.9, 0.5), Color("eceff1"))
			mb.add_box(Vector3(1.35, 0.94, -0.25), Vector3(0.36, 0.08, 0.26), Color("90caf9"))
			mb.add_box(Vector3(1.2, 0.93, -0.5), Vector3(0.2, 0.05, 0.16), Color("ffffff"))
		"wrap":
			# A light feeding blanket over her shoulder and the baby.
			mb.add_box(Vector3(0, 0, 0), Vector3(0.5, 0.42, 0.06), Color("e1bee7"))
			mb.add_box(Vector3(0.18, 0.22, 0.08), Vector3(0.14, 0.06, 0.2), Color("e1bee7"))
		"crib":
			mb.add_box(Vector3(0, 0.45, 0), Vector3(1.2, 0.06, 0.7), Color("fafafa"))
			for cx in [-0.58, 0.58]:
				mb.add_box(Vector3(cx, 0.55, 0), Vector3(0.05, 1.1, 0.7), Color("fafafa"))
			for k in 9:
				mb.add_box(Vector3(-0.5 + k * 0.125, 0.75, -0.33), Vector3(0.03, 0.5, 0.03), Color("fafafa"))
				mb.add_box(Vector3(-0.5 + k * 0.125, 0.75, 0.33), Vector3(0.03, 0.5, 0.03), Color("fafafa"))
			mb.add_box(Vector3(0, 0.52, 0), Vector3(1.1, 0.08, 0.6), Color("b3e5fc"))
		"scan":
			mb.add_box(Vector3(0, 0.6, 0), Vector3(0.5, 1.2, 0.5), Color("eceff1"))
			mb.add_box(Vector3(0, 1.45, 0), Vector3(0.6, 0.45, 0.06), Color("263238"))
			mb.add_box(Vector3(0, 1.45, -0.035), Vector3(0.5, 0.36, 0.01), Color("4dd0e1"))
			mb.add_box(Vector3(0.02, 1.43, -0.04), Vector3(0.16, 0.12, 0.01), Color("e0f7fa"))
		"tub":
			mb.add_box(Vector3(0, 0.45, 0), Vector3(0.7, 0.25, 0.45), Color("81d4fa"))
			mb.add_box(Vector3(0, 0.6, 0), Vector3(0.62, 0.06, 0.38), Color("fafafa"))
			mb.add_box(Vector3(0, 0.16, 0), Vector3(0.6, 0.32, 0.4), Color("eceff1"))
		"golf_ball":
			mb.add_box(Vector3.ZERO, Vector3(0.07, 0.07, 0.07), Color("ffffff"))
		"ball":
			mb.add_box(Vector3.ZERO, Vector3(0.24, 0.24, 0.24), Color("fafafa"))
			mb.add_box(Vector3.ZERO, Vector3(0.25, 0.08, 0.25), Color("1e88e5"))
		"mic":
			mb.add_box(Vector3(0, 0.0, 0), Vector3(0.04, 1.3, 0.04), Color("212121"))
			mb.add_box(Vector3(0, 0.7, 0), Vector3(0.08, 0.12, 0.08), Color("9e9e9e"))
		"suitcase":
			mb.add_box(Vector3(0, 0.3, 0), Vector3(0.45, 0.6, 0.22), Color("6d4c41"))
			mb.add_box(Vector3(0, 0.66, 0), Vector3(0.18, 0.05, 0.04), Color("212121"))
		"jet":
			mb.add_box(Vector3(0, 2.2, 0), Vector3(3.2, 3.0, 26.0), Color("fafafa"))
			mb.add_box(Vector3(0, 2.0, -13.6), Vector3(2.6, 2.4, 1.6), Color("eceff1"))
			mb.add_box(Vector3(0, 1.6, 0), Vector3(28.0, 0.3, 4.0), Color("eceff1"))
			mb.add_box(Vector3(0, 5.6, 11.5), Vector3(0.3, 4.0, 3.0), Color("1565c0"))
			mb.add_box(Vector3(0, 3.2, 11.8), Vector3(9.0, 0.25, 2.0), Color("eceff1"))
			for x in [-6.0, 6.0]:
				mb.add_box(Vector3(x, 0.9, -1.0), Vector3(1.4, 1.4, 3.0), Color("90a4ae"))
			for z in range(-10, 10, 2):
				mb.add_box(Vector3(1.62, 2.8, z), Vector3(0.04, 0.35, 0.35), Color("263238"))
				mb.add_box(Vector3(-1.62, 2.8, z), Vector3(0.04, 0.35, 0.35), Color("263238"))
			mb.add_box(Vector3(0, 2.6, 0), Vector3(3.25, 0.25, 26.0), Color("1565c0"))
		"speedboat":
			# A small speedboat with the boss at the wheel (pointing along -z).
			mb.add_box(Vector3(0, 0.25, 0), Vector3(1.3, 0.5, 3.4), Color("fafafa"))
			mb.add_box(Vector3(0, 0.25, -1.9), Vector3(0.8, 0.45, 0.5), Color("fafafa"))
			mb.add_box(Vector3(0, 0.52, 0.2), Vector3(1.32, 0.06, 3.0), Color("c62828"))
			mb.add_box(Vector3(0, 0.8, -0.5), Vector3(1.1, 0.4, 0.06), Color("90caf9"), Basis(Vector3.RIGHT, 0.4))
			mb.add_box(Vector3(0, 0.85, 0.2), Vector3(0.4, 0.6, 0.3), Color("212121"))
			mb.add_box(Vector3(0, 1.3, 0.2), Vector3(0.24, 0.26, 0.24), Color("5d4037"))
			mb.add_box(Vector3(0, 0.05, 2.0), Vector3(1.6, 0.06, 1.2), Color("e3f2fd"))
		"stool":
			# A round stool to sit on (seat top at 0.47 m).
			mb.add_cyl(Vector3(0, 0.40, 0), 0.21, 0.05, Color("5d4037"), 12)
			mb.add_cyl(Vector3(0, 0.02, 0), 0.04, 0.38, Color("3e2723"), 8)
			mb.add_cyl(Vector3(0, 0.0, 0), 0.17, 0.03, Color("3e2723"), 12)
		"rock":
			# A boulder to sit on: one big rounded stone and a smaller one.
			mb.add_blob(Vector3(0, 0.24, 0), Vector3(0.4, 0.26, 0.33), Color("8d8d8a"), Basis.IDENTITY, 0.18, 4)
			mb.add_blob(Vector3(0.36, 0.1, 0.18), Vector3(0.16, 0.11, 0.14), Color("7d7d7a"), Basis.IDENTITY, 0.2, 9)
		"fish":
			mb.add_box(Vector3.ZERO, Vector3(0.18, 0.3, 0.7), Color("90a4ae"))
			mb.add_box(Vector3(0, 0, 0.4), Vector3(0.05, 0.3, 0.18), Color("78909c"))
		"boxes":
			for i in 4:
				mb.add_box(Vector3((i % 2) * 0.6 - 0.3, 0.25 + (i / 2) * 0.5, 0), Vector3(0.55, 0.48, 0.5), Color("c8a165"))
		"dog":
			var c := Color("a1887f")
			mb.add_box(Vector3(0, 0.38, 0), Vector3(0.28, 0.26, 0.7), c)
			mb.add_box(Vector3(0, 0.55, -0.42), Vector3(0.22, 0.22, 0.26), c)
			for lx in [-0.1, 0.1]:
				for lz in [-0.25, 0.25]:
					mb.add_box(Vector3(lx, 0.13, lz), Vector3(0.08, 0.26, 0.08), c.darkened(0.15))
		"cake":
			mb.add_box(Vector3(0, -0.05, 0), Vector3(1.2, 0.06, 0.8), Color("6d4c41"))
			mb.add_box(Vector3(0, 0.12, 0), Vector3(0.4, 0.25, 0.4), Color("f8bbd0"))
			for cx in [-0.1, 0.0, 0.1]:
				mb.add_box(Vector3(cx, 0.3, 0), Vector3(0.02, 0.1, 0.02), Color("fff9c4"))
			var cl := _light(pos + Vector3(0, 0.45, 0), Color("ffb74d"), 0.9, 3.0)
			cl.set_meta("candle", true)
		"chest":
			# An old treasure chest, lid open, full of gold.
			mb.add_box(Vector3(0, 0.22, 0), Vector3(0.8, 0.44, 0.5), Color("6d4c41"))
			mb.add_box(Vector3(0, 0.22, 0), Vector3(0.82, 0.06, 0.52), Color("c9a227"))
			mb.add_box(Vector3(0, 0.46, 0.0), Vector3(0.74, 0.06, 0.44), Color("ffca28"))
			for cx in [-0.25, -0.05, 0.15, 0.3]:
				mb.add_box(Vector3(cx, 0.52, cx * 0.3), Vector3(0.1, 0.05, 0.1), Color("ffd54f"))
			mb.add_box(Vector3(0, 0.62, -0.3), Vector3(0.8, 0.36, 0.06), Color("5d4037"))
			mb.add_box(Vector3(0.36, 0.08, 0.35), Vector3(0.12, 0.04, 0.12), Color("ffd54f"))
		"stall":
			# A street food stall with a striped awning; the cook stands behind (-Z).
			mb.add_box(Vector3(0, 0.5, 0), Vector3(1.8, 1.0, 0.7), Color("8d6e63"))
			mb.add_box(Vector3(0, 1.02, 0), Vector3(1.9, 0.05, 0.8), Color("eeeeee"))
			for i in 6:
				mb.add_box(Vector3(-0.8 + i * 0.32, 2.15, 0.1), Vector3(0.3, 0.06, 1.1), Color("e53935") if i % 2 == 0 else Color("fafafa"))
			for x in [-0.9, 0.9]:
				mb.add_box(Vector3(x, 1.6, -0.3), Vector3(0.06, 1.1, 0.06), Color("5d4037"))
			mb.add_box(Vector3(0, 1.12, 0.1), Vector3(0.5, 0.14, 0.3), Color("424242"))
		"ribbon":
			mb.add_box(Vector3.ZERO, Vector3(3.0, 0.08, 0.02), Color("e53935"))
			mb.add_box(Vector3(0, 0, 0.02), Vector3(0.25, 0.25, 0.04), Color("c62828"))
		"volcano":
			mb.add_box(Vector3(0, -0.05, 0), Vector3(1.2, 0.06, 0.8), Color("8d6e63"))
			mb.add_box(Vector3(0, 0.1, 0), Vector3(0.4, 0.25, 0.4), Color("6d4c41"))
			mb.add_box(Vector3(0, 0.25, 0), Vector3(0.2, 0.1, 0.2), Color("4e342e"))
		"palace_gate":
			mb.add_box(Vector3(-3, 2.5, 0), Vector3(1.0, 5.0, 1.0), Color("eeeeee"))
			mb.add_box(Vector3(3, 2.5, 0), Vector3(1.0, 5.0, 1.0), Color("eeeeee"))
			mb.add_box(Vector3(0, 5.3, 0), Vector3(7.0, 0.8, 1.2), Color("e0e0e0"))
			mb.add_box(Vector3(0, 2.2, 0.0), Vector3(5.0, 4.4, 0.1), Color("212121"))
		"box_stage":
			mb.add_box(Vector3.ZERO, Vector3(2.0, 0.4, 1.6), Color("616161"))
	var mi := MeshInstance3D.new()
	mi.mesh = mb.build(MB.vc_material())
	mi.position = pos
	add_child(mi)
	_props.append(mi)


func _ground(c: Color, size := 40.0) -> void:
	_box(Vector3(0, -0.05, 0), Vector3(size, 0.1, size), c)


func _sea(y := -0.6) -> void:
	_box(Vector3(0, y, -20), Vector3(120, 0.1, 80), Color("1e6fa8"))


func _fire(p: Vector3) -> void:
	# Logs laid in a little tepee round the fire, a ring of stones, and the
	# flames as tapering tongues (bright yellow inside, orange and red outside).
	for k in 4:
		var ang := PI * k / 4.0
		var dir := Vector3(cos(ang), 0, sin(ang))
		_mb.add_cyl(p + dir * -0.42 + Vector3(0, 0.05 + 0.03 * (k % 2), 0), 0.05, 0.84, Color("5d4037") if k % 2 == 0 else Color("4e342e"), 6, Basis(Vector3.UP, -ang) * Basis(Vector3.BACK, -PI * 0.5))
	for k in 10:
		var ang2 := TAU * k / 10.0
		_mb.add_blob(p + Vector3(cos(ang2) * 0.42, 0.05, sin(ang2) * 0.42), Vector3(0.09, 0.06, 0.08), Color("757575"), Basis.IDENTITY, 0.2, k)
	var fm := MB.new()
	var rf := RandomNumberGenerator.new()
	rf.seed = 3
	for k in 7:
		var a2 := TAU * k / 7.0
		var rr := rf.randf_range(0.05, 0.16)
		fm.add_cone(Vector3(cos(a2) * rr, 0.06, sin(a2) * rr), 0.09, rf.randf_range(0.35, 0.55), Color("ff5722") if k % 2 == 0 else Color("ff9800"), 6)
	fm.add_cone(Vector3(0, 0.06, 0), 0.13, 0.75, Color("ffb300"), 7)
	fm.add_cone(Vector3(0, 0.06, 0), 0.07, 0.5, Color("fff176"), 6)
	fm.add_blob(Vector3(0, 0.08, 0), Vector3(0.2, 0.05, 0.2), Color("ff6f00"))
	var mat := MB.vc_material()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var mi := MeshInstance3D.new()
	mi.mesh = fm.build(mat)
	mi.position = p
	add_child(mi)
	var l := _light(p + Vector3(0, 1.0, 0), Color("ffa040"), 2.2, 10.0)
	l.set_meta("tv", true)


# A door on a hinge at `hinge` (floor level), `w` wide along +X when shut
# (deg 0); deg -90 swings it out toward +Z. Index in _doors for "door" beats.
func _door(hinge: Vector3, w: float, h: float, col: Color, deg: float, basis := Basis.IDENTITY) -> int:
	var pv := Node3D.new()
	pv.position = hinge
	pv.basis = basis
	add_child(pv)
	var leaf := Node3D.new()
	leaf.rotation.y = deg_to_rad(deg)
	pv.add_child(leaf)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(w, h, 0.05)
	mi.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	mi.material_override = m
	mi.position = Vector3(w * 0.5, h * 0.5 + 0.02, 0)
	leaf.add_child(mi)
	var knob := MeshInstance3D.new()
	var kb := BoxMesh.new()
	kb.size = Vector3(0.06, 0.06, 0.12)
	knob.mesh = kb
	knob.position = Vector3(w - 0.1, 1.0, 0)
	leaf.add_child(knob)
	_doors.append(leaf)
	return _doors.size() - 1


func _glass(c: Vector3, s: Vector3, col: Color) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.2
	var b := BoxMesh.new()
	b.size = s
	var mi := MeshInstance3D.new()
	mi.mesh = b
	mi.material_override = m
	mi.position = c
	add_child(mi)


func _walls(size: Vector3, wall: Color, floor_c: Color, ceiling := true) -> void:
	var hx := size.x / 2.0
	var hz := size.z / 2.0
	_box(Vector3(0, -0.05, 0), Vector3(size.x, 0.1, size.z), floor_c)
	if ceiling:
		_box(Vector3(0, size.y, 0), Vector3(size.x, 0.1, size.z), wall.darkened(0.12))
	_box(Vector3(0, size.y / 2.0, -hz), Vector3(size.x, size.y, 0.2), wall)
	_box(Vector3(0, size.y / 2.0, hz), Vector3(size.x, size.y, 0.2), wall)
	_box(Vector3(-hx, size.y / 2.0, 0), Vector3(0.2, size.y, size.z), wall)
	_box(Vector3(hx, size.y / 2.0, 0), Vector3(0.2, size.y, size.z), wall)


func _build_set(set_name: String, time: String) -> void:
	var night := time == "night" or time == "storm"
	match set_name:
		"yoga":
			# A calm studio: wooden floor, mats, plants, a big window.
			_walls(Vector3(10, 3.2, 9), Color("f1f8e9"), Color("d7b98e"))
			for k in 4:
				var mx := -3.0 + k * 2.0
				_box(Vector3(mx, 0.015, 0.8), Vector3(0.9, 0.03, 2.0), [Color("80cbc4"), Color("ce93d8"), Color("ffcc80"), Color("90caf9")][k])
			_box(Vector3(0, 0.015, -2.6), Vector3(1.0, 0.03, 2.0), Color("a5d6a7"))
			_box(Vector3(0, 1.7, -4.45), Vector3(6, 2.0, 0.05), Color("b3e5fc"))
			for o in [Vector3(-4.3, 0, -3.8), Vector3(4.3, 0, -3.8)]:
				_box(o + Vector3(0, 0.3, 0), Vector3(0.6, 0.6, 0.6), Color("8d6e63"))
				_box(o + Vector3(0, 1.0, 0), Vector3(0.9, 0.9, 0.9), Color("66bb6a"))
			_main_light = _light(Vector3(0, 3.0, 0), Color("fff8e1"), 1.2, 10.0)
		"restroom":
			# Public restroom: three cubicles at the back, sinks and a mirror
			# on the right wall.
			_walls(Vector3(6, 2.8, 6), Color("e3f2fd"), Color("b0bec5"))
			for k in 4:
				_box(Vector3(-2.4 + k * 1.3, 1.0, -1.9), Vector3(0.06, 2.0, 2.2), Color("90caf9"))
			for k in 3:
				var cx := -1.75 + k * 1.3
				_box(Vector3(cx, 0.4, -2.6), Vector3(0.45, 0.8, 0.55), Color("fafafa"))     # bowl, inside the cubicle
				if k != 1:
					_box(Vector3(cx, 1.0, -0.82), Vector3(1.2, 1.8, 0.05), Color("42a5f5"))  # closed doors
			_door(Vector3(-1.05, 0.1, -0.82), 1.2, 1.8, Color("42a5f5"), -95.0)            # the middle door: opens and shuts
			for k in 2:
				_box(Vector3(2.75, 0.85, 0.4 + k * 1.2), Vector3(0.5, 0.12, 0.7), Color("fafafa"))
				_box(Vector3(2.98, 1.0, 0.4 + k * 1.2), Vector3(0.04, 0.25, 0.04), Color("bdbdbd"))
			_box(Vector3(2.97, 1.6, 1.0), Vector3(0.04, 0.8, 2.2), Color("cfd8dc"))
			_main_light = _light(Vector3(0, 2.6, 0), Color("ffffff"), 1.1, 9.0)
		"washroom":
			_walls(Vector3(6, 2.8, 5), Color("e0f2f1"), Color("b0bec5"))
			for i in 12:
				_box(Vector3(-2.5 + (i % 6) * 1.0, 1.2, -2.38), Vector3(0.96, 0.02, 0.02), Color("b2dfdb"))
			# Shower: tray, pipe, head, frosted glass (front and side), steam.
			_box(Vector3(-1.0, 0.03, -0.75), Vector3(1.2, 0.06, 1.2), Color("eceff1"))
			_box(Vector3(-1.5, 1.2, -1.3), Vector3(0.05, 2.0, 0.05), Color("9e9e9e"))
			_box(Vector3(-1.2, 2.15, -1.25), Vector3(0.3, 0.05, 0.3), Color("bdbdbd"))
			_glass(Vector3(-1.0, 0.75, -0.13), Vector3(1.2, 1.5, 0.04), Color(0.92, 0.96, 1.0, 0.93))
			_glass(Vector3(-0.38, 0.75, -0.75), Vector3(0.04, 1.5, 1.2), Color(0.92, 0.96, 1.0, 0.93))
			_glass(Vector3(-1.0, 1.85, -0.13), Vector3(1.2, 0.7, 0.04), Color(0.9, 0.95, 1.0, 0.25))
			var st := CPUParticles3D.new()
			st.amount = 40
			st.lifetime = 2.5
			st.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
			st.emission_box_extents = Vector3(0.5, 0.3, 0.5)
			st.direction = Vector3(0, 1, 0)
			st.initial_velocity_min = 0.2
			st.initial_velocity_max = 0.5
			st.gravity = Vector3.ZERO
			st.scale_amount_min = 2.0
			st.scale_amount_max = 4.0
			var sq := QuadMesh.new()
			sq.size = Vector2(0.25, 0.25)
			var sm := StandardMaterial3D.new()
			sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			sm.albedo_color = Color(1, 1, 1, 0.25)
			sm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
			sq.material = sm
			st.mesh = sq
			st.position = Vector3(-1.0, 1.3, -0.75)
			add_child(st)
			# Bathtub full of foam.
			_box(Vector3(1.1, 0.3, -0.9), Vector3(1.9, 0.6, 0.95), Color("fafafa"))
			_box(Vector3(1.1, 0.55, -0.9), Vector3(1.75, 0.04, 0.8), Color("81d4fa"))
			var r := RandomNumberGenerator.new()
			r.seed = 7
			for i in 26:
				var fx := r.randf_range(0.35, 1.85)
				var fz := r.randf_range(-1.25, -0.55)
				_box(Vector3(fx, 0.62 + r.randf() * 0.12, fz), Vector3(0.22, 0.14, 0.22) * r.randf_range(0.8, 1.5), Color("ffffff"))
			# Toilet in the corner, and the bathroom door (front wall).
			_box(Vector3(2.55, 0.22, -0.05), Vector3(0.5, 0.44, 0.6), Color("fafafa"))
			_box(Vector3(2.55, 0.46, -0.05), Vector3(0.52, 0.05, 0.62), Color("eceff1"))
			_box(Vector3(2.85, 0.75, -0.05), Vector3(0.2, 0.6, 0.55), Color("fafafa"))
			_box(Vector3(-2.1, 1.05, 2.395), Vector3(1.0, 2.1, 0.02), Color("37474f"))        # doorway (hall beyond)
			_door(Vector3(-2.6, 0.0, 2.36), 1.0, 2.05, Color("bcaaa4"), 0.0, Basis(Vector3.UP, PI))
			# Sink and mirror.
			_box(Vector3(2.85, 0.85, 1.0), Vector3(0.5, 0.15, 0.7), Color("fafafa"))
			_box(Vector3(2.88, 1.6, 1.0), Vector3(0.03, 0.8, 0.6), Color("b3e5fc"))
			_main_light = _light(Vector3(0, 2.5, 0), Color("fff8e1"), 1.4, 9.0)
		"bedroom":
			_walls(Vector3(7, 3.0, 7), Color("cfd8dc"), Color("8d6e63"))
			_box(Vector3(0, 0.3, 1.5), Vector3(2.0, 0.6, 2.3), Color("5d4037"))
			_box(Vector3(0, 0.62, 1.4), Vector3(1.94, 0.08, 2.0), Color("f48fb1"))
			_box(Vector3(0, 0.68, 2.45), Vector3(1.6, 0.12, 0.4), Color("ffffff"))
			_box(Vector3(0, 0.9, 2.75), Vector3(2.1, 1.2, 0.1), Color("4e342e"))
			_box(Vector3(0, 0.96, 1.1), Vector3(1.9, 0.22, 1.4), Color("ec407a"))      # the blanket (thick: a duvet)
			_box(Vector3(1.4, 0.3, 2.5), Vector3(0.5, 0.6, 0.5), Color("6d4c41"))
			_main_light = _light(Vector3(0, 2.6, 0), Color("fff3e0"), 0.8, 8.0)
			var lamp := _light(Vector3(1.4, 0.9, 2.4), Color("ffcc80"), 1.2, 5.0)
			lamp.set_meta("candle", true)
		"street":
			_ground(Color("6d6d6d"), 60.0)
			_box(Vector3(0, 0.0, -2.2), Vector3(60, 0.02, 7.0), Color("424242"))
			for x in range(-24, 25, 4):
				_box(Vector3(x, 0.02, -2.2), Vector3(2.0, 0.02, 0.15), Color("f5f5f5"))
			_box(Vector3(0, 0.07, 3.0), Vector3(60, 0.14, 4.0), Color("9e9e9e"))
			var r2 := RandomNumberGenerator.new()
			r2.seed = 3
			for i in 9:
				var h := r2.randf_range(8.0, 22.0)
				var bx := -20.0 + i * 5.0
				var bc := Color.from_hsv(r2.randf(), 0.25, 0.75)
				_box(Vector3(bx, h / 2.0, 8.5), Vector3(4.6, h, 4.0), bc)
				_box(Vector3(bx, h / 2.0, -11.0), Vector3(4.6, h * 0.8, 4.0), bc.darkened(0.15))
				if night:
					for wy in range(2, int(h) - 1, 3):
						_box(Vector3(bx, wy, 6.45), Vector3(3.6, 0.8, 0.05), Color("ffe082") if r2.randf() < 0.6 else Color("37474f"))
			for lx in [-6.0, 6.0]:
				_box(Vector3(lx, 2.0, 1.4), Vector3(0.12, 4.0, 0.12), Color("263238"))
				if night or time == "sunset":
					_light(Vector3(lx, 3.8, 0.8), Color("ffe0a0"), 1.6, 12.0)
		"pier":
			_sea()
			_box(Vector3(0, 0.45, 0), Vector3(3.0, 0.1, 14.0), Color("8d6e63"))
			for z in range(-6, 7, 2):
				for x in [-1.4, 1.4]:
					_box(Vector3(x, -0.1, z), Vector3(0.2, 1.2, 0.2), Color("5d4037"))
			_box(Vector3(3.6, -0.2, -2.0), Vector3(2.2, 0.8, 6.0), Color("eeeeee"))
			_box(Vector3(3.6, 0.6, -2.6), Vector3(1.6, 1.0, 2.0), Color("1565c0"))
			_box(Vector3(0, 0.0, 9.0), Vector3(16, 1.0, 4.0), Color("d7c49e"))
		"boat":
			_sea(-0.2)
			_box(Vector3(0, 0.3, 0), Vector3(2.6, 0.6, 6.0), Color("eeeeee"))
			_box(Vector3(0, 0.62, 0), Vector3(2.4, 0.04, 5.8), Color("8d6e63"))
			_box(Vector3(0, 1.4, -1.6), Vector3(1.8, 1.6, 1.6), Color("1565c0"))
			_rain = CPUParticles3D.new()
			_rain.amount = 500
			_rain.lifetime = 0.8
			_rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
			_rain.emission_box_extents = Vector3(10, 1, 10)
			_rain.direction = Vector3(0.2, -1, 0)
			_rain.initial_velocity_min = 20.0
			_rain.initial_velocity_max = 24.0
			var rq := QuadMesh.new()
			rq.size = Vector2(0.03, 0.6)
			var rm := StandardMaterial3D.new()
			rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			rm.albedo_color = Color(0.8, 0.85, 0.95, 0.5)
			rm.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
			rq.material = rm
			_rain.mesh = rq
			add_child(_rain)
			_light(Vector3(0, 2.6, -0.6), Color("ffe0b2"), 1.0, 6.0)
		"campfire_desert", "campfire_forest":
			var desert := set_name == "campfire_desert"
			_ground(Color("d8b46a") if desert else Color("3b5e2b"), 60.0)
			_fire(Vector3.ZERO)
			var r3 := RandomNumberGenerator.new()
			r3.seed = 11
			for i in 14:
				var a := TAU * i / 14.0
				var d := r3.randf_range(9.0, 16.0)
				if desert:
					_box(Vector3(cos(a) * d, 0.8, sin(a) * d), Vector3(5, 1.6 + r3.randf() * 2.0, 4), Color("c9a35a"))
				else:
					_box(Vector3(cos(a) * d, 1.4, sin(a) * d), Vector3(0.4, 2.8, 0.4), Color("4e342e"))
					_box(Vector3(cos(a) * d, 3.6, sin(a) * d), Vector3(2.2, 2.4, 2.2), Color("1b5e20"))
			# a ridge tent: two sloping sides to the ground and triangular ends
			var tb := Basis(Vector3.UP, 0.4)
			var tc := Vector3(-2.4, 0.0, -2.0)
			_mb.add_roof(tc, Vector3(1.8, 1.25, 2.0), Color("ff7043"), tb, 0.0)
			for ez in [-1.0, 1.0]:
				var e0: Vector3 = tc + tb * Vector3(-0.9, 0.0, ez)
				var e1: Vector3 = tc + tb * Vector3(0.9, 0.0, ez)
				var e2: Vector3 = tc + tb * Vector3(0.0, 1.25, ez)
				_mb.add_tri(e0, e1, e2, Color("f4511e") if ez > 0 else Color("e64a19"), tc + Vector3.UP * 0.4)
				_mb.add_tri(e0, e2, e1, Color("bf360c"), tc + tb * Vector3(0, 0.4, ez * 3.0))
		"cabin":
			_walls(Vector3(7, 3.0, 7), Color("8d6e63"), Color("5d4037"))
			_box(Vector3(0, 0.75, -3.2), Vector3(1.8, 1.5, 0.5), Color("757575"))
			_fire(Vector3(0, 0.1, -2.9))
			_box(Vector3(0, 0.7, 0.6), Vector3(1.2, 0.06, 0.8), Color("6d4c41"))
			_legs(Vector3(0, 0.7, 0.6), Vector3(1.2, 0.06, 0.8), Color("5d4037"))
			for x in [-0.8, 0.8]:
				_stool(Vector3(x, 0.45, 0.6), Vector3(0.45, 0.06, 0.45), Color("4e342e"))
			_main_light = _light(Vector3(0, 2.4, 1.0), Color("ffcc80"), 0.6, 7.0)
		"observatory":
			_walls(Vector3(8, 3.6, 8), Color("37474f"), Color("455a64"), false)
			_box(Vector3(0, 0.9, -0.5), Vector3(0.25, 1.8, 0.25), Color("616161"))
			_box(Vector3(0, 1.9, -1.2), Vector3(0.35, 0.35, 2.0), Color("eceff1"), Basis(Vector3.RIGHT, -0.6))
			# The peak beyond the open roof, and the sky through it: a few stars and the
			# light on the summit (seen in "starview" and "stargazing").
			_box(Vector3(0, 10.0, -42.0), Vector3(30.0, 20.0, 4.0), Color("1c2430"), Basis(Vector3.FORWARD, 0.78))
			var gm := MB.new()
			var rs := RandomNumberGenerator.new()
			rs.seed = 7
			for i in 46:
				var sp := Vector3(rs.randf_range(-16, 16), rs.randf_range(14, 26), rs.randf_range(-30, -4))
				var sz := rs.randf_range(0.08, 0.18)
				gm.add_box(sp, Vector3(sz, sz, sz), Color("fffde7"))
			gm.add_box(Vector3(-3.6, 27.9, -39.8), Vector3(0.6, 0.6, 0.6), Color("ff5252"))
			var gmat := MB.vc_material()
			gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			var gmi := MeshInstance3D.new()
			gmi.mesh = gm.build(gmat)
			add_child(gmi)
			_main_light = _light(Vector3(2.5, 2.0, 2.5), Color("ff8a65"), 0.5, 6.0)
		"office":
			_walls(Vector3(8, 3.0, 7), Color("cfd8dc"), Color("607d8b"))
			_box(Vector3(0, 0.75, 0.4), Vector3(2.4, 0.06, 1.4), Color("455a64"))
			_legs(Vector3(0, 0.75, 0.4), Vector3(2.4, 0.06, 1.4), Color("37474f"))
			for p in [Vector3(-1.0, 0.45, 0.6), Vector3(1.0, 0.45, 0.6), Vector3(0, 0.45, 1.4)]:
				_stool(p, Vector3(0.45, 0.06, 0.45), Color("263238"))
			_box(Vector3(0, 1.6, -3.38), Vector3(3.0, 1.6, 0.05), Color("f5f5f5"))
			_box(Vector3(0, 1.6, -3.35), Vector3(2.6, 1.2, 0.02), Color("a5d6a7"))
			_main_light = _light(Vector3(0, 2.7, 0), Color("ffffff"), 1.4, 9.0)
		"newsroom":
			_walls(Vector3(9, 3.0, 9), Color("263238"), Color("37474f"))
			_box(Vector3(0, 0.45, -2.1), Vector3(2.4, 0.9, 0.7), Color("1565c0"))
			_stool(Vector3(0, 0.45, -2.75), Vector3(0.45, 0.06, 0.45), Color("263238"))
			_screen(Vector3(0, 1.7, -4.3), Vector2(4.0, 1.6), 1.0, 8.0)
			_box(Vector3(0, 0.225, 2.2), Vector3(2.6, 0.45, 1.0), Color("6d4c41"))
			_main_light = _light(Vector3(0, 2.6, -1.2), Color("ffffff"), 1.6, 8.0)
		"lighthouse":
			_sea(-4.0)
			_box(Vector3(0, -2.0, 6.0), Vector3(40, 4.0, 18.0), Color("5b7f3a"))
			_box(Vector3(0, -2.0, -6.0), Vector3(40, 4.0, 6.0), Color("6d6a64"))
			for i in 8:
				_box(Vector3(-5.0, 0.6 + i * 1.2, -2.0), Vector3(2.0 - i * 0.08, 1.2, 2.0 - i * 0.08), Color("e53935") if i % 2 == 0 else Color("fafafa"))
			_box(Vector3(-5.0, 10.4, -2.0), Vector3(1.4, 1.0, 1.4), Color("fff59d"))
			_light(Vector3(-5.0, 10.4, -2.0), Color("fff59d"), 2.0, 20.0)
			_box(Vector3(2.0, 0.25, 1.4), Vector3(1.6, 0.08, 0.5), Color("6d4c41"))
			_legs(Vector3(2.0, 0.25, 1.4), Vector3(1.6, 0.08, 0.5), Color("5d4037"))
		"stage":
			_ground(Color("7cb342"), 60.0)
			_box(Vector3(0, 0.4, -1.0), Vector3(6.0, 0.8, 2.6), Color("455a64"))
			_box(Vector3(0, 3.2, -2.4), Vector3(6.4, 1.4, 0.1), Color("ff7043"))
			for x in [-3.0, 3.0]:
				_box(Vector3(x, 2.0, -2.4), Vector3(0.15, 4.0, 0.15), Color("37474f"))
			for i in 6:
				_box(Vector3(-2.5 + i, 4.3, -2.4), Vector3(0.5, 0.35, 0.02), Color.from_hsv(i / 6.0, 0.7, 0.95))
		"summit":
			_ground(Color("8d8d8d"), 50.0)
			var r4 := RandomNumberGenerator.new()
			r4.seed = 5
			for i in 10:
				var a2 := TAU * i / 10.0
				var dd := r4.randf_range(18.0, 30.0)
				var hh := r4.randf_range(4.0, 12.0)
				_box(Vector3(cos(a2) * dd, -hh * 0.6, sin(a2) * dd), Vector3(10, hh, 10), Color("b0bec5") if hh > 9 else Color("78909c"))
			for i in 6:
				_mb.add_blob(Vector3(r4.randf_range(-3, 3), 0.12, r4.randf_range(-3, 3)), Vector3(0.32, 0.17, 0.27), Color("757575"), Basis(Vector3.UP, r4.randf() * 3.0), 0.2, i)
		"car":
			_ground(Color("6b8f47"), 80.0)
			_box(Vector3(0, 0.01, 0), Vector3(7.0, 0.02, 80.0), Color("424242"))
			# An open-top car: floor, doors up to the elbows, bonnet and boot,
			# wheels, the dashboard with a steering wheel, the windscreen.
			var cc := Color("ffb300")
			# the cabin floor is low (feet rest on it); the body sides come down to it
			_box(Vector3(0, 0.1, 0), Vector3(1.9, 0.1, 4.2), Color("37474f"))
			for sx in [-0.9, 0.9]:
				_box(Vector3(sx, 0.55, 0.05), Vector3(0.1, 0.8, 2.1), cc)
			_box(Vector3(0, 0.32, -0.95), Vector3(1.7, 0.34, 0.1), cc)
			_box(Vector3(0, 0.66, -1.55), Vector3(1.9, 0.42, 1.1), cc)
			_box(Vector3(0, 0.66, 1.6), Vector3(1.9, 0.42, 1.0), cc)
			_box(Vector3(0, 0.88, -1.0), Vector3(1.7, 0.06, 0.12), Color("212121"))
			for wx in [-0.95, 0.95]:
				for wz in [-1.35, 1.35]:
					_mb.add_cyl(Vector3(wx - 0.11, 0.33, wz), 0.33, 0.22, Color("212121"), 10, Basis(Vector3.BACK, -PI * 0.5))
					_mb.add_cyl(Vector3(wx - 0.115, 0.33, wz), 0.16, 0.23, Color("bdbdbd"), 8, Basis(Vector3.BACK, -PI * 0.5))
			_box(Vector3(0, 0.75, -0.9), Vector3(1.7, 0.4, 0.15), Color("212121"))
			_mb.add_cyl(Vector3(0.42, 0.95, -0.78), 0.16, 0.03, Color("37474f"), 10, Basis(Vector3.RIGHT, -1.1))
			_box(Vector3(0.42, 0.88, -0.86), Vector3(0.04, 0.04, 0.16), Color("37474f"))
			_box(Vector3(0, 1.1, -1.0), Vector3(1.5, 0.4, 0.04), Color("b3e5fc"), Basis(Vector3.RIGHT, -0.25))
			for x in [-0.42, 0.42]:
				_box(Vector3(x, 0.52, 0.15), Vector3(0.55, 0.12, 0.55), Color("4e342e"))
				_box(Vector3(x, 0.3, 0.2), Vector3(0.5, 0.36, 0.45), Color("3e2723"))   # seat base
				_box(Vector3(x, 0.9, 0.45), Vector3(0.55, 0.6, 0.1), Color("4e342e"))
		"fair":
			_ground(Color("8bc34a"), 60.0)
			for i in 12:
				var a3 := TAU * i / 12.0
				_box(Vector3(cos(a3) * 4.0, 4.5 + sin(a3) * 4.0, -0.6), Vector3(0.12, 0.12, 0.12), Color("eeeeee"))
				_box(Vector3(cos(a3) * 2.0, 4.5 + sin(a3) * 2.0, -0.6), Vector3(0.08, 4.0, 0.08), Color("e0e0e0"), Basis(Vector3.BACK, a3 + PI * 0.5))
				if i == 3:
					continue        # the top car is the open one you ride in (below)
				_box(Vector3(cos(a3) * 4.0, 4.0 + sin(a3) * 4.0, -0.6), Vector3(0.9, 0.6, 0.9), Color.from_hsv(i / 12.0, 0.7, 0.9))
			# The open car at the top, hanging from the rim: floor, a bench with a
			# back, low sides, a safety bar and a little roof on four posts.
			var gc := Color("e91e63")
			_box(Vector3(0, 6.95, -0.6), Vector3(1.5, 0.1, 1.1), gc)
			_box(Vector3(0, 7.22, -0.75), Vector3(1.3, 0.4, 0.35), gc.darkened(0.2))
			_box(Vector3(0, 7.42, -0.72), Vector3(1.3, 0.06, 0.45), Color("fafafa"))
			_box(Vector3(0, 7.75, -1.0), Vector3(1.3, 0.6, 0.06), gc)
			for gx in [-0.74, 0.74]:
				_box(Vector3(gx, 7.25, -0.6), Vector3(0.05, 0.5, 1.1), gc)
			_box(Vector3(0, 7.5, -0.1), Vector3(1.5, 0.05, 0.05), Color("bdbdbd"))
			for gx in [-0.72, 0.72]:
				for gz in [-1.12, -0.08]:
					_box(Vector3(gx, 7.75, gz), Vector3(0.04, 1.5, 0.04), Color("bdbdbd"))
			_box(Vector3(0, 8.52, -0.6), Vector3(1.6, 0.06, 1.2), gc.lightened(0.2))
			_box(Vector3(-1.5, 2.2, -0.6), Vector3(0.2, 4.6, 0.2), Color("bdbdbd"), Basis(Vector3.BACK, -0.35))
			_box(Vector3(1.5, 2.2, -0.6), Vector3(0.2, 4.6, 0.2), Color("bdbdbd"), Basis(Vector3.BACK, 0.35))
			for i in 4:
				_box(Vector3(-9 + i * 6, 1.2, 6), Vector3(3, 2.4, 2), Color.from_hsv(i / 4.0, 0.5, 0.95))
		"field":
			_ground(Color("c0a040"), 60.0)
			for z in range(-10, 11, 2):
				_box(Vector3(-6, 0.4, z), Vector3(8, 0.8, 0.6), Color("d4b44a"))
			_box(Vector3(4, 1.6, -3), Vector3(0.5, 3.2, 0.5), Color("5d4037"))
			_box(Vector3(4, 4.0, -3), Vector3(3.5, 3.0, 3.5), Color("43a047"))
			_box(Vector3(0, 0.03, 0), Vector3(1.4, 0.02, 1.2), Color("e57373"))
			_box(Vector3(0, 0.15, 0.2), Vector3(0.4, 0.25, 0.3), Color("a1887f"))
		"spa":
			# A warm, dim treatment room: massage table in the middle (head at
			# -Z), candles, towels, a plant, soft light.
			_walls(Vector3(7, 3.0, 7), Color("efe3d6"), Color("8d6e63"))
			_box(Vector3(0, 0.38, -0.2), Vector3(0.75, 0.76, 2.1), Color("6d4c41"))
			_box(Vector3(0, 0.8, -0.2), Vector3(0.8, 0.08, 2.15), Color("f5f5f5"))
			_box(Vector3(0, 0.86, -1.1), Vector3(0.4, 0.06, 0.25), Color("e0e0e0"))
			_box(Vector3(-2.6, 0.45, -2.6), Vector3(0.9, 0.9, 0.5), Color("a1887f"))
			for cx in [-2.85, -2.6, -2.35]:
				_box(Vector3(cx, 0.98, -2.6), Vector3(0.08, 0.16, 0.08), Color("fff3e0"))
				_box(Vector3(cx, 1.08, -2.6), Vector3(0.03, 0.05, 0.03), Color("ffb300"))
			for ty in [0.95, 1.05, 1.15]:
				_box(Vector3(-2.3, ty, -2.55), Vector3(0.4, 0.09, 0.3), Color("fafafa"))
			_box(Vector3(2.8, 0.3, -2.8), Vector3(0.5, 0.6, 0.5), Color("8d6e63"))
			_box(Vector3(2.8, 1.0, -2.8), Vector3(0.9, 0.9, 0.9), Color("66bb6a"))
			_box(Vector3(0, 1.8, -3.45), Vector3(2.4, 1.2, 0.04), Color("c5a880"))
			_main_light = _light(Vector3(0, 2.6, 0.4), Color("ffd8a8"), 1.0, 7.0)
		"wc_hut":
			# The little public WC hut, from outside: you go in, the door
			# shuts, a flush, out again and hands washed at the outside basin.
			_ground(Color("7cb342"), 40.0)
			_box(Vector3(0, 1.3, -2.0), Vector3(2.6, 2.6, 2.2), Color("e3f2fd"))
			_box(Vector3(0, 1.0, -0.93), Vector3(0.92, 2.0, 0.05), Color("263238"))     # dark doorway
			_box(Vector3(0, 2.7, -2.0), Vector3(2.9, 0.2, 2.5), Color("1565c0"))
			_box(Vector3(0, 2.35, -0.88), Vector3(0.9, 0.3, 0.04), Color("1565c0"))
			_door(Vector3(-0.45, 0.02, -0.86), 0.9, 1.95, Color("90caf9"), 0.0)
			_box(Vector3(0.95, 0.85, -0.75), Vector3(0.5, 0.12, 0.3), Color("fafafa"))    # basin beside the door
			_box(Vector3(0.95, 1.0, -0.88), Vector3(0.05, 0.25, 0.05), Color("bdbdbd"))
			_main_light = _light(Vector3(2, 4, 2), Color("ffffff"), 0.6, 12.0)
		"riverbank":
			# Grass by the river under the big red bridge (river behind, -Z).
			_ground(Color("6aa84f"), 70.0)
			_box(Vector3(0, 0.02, -11.0), Vector3(90, 0.02, 9.0), Color("3f7fbf"))
			_box(Vector3(0, 0.03, -6.2), Vector3(90, 0.04, 1.2), Color("bcaaa4"))
			_box(Vector3(0, 0.1, -18.0), Vector3(90, 0.2, 6.0), Color("5c9a45"))
			for tx in [-14.0, 16.0]:
				_box(Vector3(tx, 9.0, -24.0), Vector3(1.4, 18.0, 1.4), Color("c62828"))
				_box(Vector3(tx + 5.0, 9.0, -24.0), Vector3(1.4, 18.0, 1.4), Color("c62828"))
				_box(Vector3(tx + 2.5, 15.0, -24.0), Vector3(6.4, 1.0, 1.0), Color("c62828"))
			_box(Vector3(0, 5.0, -24.0), Vector3(90, 0.8, 7.0), Color("9e9e9e"))
			# The deck stands on piers and hangs from cables between the towers.
			for px2 in [-40.0, -30.0, -22.0, 28.0, 36.0, 44.0]:
				_box(Vector3(px2, 2.3, -24.0), Vector3(1.6, 4.6, 1.6), Color("8d8d8d"))
			var cab := func(x0: float, y0: float, x1: float, y1: float, sag: float) -> void:
				var n := 14
				for k in n:
					var ta := float(k) / n
					var tb := float(k + 1) / n
					var pa := Vector3(lerpf(x0, x1, ta), lerpf(y0, y1, ta) - sag * 4.0 * ta * (1.0 - ta), -24.0)
					var pb := Vector3(lerpf(x0, x1, tb), lerpf(y0, y1, tb) - sag * 4.0 * tb * (1.0 - tb), -24.0)
					var mid := (pa + pb) * 0.5
					var d := pb - pa
					_box(mid, Vector3(d.length() + 0.05, 0.18, 0.18), Color("b71c1c"), Basis(Vector3.BACK, atan2(d.y, d.x)))
					if k > 0 and pa.y > 6.0:
						_box(Vector3(pa.x, (pa.y + 5.4) * 0.5, -24.0), Vector3(0.06, pa.y - 5.4, 0.06), Color("9e9e9e"))
			cab.call(-11.5, 18.0, 18.5, 18.0, 11.5)
			cab.call(-45.0, 5.6, -11.5, 18.0, 2.0)
			cab.call(18.5, 18.0, 45.0, 5.6, 2.0)
			var rr := RandomNumberGenerator.new()
			rr.seed = 21
			for i in 9:
				var px := rr.randf_range(-20.0, 20.0)
				var pz := rr.randf_range(4.0, 16.0)
				_box(Vector3(px, 1.4, pz), Vector3(0.3, 2.8, 0.3), Color("6d4c41"))
				_box(Vector3(px, 3.2, pz), Vector3(2.4, 1.6, 2.4), Color("43a047"))
		"cinema":
			# A cinema hall: big glowing screen in front (-Z), three stepped rows
			# of red seats. Seats sit 0.1 m behind where actors are placed, like
			# the sofa; row floors rise 0.3 m per row (rows at z 1.5, 2.7, 3.9).
			_walls(Vector3(12, 4.2, 13), Color("2a1f3d"), Color("3b2a4a"))
			for row in 3:
				var rz := 1.5 + row * 1.2
				var ry := row * 0.3
				if row > 0:
					_box(Vector3(0, ry / 2.0, rz + 0.1), Vector3(11.8, ry, 1.2), Color("33244a"))
				for sx in range(-5, 6):
					_box(Vector3(sx * 0.75, ry + 0.25, rz), Vector3(0.65, 0.5, 0.6), Color("b71c1c"))
					_box(Vector3(sx * 0.75, ry + 0.75, rz + 0.33), Vector3(0.65, 0.6, 0.12), Color("8e0000"))
			_box(Vector3(0, 2.1, -6.35), Vector3(9.6, 3.6, 0.05), Color("1a1a1a"))
			_screen(Vector3(0, 2.1, -6.3), Vector2(9.2, 3.3), 2.4, 14.0)
			for sx in [-5.8, 5.8]:
				_box(Vector3(sx, 0.1, -1.0), Vector3(0.3, 0.05, 6.0), Color("ffb300"))
			_main_light = _light(Vector3(0, 3.9, 3.0), Color("ffe0b2"), 0.6, 10.0)
		"sofa":
			_walls(Vector3(9, 3.0, 9), Color("efe6d8"), Color("b08968"))
			_box(Vector3(0, 0.23, 1.5), Vector3(2.8, 0.46, 1.0), Color("1e88e5"))
			_box(Vector3(0, 0.7, 2.0), Vector3(2.8, 0.6, 0.25), Color("1565c0"))
			_box(Vector3(0, 0.3, -2.6), Vector3(2.0, 0.6, 0.6), Color("4e342e"))
			_box(Vector3(0, 1.35, -2.85), Vector3(2.0, 1.15, 0.08), Color("111111"))
			_screen(Vector3(0, 1.35, -2.8), Vector2(1.85, 1.0), 1.2, 6.0)
			_main_light = _light(Vector3(2.5, 2.4, 2.5), Color("ffcc80"), 0.6 if night else 1.2, 8.0)
		"flat":
			_walls(Vector3(8, 3.0, 8), Color("e8e0d0"), Color("a1887f"))
			_box(Vector3(0, 1.6, 3.9), Vector3(3.0, 1.6, 0.05), Color("1a237e") if night else Color("90caf9"))
			if night:
				for i in 10:
					_box(Vector3(-1.3 + i * 0.29, 1.2 + (i % 3) * 0.25, 3.86), Vector3(0.1, 0.1, 0.02), Color("ffe082"))
			_box(Vector3(-2.6, 0.15, -2.4), Vector3(1.6, 0.3, 2.0), Color("90caf9"))
			_box(Vector3(2.8, 0.25, -2.8), Vector3(0.6, 0.5, 0.6), Color("c8a165"))
			_box(Vector3(0, 0.72, 0), Vector3(1.4, 0.06, 0.9), Color("6d4c41"))
			for lx in [-0.64, 0.64]:
				for lz in [-0.39, 0.39]:
					_box(Vector3(lx, 0.345, lz), Vector3(0.06, 0.69, 0.06), Color("5d4037"))   # table legs
			_main_light = _light(Vector3(0, 2.6, 0), Color("fff3e0"), 0.7 if night else 1.4, 9.0)
		"hospital":
			_walls(Vector3(6, 3.0, 6), Color("e3f2fd"), Color("cfd8dc"))
			_box(Vector3(0, 0.3, 0.6), Vector3(1.1, 0.6, 2.2), Color("eceff1"))
			_box(Vector3(0, 0.62, 1.4), Vector3(0.9, 0.1, 0.4), Color("ffffff"))
			# Heart monitor on a stand, against the wall by the head of the bed
			# (out of the way of the camera and the people at the bed).
			_box(Vector3(-1.4, 0.65, -1.3), Vector3(0.05, 1.3, 0.05), Color("9e9e9e"))
			_box(Vector3(-1.4, 0.02, -1.3), Vector3(0.4, 0.04, 0.4), Color("9e9e9e"))
			_box(Vector3(-1.4, 1.45, -1.3), Vector3(0.12, 0.26, 0.32), Color("263238"))
			_box(Vector3(-1.33, 1.45, -1.3), Vector3(0.01, 0.2, 0.26), Color("1de9b6"))
			_box(Vector3(-1.6, 1.4, 0), Vector3(0.05, 2.4, 3.0), Color("80cbc4"))
			_main_light = _light(Vector3(0, 2.6, 0), Color("ffffff"), 1.4, 8.0)
		"cell":
			_walls(Vector3(4, 3.0, 4), Color("9e9e9e"), Color("757575"))
			for x in range(-9, 10, 2):
				_box(Vector3(x * 0.18, 1.5, 0.9), Vector3(0.05, 3.0, 0.05), Color("424242"))
			_box(Vector3(0, 0.42, -1.2), Vector3(2.0, 0.06, 0.5), Color("616161"))
			_legs(Vector3(0, 0.42, -1.2), Vector3(2.0, 0.06, 0.5), Color("424242"))
			_main_light = _light(Vector3(0, 2.6, 1.6), Color("e0e0e0"), 0.6, 6.0)
		"wedding":
			_ground(Color("7cb342"), 60.0)
			_sea(-3.0)
			_box(Vector3(0, 0.02, 1.0), Vector3(1.2, 0.02, 7.0), Color("fafafa"))
			for x in [-1.1, 1.1]:
				_box(Vector3(x, 1.3, -1.8), Vector3(0.15, 2.6, 0.15), Color("fafafa"))
			_box(Vector3(0, 2.6, -1.8), Vector3(2.4, 0.2, 0.2), Color("fafafa"))
			for i in 10:
				_box(Vector3(-1.1 + i * 0.25, 2.7 + sin(i) * 0.1, -1.75), Vector3(0.18, 0.18, 0.18), Color("f48fb1") if i % 2 == 0 else Color("ffffff"))
			for z in [1.6, 2.8]:
				for x in [-1.6, -0.6, 0.6, 1.6]:
					_chair(Vector3(x, 0.45, z), Color("fafafa"))
		"beach", "beach_court":
			# Sand, the sea in front, palms; a volleyball net for the court.
			_sea(-0.3)
			_box(Vector3(0, -0.05, 16.0), Vector3(90, 0.1, 50.0), Color("e3cf9a"))
			_box(Vector3(0, -0.12, -10.5), Vector3(120, 0.1, 3.0), Color("cdb98a"))
			var rp := RandomNumberGenerator.new()
			rp.seed = 5
			for i in 7:
				var px := -14.0 + i * 4.7
				var pz := rp.randf_range(7.0, 12.0)
				_box(Vector3(px, 2.2, pz), Vector3(0.3, 4.4, 0.3), Color("8d6e63"), Basis(Vector3.FORWARD, rp.randf_range(-0.15, 0.15)))
				for k in 4:
					_box(Vector3(px, 4.5, pz), Vector3(2.6, 0.12, 0.5), Color("43a047"), Basis(Vector3.UP, k * PI / 4.0) * Basis(Vector3.RIGHT, 0.25))
			for i in 4:
				var ux := -9.0 + i * 5.5
				_box(Vector3(ux, 1.1, 4.5), Vector3(0.06, 2.2, 0.06), Color("eeeeee"))
				_box(Vector3(ux, 2.2, 4.5), Vector3(2.2, 0.12, 2.2), [Color("e53935"), Color("fdd835"), Color("1e88e5"), Color("43a047")][i])
				_box(Vector3(ux + 0.6, 0.02, 5.4), Vector3(0.8, 0.02, 1.8), [Color("f8bbd0"), Color("b3e5fc"), Color("fff59d"), Color("c8e6c9")][i])
			if set_name == "beach_court":
				for x in [-3.2, 3.2]:
					_box(Vector3(x, 1.2, 0), Vector3(0.1, 2.4, 0.1), Color("eceff1"))
				_box(Vector3(0, 2.4, 0), Vector3(6.4, 0.08, 0.03), Color("fafafa"))
				_box(Vector3(0, 1.8, 0), Vector3(6.4, 0.04, 0.03), Color("eeeeee"))
				for nx in range(-3, 4):
					_box(Vector3(nx, 2.1, 0), Vector3(0.03, 0.6, 0.03), Color("e0e0e0"))
				_box(Vector3(0, 0.01, 0), Vector3(8.0, 0.01, 0.06), Color("ffffff"))
			if night:
				_fire(Vector3(0, 0, 0) if set_name == "beach" else Vector3(5, 0, 3))
		"garage":
			_walls(Vector3(12, 4.0, 10), Color("90a4ae"), Color("616161"))
			_box(Vector3(0, 0.01, -1.0), Vector3(4.0, 0.01, 6.0), Color("ffca28"))
			_box(Vector3(-2.2, 0.55, -2.0), Vector3(1.9, 0.6, 4.2), Color("1e88e5"))
			_box(Vector3(-2.2, 1.1, -2.2), Vector3(1.7, 0.5, 2.0), Color("1565c0"))
			for i in 4:
				_box(Vector3(5.6, 0.5 + i * 0.7, -2.0), Vector3(0.6, 0.06, 3.0), Color("6d4c41"))
				for k in 4:
					_box(Vector3(5.6, 0.62 + i * 0.7, -3.2 + k * 0.8), Vector3(0.3, 0.2, 0.3), Color.from_hsv(k * 0.2 + i * 0.1, 0.6, 0.8))
			_box(Vector3(0, 2.2, -4.88), Vector3(5.0, 1.2, 0.05), Color("37474f"))
			_main_light = _light(Vector3(0, 3.6, 0), Color("fff3e0"), 1.3 if not night else 0.9, 12.0)
			if night:
				_light(Vector3(2, 2.5, 2), Color("e040fb"), 1.2, 6.0)
		"park":
			_ground(Color("6aa84f"), 70.0)
			var rk := RandomNumberGenerator.new()
			rk.seed = 9
			for i in 12:
				var a := TAU * i / 12.0
				var d := rk.randf_range(13.0, 20.0)
				_box(Vector3(cos(a) * d, 1.3, sin(a) * d), Vector3(0.4, 2.6, 0.4), Color("5d4037"))
				_box(Vector3(cos(a) * d, 3.4, sin(a) * d), Vector3(2.6, 2.4, 2.6), Color("2e7d32"))
			# A small football pitch.
			_box(Vector3(0, 0.005, 0), Vector3(12.0, 0.01, 0.08), Color("ffffff"))
			for gx in [-6.5, 6.5]:
				_box(Vector3(gx, 0.6, -1.0), Vector3(0.08, 1.2, 0.08), Color("ffffff"))
				_box(Vector3(gx, 0.6, 1.0), Vector3(0.08, 1.2, 0.08), Color("ffffff"))
				_box(Vector3(gx, 1.2, 0), Vector3(0.08, 0.08, 2.0), Color("ffffff"))
			_box(Vector3(-2.5, 0.02, 4.5), Vector3(2.0, 0.02, 1.5), Color("e57373"))
			_box(Vector3(-2.5, 0.15, 4.5), Vector3(0.5, 0.3, 0.35), Color("a1887f"))
		"pub":
			_walls(Vector3(10, 3.2, 9), Color("5d4037"), Color("3e2723"))
			_box(Vector3(-3.0, 0.55, -3.6), Vector3(3.6, 1.1, 0.8), Color("4e342e"))
			for i in 8:
				_box(Vector3(-4.4 + i * 0.4, 1.9, -4.3), Vector3(0.12, 0.3, 0.12), Color.from_hsv(i * 0.12, 0.6, 0.8))
			_box(Vector3(2.5, 0.2, -3.0), Vector3(3.5, 0.4, 2.5), Color("212121"))
			_box(Vector3(2.5, 1.6, -4.4), Vector3(2.2, 1.2, 0.05), Color("1a237e"))
			_box(Vector3(2.5, 1.4, -2.6), Vector3(0.05, 1.4, 0.05), Color("9e9e9e"))
			_light(Vector3(2.5, 2.8, -3.0), Color("e040fb"), 2.2, 7.0)
			_light(Vector3(2.5, 2.4, -1.0), Color("fff3e0"), 1.6, 6.0)
			_light(Vector3(-3, 2.6, -2.0), Color("ffcc80"), 1.2, 8.0)
			_main_light = _light(Vector3(0, 2.8, 2.0), Color("ffe0b2"), 1.0, 9.0)
			for t in [Vector3(-2, 0, 1.5), Vector3(1.5, 0, 2.0)]:
				_box(t + Vector3(0, 0.75, 0), Vector3(1.0, 0.06, 1.0), Color("6d4c41"))
				_box(t + Vector3(0, 0.36, 0), Vector3(0.1, 0.72, 0.1), Color("3e2723"))   # pedestal
				_box(t + Vector3(0, 0.02, 0), Vector3(0.5, 0.04, 0.5), Color("3e2723"))   # foot
		"playhouse":
			# Inside the VI6 Games Playhouse: arcade (left back), trampolines
			# (middle back), ball pit (right), mini golf (front).
			_walls(Vector3(18, 4.2, 14), Color("ede7f6"), Color("4527a0"))
			var stripes := [Color("ef5350"), Color("ffca28"), Color("66bb6a"), Color("29b6f6"), Color("ec407a"), Color("ffa726")]
			for k in 6:
				_box(Vector3(-7.5 + k * 3.0, 3.6, -6.9), Vector3(2.8, 1.0, 0.05), stripes[k])
			for k in 3:
				var ax := -7.4 + k * 1.2
				_box(Vector3(ax, 0.95, -5.6), Vector3(1.0, 1.9, 0.8), Color("1a1a2e"))
				_box(Vector3(ax, 1.45, -5.19), Vector3(0.8, 0.6, 0.03), [Color("40c4ff"), Color("ff4081"), Color("ffeb3b")][k])
				_box(Vector3(ax, 1.0, -5.05), Vector3(0.9, 0.08, 0.35), Color("37474f"))
				_box(Vector3(ax, 2.05, -5.6), Vector3(1.0, 0.3, 0.82), stripes[k])
			_light(Vector3(-6.2, 2.2, -4.2), Color("80d8ff"), 1.4, 5.0)
			for tx in [-1.6, 1.6]:
				_box(Vector3(tx, 0.2, -4.0), Vector3(3.0, 0.4, 3.0), Color("1565c0"))
				_box(Vector3(tx, 0.41, -4.0), Vector3(2.5, 0.04, 2.5), Color("212121"))
			for e in [[Vector3(6.0, 0.3, -5.4), Vector3(4.0, 0.6, 0.2)], [Vector3(6.0, 0.3, -1.6), Vector3(4.0, 0.6, 0.2)], [Vector3(4.1, 0.3, -3.5), Vector3(0.2, 0.6, 4.0)], [Vector3(7.9, 0.3, -3.5), Vector3(0.2, 0.6, 4.0)]]:
				_box(e[0], e[1], Color("29b6f6"))
			var rb := RandomNumberGenerator.new()
			rb.seed = 66
			for k in 140:
				_mb.add_blob(Vector3(rb.randf_range(4.35, 7.65), rb.randf_range(0.1, 0.45), rb.randf_range(-5.15, -1.85)), Vector3(0.09, 0.09, 0.09), [Color("ef5350"), Color("ffca28"), Color("66bb6a"), Color("29b6f6"), Color("ec407a")][k % 5])
			_box(Vector3(-1.0, 0.015, 3.5), Vector3(9.0, 0.03, 1.6), Color("43a047"))
			_box(Vector3(-1.0, 0.06, 2.65), Vector3(9.0, 0.12, 0.1), Color("ffffff"))
			_box(Vector3(-1.0, 0.06, 4.35), Vector3(9.0, 0.12, 0.1), Color("ffffff"))
			_box(Vector3(-5.0, 0.035, 3.5), Vector3(0.14, 0.02, 0.14), Color("111111"))
			_box(Vector3(-5.6, 0.9, 3.5), Vector3(0.8, 1.8, 1.0), Color("ffca28"))
			_box(Vector3(-5.6, 2.0, 3.5), Vector3(0.9, 0.5, 1.1), Color("e53935"))
			for bl in 2:
				_box(Vector3(-5.05, 1.4, 3.5), Vector3(0.05, 2.0, 0.22), Color("fafafa"), Basis(Vector3.RIGHT, bl * PI / 2.0 + 0.4))
			_main_light = _light(Vector3(0, 3.8, 0), Color("fff3e0"), 1.3, 14.0)
		"games":
			_walls(Vector3(8, 3.0, 8), Color("efe6d8"), Color("a1887f"))
			_box(Vector3(0, 0.45, 0), Vector3(1.6, 0.06, 1.6), Color("6d4c41"))
			_legs(Vector3(0, 0.45, 0), Vector3(1.6, 0.06, 1.6), Color("5d4037"))
			_box(Vector3(0, 0.49, 0), Vector3(0.8, 0.02, 0.8), Color("fff8e1"))
			for i in 6:
				_box(Vector3(-0.3 + (i % 3) * 0.3, 0.52, -0.2 + int(i / 3) * 0.4), Vector3(0.08, 0.06, 0.08), [Color("e53935"), Color("1e88e5"), Color("43a047")][i % 3])
			_box(Vector3(0.6, 0.5, 0.6), Vector3(0.3, 0.04, 0.4), Color("ffffff"))
			for c in [Vector3(-1.2, 0, 0), Vector3(1.2, 0, 0), Vector3(0, 0, -1.2), Vector3(0, 0, 1.2)]:
				_box(c + Vector3(0, 0.2, 0), Vector3(0.6, 0.4, 0.6), Color("8e24aa"))
			_main_light = _light(Vector3(0, 2.4, 0), Color("ffe0b2"), 1.2, 8.0)
		"gym":
			_walls(Vector3(12, 3.6, 10), Color("cfd8dc"), Color("37474f"))
			_box(Vector3(0, 2.0, -4.88), Vector3(10.0, 2.4, 0.05), Color("b3e5fc"))
			for i in 3:
				var tx := -4.0 + i * 1.6
				_box(Vector3(tx, 0.18, -3.2), Vector3(0.8, 0.36, 1.8), Color("212121"))   # treadmill deck, on the floor
				_box(Vector3(tx, 1.0, -4.0), Vector3(0.7, 0.9, 0.1), Color("424242"))
				for px in [-0.32, 0.32]:
					_box(Vector3(tx + px, 0.78, -3.98), Vector3(0.05, 0.84, 0.05), Color("424242"))   # console posts
			_box(Vector3(3.0, 0.2, -2.5), Vector3(0.5, 0.4, 1.4), Color("212121"))   # weight bench
			_box(Vector3(3.0, 1.2, -2.5), Vector3(1.8, 0.05, 0.05), Color("9e9e9e"))
			for px in [2.45, 3.55]:
				_box(Vector3(px, 0.6, -2.5), Vector3(0.06, 1.2, 0.06), Color("616161"))   # bar rack uprights
			for x in [2.15, 3.85]:
				_box(Vector3(x, 1.2, -2.5), Vector3(0.12, 0.45, 0.45), Color("212121"))
			for i in 6:
				_box(Vector3(-4.5 + i * 0.35, 0.3, 4.4), Vector3(0.2, 0.2, 0.3), Color("616161"))
			for i in 5:
				_box(Vector3(-2.0 + i * 1.0, 0.01, 2.0), Vector3(0.7, 0.02, 1.8), [Color("ef5350"), Color("42a5f5"), Color("66bb6a"), Color("ffca28"), Color("ab47bc")][i])
			_main_light = _light(Vector3(0, 3.2, 0), Color.WHITE, 1.4, 12.0)
		"grey_city":
			# The mainland: rain, grey towers, a bus stop.
			_ground(Color("8a9098"), 80.0)
			_box(Vector3(0, 0.0, -2.0), Vector3(80, 0.02, 7.0), Color("5c6168"))
			var rg := RandomNumberGenerator.new()
			rg.seed = 21
			for i in 12:
				var h := rg.randf_range(14.0, 34.0)
				_box(Vector3(-28.0 + i * 5.2, h / 2.0, 9.0), Vector3(4.8, h, 4.0), Color.from_hsv(0.6, 0.06, rg.randf_range(0.7, 0.85)))
				_box(Vector3(-28.0 + i * 5.2, h / 2.0, -12.0), Vector3(4.8, h * 0.9, 4.0), Color.from_hsv(0.6, 0.05, rg.randf_range(0.62, 0.75)))
			_box(Vector3(2.5, 2.4, 3.0), Vector3(3.2, 0.08, 1.4), Color("37474f"))
			_box(Vector3(2.5, 1.3, 3.65), Vector3(3.2, 2.2, 0.05), Color(0.7, 0.8, 0.9))
			for x in [1.0, 4.0]:
				_box(Vector3(x, 1.2, 3.6), Vector3(0.08, 2.4, 0.08), Color("263238"))
			_main_light = _light(Vector3(2.5, 2.2, 2.2), Color("e3ecf5"), 1.6, 9.0)
			_light(Vector3(-4.0, 4.0, 0.0), Color("ffe0a0"), 1.2, 14.0)
			_box(Vector3(2.5, 0.45, 2.8), Vector3(2.4, 0.08, 0.4), Color("546e7a"))
			_legs(Vector3(2.5, 0.45, 2.8), Vector3(2.4, 0.08, 0.4), Color("37474f"))
			_rain = CPUParticles3D.new()
			_rain.amount = 700
			_rain.lifetime = 0.8
			_rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
			_rain.emission_box_extents = Vector3(14, 1, 14)
			_rain.position = Vector3(0, 9, 0)
			_rain.direction = Vector3(0.1, -1, 0)
			_rain.initial_velocity_min = 18.0
			_rain.initial_velocity_max = 22.0
			var rq2 := QuadMesh.new()
			rq2.size = Vector2(0.03, 0.6)
			var rm2 := StandardMaterial3D.new()
			rm2.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			rm2.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			rm2.albedo_color = Color(0.8, 0.85, 0.95, 0.45)
			rm2.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
			rq2.material = rm2
			_rain.mesh = rq2
			add_child(_rain)
		"ferry":
			_sea(-1.0)
			_box(Vector3(0, -0.4, 0), Vector3(7.0, 1.2, 18.0), Color("eceff1"))
			_box(Vector3(0, 0.22, 0), Vector3(6.6, 0.04, 17.6), Color("90a4ae"))
			for z in range(-8, 9, 2):
				for x in [-3.3, 3.3]:
					_box(Vector3(x, 0.75, z), Vector3(0.06, 1.0, 0.06), Color("eceff1"))
			for x in [-3.3, 3.3]:
				_box(Vector3(x, 1.2, 0), Vector3(0.06, 0.06, 17.6), Color("eceff1"))
			_box(Vector3(0, 1.8, 5.0), Vector3(5.0, 3.2, 5.0), Color("fafafa"))
			_box(Vector3(0, 2.4, 2.48), Vector3(4.0, 1.0, 0.05), Color("4fc3f7"))
			_box(Vector3(0, 4.0, 6.0), Vector3(1.0, 1.4, 1.0), Color("c62828"))
			# The island ahead: green hills, a lighthouse and the town.
			for i in 7:
				_box(Vector3(-40.0 + i * 13.0, 3.0 + (i % 3) * 3.0, -70.0), Vector3(16.0, 8.0 + (i % 3) * 6.0, 10.0), Color("4f7f3a"))
			_box(Vector3(0, 0.5, -64.0), Vector3(90.0, 1.4, 6.0), Color("e3cf9a"))
			_box(Vector3(18.0, 7.0, -62.0), Vector3(1.2, 12.0, 1.2), Color("fafafa"))
			_box(Vector3(18.0, 13.5, -62.0), Vector3(1.6, 1.4, 1.6), Color("e53935"))
			for i in 6:
				_box(Vector3(-12.0 + i * 3.0, 3.0 + (i % 2) * 2.0, -66.0), Vector3(2.4, 6.0 + (i % 2) * 4.0, 2.4), Color.from_hsv(i * 0.15, 0.3, 0.9))
		"plane":
			_walls(Vector3(4.0, 2.4, 14.0), Color("eceff1"), Color("546e7a"))
			for z in range(-5, 6, 1):
				for x in [-1.2, -0.7, 0.7, 1.2]:
					_box(Vector3(x, 0.3, z), Vector3(0.45, 0.6, 0.45), Color("1565c0"))
					_box(Vector3(x, 0.8, z + 0.22), Vector3(0.45, 0.8, 0.08), Color("0d47a1"))
			for z in range(-5, 6, 2):
				_box(Vector3(-1.98, 1.4, z), Vector3(0.05, 0.35, 0.28), Color("90caf9"))
				_box(Vector3(1.98, 1.4, z), Vector3(0.05, 0.35, 0.28), Color("90caf9"))
			_main_light = _light(Vector3(0, 2.1, 0), Color("fff8e1"), 1.1, 10.0)
		"airport":
			_ground(Color("8d9a6e"), 120.0)
			_box(Vector3(0, 0.01, -6.0), Vector3(120.0, 0.02, 12.0), Color("37474f"))
			for x in range(-50, 51, 8):
				_box(Vector3(x, 0.03, -6.0), Vector3(4.0, 0.02, 0.3), Color("ffffff"))
			_box(Vector3(0, 3.0, 14.0), Vector3(30.0, 6.0, 8.0), Color("cfd8dc"))
			_box(Vector3(0, 3.4, 9.95), Vector3(28.0, 3.0, 0.1), Color("4fc3f7"))
			_box(Vector3(12.0, 9.0, 12.0), Vector3(2.4, 12.0, 2.4), Color("eceff1"))
			_box(Vector3(12.0, 15.5, 12.0), Vector3(4.0, 2.0, 4.0), Color("4fc3f7"))
		_:
			_walls(Vector3(8, 3.0, 8), Color("e8e0d0"), Color("a1887f"))
			_main_light = _light(Vector3(0, 2.6, 0), Color.WHITE, 1.2, 9.0)
