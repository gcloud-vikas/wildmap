# Wildmap entry point. Builds the world, player, camera, controls and saves.
extends Node3D

const WORLD_SEED := 20261213
const AUTOSAVE_SEC := 60.0
const CAR_COLORS := [
	Color("c0392b"), Color("2e86c1"), Color("f1c40f"), Color("27ae60"),
	Color("ecf0f1"), Color("2c3e50"), Color("e67e22"), Color("8e44ad"),
]

var world
var player
var cam_rig
var ui
var saves
var money := 0
var play_time := 0.0
var _autosave_t := 0.0


func _ready() -> void:
	_setup_environment()

	saves = preload("res://scripts/save_system.gd").new()
	add_child(saves)

	world = preload("res://scripts/city_gen.gd").new()
	world.name = "World"
	world.seed_value = WORLD_SEED
	add_child(world)
	world.generate()

	var car_script = preload("res://scripts/car.gd")
	var rng := RandomNumberGenerator.new()
	rng.seed = WORLD_SEED + 7
	for t in world.car_spawns:
		var car = car_script.new()
		car.body_color = CAR_COLORS[rng.randi() % CAR_COLORS.size()]
		add_child(car)
		car.global_transform = t

	var layer := CanvasLayer.new()
	add_child(layer)
	ui = preload("res://scripts/touch_ui.gd").new()
	layer.add_child(ui)

	player = preload("res://scripts/player.gd").new()
	player.name = "Player"
	add_child(player)
	cam_rig = preload("res://scripts/camera_rig.gd").new()
	add_child(cam_rig)
	cam_rig.ui = ui
	player.ui = ui
	player.cam = cam_rig
	player.world = world
	ui.player = player

	_load_or_spawn()
	cam_rig.set_target(player)

	if "--test" in OS.get_cmdline_user_args():
		var t = load("res://tests/auto_test.gd").new()
		t.main = self
		add_child(t)
	var args := OS.get_cmdline_user_args()
	var si := args.find("--shots")
	if si != -1:
		var sh = load("res://tests/screenshots.gd").new()
		sh.main = self
		if si + 1 < args.size():
			sh.out_dir = args[si + 1]
		add_child(sh)


func _setup_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color("4a86c8")
	sm.sky_horizon_color = Color("bcd4e6")
	sm.ground_horizon_color = Color("bcd4e6")
	sm.ground_bottom_color = Color("6a7a5a")
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color("bcd4e6")
	env.fog_density = 0.0012
	env.fog_sky_affect = 0.3
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-52), deg_to_rad(-38), 0)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 70.0
	add_child(sun)


func _load_or_spawn() -> void:
	var d = saves.load_game()
	player.global_position = world.spawn_point
	if d == null:
		return
	var p = d.get("pos", null)
	if p is Array and p.size() == 3:
		var v := Vector3(p[0], p[1], p[2])
		if v.y > -5.0:
			player.global_position = v + Vector3.UP * 0.3
	player.facing = float(d.get("facing", 0.0))
	cam_rig.yaw = player.facing
	money = int(d.get("money", 0))
	play_time = float(d.get("play_time", 0.0))


func save_now(show := true) -> bool:
	var pos: Vector3 = player.global_position
	if player.is_driving():
		pos = player.vehicle.global_position + Vector3.UP * 1.0
	var ok: bool = saves.save_game({
		"pos": [pos.x, pos.y, pos.z],
		"facing": player.facing,
		"money": money,
		"play_time": play_time,
	})
	if show:
		ui.toast("Game saved" if ok else "Save failed")
	return ok


func _process(delta: float) -> void:
	play_time += delta
	_autosave_t += delta
	if _autosave_t >= AUTOSAVE_SEC:
		_autosave_t = 0.0
		save_now(false)
	if ui.consume("save"):
		save_now(true)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		if player != null:
			save_now(false)
