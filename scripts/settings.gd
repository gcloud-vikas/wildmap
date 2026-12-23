# Player settings, stored in user://settings.cfg (separate from the two save files).
extends Node

const CAR = preload("res://scripts/car.gd")
const MB = preload("res://scripts/mesh_builder.gd")

const PATH := "user://settings.cfg"
const QUALITY := ["Low", "Medium", "High", "Ultra"]
const SIZES := ["Small", "Medium", "Large"]

var main
var quality := default_quality()
var cam_sens := 1.0
var invert_y := false
var controls_size := 1
var text_size := 0              # 0 normal, 1 large, 2 extra large
var needs := false              # hunger & energy (off by default)
var show_fps := false
var dev_console := false        # error console; switched in the phone's hidden studio tools
var studio := false             # studio tools unlocked on this device (10 taps on Developer options title)
var drive_buttons := false
var bg_loading := true          # terrain built on background threads
var fuel := false               # vehicles need fuel (off by default)
var sound := 2                  # 0 off .. 3 high
var music := 2
var voices := true              # characters read their lines aloud
var auto_swimwear := false      # change into swimwear in the water (off: use a changing room)       # false = joystick steering, true = left/right + gas/brake buttons


# Shapes: Low = the classic blocks, Medium / High = low-poly shapes,
# Ultra = rounder. Read before the world is built (main._ready).
static func shape_for(q: int) -> int:
	return [0, 1, 1, 2][clampi(q, 0, 3)]


# First run: phones start on Medium, computers on High (exported desktop games
# only: runs from the editor and the tests stay on Medium).
static func default_quality() -> int:
	return 2 if OS.has_feature("pc") and OS.has_feature("template") else 1


# "--quality=N" on the command line (picture tools such as the splash render)
# overrides the saved Graphics setting for that run only.
static func _quality_arg(q: int) -> int:
	for a in OS.get_cmdline_user_args():
		if String(a).begins_with("--quality="):
			return clampi(int(String(a).substr(10)), 0, 3)
	return q


static func early_shape() -> int:
	var cf := ConfigFile.new()
	var q := default_quality()
	if cf.load(PATH) == OK:
		q = int(cf.get_value("game", "quality", q))
	q = _quality_arg(q)
	MB.detail = clampi(q, 0, 3)
	return shape_for(q)


func load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load(PATH) != OK:
		quality = clampi(_quality_arg(quality), 0, 3)
		return
	quality = clampi(_quality_arg(int(cf.get_value("game", "quality", quality))), 0, 3)
	cam_sens = float(cf.get_value("game", "cam_sens", cam_sens))
	invert_y = bool(cf.get_value("game", "invert_y", invert_y))
	controls_size = int(cf.get_value("game", "controls_size", controls_size))
	text_size = int(cf.get_value("game", "text_size", text_size))
	needs = bool(cf.get_value("game", "needs", needs))
	show_fps = bool(cf.get_value("game", "show_fps", show_fps))
	dev_console = bool(cf.get_value("game", "dev_console", dev_console))
	studio = bool(cf.get_value("game", "studio", studio))
	drive_buttons = bool(cf.get_value("game", "drive_buttons", drive_buttons))
	bg_loading = bool(cf.get_value("game", "bg_loading", bg_loading))
	fuel = bool(cf.get_value("game", "fuel", fuel))
	auto_swimwear = bool(cf.get_value("game", "auto_swimwear2", auto_swimwear))
	sound = int(cf.get_value("game", "sound", sound))
	music = int(cf.get_value("game", "music", music))
	voices = bool(cf.get_value("game", "voices", voices))


func save_settings() -> void:
	var cf := ConfigFile.new()
	cf.set_value("game", "quality", quality)
	cf.set_value("game", "cam_sens", cam_sens)
	cf.set_value("game", "invert_y", invert_y)
	cf.set_value("game", "controls_size", controls_size)
	cf.set_value("game", "text_size", text_size)
	cf.set_value("game", "needs", needs)
	cf.set_value("game", "show_fps", show_fps)
	cf.set_value("game", "dev_console", dev_console)
	cf.set_value("game", "studio", studio)
	cf.set_value("game", "drive_buttons", drive_buttons)
	cf.set_value("game", "bg_loading", bg_loading)
	cf.set_value("game", "fuel", fuel)
	cf.set_value("game", "auto_swimwear2", auto_swimwear)
	cf.set_value("game", "sound", sound)
	cf.set_value("game", "music", music)
	cf.set_value("game", "voices", voices)
	cf.save(PATH)


func apply() -> void:
	if main == null:
		return
	if main.get("console") != null:
		main.console.enabled = dev_console
	if main.audio != null:
		main.audio.volume = sound
		main.audio.music_volume = music
	var q2: int = mini(quality, 2)       # Ultra: High's budgets (+ rounder shapes)
	main.sky.sun.directional_shadow_max_distance = [0.0, 50.0, 80.0, 100.0][quality]
	main.sky.shadows_allowed = quality > 0
	var phone: bool = OS.has_feature("mobile") or "--phone" in OS.get_cmdline_user_args()
	main.terrain.VIEW = ([3, 4, 5] if phone else [4, 5, 6])[q2]
	if main.lights != null:
		main.lights.max_lights = [0, 3, 6][q2]
	# Physics: fewer steps on phones, and never pile up steps when a frame is
	# slow (that is what made the game crawl at 3-8 fps and then close).
	Engine.max_physics_steps_per_frame = 2 if phone else 4
	Engine.physics_ticks_per_second = ([30, 40, 60] if phone else [60, 60, 60])[q2]
	Engine.max_fps = 60
	# Phones: no multisampling on Low/Medium (less GPU work, fewer driver problems).
	main.get_viewport().msaa_3d = Viewport.MSAA_DISABLED if phone and quality < 2 else Viewport.MSAA_2X
	main.terrain._last_center = Vector2i(99999, 99999)
	# Shapes changed (blocks <-> low-poly): rebuild the island's chunks; the
	# city and people pick it up on the next start.
	var sh := shape_for(quality)
	var det_changed: bool = MB.detail != quality
	MB.detail = quality
	if sh != MB.shape or (det_changed and sh > 0):
		MB.shape = sh
		if sh > 0:
			preload("res://scripts/model_lib.gd").load_all()
		if main.terrain.has_method("rebuild_all"):
			main.terrain.rebuild_all()
	main.npcs.civ_count = [7, 11, 14][q2]
	main.traffic.count = [6, 9, 14][q2]
	main.get_viewport().scaling_3d_scale = [0.7, 0.85, 1.0][q2]
	main.ui.size_mul = [0.85, 1.0, 1.2][controls_size]
	main.dialog.text_mul = [1.0, 1.15, 1.3][text_size]
	main.ui.drive_buttons = drive_buttons
	main.terrain.threaded = bg_loading
	CAR.fuel_on = fuel


func rows(reopen: Callable) -> Array:
	var r: Array = []
	r.append({"label": "Graphics", "sub": "Low: classic blocks, smoothest on older phones. Ultra: roundest shapes. (The city changes on the next start.)", "value": QUALITY[quality], "call": func():
		quality = (quality + 1) % 4
		_changed(reopen),
		"prev": func():
			quality = (quality + 3) % 4
			_changed(reopen)})
	r.append({"label": "Sound", "value": ["Off", "Low", "Medium", "High"][sound], "call": func():
		sound = (sound + 1) % 4
		_changed(reopen),
		"prev": func():
			sound = (sound + 3) % 4
			_changed(reopen)})
	r.append({"label": "Music", "sub": "Home screen, car radio, clubs", "value": ["Off", "Low", "Medium", "High"][music], "call": func():
		music = (music + 1) % 4
		_changed(reopen),
		"prev": func():
			music = (music + 3) % 4
			_changed(reopen)})
	r.append({"label": "Voices", "sub": "Characters speak their lines (your phone's text-to-speech)", "value": "On" if voices else "Off", "call": func():
		voices = not voices
		_changed(reopen)})
	r.append({"label": "Camera sensitivity", "value": "%.1fx" % cam_sens, "call": func():
		cam_sens = 0.5 if cam_sens >= 2.0 else snappedf(cam_sens + 0.25, 0.25)
		_changed(reopen),
		"prev": func():
			cam_sens = 2.0 if cam_sens <= 0.5 else snappedf(cam_sens - 0.25, 0.25)
			_changed(reopen)})
	r.append({"label": "Invert camera up/down", "value": "On" if invert_y else "Off", "call": func():
		invert_y = not invert_y
		_changed(reopen)})
	r.append({"label": "Text size", "sub": "Menus and messages", "value": ["Normal", "Large", "Extra large"][text_size], "call": func():
		text_size = (text_size + 1) % 3
		_changed(reopen),
		"prev": func():
			text_size = (text_size + 2) % 3
			_changed(reopen)})
	r.append({"label": "Button size", "value": SIZES[controls_size], "call": func():
		controls_size = (controls_size + 1) % 3
		_changed(reopen),
		"prev": func():
			controls_size = (controls_size + 2) % 3
			_changed(reopen)})
	r.append({"label": "Driving controls", "sub": "Joystick, or arrows with gas and brake", "value": "Buttons" if drive_buttons else "Joystick", "call": func():
		drive_buttons = not drive_buttons
		_changed(reopen)})
	r.append({"label": "Hunger & energy", "sub": "When on, you need to eat and sleep", "value": "On" if needs else "Off", "call": func():
		needs = not needs
		_changed(reopen)})
	r.append({"label": "Tutorial", "sub": "Show the beginner tips again", "value": "Play", "call": func():
		main.dialog.close()
		if main.in_menu:
			main.ui.toast("Starts when you're in the game")
		main.tutorial.start()})
	r.append({"label": "Background loading", "sub": "If the game closes by itself, try Off", "value": "On" if bg_loading else "Off", "call": func():
		bg_loading = not bg_loading
		_changed(reopen)})
	r.append({"label": "Copy problem report", "sub": "If the game closes by itself, tap this and paste it to the developer", "call": func(): main.diag.copy_report()})
	r.append({"label": "Swimwear in the water", "sub": "Off: you swim in your clothes; change at any restroom or WC", "value": "On" if auto_swimwear else "Off", "call": func():
		auto_swimwear = not auto_swimwear
		_changed(reopen)})
	r.append({"label": "Fuel", "sub": "When on, vehicles need filling up at fuel stations", "value": "On" if fuel else "Off", "call": func():
		fuel = not fuel
		_changed(reopen)})
	r.append({"label": "Show FPS", "value": "On" if show_fps else "Off", "call": func():
		show_fps = not show_fps
		_changed(reopen)})
	return r


func _changed(reopen: Callable) -> void:
	save_settings()
	apply()
	reopen.call()
