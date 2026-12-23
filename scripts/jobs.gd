# Part-time jobs (for money and food) and volunteering (for reputation).
# Each job is a chain of checkpoints shown with a glowing ring and the GPS.
extends Node

const MB = preload("res://scripts/mesh_builder.gd")

const JOBS := [
	{"id": "taxi", "name": "Taxi driver", "sub": "Pick up passengers, drive them anywhere. Needs a car.", "kind": "job"},
	{"id": "delivery", "name": "Delivery rider", "sub": "Collect a parcel, deliver it before the timer runs out.", "kind": "job"},
	{"id": "farm", "name": "Farm hand", "sub": "Collect hay bales in Millbrook's fields. Paid in cash + a meal.", "kind": "job"},
	{"id": "beach", "name": "Beach clean-up", "sub": "Pick up litter on Sunny Bay beach.", "kind": "volunteer"},
	{"id": "fire", "name": "Firefighter", "sub": "Put out fires in the city.", "kind": "volunteer"},
	{"id": "groceries", "name": "Help a neighbour", "sub": "Carry groceries to someone's home.", "kind": "volunteer"},
]

var main
var active := ""
var step := 0
var points: Array = []          # Vector3 checkpoints still to reach
var items: Array = []           # nodes for collectables (bales, litter, fires)
var timer := 0.0                # seconds left (0 = no limit)
var pay := 0
var earned := 0
var done_count := 0
var _ring: MeshInstance3D
var _hold := 0.0
var _rng := RandomNumberGenerator.new()
var _fare_from := Vector3.ZERO
var _passenger = null


func setup() -> void:
	_rng.randomize()
	_ring = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 3.0
	cyl.bottom_radius = 3.0
	cyl.height = 2.5
	cyl.radial_segments = 16
	cyl.cap_top = false
	cyl.cap_bottom = false
	_ring.mesh = cyl
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(1.0, 0.85, 0.1, 0.45)
	_ring.material_override = m
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.visible = false
	main.add_child(_ring)


func rows() -> Array:
	var r: Array = []
	if active != "":
		r.append({"label": "Stop current job", "sub": _name(active), "color": Color("8e2b2b"), "call": func():
			main.dialog.close()
			stop("Job stopped")})
	for j in JOBS:
		var id: String = j.id
		r.append({"label": ("Volunteer: " if j.kind == "volunteer" else "") + j.name, "sub": j.sub, "call": func():
			main.dialog.close()
			start(id)})
	return r


func _name(id: String) -> String:
	for j in JOBS:
		if j.id == id:
			return j.name
	return id


# ---------------------------------------------------------------- start

func start(id: String) -> void:
	stop("")
	active = id
	step = 0
	earned = 0
	var pp: Vector3 = main.player.global_position
	match id:
		"taxi":
			_next_fare()
		"delivery":
			var k: Vector3 = _nearest(main.life.food, pp)
			points = [k, _random_house(k, 250.0, 900.0)]
			timer = 0.0
			pay = 0
			main.ui.toast("Delivery: collect the parcel")
		"farm":
			var c := _village("Millbrook")
			points = [c]
			main.ui.toast("Farm hand: head to Millbrook")
		"beach":
			points = [_village("Sunny Bay")]
			main.ui.toast("Beach clean-up: head to Sunny Bay")
		"fire":
			var w = main.world
			var b := Vector2i(_rng.randi_range(1, w.BLOCKS - 2), _rng.randi_range(1, w.BLOCKS - 2))
			var c: Vector3 = w.block_center_of(b)
			points = [c + Vector3(w.RING, 0, 0)]
			_fire_block = b
			main.ui.toast("Fire reported! Get there fast")
		"groceries":
			var k2: Vector3 = _nearest(main.life.food, pp)
			points = [k2, _random_house(k2, 200.0, 700.0)]
			main.ui.toast("Help a neighbour: pick up the groceries")
	_aim()


var _fire_block := Vector2i.ZERO


func stop(msg: String) -> void:
	active = ""
	points.clear()
	for it in items:
		if is_instance_valid(it):
			it.queue_free()
	items.clear()
	timer = 0.0
	_ring.visible = false
	if _passenger != null and is_instance_valid(_passenger):
		_passenger.queue_free()
	_passenger = null
	if main.nav.destination != null:
		main.nav.clear_destination()
	if msg != "":
		main.ui.toast(msg)


func _aim() -> void:
	if points.is_empty():
		_ring.visible = false
		return
	var p: Vector3 = points[0]
	_ring.visible = true
	_ring.global_position = p + Vector3.UP * 1.0
	main.nav.set_destination(p)


func _village(name: String) -> Vector3:
	for v in main.terrain.villages:
		if v.name == name:
			return Vector3(v.pos.x, main.terrain.height(v.pos.x, v.pos.y), v.pos.y)
	return Vector3.ZERO


func _nearest(list: Array, p: Vector3) -> Vector3:
	var best: Vector3 = list[0]
	for q in list:
		if (q as Vector3).distance_to(p) < best.distance_to(p):
			best = q
	return best


func _random_house(from: Vector3, dmin: float, dmax: float) -> Vector3:
	var t = main.terrain
	var cands: Array = []
	for hd in t.houses:
		if hd[4] in ["house", "cabin", "adobe", "farmhouse"]:
			var d: float = (hd[0] as Vector3).distance_to(from)
			if d > dmin and d < dmax:
				cands.append(hd)
	if cands.is_empty():
		for hd in t.houses:
			if hd[4] == "house":
				cands.append(hd)
	return main.life._door(cands[_rng.randi() % cands.size()])


func _road_spot(center: Vector3, dmin: float, dmax: float) -> Vector3:
	var nav = main.nav
	for tries in 40:
		var i: int = _rng.randi() % nav.nodes.size()
		var p: Vector3 = nav.nodes[i]
		var d := p.distance_to(center)
		if d > dmin and d < dmax:
			return p
	return nav.nodes[nav.nearest_node(center)]


# ---------------------------------------------------------------- taxi

func _next_fare() -> void:
	var pp: Vector3 = main.player.global_position
	var pick := _road_spot(pp, 120.0, 450.0)
	pick.y = main.terrain.ground_height(pick.x, pick.z)
	points = [pick]
	step = 0
	if _passenger != null and is_instance_valid(_passenger):
		_passenger.queue_free()
	_passenger = main.npcs.spawn("civ", pick + Vector3(3.5, 0.3, 0))
	_passenger.state = "waiting"
	_passenger.human.play("wave", 600.0)
	main.ui.toast("Taxi: a passenger is waving for you")
	_aim()


# ---------------------------------------------------------------- update

func status_text() -> String:
	if active == "":
		return ""
	var t := ""
	if timer > 0.0:
		t = "  ·  %d:%02d" % [int(timer) / 60, int(timer) % 60]
	match active:
		"taxi":
			return ("Taxi: pick up the passenger" if step == 0 else "Taxi: drive to the destination") + ("  ·  earned %d vix" % earned)
		"delivery":
			return ("Delivery: collect the parcel" if step == 0 else "Delivery: deliver it") + t
		"farm":
			return "Farm: collect hay bales  %d left" % items.size() + t if step > 0 else "Farm: go to Millbrook"
		"beach":
			return "Clean-up: %d pieces of litter left" % items.size() if step > 0 else "Clean-up: go to Sunny Bay"
		"fire":
			return "Fire: %d fires left" % items.size() if step > 0 else "Fire: get to the fire"
		"groceries":
			return "Help: collect groceries" if step == 0 else "Help: carry them to the house"
	return ""


func _physics_process(delta: float) -> void:
	if active == "" or main.in_menu:
		return
	var p = main.player
	var pp: Vector3 = p.global_position
	_ring.rotation.y += delta
	if timer > 0.0:
		timer -= delta
		if timer <= 0.0:
			stop("Too late! Job failed")
			return
	# Collectables (bales, litter, fires).
	for i in range(items.size() - 1, -1, -1):
		var it: Node3D = items[i]
		var d := Vector2(it.global_position.x - pp.x, it.global_position.z - pp.z).length()
		var need_hold := active == "fire"
		if d < (3.0 if need_hold else 2.2):
			if need_hold:
				_hold += delta
				if _hold < 1.5:
					continue
			_hold = 0.0
			it.queue_free()
			items.remove_at(i)
			main.ui.toast(("Fire out!" if active == "fire" else "Collected!") + "  %d left" % items.size())
			if items.size() > 0:
				_aim_item()
			else:
				_finish()
			return
	if items.size() > 0:
		if is_instance_valid(items[0]):
			items[0].rotation.y += delta * 2.0
		return
	if points.is_empty():
		return
	var target: Vector3 = points[0]
	var dist := Vector2(target.x - pp.x, target.z - pp.z).length()
	var reached := dist < 4.0
	if active == "taxi":
		reached = dist < 8.0 and p.is_driving() and p.vehicle.linear_velocity.length() < 3.0
	if not reached:
		return
	_reach()


func _reach() -> void:
	var pp: Vector3 = main.player.global_position
	points.pop_front()
	step += 1
	match active:
		"taxi":
			if step == 1:
				if _passenger != null and is_instance_valid(_passenger):
					_passenger.queue_free()
				_passenger = null
				_fare_from = pp
				var drop := _road_spot(pp, 400.0, 1600.0)
				drop.y = main.terrain.ground_height(drop.x, drop.z)
				points = [drop]
				main.ui.toast("Passenger in. Drive to the marker")
			else:
				var fare := 20 + int(_fare_from.distance_to(pp) * 0.06)
				main.money += fare
				earned += fare
				done_count += 1
				main.ui.toast("Fare paid  +%d vix" % fare)
				_next_fare()
				return
		"delivery":
			if step == 1:
				var dist: float = pp.distance_to(points[0])
				timer = 45.0 + dist / 11.0
				pay = 40 + int(dist * 0.05)
				main.ui.toast("Parcel collected. Deliver before time runs out")
			else:
				main.money += pay
				done_count += 1
				stop("")
				main.ui.toast("Delivered!  +%d vix" % pay)
				return
		"farm":
			_spawn_items("bale", pp, 8, 70.0)
			timer = 180.0
			main.ui.toast("Collect all the hay bales")
		"beach":
			_spawn_items("litter", pp, 8, 110.0)
			main.ui.toast("Pick up all the litter")
		"fire":
			var c: Vector3 = main.world.block_center_of(_fire_block)
			for k in 3:
				var a := k * TAU / 3.0 + 0.4
				_add_item("fire", c + Vector3(cos(a), 0, sin(a)) * main.world.RING + Vector3(0, 0.2, 0))
			timer = 120.0
			main.ui.toast("Stand next to each fire to put it out")
			_aim_item()
		"groceries":
			if step == 1:
				main.ui.toast("Groceries in hand. Take them to the house")
			else:
				main.life.reputation += 8
				done_count += 1
				stop("")
				main.ui.toast("Thank you!  +8 reputation")
				return
	_aim()


func _spawn_items(kind: String, center: Vector3, n: int, radius: float) -> void:
	var t = main.terrain
	var made := 0
	for tries in 200:
		if made >= n:
			break
		var a := _rng.randf() * TAU
		var r := _rng.randf_range(15.0, radius)
		var x := center.x + cos(a) * r
		var z := center.z + sin(a) * r
		var h: float = t.height(x, z)
		if h < t.SEA + 0.5:
			continue
		if kind == "litter" and h > 6.0:
			continue
		_add_item(kind, Vector3(x, h, z))
		made += 1
	_aim_item()


func _add_item(kind: String, p: Vector3) -> void:
	var mb := MB.new()
	match kind:
		"bale":
			mb.add_box(Vector3(0, 0.5, 0), Vector3(1.6, 1.0, 1.0), Color("d9b44a"))
		"litter":
			mb.add_box(Vector3(0, 0.15, 0), Vector3(0.4, 0.3, 0.3), Color("2e86c1"))
			mb.add_box(Vector3(0.3, 0.1, 0.2), Vector3(0.2, 0.2, 0.4), Color("e74c3c"))
		"fire":
			mb.add_box(Vector3(0, 0.6, 0), Vector3(1.4, 1.2, 1.4), Color("ff6a00"))
			mb.add_box(Vector3(0, 1.4, 0), Vector3(0.9, 1.0, 0.9), Color("ffcc33"))
			mb.add_box(Vector3(0, 2.6, 0), Vector3(1.2, 1.4, 1.2), Color("555555"))
	var mi := MeshInstance3D.new()
	mi.mesh = mb.build(MB.vc_material())
	main.add_child(mi)
	mi.global_position = p
	items.append(mi)


func _aim_item() -> void:
	if items.is_empty():
		return
	var pp: Vector3 = main.player.global_position
	var best: Node3D = items[0]
	for it in items:
		if it.global_position.distance_to(pp) < best.global_position.distance_to(pp):
			best = it
	items.erase(best)
	items.push_front(best)
	_ring.visible = true
	_ring.global_position = best.global_position + Vector3.UP * 1.0
	main.nav.set_destination(best.global_position)


func _finish() -> void:
	match active:
		"farm":
			main.money += 150
			main.player.heal(40.0)
			main.life.on_ate()
			main.ui.toast("Farm work done  +150 vix and a hot meal")
		"beach":
			main.life.reputation += 10
			main.ui.toast("Beach is clean!  +10 reputation")
		"fire":
			main.life.reputation += 15
			main.ui.toast("All fires out!  +15 reputation")
	done_count += 1
	stop("")
