# Wildmap entry point. Builds the world, player, people, camera, controls,
# phone, sky and saves, and runs cheats.
extends Node3D

const WORLD_SEED := 20261213
const AUTOSAVE_SEC := 60.0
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
var money := 100
var play_time := 0.0
var cheats := {}
var _autosave_t := 0.0
var _spawned_cars: Array = []


func _ready() -> void:
	sky = preload("res://scripts/sky_weather.gd").new()
	sky.main = self
	add_child(sky)
	sky.setup(self)

	saves = preload("res://scripts/save_system.gd").new()
	add_child(saves)

	world = preload("res://scripts/city_gen.gd").new()
	world.name = "World"
	world.seed_value = WORLD_SEED
	add_child(world)
	world.generate()
	sky._apply()

	terrain = preload("res://scripts/terrain.gd").new()
	terrain.name = "Terrain"
	terrain.main = self
	terrain.city_half = world.city_half()
	add_child(terrain)
	terrain.setup()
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
	var types := ["sedan", "sedan", "sedan", "taxi", "van", "sports", "bike", "dirtbike"]
	for t in world.car_spawns:
		var car = CAR_SCRIPT.new()
		car.vtype = types[rng.randi() % types.size()]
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

	_load_or_spawn()
	cam_rig.set_target(player)
	terrain.focus = player
	water.follow = cam_rig
	terrain.ensure_loaded(player.global_position)
	_setup_fixed_vehicles()
	nav.setup()

	var args := OS.get_cmdline_user_args()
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
	var p = d.get("pos", null)
	if p is Array and p.size() == 3:
		var v := Vector3(p[0], p[1], p[2])
		if v.y > -5.0:
			player.global_position = v + Vector3.UP * 0.3
	player.facing = float(d.get("facing", 0.0))
	cam_rig.yaw = player.facing
	money = int(d.get("money", 100))
	play_time = float(d.get("play_time", 0.0))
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


func save_now(show := true) -> bool:
	var pos: Vector3 = player.global_position
	if player.is_driving():
		pos = player.vehicle.global_position + Vector3.UP * 1.0
	if player.is_dead():
		pos = world.hospital_point
	var ok: bool = saves.save_game({
		"pos": [pos.x, pos.y, pos.z],
		"facing": player.facing,
		"money": money,
		"play_time": play_time,
		"health": player.health,
		"armor": player.armor,
		"ammo": player.ammo,
		"weapon": player.weapon,
		"cheats": cheats,
		"hour": sky.hour,
		"weather": sky.weather,
		"collection": collection.found,
	})
	if show:
		ui.toast("Game saved" if ok else "Save failed")
	return ok


# ---------------------------------------------------------------- game events

func player_died() -> void:
	var fee := mini(money, 50 + int(money * 0.05))
	money -= fee
	npcs.reset_after_death()
	player.revive_at(world.hospital_point)
	cam_rig.set_target(player)
	ui.toast("You woke up at the hospital  -$%d" % fee)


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


func teleport(pos: Vector3) -> void:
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
	ui.toast("Teleported")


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


# ---------------------------------------------------------------- loop

func _process(delta: float) -> void:
	play_time += delta
	_update_fixed_vehicles(delta)
	_autosave_t += delta
	if _autosave_t >= AUTOSAVE_SEC:
		_autosave_t = 0.0
		save_now(false)
	if ui.consume("save"):
		save_now(true)
	if ui.consume("phone") and not phone.open and not player.is_dead():
		phone.show_phone()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		if player != null:
			save_now(false)
