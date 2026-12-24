# Wildmap entry point. Builds the world, player, people, camera, controls,
# phone, sky and saves, and runs cheats.
extends Node3D

const WORLD_SEED := 20261213
const AUTOSAVE_SEC := 40.0
const CAR_SCRIPT = preload("res://scripts/car.gd")
const W = preload("res://scripts/weapons.gd")
const CAR_COLORS := [
	Color("c0392b"), Color("2e86c1"), Color("f1c40f"), Color("27ae60"),
	Color("ecf0f1"), Color("2c3e50"), Color("e67e22"), Color("8e44ad"),
]

var world
var player
var cam_rig
var ui
var phone
var npcs
var fx
var sky
var saves
var terrain
var water
var collection
var nav
var dialog
var menu
var settings
var avatar
var life
var places
var traffic
var boards
var lights
var console           # developer console (testing builds)
var diag
var interiors
var profile
var text_input
var story
var maker                        # Mission Maker (your own missions)
var people
var net
var audio
var voice
var cutscene
var party
var papps
var weekend
var landmarks
var ads
var tutorial
var wildlife
var jobs
var logo_texture: Texture2D
var in_menu := false
var dev_unlocked := false      # phone developer options found
var cheat_apps := false        # cheat apps installed on the phone
var avatar_preview := false
var money := 100
var play_time := 0.0
var game_day: int:
	get:
		return sky.day if sky != null else 1
var cheats := {}
var _autosave_t := 0.0
var _spawned_cars: Array = []


var _ld = null      # the loading screen while the world is built (players only)


func _wants_loading_screen() -> bool:
	if DisplayServer.get_name() == "headless":
		return false
	for a in OS.get_cmdline_user_args():
		if String(a).begins_with("--"):
			return false      # tests, tools and picture runs start in one go
	return true


# Shows how far along the build is and lets one frame draw (players only).
func _load_step(p: float, what: String) -> void:
	if _ld == null:
		return
	_ld.step(p, what)
	await get_tree().process_frame
	await get_tree().process_frame


func _ready() -> void:
	# A real loading screen for players: the world is built in steps with a
	# frame drawn between them, so the bar moves. Tests and tools build it in
	# one go as before (no loading screen, nothing waits).
	if _wants_loading_screen():
		_ld = preload("res://scripts/loading_screen.gd").new()
		add_child(_ld)
		process_mode = Node.PROCESS_MODE_DISABLED      # nothing runs until it's all built
	await _load_step(0.02, "Building the city")
	sky = preload("res://scripts/sky_weather.gd").new()
	sky.main = self
	add_child(sky)
	sky.setup(self)

	saves = preload("res://scripts/save_system.gd").new()
	add_child(saves)

	# Blocks or low-poly shapes, from Settings > Graphics (before anything is built).
	preload("res://scripts/mesh_builder.gd").shape = preload("res://scripts/settings.gd").early_shape()
	if preload("res://scripts/mesh_builder.gd").shape > 0:
		preload("res://scripts/model_lib.gd").load_all()      # ready-made trees, rocks... (before chunks build)
	world = preload("res://scripts/city_gen.gd").new()
	world.name = "World"
	world.seed_value = WORLD_SEED
	add_child(world)
	world.generate()
	sky._apply()
	await _load_step(0.12, "Shaping the island")

	terrain = preload("res://scripts/terrain.gd").new()
	terrain.name = "Terrain"
	terrain.main = self
	terrain.city_half = world.city_half()
	add_child(terrain)
	terrain.setup()
	await _load_step(0.38, "Parking the cars")
	water = preload("res://scripts/water.gd").new()
	add_child(water)
	collection = preload("res://scripts/collection.gd").new()
	collection.main = self
	collection.terrain = terrain
	collection.world = world
	add_child(collection)
	collection.setup()
	nav = preload("res://scripts/nav.gd").new()
	nav.main = self
	add_child(nav)

	var rng := RandomNumberGenerator.new()
	rng.seed = WORLD_SEED + 7
	var types := ["sedan", "sedan", "sedan", "taxi", "van", "sports", "convertible", "bike", "dirtbike"]
	for ci in world.car_spawns.size():
		var t: Transform3D = world.car_spawns[ci]
		var car = CAR_SCRIPT.new()
		car.vtype = types[rng.randi() % types.size()]
		if ci in world.police_cars:
			car.vtype = "police"
		car.body_color = CAR_COLORS[rng.randi() % CAR_COLORS.size()]
		add_child(car)
		car.global_transform = t

	fx = preload("res://scripts/fx.gd").new()
	add_child(fx)

	var layer := CanvasLayer.new()
	add_child(layer)
	ui = preload("res://scripts/touch_ui.gd").new()
	layer.add_child(ui)
	phone = preload("res://scripts/phone_ui.gd").new()
	phone.main = self
	layer.add_child(phone)
	dialog = preload("res://scripts/dialog_ui.gd").new()
	dialog.main = self
	dialog.process_mode = Node.PROCESS_MODE_ALWAYS
	layer.add_child(dialog)
	text_input = preload("res://scripts/text_input.gd").new()
	text_input.process_mode = Node.PROCESS_MODE_ALWAYS
	layer.add_child(text_input)
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	if ResourceLoader.exists("res://branding/logo_wide.png"):
		logo_texture = load("res://branding/logo_wide.png")

	player = preload("res://scripts/player.gd").new()
	player.name = "Player"
	add_child(player)
	cam_rig = preload("res://scripts/camera_rig.gd").new()
	add_child(cam_rig)
	cam_rig.ui = ui
	player.ui = ui
	player.cam = cam_rig
	player.world = world
	player.main = self
	ui.player = player
	ui.main = self

	npcs = preload("res://scripts/npc_manager.gd").new()
	npcs.main = self
	npcs.world = world
	npcs.player = player
	add_child(npcs)

	settings = preload("res://scripts/settings.gd").new()
	settings.main = self
	add_child(settings)
	avatar = preload("res://scripts/avatar.gd").new()
	avatar.main = self
	add_child(avatar)
	life = preload("res://scripts/life.gd").new()
	life.main = self
	add_child(life)
	profile = preload("res://scripts/profile.gd").new()
	profile.main = self
	add_child(profile)
	console = preload("res://scripts/dev_console.gd").new()
	console.main = self
	add_child(console)
	diag = preload("res://scripts/diag.gd").new()
	diag.main = self
	saves.diag = diag
	add_child(diag)
	boards = preload("res://scripts/boards.gd").new()
	boards.main = self
	add_child(boards)
	lights = preload("res://scripts/lights.gd").new()
	lights.main = self
	add_child(lights)
	traffic = preload("res://scripts/traffic.gd").new()
	traffic.main = self
	add_child(traffic)
	cutscene = preload("res://scripts/cutscene.gd").new()
	cutscene.name = "Cutscene"
	cutscene.main = self
	add_child(cutscene)
	voice = preload("res://scripts/voice.gd").new()
	voice.main = self
	add_child(voice)
	audio = preload("res://scripts/audio.gd").new()
	audio.name = "Audio"
	audio.main = self
	add_child(audio)
	party = preload("res://scripts/beach_party.gd").new()
	party.name = "BeachParty"
	party.main = self
	add_child(party)
	tutorial = preload("res://scripts/tutorial.gd").new()
	tutorial.name = "Tutorial"
	tutorial.main = self
	add_child(tutorial)
	landmarks = preload("res://scripts/landmarks.gd").new()
	landmarks.name = "Landmarks"
	landmarks.main = self
	add_child(landmarks)
	wildlife = preload("res://scripts/wildlife.gd").new()
	wildlife.name = "Wildlife"
	wildlife.main = self
	add_child(wildlife)
	papps = preload("res://scripts/phone_apps.gd").new()
	papps.name = "PhoneApps"
	papps.main = self
	add_child(papps)
	weekend = preload("res://scripts/weekend.gd").new()
	weekend.name = "Weekend"
	weekend.main = self
	add_child(weekend)
	net = preload("res://scripts/net.gd").new()
	net.name = "Net"
	net.main = self
	add_child(net)
	people = preload("res://scripts/people.gd").new()
	people.main = self
	add_child(people)
	story = preload("res://scripts/story.gd").new()
	story.main = self
	add_child(story)
	interiors = preload("res://scripts/interiors.gd").new()
	interiors.main = self
	add_child(interiors)
	places = preload("res://scripts/places.gd").new()
	places.main = self
	add_child(places)
	jobs = preload("res://scripts/jobs.gd").new()
	jobs.main = self
	add_child(jobs)
	menu = preload("res://scripts/menu.gd").new()
	menu.main = self
	menu.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(menu)
	if _ld != null:
		# (built but held still until the loading is done)
		menu.process_mode = Node.PROCESS_MODE_DISABLED
		layer.process_mode = Node.PROCESS_MODE_DISABLED
	await _load_step(0.45, "Opening the shops")

	player.global_position = world.spawn_point
	cam_rig.set_target(player)
	terrain.focus = player
	water.follow = cam_rig
	_setup_fixed_vehicles()
	nav.setup()
	boards.setup()
	interiors.setup()
	await _load_step(0.5, "Moving people in")
	life.setup()
	await _load_step(0.82, "Writing the stories")
	life.add_boards()
	places.setup()
	people.setup()
	story.setup()
	maker = preload("res://scripts/mission_maker.gd").new()
	maker.setup(self)
	party.setup()
	landmarks.setup()
	ads = preload("res://scripts/ads.gd").new()
	ads.name = "Ads"
	ads.main = self
	add_child(ads)
	ads.setup()
	traffic.setup()
	lights.setup()
	jobs.setup()
	settings.load_settings()
	settings.apply()
	# Pre-built terrain (made at export time by tools/bake_world): checked against
	# the generator now that every system has added its flat pads.
	await _load_step(0.92, "Planting the trees")
	if not "--no-bake" in OS.get_cmdline_user_args():
		terrain.load_baked()
	await _load_step(0.97, "Waking everyone up")
	npcs.prewarm(player.global_position)
	if _ld != null:
		menu.process_mode = Node.PROCESS_MODE_ALWAYS
		layer.process_mode = Node.PROCESS_MODE_ALWAYS
		process_mode = Node.PROCESS_MODE_INHERIT
		_ld.finish()
		_ld = null

	var args := OS.get_cmdline_user_args()
	var testing := false
	for a in ["--test", "--shots", "--world-shots", "--vehicle-shots", "--mapshot", "--navdbg", "--splash-scene", "--soak", "--mp-host", "--mp-join", "--perf", "--fix-shots", "--hud-shot", "--scene-shots", "--nanscan", "--lineup", "--flip"]:
		if a in args:
			testing = true
	for a in args:
		if String(a).begins_with("--tscript="):
			testing = true
	if testing:
		_load_or_spawn()
		terrain.ensure_loaded(player.global_position)
	else:
		terrain.ensure_loaded(Vector3.ZERO)
		menu.show_home()
	if "--menu-shots" in args:
		var mshot = load("res://tests/menu_shots.gd").new()
		mshot.main = self
		mshot.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(mshot)
	if "--splash-scene" in args:
		var ss = load("res://tests/splash_scene.gd").new()
		ss.main = self
		add_child(ss)
	if "--mp-host" in args or "--mp-join" in args:
		var mp = load("res://tests/mp_test.gd").new()
		mp.main = self
		mp.role = "host" if "--mp-host" in args else "join"
		profile.player_name = "Host" if mp.role == "host" else "Guest"
		add_child(mp)
	if "--scene-shots" in args:
		var ss = load("res://tests/scene_shots.gd").new()
		ss.main = self
		add_child(ss)
	if "--hud-shot" in args:
		var hs = load("res://tests/hud_shot.gd").new()
		hs.main = self
		add_child(hs)
	if "--fix-shots" in args:
		var fs = load("res://tests/fix_shots.gd").new()
		fs.main = self
		add_child(fs)
	if "--flip" in args:
		var fl = load("res://tests/flip_test.gd").new()
		fl.main = self
		add_child(fl)
	if "--lineup" in args:
		var lu = load("res://tests/lineup.gd").new()
		lu.main = self
		add_child(lu)
	for a in args:
		# --tscript=name runs res://tests/<name>.gd (screenshot and check scripts).
		if String(a).begins_with("--tscript="):
			var ts = load("res://tests/%s.gd" % String(a).substr(10)).new()
			ts.main = self
			ts.process_mode = Node.PROCESS_MODE_ALWAYS
			add_child(ts)
	if "--nanscan" in args:
		var ns = load("res://tests/nan_scan.gd").new()
		ns.main = self
		ns.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(ns)
	if "--perf" in args:
		var pf = load("res://tests/perf.gd").new()
		pf.main = self
		add_child(pf)
	if "--soak" in args:
		var sk = load("res://tests/soak.gd").new()
		sk.main = self
		add_child(sk)
		cheats["god"] = true
	if "--navdbg" in args:
		var nd = load("res://tests/navdbg.gd").new()
		nd.main = self
		add_child(nd)
	var vi := args.find("--vehicle-shots")
	if vi != -1:
		var vs = load("res://tests/vehicle_shots.gd").new()
		vs.main = self
		if vi + 1 < args.size():
			vs.out_dir = args[vi + 1]
		add_child(vs)
	var wi := args.find("--world-shots")
	if wi != -1:
		var ws = load("res://tests/world_shots.gd").new()
		ws.main = self
		if wi + 1 < args.size():
			ws.out_dir = args[wi + 1]
		add_child(ws)
	if "--mapshot" in args:
		var ms = load("res://tests/mapshot.gd").new()
		ms.main = self
		add_child(ms)
	if "--test" in args:
		var t = load("res://tests/auto_test.gd").new()
		t.main = self
		add_child(t)
	var si := args.find("--shots")
	if si != -1:
		var sh = load("res://tests/screenshots.gd").new()
		sh.main = self
		if si + 1 < args.size():
			sh.out_dir = args[si + 1]
		add_child(sh)


# ---------------------------------------------------------------- saves

func _load_or_spawn() -> void:
	var d = saves.load_game()
	player.global_position = world.spawn_point
	if d == null:
		return
	apply_save(d)


func apply_save(d: Dictionary) -> void:
	reset_state()
	var p = d.get("pos", null)
	if p is Array and p.size() == 3:
		var v := Vector3(p[0], p[1], p[2])
		if v.y > -5.0:
			player.global_position = v + Vector3.UP * 0.3
	player.facing = float(d.get("facing", 0.0))
	cam_rig.yaw = player.facing
	money = int(d.get("money", 100))
	play_time = float(d.get("play_time", 0.0))
	sky.day = int(d.get("day", 1))
	player.health = clampf(float(d.get("health", 100.0)), 1.0, 100.0)
	player.armor = clampf(float(d.get("armor", 0.0)), 0.0, 100.0)
	var am = d.get("ammo", null)
	if am is Dictionary:
		player.ammo = {}
		for k in am:
			if W.DATA.has(k):
				player.ammo[k] = int(am[k])
		player.ammo["fist"] = -1
	var wpn: String = d.get("weapon", "fist")
	player.weapon = wpn if player.ammo.has(wpn) else "fist"
	player.human.set_held(player.weapon)
	var ch = d.get("cheats", null)
	if ch is Dictionary:
		for k in ch:
			cheats[k] = bool(ch[k])
	var fl = d.get("collection", null)
	if fl is Array:
		for id in fl:
			if collection.info(String(id)).size() > 0 and not collection.is_found(String(id)):
				collection.found.append(String(id))
	sky.hour = float(d.get("hour", 13.0))
	sky.set_weather(String(d.get("weather", "clear")))
	avatar.from_save(d.get("look", null))
	profile.from_save(d.get("profile", null))
	dev_unlocked = bool(d.get("dev", false))
	cheat_apps = bool(d.get("cheat_apps", false))
	life.from_save(d.get("life", null))
	places.from_save(d.get("places", null))
	people.from_save(d.get("people", null))
	papps.from_save(d.get("phone", null))
	weekend.from_save(d.get("weekend", null))
	net.from_save(d.get("net", null))
	story.from_save(d.get("story", null))


# Fresh state for a new game (or before loading a save).
func reset_state() -> void:
	money = 100
	play_time = 0.0
	sky.day = 1
	cheats = {}
	dev_unlocked = false
	cheat_apps = false
	collection.found.clear()
	player.health = 100.0
	player.armor = 0.0
	player.ammo = {"fist": -1}
	player.weapon = "fist"
	player.human.set_held("fist")
	npcs.set_wanted(0)
	jobs.stop("")
	nav.clear_destination()
	life.reset()
	places.reset()
	people.reset()
	papps.reset()
	weekend.reset()
	story.reset()
	if interiors.inside():
		interiors._clear()
		interiors.current = ""
	sky.set_hour(9.0)
	sky.day = 1
	sky.set_weather("clear")


# ---------------------------------------------------------------- menus

func enter_menu() -> void:
	in_menu = true
	get_tree().paused = false
	if player.is_driving():
		player._exit_vehicle()
	if phone.open:
		phone.hide_phone()
	ui.visible = false
	player.set_physics_process(false)
	cam_rig.set_target(null)
	cam_rig.arm.spring_length = 0.0
	terrain.focus = cam_rig


func exit_menu() -> void:
	menu.home_active = false
	in_menu = false
	ui.visible = true
	ui.blocked = false
	player.set_physics_process(true)
	cam_rig.set_target(player)
	cam_rig.yaw = player.facing
	terrain.focus = player
	terrain.ensure_loaded(player.global_position)
	_autosave_t = 0.0


func start_from_save(d: Dictionary) -> void:
	apply_save(d)
	terrain.ensure_loaded(player.global_position)
	player.revive_at(player.global_position)
	player.health = clampf(float(d.get("health", 100.0)), 1.0, 100.0)
	exit_menu()
	ui.toast("Welcome back")


func new_game() -> void:
	menu.home_active = false
	diag.log_event("new game")
	reset_state()
	avatar.reset()
	profile.reset()
	player.revive_at(world.spawn_point)
	player.facing = PI
	_new_game_profile()


# New game steps, with Back between them: your profile -> your look.
func _new_game_profile() -> void:
	profile.open_setup(_new_game_look)


func _new_game_look() -> void:
	avatar.open("Create your character", 0, func():
		exit_menu()
		ui.toast("Welcome to Wildmap, %s!" % profile.player_name)
		if story != null:
			story.on_new_game(), "all", _new_game_profile)


# Close-up camera on the player while editing the avatar.
func preview_avatar(on: bool) -> void:
	avatar_preview = on
	if on:
		ui.visible = false
		player.set_physics_process(false)
		player.velocity = Vector3.ZERO
		player.human.mode = "idle"
		cam_rig.set_target(null)
		cam_rig.arm.spring_length = 0.0
		# The fitting stage: a plain, evenly lit studio high above where you are
		# (the world around you stays loaded), so what you try on, your tattoos
		# and your face are always seen clearly, whatever the room or the hour.
		if not _on_stage:
			_stage_home = player.global_position
			_stage_facing = player.facing
			_on_stage = true
		var base := _stage_home + Vector3.UP * STAGE_UP
		_stage_at(base)
		player.global_position = base
		player.facing = 0.0
		player.human.rotation.y = 0.0
		_frame_preview()
	else:
		_unhide_between()
		_preview_focus = {}
		if _on_stage:
			_on_stage = false
			player.global_position = _stage_home
			player.facing = _stage_facing
			player.human.rotation.y = player.facing
			if _stage != null:
				_stage.visible = false
	if not on and not in_menu:
		cam_rig.cam.fov = 70.0
		ui.visible = true
		player.set_physics_process(true)
		cam_rig.set_target(player)


const STAGE_UP := 600.0
var _stage: Node3D
var _on_stage := false
var _stage_home := Vector3.ZERO
var _stage_facing := 0.0
var _preview_focus := {}       # {"bone": name, "h": metres of view} for a close-up


func _stage_at(base: Vector3) -> void:
	if _stage == null:
		_stage = Node3D.new()
		_stage.name = "FittingStage"
		add_child(_stage)
		# floor: a soft grey disc, and a backdrop all round (inside of a dome)
		var fl := MeshInstance3D.new()
		var cy := CylinderMesh.new()
		cy.top_radius = 3.0
		cy.bottom_radius = 3.0
		cy.height = 0.04
		fl.mesh = cy
		var fm := StandardMaterial3D.new()
		fm.albedo_color = Color("c9ced6")
		fm.roughness = 0.95
		fl.material_override = fm
		fl.position = Vector3(0, -0.02, 0)
		_stage.add_child(fl)
		var dome := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = 6.0
		sp.height = 12.0
		sp.flip_faces = true
		dome.mesh = sp
		var dm := StandardMaterial3D.new()
		dm.albedo_color = Color("e3e7ed")
		dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		dome.material_override = dm
		dome.position = Vector3(0, 1.0, 0)
		dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_stage.add_child(dome)
		# key light front-left, fill front-right, a rim light behind
		for l in [[Vector3(-1.6, 2.4, -2.4), 2.6, 7.0], [Vector3(1.9, 1.6, -2.2), 1.3, 7.0], [Vector3(0.4, 2.6, 2.0), 1.6, 6.0]]:
			var o := OmniLight3D.new()
			o.position = l[0]
			o.light_energy = l[1]
			o.omni_range = l[2]
			o.omni_attenuation = 0.6
			o.light_color = Color(1.0, 0.97, 0.93)
			_stage.add_child(o)
	_stage.global_position = base
	_stage.visible = true


# Puts the preview camera on you: the whole of you, or a close-up of one part
# (_preview_focus), in the part of the screen beside the menu on the left.
func _frame_preview() -> void:
	var f: Vector3 = player.facing_dir()
	var fov := 34.0
	var target: Vector3 = player.global_position + Vector3.UP * 0.92
	var view_h := 2.12
	if not _preview_focus.is_empty():
		target = player.human.bone_world(String(_preview_focus.bone)) + Vector3.UP * float(_preview_focus.get("off", 0.0))
		view_h = float(_preview_focus.get("h", 0.6))
	var dist: float = view_h * 0.5 / tan(deg_to_rad(fov * 0.5))
	var vs: Vector2 = get_viewport().get_visible_rect().size
	var aspect: float = vs.x / maxf(vs.y, 1.0)
	# the menu covers the left part (about 510 px at the dialog's scale)
	var panel: float = clampf(510.0 * (dialog._s() if dialog.has_method("_s") else 1.0) / maxf(vs.x, 1.0), 0.0, 0.6)
	var ndc: float = 2.0 * (panel + (1.0 - panel) * 0.5) - 1.0
	var half_w: float = tan(deg_to_rad(fov * 0.5)) * aspect
	var look := -f
	var cam_right := look.cross(Vector3.UP).normalized()
	var cam_pos: Vector3 = target + f * dist - cam_right * (ndc * half_w * dist)
	cam_rig.cam.fov = fov
	cam_rig.global_position = cam_pos
	cam_rig.look_at(cam_pos + look)


# Where you really are in the world: on the fitting stage that's the spot you
# left (so people, traffic and the land around you stay as they are).
func world_pos() -> Vector3:
	return _stage_home if _on_stage else player.global_position


# A close-up on part of you (tattoos), or back to all of you ({}).
func preview_focus(focus: Dictionary) -> void:
	_preview_focus = focus
	if avatar_preview:
		_frame_preview()


# Dragging on yourself (beside the menu) turns you round.
func preview_turn(dx: float) -> void:
	if avatar_preview and player != null and player.human != null:
		player.human.rotation.y += dx * 0.012


# Trying clothes on: anyone (a shopkeeper, a mannequin, a shopper) standing
# between the camera and you is hidden while you look, so you see yourself.
var _preview_hidden: Array = []


func _hide_between(from: Vector3, to: Vector3) -> void:
	_unhide_between()
	var a2 := Vector2(from.x, from.z)
	var b2 := Vector2(to.x, to.z)
	for n in get_tree().root.find_children("*", "Node3D", true, false):
		if n == player.human or not n.visible or not n.has_method("animate") or not n.has_method("build"):
			continue
		var p: Vector3 = n.global_position
		if absf(p.y - to.y) > 3.0:
			continue
		var q := Geometry2D.get_closest_point_to_segment(Vector2(p.x, p.z), a2, b2)
		if q.distance_to(Vector2(p.x, p.z)) < 0.9 and q.distance_to(b2) > 0.4:
			n.visible = false
			_preview_hidden.append(n)


func _unhide_between() -> void:
	for n in _preview_hidden:
		if is_instance_valid(n):
			n.visible = true
	_preview_hidden.clear()


func save_now(show := true) -> bool:
	var pos: Vector3 = player.global_position
	if interiors.inside():
		pos = interiors.outside_pos()
	if player.is_driving():
		pos = player.vehicle.global_position + Vector3.UP * 1.0
	if player.is_dead():
		pos = world.hospital_point
	var ok: bool = saves.save_game({
		"pos": [pos.x, pos.y, pos.z],
		"facing": player.facing,
		"money": money,
		"play_time": play_time,
		"day": sky.day,
		"health": player.health,
		"armor": player.armor,
		"ammo": player.ammo,
		"weapon": player.weapon,
		"cheats": cheats,
		"hour": sky.hour,
		"weather": sky.weather,
		"collection": collection.found,
		"look": avatar.to_save(),
		"profile": profile.to_save(),
		"dev": dev_unlocked,
		"cheat_apps": cheat_apps,
		"life": life.to_save(),
		"places": places.to_save(),
		"people": people.to_save(),
		"phone": papps.to_save(),
		"weekend": weekend.to_save(),
		"net": net.to_save(),
		"story": story.to_save(),
	})
	if show:
		ui.toast("Game saved" if ok else "Save failed")
	return ok


# ---------------------------------------------------------------- game events

func player_died() -> void:
	var fee := mini(money, 50 + int(money * 0.05))
	money -= fee
	# Taken down by the police with 2+ stars: a night in the cell first.
	var busted: bool = npcs.wanted >= 2
	npcs.reset_after_death()
	if busted:
		var fine := mini(money, 100)
		money -= fine
		player.revive_at(world.police_point)
		life.hunger = maxf(life.hunger, 60.0)
		people.scene("cell", "", [])
		cam_rig.set_target(player)
		ui.toast("Busted! A night in the cell  -%d vix" % (fee + fine))
		return
	player.revive_at(world.hospital_point)
	# The hospital fed you: no waking up starving.
	life.hunger = maxf(life.hunger, 70.0)
	life.energy = maxf(life.energy, 60.0)
	audio.ambulance()
	people.scene("hospital", "", [])
	cam_rig.set_target(player)
	ui.toast("You woke up at the hospital  -%d vix" % fee)


func on_chunk_built(_k: Vector2i, _node: Node3D, _col: bool) -> void:
	pass


const HELI_SCRIPT = preload("res://scripts/heli.gd")
var _fixed: Array = []        # vehicles that live at fixed spots (helipads, village bikes)
var _fixed_t := 0.0


func _setup_fixed_vehicles() -> void:
	for hp in world.helipads:
		_fixed.append({"type": "heli", "pos": hp, "yaw": 0.0, "node": null})
	for v in terrain.villages:
		var vp: Vector2 = v.pos
		if v.kind in ["town", "port", "ski_lodge"]:
			var hx := vp.x - 60.0
			var hz := vp.y - 60.0
			if v.kind == "port":
				hx = vp.x - (v.sea as Vector2).x * 90.0
				hz = vp.y - (v.sea as Vector2).y * 90.0
			_fixed.append({"type": "heli", "pos": Vector3(hx, terrain.height(hx, hz) + 0.2, hz), "yaw": 0.0, "node": null})
		var bx := vp.x + 12.0
		var bz := vp.y + 12.0
		_fixed.append({"type": "dirtbike" if v.biome in ["desert", "forest", "snow"] else "bike", "pos": Vector3(bx, terrain.height(bx, bz) + 0.5, bz), "yaw": 1.0, "node": null})


func _update_fixed_vehicles(delta: float) -> void:
	_fixed_t += delta
	if _fixed_t < 0.5:
		return
	_fixed_t = 0.0
	var pp: Vector3 = player.global_position
	for f in _fixed:
		var n = f.node
		if n != null and not is_instance_valid(n):
			f.node = null
			n = null
		if n != null:
			if n.driver == null and n.global_position.distance_to(pp) > 450.0:
				n.queue_free()
				f.node = null
			continue
		var pos: Vector3 = f.pos
		var in_city: bool = absf(pos.x) < world.city_half() and absf(pos.z) < world.city_half()
		if pos.distance_to(pp) < 160.0 and (in_city or terrain.has_collision_at(pos)):
			var v = HELI_SCRIPT.new() if f.type == "heli" else CAR_SCRIPT.new()
			v.vtype = f.type
			if f.type != "heli":
				v.body_color = CAR_COLORS[randi() % CAR_COLORS.size()]
			add_child(v)
			v.global_transform = Transform3D(Basis(Vector3.UP, f.yaw), pos + Vector3.UP * 0.3)
			f.node = v


func spawn_vehicle(vtype: String) -> void:
	if player.is_driving() or player.is_dead():
		return
	var car = HELI_SCRIPT.new() if vtype == "heli" else CAR_SCRIPT.new()
	car.vtype = vtype
	if vtype != "heli":
		car.body_color = CAR_COLORS[randi() % CAR_COLORS.size()]
	add_child(car)
	var f: Vector3 = cam_rig.forward_flat()
	var pos: Vector3 = player.global_position + f * (9.0 if vtype == "heli" else 5.0) + Vector3.UP * 0.6
	# Park it sideways in front of the player.
	var heading := Vector3(f.z, 0, -f.x)
	car.global_transform = Transform3D(Basis.looking_at(-heading, Vector3.UP), pos)
	_spawned_cars.append(car)
	while _spawned_cars.size() > 4:
		var old = _spawned_cars.pop_front()
		if is_instance_valid(old) and old.driver == null:
			old.queue_free()
	ui.toast("%s delivered" % ("Helicopter" if vtype == "heli" else CAR_SCRIPT.TYPES[vtype].name))


func teleport(pos: Vector3, notify := false) -> void:
	if interiors != null and interiors.inside():
		interiors._clear()
		interiors.current = ""
	if player.is_driving():
		player._exit_vehicle()
	terrain.ensure_loaded(pos)
	var q := PhysicsRayQueryParameters3D.create(Vector3(pos.x, 900.0, pos.z), Vector3(pos.x, -40.0, pos.z))
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	var y: float = r.position.y + 0.2 if not r.is_empty() else terrain.ground_height(pos.x, pos.z) + 0.5
	var target := Vector3(pos.x, y, pos.z)
	if player.is_dead():
		player.revive_at(target)
	player.global_position = target
	player.velocity = Vector3.ZERO
	cam_rig.set_target(player)
	if notify:
		ui.toast("Teleported")


func set_cheat_apps(on: bool) -> void:
	cheat_apps = on
	if not on:
		# Removing the apps switches every cheat off.
		for k in cheats.keys():
			cheats[k] = false
		Engine.time_scale = 1.0


func set_cheat(id: String, on: bool) -> void:
	cheats[id] = on
	if id == "never_wanted" and on:
		npcs.set_wanted(0)


func run_cheat(id: String) -> void:
	match id:
		"all_weapons":
			for w in W.ORDER:
				player.give_weapon(w, int(W.DATA[w].get("pickup", 0)) * 4)
		"full_ammo":
			for w in player.ammo:
				if player.ammo[w] >= 0:
					player.ammo[w] = maxi(player.ammo[w], 300)
		"heal":
			player.health = 100.0
			player.armor = 100.0
		"money":
			money += 10000
		"time_morning":
			sky.set_hour(7.0)
		"time_noon":
			sky.set_hour(12.5)
		"time_evening":
			sky.set_hour(18.5)
		"time_night":
			sky.set_hour(0.5)
		"weather_clear":
			sky.set_weather("clear")
		"weather_rain":
			sky.set_weather("rain")
		"weather_fog":
			sky.set_weather("fog")
		"clear_wanted":
			npcs.set_wanted(0)
		"raise_wanted":
			npcs.set_wanted(npcs.wanted + 1)
		"mission_done":
			story.cheat_complete()


# ---------------------------------------------------------------- loop

func _process(delta: float) -> void:
	if avatar_preview:
		player.human.animate(delta)
	if in_menu:
		return
	play_time += delta
	_update_fixed_vehicles(delta)
	_autosave_t += delta
	if _autosave_t >= AUTOSAVE_SEC:
		_autosave_t = 0.0
		save_now(false)
	if ui.consume("save"):
		menu.pause()
	if ui.consume("phone") and not phone.open and not player.is_dead():
		phone.show_phone()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		if player != null and not in_menu:
			save_now(false)
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_on_back.call_deferred()


# Android back gesture / back button. (Godot's default was to quit the app, which on
# some phones left it frozen on the last picture.) Now back does what you'd expect:
# closes what's open, opens the pause menu in the game, asks before leaving at home.
func _on_back() -> void:
	if console != null and console._panel.visible:
		console.show_console(false)
	elif dialog.is_open:
		if in_menu and menu.home_active and dialog.title == "WILDMAP":
			dialog.open("Leave Wildmap?", [
				{"label": "Yes, close the game", "color": Color("6d4c41"), "call": func():
					get_tree().quit()},
				{"label": "No", "call": func(): menu.show_home()}], "")
		else:
			dialog.close()       # same as the X (home pages go back to home)
	elif phone != null and phone.open:
		phone.hide_phone()
	elif in_menu:
		menu.show_home()
	elif cutscene == null or not cutscene.playing:
		menu.pause()
