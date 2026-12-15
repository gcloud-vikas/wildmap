# Public landmarks: Paradise Beach (the famous tourist beach: sunbathers,
# swimmers, a snack bar, restrooms), the Island Marina (rent a jet ski or a
# speedboat) and Wildmap Airport (one flight off the island, in a mission).
extends Node3D

const BOAT_SCRIPT = preload("res://scripts/boat.gd")
const Humanoid = preload("res://scripts/humanoid.gd")

var main
var paradise = null
var marina = null
var airport = null
var _tourists: Array = []
var _built := false
var _t := 0.0
var _boat = null


func setup() -> void:
	for pl in main.terrain.places:
		match pl.kind:
			"tourist":
				paradise = pl
			"marina":
				marina = pl
			"airport":
				airport = pl
	_find_climbs()
	var B = main.boards
	if B == null:
		return
	if paradise != null:
		var b := Basis(Vector3.UP, paradise.yaw)
		var sp: Vector3 = paradise.pos + b * Vector3(0, 0, -21)
		B.add("lm_paradise", sp, b * Vector3(0, 0, -1), "PARADISE BEACH", "Swim · Sun · Snacks", 7.0, 1.6, 2.0, Color("00acc1"))
	if marina != null:
		var b2 := Basis(Vector3.UP, marina.yaw)
		B.add("lm_marina", marina.pos + b2 * Vector3(4, 0, -12), b2 * Vector3(0, 0, -1), "ISLAND MARINA", "Boat rental", 5.0, 1.2, 1.6, Color("01579b"))
	if airport != null:
		var b3 := Basis(Vector3.UP, airport.yaw)
		B.add("lm_airport", airport.pos + b3 * Vector3(0, 0, -60), b3 * Vector3(0, 0, -1), "WILDMAP AIRPORT", "Departures", 7.0, 1.6, 2.0, Color("1565c0"))


# ---------------------------------------------------------------- climbing

# Things you can climb: lighthouses (stairs inside), the radio tower, watch
# towers (ladders) and the airport control tower. [base, top, name]
var climbs: Array = []


func _find_climbs() -> void:
	climbs.clear()
	for hd in main.terrain.houses:
		var p: Vector3 = hd[0]
		var sz: Vector3 = hd[3]
		var b := Basis(Vector3.UP, hd[1])
		match String(hd[4]):
			"lighthouse":
				climbs.append([p + b * Vector3(0, 0, -sz.z * 0.5 - 1.2), p + Vector3(0, 24.4, 0), "the lighthouse", 3.0])
			"radiotower":
				climbs.append([p + b * Vector3(0, 0, -sz.z * 0.5 - 1.0), p + Vector3(0, sz.y + 0.1, 0), "the radio tower", 2.6])
			"watchtower":
				climbs.append([p + b * Vector3(0, 0, sz.z * 0.5 + 1.0), p + Vector3(0, sz.y + 0.25, 0), "the watchtower", 2.2])
			"box":
				if absf(sz.y - 26.0) < 0.1 and absf(sz.x - 5.0) < 0.1:
					climbs.append([p + b * Vector3(0, 0, -sz.z * 0.5 - 1.0), p + Vector3(0, 26.1, 0), "the control tower", 2.0])


func _climb_actions() -> Array:
	var pp: Vector3 = main.player.global_position
	for c in climbs:
		var base: Vector3 = c[0]
		var top: Vector3 = c[1]
		if Vector2(pp.x - base.x, pp.z - base.z).length() < 2.6 and absf(pp.y - base.y) < 3.0:
			var cc: Array = c
			return [["CLIMB UP", func(): _climb(cc, true)]]
		if Vector2(pp.x - top.x, pp.z - top.z).length() < float(c[3]) and absf(pp.y - top.y) < 2.0:
			var cc2: Array = c
			return [["CLIMB DOWN", func(): _climb(cc2, false)]]
	return []


func _climb(c: Array, up: bool) -> void:
	var p = main.player
	p.human.play("raise_hand", 0.6)
	main.interiors.fade(func():
		var to: Vector3 = c[1] if up else c[0]
		p.global_position = to + Vector3.UP * 0.3
		p.velocity = Vector3.ZERO
		main.terrain.ensure_loaded(to)
		main.ui.toast(("Top of %s. What a view!" % c[2]) if up else "Back down"), 0.8)


# Story anchors: "tourist", "marina", "airport".
func anchor(a: String):
	match a:
		"tourist":
			return _pt(paradise, Vector3(0, 0, 4)) if paradise != null else null
		"marina":
			return _pt(marina, Vector3(-4, 0, -2)) if marina != null else null
		"airport":
			return airport.checkin if airport != null else null
	return null


func _pt(pl: Dictionary, local: Vector3) -> Vector3:
	return pl.pos + Basis(Vector3.UP, pl.yaw) * local


func _near(p, r := 2.6) -> bool:
	if p == null:
		return false
	var pp: Vector3 = main.player.global_position
	return Vector2(p.x - pp.x, p.z - pp.z).length() < r and absf(p.y - pp.y) < 4.0


# ---------------------------------------------------------------- context buttons

func actions() -> Array:
	var out: Array = _climb_actions()
	if paradise != null:
		if _near(paradise.get("snack")):
			out.append(["SNACKS", _snack_menu])
		if _near(paradise.get("restroom")):
			out.append(["RESTROOM", func(): main.life.use_toilet()])
	if marina != null and _near(marina.get("desk"), 3.0):
		out.append(["RENT A BOAT", _boat_menu])
	if airport != null and _near(airport.get("checkin"), 3.5):
		out.append(["CHECK-IN", _checkin])
	return out


func _snack_menu() -> void:
	var rows: Array = []
	for it in [["Ice cream", 4, "Cold and sweet", false], ["Coconut water", 3, "Energy +15", true], ["Fries & fish", 8, "A beach meal", false], ["Rent a sunbed", 6, "Relax an hour: energy back", false]]:
		var item: Array = it
		rows.append({"label": item[0], "value": "$%d" % item[1], "sub": item[2], "enabled": main.money >= int(item[1]), "call": func():
			main.money -= int(item[1])
			main.dialog.close()
			var nm: String = item[0]
			if nm == "Ice cream":
				main.life.hunger = minf(100.0, main.life.hunger + 12.0)
				main.player.human.play("eat", 3.0)
				main.ui.toast("Mmm, mango ice cream")
			elif nm == "Coconut water":
				main.life.on_drink()
				main.life.energy = minf(100.0, main.life.energy + 15.0)
				main.ui.toast("Refreshing!")
			elif nm == "Fries & fish":
				main.money += 5
				main.player.eat_meal()
			else:
				main.interiors.fade(func():
					main.sky.set_hour(fmod(main.sky.hour + 1.0, 24.0))
					main.life.energy = minf(100.0, main.life.energy + 35.0)
					main.ui.toast("An hour in the sun. Bliss."), 1.6)})
	rows.append(main.life.toilet_row())
	rows.append({"label": "Close", "call": func(): main.dialog.close()})
	main.dialog.open("Paradise Beach Snack Bar", rows, "")


func _boat_menu() -> void:
	var rows: Array = []
	for b in [["jetski", "Jet ski", 40, "Fast and splashy, 1 rider"], ["speedboat", "Speedboat", 80, "Room for friends"]]:
		var bb: Array = b
		rows.append({"label": bb[1], "value": "$%d" % bb[2], "sub": bb[3], "enabled": main.money >= int(bb[2]), "call": func():
			main.money -= int(bb[2])
			main.dialog.close()
			launch(bb[0])})
	rows.append({"label": "Close", "call": func(): main.dialog.close()})
	main.dialog.open("Island Marina", rows, "Rent a boat for the day. It waits at the end of the jetty.\nStay near the island - the open ocean is too rough.")


func launch(kind: String) -> Node3D:
	if _boat != null and is_instance_valid(_boat) and _boat.driver == null:
		_boat.queue_free()
	var bt = BOAT_SCRIPT.new()
	bt.vtype = kind
	bt.main = main
	bt.body_color = Color("e53935") if kind == "jetski" else Color("1565c0")
	main.add_child(bt)
	var p: Vector3 = marina.launch if marina != null else main.player.global_position + Vector3(0, 0, 6)
	p.y = main.terrain.SEA
	bt.global_transform = Transform3D(Basis(Vector3.UP, marina.yaw if marina != null else 0.0), p)
	_boat = bt
	if main.nav != null:
		main.nav.set_destination(p)
	main.ui.toast("Your %s is waiting at the end of the jetty" % ("jet ski" if kind == "jetski" else "speedboat"))
	return bt


func _checkin() -> void:
	var S = main.story
	if S.active == "flight_home" or S.flags.get("flight_done", false):
		main.dialog.open("Wildmap Airport", [{"label": "OK", "call": func(): main.dialog.close()}],
			"Flights to the mainland are full this season.\nThe island's waiting for you anyway." if S.flags.get("flight_done", false) else "Your ticket is booked - follow the mission.")
		return
	main.dialog.open("Wildmap Airport", [{"label": "OK", "call": func(): main.dialog.close()}],
		"Departures: Mainland - FULL\nThere are only a few flights a year. When your family calls, you'll get a seat.")


# ---------------------------------------------------------------- families

# Parents out with their kids in villages, the city park and the beach.
# Pure scenery: no physics, nothing can hit or hurt them, and they head off
# as soon as there's trouble (a wanted level) or you drive close.
var families: Array = []       # {parent, kid, dir, t}
var _fam_t := 0.0


func _update_families(delta: float) -> void:
	for f in families:
		var pa: Node3D = f.parent
		var kd: Node3D = f.kid
		if not is_instance_valid(pa) or not is_instance_valid(kd):
			continue
		f.t -= delta
		if f.t <= 0.0:
			f.t = randf_range(4.0, 9.0)
			f.dir = f.dir.rotated(Vector3.UP, randf_range(-1.2, 1.2))
		var np: Vector3 = pa.global_position + f.dir * 1.0 * delta
		if main.terrain.is_water(np.x, np.z):
			f.dir = -f.dir
			continue
		np.y = main.people._ground(np).y
		pa.global_position = np
		pa.rotation.y = atan2(-f.dir.x, -f.dir.z)
		var side := Vector3(f.dir.z, 0, -f.dir.x)
		var kp: Vector3 = np + side * 0.6 - f.dir * 0.2
		kp.y = np.y
		kd.global_position = kp
		kd.rotation.y = pa.rotation.y
		pa.mode = "walk"
		pa.speed = 1.0
		kd.mode = "walk"
		kd.speed = 1.6
		pa.animate(delta)
		kd.animate(delta)
	_fam_t -= delta
	if _fam_t > 0.0:
		return
	_fam_t = 2.0
	var pp: Vector3 = main.player.global_position
	var danger: bool = main.npcs.wanted > 0
	for i in range(families.size() - 1, -1, -1):
		var f2: Dictionary = families[i]
		var far: bool = not is_instance_valid(f2.parent) or f2.parent.global_position.distance_to(pp) > 120.0
		if far or danger:
			for n in [f2.parent, f2.kid]:
				if is_instance_valid(n):
					n.queue_free()
			families.remove_at(i)
	var h: float = main.sky.hour
	if danger or h < 8.0 or h > 19.0 or main.interiors.inside() or families.size() >= 2 or main.player.is_driving():
		return
	var T = main.terrain
	var ch: float = main.world.city_half()
	var in_city: bool = absf(pp.x) < ch and absf(pp.z) < ch
	var park: bool = in_city and pp.distance_to(main.world.spawn_point) < 90.0
	var beach: bool = paradise != null and pp.distance_to(paradise.pos) < 120.0
	var village: bool = not in_city and T.near_settlement(pp.x, pp.z, 120.0)
	if not (park or beach or village) or randf() > 0.4:
		return
	var a := randf() * TAU
	var at: Vector3 = pp + Vector3(cos(a), 0, sin(a)) * randf_range(18.0, 35.0)
	if T.is_water(at.x, at.z) or (not in_city and T.on_road(at.x, at.z)):
		return
	at = main.people._ground(at)
	var plook: Dictionary = main.npcs._look("civ", -1, at)
	var klook: Dictionary = main.npcs._look("civ", -1, at)
	klook["pregnant"] = false
	klook["width"] = 0.9
	klook["facial"] = 0
	klook["acc"] = {}
	klook["shoe"] = 0
	klook["top"] = [0, 6, 2][randi() % 3]
	klook["bottom"] = [1, 0][randi() % 2]
	var parent = Humanoid.new()
	add_child(parent)
	parent.build(plook)
	parent.global_position = at
	var kid = Humanoid.new()
	add_child(kid)
	kid.build(klook)
	kid.scale = Vector3.ONE * 0.62
	kid.global_position = at + Vector3(0.6, 0, 0)
	parent.hold("hold_hand")
	families.append({"parent": parent, "kid": kid, "dir": Vector3(cos(a + PI * 0.6), 0, sin(a + PI * 0.6)), "t": 5.0})


# ---------------------------------------------------------------- tourists

func _process(delta: float) -> void:
	if main == null or main.in_menu or main.player == null:
		return
	_update_families(delta)
	if paradise == null:
		return
	for hm in _tourists:
		if is_instance_valid(hm):
			hm.animate(delta)
	_t -= delta
	if _t > 0.0:
		return
	_t = 1.0
	var pp: Vector3 = main.player.global_position
	var near: bool = Vector2(pp.x - paradise.pos.x, pp.z - paradise.pos.z).length() < 180.0 and not main.interiors.inside()
	var day: bool = main.sky.hour > 7.5 and main.sky.hour < 19.5
	if near and day and not _built:
		_build_tourists()
	elif _built and (not near or not day):
		_clear_tourists()


func _build_tourists() -> void:
	_built = true
	var r := RandomNumberGenerator.new()
	r.seed = main.game_day
	var n: int = [10, 16, 22][clampi(main.settings.quality, 0, 2)]
	var b := Basis(Vector3.UP, paradise.yaw)
	var sea: float = main.terrain.SEA
	for i in n:
		var look: Dictionary = main.npcs._look("civ", -1, paradise.pos)
		var role := i % 5
		if role != 3:
			look["top"] = 9 if look.get("female", false) else 6
			look["bottom"] = 5
			look["hat"] = 0
		var hm = Humanoid.new()
		add_child(hm)
		hm.build(look)
		var local := Vector3(r.randf_range(-34, 34), 0, r.randf_range(6, 30))
		match role:
			0, 1:
				# Sunbathing on a towel.
				var ux := (r.randi_range(-4, 4)) * 8.0 + 1.6
				local = Vector3(ux, 0, 9.0 + r.randi_range(0, 2) * 9.0)
				hm.global_position = main.people._ground(paradise.pos + b * local) + Vector3.UP * 0.12
				hm.rotation = Vector3(PI * 0.5, paradise.yaw + r.randf_range(-0.3, 0.3), 0)
			2:
				# Swimming out in the sea.
				local = Vector3(r.randf_range(-40, 40), 0, r.randf_range(48, 70))
				var wp: Vector3 = paradise.pos + b * local
				if main.terrain.height(wp.x, wp.z) < sea - 0.8:
					hm.global_position = Vector3(wp.x, sea - 1.2, wp.z)
					hm.mode = "swim"
				else:
					hm.global_position = main.people._ground(wp)
				hm.rotation.y = r.randf() * TAU
			3:
				# Strolling / at the snack bar.
				local = Vector3(-22 + r.randf_range(-4, 4), 0, -8 + r.randf_range(-2, 2))
				hm.global_position = main.people._ground(paradise.pos + b * local)
				hm.rotation.y = paradise.yaw + PI
				hm.hold(["phone", "eat", "photo"][i % 3])
			_:
				# Playing on the sand near the net.
				local = Vector3(r.randf_range(-3, 3), 0, 2 + (1.6 if i % 2 == 0 else -1.6))
				hm.global_position = main.people._ground(paradise.pos + b * local)
				hm.rotation.y = paradise.yaw + (0.0 if local.z > 2 else PI)
				hm.play(["raise_hand", "cheer"][i % 2], 600.0)
		_tourists.append(hm)


func _clear_tourists() -> void:
	_built = false
	for hm in _tourists:
		if is_instance_valid(hm):
			hm.queue_free()
	_tourists.clear()
