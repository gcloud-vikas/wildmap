# Sound effects, all made in code at start-up (no audio files): gunshots,
# punches, car engine, horn, police siren, ambulance, phone ringtone and
# message ping, people talking (babble), splash, birds, waves and party music.
# Sounds are built on a background thread so the game starts straight away.
extends Node

const RATE := 22050
const POOL := 12

const MusicGen = preload("res://scripts/music_gen.gd")
const STATIONS := [["Wildmap FM", "theme"], ["Island Beats", "dance"], ["Sunset Chill", "chill"]]

var main
var volume := 2               # 0 off, 1 low, 2 medium, 3 high
var music_volume := 2
var radio := -1               # car radio station, -1 = off
var music_ok := false
var _mtask := -1
var _mgen := {}
var _menu_music: AudioStreamPlayer
var _radio: AudioStreamPlayer
var streams := {}
var ready_ok := false
var _task := -1
var _gen := {}
var _pool: Array = []
var _next := 0
var _ui: AudioStreamPlayer
var _ui2: AudioStreamPlayer
var _engine: AudioStreamPlayer3D
var _siren: AudioStreamPlayer3D
var _ambulance: AudioStreamPlayer
var _music: AudioStreamPlayer3D
var _waves: AudioStreamPlayer
var _road: AudioStreamPlayer       # tyres on gravel/grass when driving off the road
var _screech: AudioStreamPlayer    # tyres sliding
var _city: AudioStreamPlayer       # distant traffic hum in the city
var _area: AudioStreamPlayer       # quiet music in some places (beach, park, mall front)
var _t := 0.0
var _chat_t := 4.0
var _bird_t := 6.0
var _horn_cd := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	add_to_group("audio")
	_rng.randomize()
	for i in POOL:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 8.0
		p.max_distance = 140.0
		p.attenuation_filter_cutoff_hz = 6000.0
		add_child(p)
		_pool.append(p)
	_ui = AudioStreamPlayer.new()
	add_child(_ui)
	_ui2 = AudioStreamPlayer.new()
	add_child(_ui2)
	_engine = AudioStreamPlayer3D.new()
	_engine.unit_size = 10.0
	add_child(_engine)
	_siren = AudioStreamPlayer3D.new()
	_siren.unit_size = 30.0
	_siren.max_distance = 400.0
	add_child(_siren)
	_ambulance = AudioStreamPlayer.new()
	add_child(_ambulance)
	_music = AudioStreamPlayer3D.new()
	_music.unit_size = 14.0
	_music.max_distance = 120.0
	add_child(_music)
	_waves = AudioStreamPlayer.new()
	add_child(_waves)
	_road = AudioStreamPlayer.new()
	add_child(_road)
	_screech = AudioStreamPlayer.new()
	add_child(_screech)
	_city = AudioStreamPlayer.new()
	add_child(_city)
	_area = AudioStreamPlayer.new()
	add_child(_area)
	_menu_music = AudioStreamPlayer.new()
	add_child(_menu_music)
	_radio = AudioStreamPlayer.new()
	add_child(_radio)
	_task = WorkerThreadPool.add_task(_generate_all, false, "wildmap sounds")


func _mdb() -> float:
	return [-80.0, -16.0, -9.0, -4.0][clampi(music_volume, 0, 3)]


# Car radio: off -> Wildmap FM -> Island Beats -> Sunset Chill -> off.
func next_station() -> void:
	radio += 1
	if radio >= STATIONS.size():
		radio = -1
	_radio.stop()
	if main != null:
		main.ui.toast("Radio off" if radio < 0 else "Radio: %s" % STATIONS[radio][0])


var _scene_mp: AudioStreamPlayer


# Music under a party scene (plays while the game is paused for the scene).
func scene_music(on: bool) -> void:
	if _scene_mp == null:
		_scene_mp = AudioStreamPlayer.new()
		_scene_mp.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(_scene_mp)
	if on and music_ok and music_volume > 0:
		_scene_mp.stream = streams.dance
		_scene_mp.volume_db = _mdb()
		_scene_mp.play(randf() * 10.0)
	else:
		_scene_mp.stop()


func sting() -> void:
	if music_ok and music_volume > 0:
		_ui2.stream = streams.sting
		_ui2.volume_db = _mdb() + 2.0
		_ui2.play()


func _db() -> float:
	return [-80.0, -14.0, -6.0, 0.0][clampi(volume, 0, 3)]


# ---------------------------------------------------------------- playing

func at(name: String, pos: Vector3, db := 0.0, pitch := 1.0) -> void:
	if not ready_ok or volume == 0 or not streams.has(name):
		return
	var p: AudioStreamPlayer3D = _pool[_next]
	_next = (_next + 1) % POOL
	p.stream = streams[name]
	p.global_position = pos
	p.volume_db = _db() + db
	p.pitch_scale = pitch
	p.play()


func ui(name: String, db := 0.0, pitch := 1.0) -> void:
	if not ready_ok or volume == 0 or not streams.has(name):
		return
	# Phone on silent: no ringtone or message tone (you still see the alert).
	if name in ["ring", "notify"] and main != null and main.get("papps") != null and main.papps.silent:
		return
	if name in ["ring", "notify"] and main != null and main.get("papps") != null:
		pitch *= main.papps.tone_pitch(name)
	var p := _ui if not _ui.playing else _ui2
	p.stream = streams[name]
	p.volume_db = _db() + db
	p.pitch_scale = pitch
	p.play()


func talk(pos: Vector3, female: bool, db := -4.0) -> void:
	at("talk_%s%d" % ["f" if female else "m", _rng.randi() % 3], pos, db, _rng.randf_range(0.93, 1.08))


func shot(w: String, pos: Vector3) -> void:
	var n := "shot_pistol"
	if w in ["smg", "rifle"]:
		n = "shot_rifle"
	elif w == "shotgun":
		n = "shot_shotgun"
	at(n, pos, 2.0, _rng.randf_range(0.92, 1.08))


func ambulance() -> void:
	if not ready_ok or volume == 0:
		return
	_ambulance.stream = streams.ambulance
	_ambulance.volume_db = _db() - 6.0
	_ambulance.play()
	get_tree().create_timer(5.0).timeout.connect(func(): _ambulance.stop())


# ---------------------------------------------------------------- every frame

func _process(delta: float) -> void:
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		streams = _gen
		ready_ok = true
		_mtask = WorkerThreadPool.add_task(_generate_music, false, "wildmap music")
	if _mtask >= 0 and WorkerThreadPool.is_task_completed(_mtask):
		WorkerThreadPool.wait_for_task_completion(_mtask)
		_mtask = -1
		for k in _mgen:
			streams[k] = _mgen[k]
		music_ok = true
	_update_menu_music()
	if main != null and main.ui != null and main.ui.consume("radio"):
		next_station()
	_update_radio()
	if not ready_ok or main == null or main.player == null or main.in_menu:
		if _engine.playing:
			_engine.stop()
		return
	var p = main.player
	# Engine of the vehicle you're driving.
	if p.is_driving() and not p.passenger and volume > 0:
		var v = p.vehicle
		var spd: float = absf(v.forward_speed()) if v.has_method("forward_speed") else v.linear_velocity.length()
		if not _engine.playing:
			_engine.stream = streams.engine_heli if v.vtype == "heli" else (streams.engine_bike if v.is_bike else streams.engine)
			_engine.play()
		_engine.global_position = v.global_position
		var thr: float = 1.0 if main.ui.is_held("gas") or main.ui.get_move().y > 0.3 else 0.0
		_engine.pitch_scale = clampf(0.75 + spd / 22.0 + thr * 0.12, 0.6, 2.6)
		_engine.volume_db = _db() - 8.0 + thr * 3.0
		# Tyres: crunch off the road, squeal when sliding.
		if v.get("vtype") != "heli" and v.has_method("forward_speed"):
			var vp: Vector3 = v.global_position
			var off_road: bool = absf(vp.x) > main.world.city_half() + 5.0 or absf(vp.z) > main.world.city_half() + 5.0
			off_road = off_road and not main.terrain.on_road(vp.x, vp.z)
			var dirt: bool = off_road or main.terrain.on_dirt(vp.x, vp.z)
			_loop(_road, "gravel", dirt and spd > 2.0, _db() - 14.0 + clampf(spd / 25.0, 0.0, 1.0) * 8.0, clampf(0.8 + spd / 40.0, 0.8, 1.6))
			var slip: float = absf(v.linear_velocity.dot(v.global_basis.x))
			_loop(_screech, "screech", not dirt and slip > 4.5 and spd > 8.0, _db() - 12.0 + clampf((slip - 4.5) / 6.0, 0.0, 1.0) * 6.0, 1.0)
		# Horn.
		_horn_cd -= delta
		if main.ui.consume("horn") and _horn_cd <= 0.0:
			_horn_cd = 0.4
			at("horn_bike" if v.is_bike else "horn", v.global_position, 2.0)
	elif _engine.playing:
		_engine.stop()
		_loop(_road, "gravel", false, 0.0, 1.0)
		_loop(_screech, "screech", false, 0.0, 1.0)
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.25
	_update_siren(p)
	_update_music(p)
	_update_ambience(p, 0.25)


func _update_siren(p) -> void:
	var wanted: int = main.npcs.wanted if "wanted" in main.npcs else 0
	if wanted <= 0 or volume == 0:
		if _siren.playing:
			_siren.stop()
		return
	# Siren comes from the nearest police officer, or from round the corner.
	var pp: Vector3 = p.global_position
	var src := pp + Vector3(55, 0, 30)
	var bd := 1e9
	for n in main.npcs.npcs():
		if n.kind == "cop" and not n.is_dead():
			var d: float = n.global_position.distance_squared_to(pp)
			if d < bd:
				bd = d
				src = n.global_position + (n.global_position - pp).normalized() * 25.0
	_siren.global_position = src
	_siren.volume_db = _db() - 4.0 + minf(wanted, 3) * 1.5
	if not _siren.playing:
		_siren.stream = streams.siren
		_siren.play()


func _update_menu_music() -> void:
	var want: bool = music_ok and music_volume > 0 and main != null and main.in_menu
	if want and not _menu_music.playing:
		_menu_music.stream = streams.theme
		_menu_music.volume_db = _mdb()
		_menu_music.play()
	elif not want and _menu_music.playing:
		_menu_music.volume_db -= 1.5
		if _menu_music.volume_db < -45.0:
			_menu_music.stop()


func _update_radio() -> void:
	var p = main.player if main != null else null
	var want: bool = music_ok and music_volume > 0 and radio >= 0 and p != null and p.is_driving() and not main.in_menu
	if want:
		var st: AudioStream = streams[STATIONS[radio][1]]
		if _radio.stream != st or not _radio.playing:
			_radio.stream = st
			_radio.play(randf() * 20.0)
		_radio.volume_db = _mdb() - 3.0
	elif _radio.playing:
		_radio.stop()


# Start/stop/adjust a looping sound player.
func _loop(pl: AudioStreamPlayer, sname: String, on: bool, db: float, pitch: float) -> void:
	if on and volume > 0 and streams.has(sname):
		if not pl.playing:
			pl.stream = streams[sname]
			pl.play()
		pl.volume_db = lerpf(pl.volume_db, db, 0.3)
		pl.pitch_scale = pitch
	elif pl.playing:
		pl.volume_db -= 3.0
		if pl.volume_db < -45.0:
			pl.stop()


func _update_music(p) -> void:
	var src = null
	if main.party != null and main.party._built:
		src = main.party.spot
	elif main.interiors.current in ["pub"]:
		src = main.player.global_position + Vector3(4, 1, 0)
	if src == null or music_volume == 0 or radio >= 0 and main.player.is_driving():
		if _music.playing:
			_music.stop()
		return
	if not music_ok:
		return
	_music.global_position = src
	_music.volume_db = _mdb()
	if not _music.playing:
		_music.stream = streams.dance
		_music.play()


func _update_ambience(p, dt: float) -> void:
	var pp: Vector3 = p.global_position
	# City hum (traffic far away) when you're in the city and outside.
	var city_in: bool = maxf(absf(pp.x), absf(pp.z)) < main.world.city_half() + 20.0 and not main.interiors.inside()
	_loop(_city, "city", city_in, _db() - (24.0 if p.is_driving() else 17.0), 1.0)
	# A little music in some places when you're on foot: chill at the beaches
	# and the park, the theme near the mall front.
	var area_song := ""
	if not p.is_driving() and not main.interiors.inside() and music_volume > 0 and music_ok:
		var L = main.landmarks
		if L != null and L.paradise != null and pp.distance_to(L.paradise.pos) < 70.0:
			area_song = "chill"
		elif pp.distance_to(main.world.spawn_point) < 45.0 and main.sky.hour > 8.0 and main.sky.hour < 21.0:
			area_song = "chill"
	if area_song != "":
		if not _area.playing:
			_area.stream = streams[area_song]
			_area.volume_db = -40.0
			_area.play()
		_area.volume_db = lerpf(_area.volume_db, _mdb() - 16.0, 0.2)
	elif _area.playing:
		_area.volume_db -= 2.0
		if _area.volume_db < -45.0:
			_area.stop()
	# People chatting around you.
	_chat_t -= dt
	if _chat_t <= 0.0:
		_chat_t = _rng.randf_range(2.5, 6.0)
		var best = null
		var bd := 18.0 * 18.0
		for n in main.npcs.npcs():
			if n.kind != "cop" and not n.is_dead():
				var d: float = n.global_position.distance_squared_to(pp)
				if d < bd and d > 4.0:
					bd = d
					best = n
		if best != null:
			talk(best.global_position + Vector3.UP * 1.6, best.female, -10.0)
	# Birds outside the city in the daytime.
	var h: float = main.sky.hour
	var in_city: bool = maxf(absf(pp.x), absf(pp.z)) < main.world.city_half() + 40.0
	_bird_t -= dt
	if _bird_t <= 0.0:
		_bird_t = _rng.randf_range(3.0, 9.0)
		if not in_city and h > 6.0 and h < 19.0 and not main.interiors.inside() and not p.is_driving():
			at("bird", pp + Vector3(_rng.randf_range(-15, 15), 6, _rng.randf_range(-15, 15)), -8.0, _rng.randf_range(0.85, 1.2))
	# Waves near the sea.
	var t = main.terrain
	var near_sea := false
	if not main.interiors.inside():
		for o in [Vector2(30, 0), Vector2(-30, 0), Vector2(0, 30), Vector2(0, -30), Vector2.ZERO]:
			if t.is_water(pp.x + o.x, pp.z + o.y):
				near_sea = true
				break
	if near_sea and volume > 0:
		if not _waves.playing:
			_waves.stream = streams.waves
			_waves.play()
		_waves.volume_db = lerpf(_waves.volume_db, _db() - 12.0, 0.3)
	elif _waves.playing:
		_waves.volume_db -= 4.0
		if _waves.volume_db < -50.0:
			_waves.stop()


# ---------------------------------------------------------------- making sounds

# Godot 4.5.1 mixes a looping sound up to AND INCLUDING the sample at
# loop_end, and doesn't pad the data. With loop_end = size it read 2 bytes past
# the buffer; when the buffer ended on a memory page boundary Android killed the
# game (SIGSEGV in the AudioTrack thread, AudioStreamPlaybackWAV::decode_samples
# - the 0.13/0.14 crash). So every buffer gets PAD spare samples after the end:
# the start of the sound again for loops (a seamless wrap), silence otherwise.
const PAD := 8


func _wav(s: PackedFloat32Array, loop := false) -> AudioStreamWAV:
	var n := s.size()
	var b := PackedByteArray()
	b.resize((n + PAD) * 2)
	for i in n + PAD:
		var v: float = s[i] if i < n else (s[(i - n) % n] if loop and n > 0 else 0.0)
		b.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = b
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = n
	return w


func _buf(sec: float) -> PackedFloat32Array:
	var s := PackedFloat32Array()
	s.resize(int(sec * RATE))
	return s


func _generate_all() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 6
	var g := {}
	g.shot_pistol = _wav(_shot(r, 0.45, 22.0, 0.35, 110.0))
	g.shot_rifle = _wav(_shot(r, 0.35, 30.0, 0.5, 90.0))
	g.shot_shotgun = _wav(_shot(r, 0.7, 12.0, 0.25, 70.0))
	g.punch = _wav(_punch(r))
	g.horn = _wav(_horn(415.0, 494.0, 0.55))
	g.horn_bike = _wav(_horn(620.0, 740.0, 0.3))
	g.siren = _wav(_siren_wail(), true)
	g.ambulance = _wav(_hilo(), true)
	g.ring = _wav(_ringtone())
	g.ringback = _wav(_ringback())
	g.notify = _wav(_notify())
	g.engine = _wav(_engine_loop(r, 48.0, 0.5), true)
	g.engine_bike = _wav(_engine_loop(r, 70.0, 0.7), true)
	g.engine_heli = _wav(_rotor(r), true)
	g.splash = _wav(_splash(r))
	g.bird = _wav(_bird(r))
	g.waves = _wav(_waves_loop(r), true)
	g.gravel = _wav(_gravel_loop(r), true)
	g.screech = _wav(_screech_loop(r), true)
	g.city = _wav(_city_loop(r), true)
	g.flush = _wav(_flush(r))
	g.bark = _wav(_bark())
	g.jet = _wav(_jet(r))
	for i in 3:
		g["talk_m%d" % i] = _wav(_babble(r, 115.0 + i * 12.0))
		g["talk_f%d" % i] = _wav(_babble(r, 205.0 + i * 15.0))
	_gen = g


# Never quit while a background job is still building sounds or music: the
# engine would crash (signal 11) freeing things the job is using.
func _exit_tree() -> void:
	for t in [_task, _mtask]:
		if t >= 0:
			WorkerThreadPool.wait_for_task_completion(t)
	_task = -1
	_mtask = -1


func _generate_music() -> void:
	var g := {}
	for st in ["theme", "dance", "chill"]:
		g[st] = _wav16(MusicGen.song(st), true)
	g.sting = _wav16(MusicGen.sting(), false)
	_mgen = g


func _wav16(s: PackedFloat32Array, loop: bool) -> AudioStreamWAV:
	var w := _wav(s, loop)
	w.mix_rate = MusicGen.RATE
	return w


func _shot(r: RandomNumberGenerator, sec: float, decay: float, bright: float, thump: float) -> PackedFloat32Array:
	var s := _buf(sec)
	var lp := 0.0
	for i in s.size():
		var t := float(i) / RATE
		var n := r.randf_range(-1.0, 1.0)
		lp += (n - lp) * (bright if t < 0.02 else bright * 0.4)
		var body := sin(TAU * thump * t * (1.0 - t)) * exp(-t * 28.0)
		var crack := lp * exp(-t * decay)
		s[i] = tanh((crack * 1.6 + body * 0.9) * 1.8) * 0.9
	return s


func _punch(r: RandomNumberGenerator) -> PackedFloat32Array:
	var s := _buf(0.16)
	for i in s.size():
		var t := float(i) / RATE
		s[i] = (sin(TAU * 75.0 * t) * exp(-t * 30.0) + r.randf_range(-1, 1) * exp(-t * 90.0) * 0.4) * 0.8
	return s


func _horn(f1: float, f2: float, sec: float) -> PackedFloat32Array:
	var s := _buf(sec)
	for i in s.size():
		var t := float(i) / RATE
		var env := minf(1.0, t / 0.015) * minf(1.0, (sec - t) / 0.04)
		var v := tanh(sin(TAU * f1 * t) * 2.5) + tanh(sin(TAU * f2 * t) * 2.5)
		s[i] = v * 0.3 * env
	return s


func _siren_wail() -> PackedFloat32Array:
	var s := _buf(4.0)
	var ph := 0.0
	for i in s.size():
		var t := float(i) / RATE
		var f := 975.0 - 425.0 * cos(TAU * t / 2.0)
		ph += f / RATE
		s[i] = tanh(sin(TAU * ph) * 2.0) * 0.45
	return s


func _hilo() -> PackedFloat32Array:
	var s := _buf(2.0)
	var ph := 0.0
	for i in s.size():
		var t := float(i) / RATE
		var f := 960.0 if fmod(t, 1.0) < 0.5 else 770.0
		ph += f / RATE
		s[i] = tanh(sin(TAU * ph) * 1.6) * 0.42
	return s


func _note(s: PackedFloat32Array, start: float, f: float, dur: float, amp: float) -> void:
	var a := int(start * RATE)
	for k in int(dur * RATE):
		if a + k >= s.size():
			return
		var t := float(k) / RATE
		var env := minf(1.0, t / 0.004) * exp(-t * 7.0)
		s[a + k] += (sin(TAU * f * t) + 0.3 * sin(TAU * f * 3.0 * t) * exp(-t * 20.0)) * env * amp


func _ringtone() -> PackedFloat32Array:
	var s := _buf(2.6)
	var mel := [1318.5, 1046.5, 1568.0, 1318.5, 1760.0, 1568.0]
	for rep in 2:
		for i in mel.size():
			_note(s, rep * 1.3 + i * 0.13, mel[i], 0.35, 0.28)
	return s


func _ringback() -> PackedFloat32Array:
	var s := _buf(3.0)
	for i in s.size():
		var t := float(i) / RATE
		if t < 1.0:
			s[i] = (sin(TAU * 400.0 * t) + sin(TAU * 450.0 * t)) * 0.18 * minf(1.0, t / 0.02) * minf(1.0, (1.0 - t) / 0.02)
	return s


func _notify() -> PackedFloat32Array:
	var s := _buf(0.6)
	_note(s, 0.0, 1174.7, 0.4, 0.35)
	_note(s, 0.11, 1760.0, 0.45, 0.35)
	return s


func _engine_loop(r: RandomNumberGenerator, f0: float, grit: float) -> PackedFloat32Array:
	var s := _buf(1.0)
	var lp := 0.0
	for i in s.size():
		var t := float(i) / RATE
		var v := 0.0
		for h in [1, 2, 3, 4, 6]:
			v += sin(TAU * f0 * h * t + h) / h
		var fire := pow(0.5 + 0.5 * sin(TAU * f0 * 0.5 * t), 6.0)
		lp += (r.randf_range(-1, 1) - lp) * 0.15
		s[i] = tanh((v * 0.5 + fire * 0.4 + lp * grit) * 1.4) * 0.5
	return s


func _rotor(r: RandomNumberGenerator) -> PackedFloat32Array:
	var s := _buf(1.0)
	var lp := 0.0
	for i in s.size():
		var t := float(i) / RATE
		lp += (r.randf_range(-1, 1) - lp) * 0.08
		var chop := pow(0.5 + 0.5 * sin(TAU * 17.0 * t), 8.0)
		s[i] = (lp * 2.0 * (0.3 + chop) + sin(TAU * 34.0 * t) * 0.2) * 0.6
	return s


func _flush(r: RandomNumberGenerator) -> PackedFloat32Array:
	var s := _buf(1.8)
	var lp := 0.0
	for i in s.size():
		var t := float(i) / RATE
		var env := smoothstep(0.0, 0.15, t) * (1.0 - smoothstep(0.9, 1.8, t))
		lp += (r.randf_range(-1, 1) - lp) * (0.12 + 0.08 * sin(t * 9.0))
		s[i] = lp * env * 1.6 + sin(TAU * (180.0 - t * 60.0) * t) * 0.04 * env
	return s


func _bark() -> PackedFloat32Array:
	var s := _buf(0.5)
	for i in s.size():
		var t := float(i) / RATE
		var k := t if t < 0.18 else t - 0.26
		if k < 0.0:
			continue
		var env := exp(-k * 18.0) * smoothstep(0.0, 0.01, k)
		var f := 520.0 - k * 900.0
		s[i] = (sin(TAU * f * k) * 0.6 + sin(TAU * f * 2.02 * k) * 0.25 + signf(sin(TAU * f * 0.5 * k)) * 0.15) * env
	return s


func _jet(r: RandomNumberGenerator) -> PackedFloat32Array:
	var s := _buf(4.0)
	var lp := 0.0
	for i in s.size():
		var t := float(i) / RATE
		var env := smoothstep(0.0, 1.5, t) * (1.0 - smoothstep(2.5, 4.0, t))
		lp += (r.randf_range(-1, 1) - lp) * 0.25
		s[i] = (lp * 0.9 + sin(TAU * 2400.0 * t) * 0.05) * env
	return s


func _splash(r: RandomNumberGenerator) -> PackedFloat32Array:
	var s := _buf(0.7)
	var lp := 0.0
	for i in s.size():
		var t := float(i) / RATE
		lp += (r.randf_range(-1, 1) - lp) * lerpf(0.6, 0.08, t / 0.7)
		s[i] = lp * exp(-t * 5.0) * 1.4
	return s


func _bird(r: RandomNumberGenerator) -> PackedFloat32Array:
	var s := _buf(0.6)
	var n := r.randi_range(2, 4)
	for c in n:
		var a := int((c * 0.14) * RATE)
		var ph := 0.0
		for k in int(0.09 * RATE):
			var t := float(k) / RATE
			ph += lerpf(3200.0, 4600.0, sin(t / 0.09 * PI)) / RATE
			if a + k < s.size():
				s[a + k] = sin(TAU * ph) * sin(t / 0.09 * PI) * 0.4
	return s


# Tyres on gravel: crackly filtered noise with little random pops.
func _gravel_loop(r: RandomNumberGenerator) -> PackedFloat32Array:
	var s := _buf(2.0)
	var lp := 0.0
	for i in s.size():
		var n := r.randf_range(-1, 1)
		lp += (n - lp) * 0.35
		var pop := r.randf_range(-1, 1) * 0.8 if r.randf() < 0.004 else 0.0
		s[i] = (n - lp) * 0.35 + pop
	return s


# Tyre squeal: a wobbling high tone with a bit of noise.
func _screech_loop(r: RandomNumberGenerator) -> PackedFloat32Array:
	var s := _buf(1.5)
	var ph := 0.0
	for i in s.size():
		var t := float(i) / RATE
		var f := 1150.0 + sin(TAU * 7.0 * t) * 60.0 + sin(TAU * 1.3 * t) * 40.0
		ph += TAU * f / RATE
		s[i] = sin(ph) * 0.28 + sin(ph * 2.02) * 0.08 + r.randf_range(-1, 1) * 0.06
	return s


# Distant city: low rumble plus the odd far horn-like tone.
func _city_loop(r: RandomNumberGenerator) -> PackedFloat32Array:
	var s := _buf(8.0)
	var lp := 0.0
	var lp2 := 0.0
	for i in s.size():
		var t := float(i) / RATE
		lp += (r.randf_range(-1, 1) - lp) * 0.02
		lp2 += (lp - lp2) * 0.1
		var swell := 0.6 + 0.4 * sin(TAU * t / 8.0)
		s[i] = lp2 * 3.0 * swell
	return s


func _waves_loop(r: RandomNumberGenerator) -> PackedFloat32Array:
	var s := _buf(6.0)
	var lp := 0.0
	var lp2 := 0.0
	for i in s.size():
		var t := float(i) / RATE
		lp += (r.randf_range(-1, 1) - lp) * 0.05
		lp2 += (lp - lp2) * 0.3
		var swell := 0.35 + 0.65 * pow(0.5 - 0.5 * cos(TAU * t / 6.0), 2.0)
		s[i] = lp2 * swell * 2.2
	return s


# Babble that sounds like someone talking in an unknown language: voiced
# syllables shaped by two vowel formants.
func _babble(r: RandomNumberGenerator, f0: float) -> PackedFloat32Array:
	var vowels := [[730.0, 1090.0], [530.0, 1840.0], [270.0, 2290.0], [570.0, 840.0], [300.0, 870.0], [660.0, 1700.0]]
	var s := _buf(1.4)
	var pos := 0
	var b1 := [0.0, 0.0]
	var b2 := [0.0, 0.0]
	while pos < s.size() - 2000:
		var dur := int(r.randf_range(0.09, 0.2) * RATE)
		var vw: Array = vowels[r.randi() % vowels.size()]
		var pitch := f0 * r.randf_range(0.9, 1.15)
		var c1 := _reson(vw[0], 90.0)
		var c2 := _reson(vw[1], 120.0)
		var ph := 0.0
		for k in dur:
			if pos + k >= s.size():
				break
			var x := float(k) / dur
			ph += pitch * (1.0 + 0.1 * (0.5 - x)) / RATE
			var src := (1.0 if fmod(ph, 1.0) < 0.08 else 0.0) + r.randf_range(-0.04, 0.04)
			var y1: float = c1[0] * src + c1[1] * b1[0] + c1[2] * b1[1]
			b1[1] = b1[0]
			b1[0] = y1
			var y2: float = c2[0] * src + c2[1] * b2[0] + c2[2] * b2[1]
			b2[1] = b2[0]
			b2[0] = y2
			s[pos + k] = (y1 + y2 * 0.6) * sin(x * PI) * 0.35
		pos += dur + (int(r.randf_range(0.01, 0.05) * RATE) if r.randf() < 0.8 else int(0.15 * RATE))
	var peak := 0.001
	for v in s:
		peak = maxf(peak, absf(v))
	for i in s.size():
		s[i] = s[i] / peak * 0.6
	return s


func _reson(f: float, bw: float) -> Array:
	var rr := exp(-PI * bw / RATE)
	return [1.0 - rr, 2.0 * rr * cos(TAU * f / RATE), -rr * rr]
