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
var school = null
var playhouse = null
var _kids: Array = []
var _kids_at := ""
var _tourists: Array = []
var _walkers: Array = []        # beach strollers: [humanoid, a, b, going to b]
var _village_beach := {}        # village name -> [humanoids] while you're near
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
	school = main.world.school_info
	playhouse = main.world.playhouse_info
	_find_climbs()
	_build_logo()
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
	if school != null:
		var b4 := Basis(Vector3.UP, school.yaw)
		B.add("lm_school", school.pos + b4 * Vector3(-15, 0, 17.5), b4 * Vector3(0, 0, 1), "WILDMAP SCHOOL", "Classes Mon-Fri 8:00-15:00", 6.0, 1.4, 1.8, Color("c62828"))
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
			out.append(["RESTROOM", func(): main.life.wc_menu("hut")])
	if marina != null and _near(marina.get("desk"), 3.0):
		out.append(["RENT A BOAT", _boat_menu])
	if airport != null and _near(airport.get("checkin"), 3.5):
		out.append(["CHECK-IN", _checkin])
	if _busker != null and is_instance_valid(_busker) and _near(_busker.global_position, 3.0):
		out.append(["TIP 2 VIX", _tip_busker])
	if _vendor != null and is_instance_valid(_vendor) and _near(_vendor.global_position, 3.0):
		out.append(["HOT DOG 4 VIX", _buy_hotdog])
	if school != null and _near(school.get("gate"), 3.5):
		out.append(["SCHOOL", _school_menu])
	if playhouse != null and _near(playhouse.get("door"), 3.5):
		out.append(["PLAY", _play_menu])
	return out


# ---------------------------------------------------------------- school and playhouse

# The VI6 Games logo over the playhouse door: the real logo picture, PLAYHOUSE under it.
func _build_logo() -> void:
	if playhouse == null:
		return
	var root := Node3D.new()
	add_child(root)
	root.global_position = playhouse.logo
	root.rotation.y = playhouse.yaw
	var mk := func(t: String, x: float, size: int, col: Color) -> void:
		var l := Label3D.new()
		l.text = t
		l.font_size = size
		l.pixel_size = 0.02
		l.modulate = col
		l.outline_size = 18
		l.outline_modulate = Color("1a1a1a")
		l.position = Vector3(x, 0, 0)
		root.add_child(l)
	# Dark panel so the white logo reads against the sky.
	var mb = preload("res://scripts/mesh_builder.gd").new()
	mb.add_box(Vector3(0, -0.6, -0.15), Vector3(12.4, 4.6, 0.2), Color("311b92"))
	var mi := MeshInstance3D.new()
	mi.mesh = mb.build(preload("res://scripts/mesh_builder.gd").vc_material())
	root.add_child(mi)
	var lg = preload("res://scripts/logo.gd").quad(preload("res://scripts/logo.gd").VI, 2.2, 11.4)
	lg.position = Vector3(0, 0.3, 0)
	root.add_child(lg)
	mk.call("PLAYHOUSE", 0.0, 60, Color("ffca28"))
	root.get_child(root.get_child_count() - 1).position = Vector3(0, -1.9, 0.05)


func _school_menu() -> void:
	var day: int = (main.game_day - 1) % 7
	var open: bool = day < 5 and main.sky.hour >= 8.0 and main.sky.hour < 15.0
	main.dialog.open("Wildmap School", [
		{"label": "Help at the school fair", "sub": "Weekends: run a stall for an hour (+40 vix, +reputation)", "enabled": day >= 5 and main.sky.hour > 9.0 and main.sky.hour < 17.0, "call": func():
			main.dialog.close()
			main.interiors.fade(func():
				main.money += 40
				main.life.reputation += 2
				main.sky.set_hour(main.sky.hour + 1.0)
				main.ui.toast("The kids loved your stall! +40 vix"), 1.4)},
		{"label": "OK", "call": func(): main.dialog.close()},
	], ("Classes are on. The playground is busy at break time." if open else "Classes run Monday to Friday, 8:00 to 15:00."))


func _play_menu() -> void:
	var rows: Array = []
	# Each game plays its own short scene (you playing it), then the result.
	for it in [["Dice Dash arcade", 5, "Roll, dash, high score!", "ph_arcade", "New high score on Dice Dash: %d!"], ["Trampolines", 8, "Bounce for half an hour", "ph_trampoline", "Boing! Your legs are jelly."], ["Ball pit dive", 3, "Yes, adults too", "ph_ballpit", "Diving into a sea of balls. Pure joy."], ["Mini golf", 6, "Nine crazy holes", "ph_golf", "Hole in one on the windmill hole!"]]:
		var item: Array = it
		rows.append({"label": item[0], "value": "%d vix" % item[1], "sub": item[2], "enabled": main.money >= int(item[1]), "call": func():
			main.money -= int(item[1])
			main.dialog.close()
			main.people.scene(item[3], "", [], func():
				main.sky.set_hour(fmod(main.sky.hour + 0.5, 24.0))
				main.life.energy = maxf(0.0, main.life.energy - 6.0)
				var msg: String = item[4]
				if msg.contains("%d"):
					msg = msg % randi_range(4000, 9999)
				main.ui.toast(msg))})
	rows.append({"label": "Close", "call": func(): main.dialog.close()})
	main.dialog.open("VI6 Games Playhouse", rows, "Games, bouncy castle, ball pit and slides. Kids play free!")


# Kids playing at the school (weekday daytime) and the playhouse (every day).
# Pure scenery: no physics, nothing can hit or hurt them.
func _update_kids(delta: float) -> void:
	for k in _kids:
		if is_instance_valid(k) and k.has_method("animate"):
			k.animate(delta)
	var pp: Vector3 = main.player.global_position
	var where := ""
	var h: float = main.sky.hour
	var wd: int = (main.game_day - 1) % 7
	if school != null and pp.distance_to(school.pos) < 90.0 and wd < 5 and h >= 8.0 and h < 15.0:
		where = "school"
	elif playhouse != null and pp.distance_to(playhouse.pos) < 90.0 and h >= 9.0 and h < 19.0:
		where = "playhouse"
	if main.npcs.wanted > 0 or main.interiors.inside():
		where = ""
	if where == _kids_at:
		return
	for k in _kids:
		if is_instance_valid(k):
			k.queue_free()
	_kids.clear()
	_kids_at = where
	if where == "":
		return
	var pl: Dictionary = school if where == "school" else playhouse
	var b := Basis(Vector3.UP, pl.yaw)
	var r := RandomNumberGenerator.new()
	r.seed = main.game_day * 7 + (1 if where == "school" else 2)
	var n: int = [6, 9, 12][clampi(main.settings.quality, 0, 2)]
	for i in n:
		var lk: Dictionary = main.npcs._look("civ", -1, pl.pos)
		lk["pregnant"] = false
		lk["kid"] = true
		lk["facial"] = 0
		lk["acc"] = {}
		lk["hat"] = 0
		lk["top"] = [0, 6, 2, 0][i % 4]
		lk["bottom"] = [1, 0, 2][i % 3] if lk.get("female", false) else [1, 0][i % 2]
		lk["shoe"] = 0
		var kid = Humanoid.new()
		add_child(kid)
		kid.build(lk)
		kid.scale = Vector3.ONE * r.randf_range(0.55, 0.68)
		# Two kids bounce on top of the bouncy castle; the rest stand on open
		# ground (never inside the slide, swings, ball pit or each other).
		if where == "playhouse" and i < 2:
			kid.global_position = pl.pos + b * Vector3(-10.0 + (i * 2 - 1) * 1.4, 1.3, 6.0 + (i * 2 - 1) * 0.9)
		else:
			kid.global_position = _kid_spot(pl.pos, b, r)
		kid.rotation.y = r.randf() * TAU
		match i % 4:
			0:
				kid.play("cheer", 9999.0)
			1:
				kid.play(["dance1", "dance2"][i % 2], 9999.0)
			2:
				kid.mode = "sit_ground"
			3:
				kid.play("kick", 9999.0)
		if where == "playhouse" and i < 2:
			kid.mode = "idle"
			kid.play("cheer", 9999.0)
		_kids.append(kid)
		_kids.append(_kid_body(kid))
	if where == "school":
		var tl: Dictionary = main.npcs._look("civ", -1, pl.pos)
		tl["pregnant"] = false
		var t = Humanoid.new()
		add_child(t)
		t.build(tl)
		t.global_position = main.people._ground(pl.pos + b * Vector3(0, 0, 0))
		t.rotation.y = pl.yaw + PI
		t.hold("point")
		_kids.append(t)


# A clear spot for a kid: nothing solid there (slide, swings, ball pit,
# carousel, walls) and not on top of another kid.
func _kid_spot(c: Vector3, b: Basis, r: RandomNumberGenerator) -> Vector3:
	var space := get_world_3d().direct_space_state
	var box := BoxShape3D.new()
	box.size = Vector3(0.7, 1.0, 0.7)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	var p := Vector3.ZERO
	for tries in 24:
		p = main.people._ground(c + b * Vector3(r.randf_range(-15, 15), 0, r.randf_range(1, 17)))
		q.transform = Transform3D(Basis.IDENTITY, p + Vector3(0, 0.8, 0))
		if not space.intersect_shape(q, 1).is_empty():
			continue
		var near := false
		for k in _kids:
			if is_instance_valid(k) and k is Node3D and k.global_position.distance_to(p) < 1.2:
				near = true
				break
		if not near:
			return p
	return p


# Kids are solid (you bump into them, cars stop) but nothing can hurt them:
# a plain body with no health, separate from the scaled-down figure.
func _kid_body(kid: Node3D) -> StaticBody3D:
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	var sc: float = kid.scale.x
	cap.radius = 0.22
	cap.height = 1.75 * sc
	cs.shape = cap
	sb.add_child(cs)
	add_child(sb)
	sb.global_position = kid.global_position + Vector3.UP * cap.height * 0.5
	return sb


func _snack_menu() -> void:
	var rows: Array = []
	for it in [["Ice cream", 4, "Cold and sweet", false], ["Coconut water", 3, "Energy +15", true], ["Fries & fish", 8, "A beach meal", false], ["Rent a sunbed", 6, "Relax an hour: energy back", false]]:
		var item: Array = it
		rows.append({"label": item[0], "value": "%d vix" % item[1], "sub": item[2], "enabled": main.money >= int(item[1]), "call": func():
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
	rows.append_array(main.life.swim_change_rows())
	rows.append({"label": "Close", "call": func(): main.dialog.close()})
	main.dialog.open("Paradise Beach Snack Bar", rows, "")


func _boat_menu() -> void:
	var rows: Array = []
	for b in [["jetski", "Jet ski", 40, "Fast and splashy, 1 rider"], ["speedboat", "Speedboat", 80, "Room for friends"]]:
		var bb: Array = b
		rows.append({"label": bb[1], "value": "%d vix" % bb[2], "sub": bb[3], "enabled": main.money >= int(bb[2]), "call": func():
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
# Solid (you bump into them, never walk through), but nothing can hurt them;
# they keep off roads and streets, and head off as soon as there's trouble
# (a wanted level) or you drive close.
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
		var sd := Vector3(f.dir.z, 0, -f.dir.x)
		if main.terrain.is_water(np.x, np.z) or _road_here(np) or _road_here(np + sd * 0.6) or _blocked_ahead(pa, f.dir):
			f.dir = -f.dir
			f.t = randf_range(4.0, 9.0)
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
		var bl: Array = f.get("bodies", [])
		for k in bl.size():
			if is_instance_valid(bl[k]):
				var hh: float = 0.9 if k == 0 else 0.55
				bl[k].global_position = [pa, kd][k].global_position + Vector3.UP * hh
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
			for n in [f2.parent, f2.kid] + f2.get("bodies", []):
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
	if T.is_water(at.x, at.z) or _road_here(at) or _road_here(at + Vector3(0.5, 0, 0)):
		return
	at = main.people._ground(at)
	var plook: Dictionary = main.npcs._look("civ", -1, at)
	var klook: Dictionary = main.npcs._look("civ", -1, at)
	klook["pregnant"] = false
	klook["kid"] = true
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
	# Solid, but no one can hurt them (no damage handler).
	var bodies: Array = []
	for k in 2:
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.25 if k == 0 else 0.2
		cap.height = 1.75 if k == 0 else 1.1
		cs.shape = cap
		sb.add_child(cs)
		add_child(sb)
		sb.global_position = [parent, kid][k].global_position + Vector3.UP * (0.9 if k == 0 else 0.55)
		bodies.append(sb)
	families.append({"parent": parent, "kid": kid, "dir": Vector3(cos(a + PI * 0.6), 0, sin(a + PI * 0.6)), "t": 5.0, "bodies": bodies})


# ---------------------------------------------------------------- tourists

func _process(delta: float) -> void:
	if main == null or main.in_menu or main.player == null:
		return
	_update_families(delta)
	_update_couples(delta)
	_update_street_life(delta)
	_update_kids(delta)
	if paradise == null:
		return
	for hm in _tourists:
		if is_instance_valid(hm) and hm is Humanoid and hm.mode != "walk":
			hm.animate(delta)
	_update_walkers(delta)
	for vn in _village_beach:
		for hm in _village_beach[vn]:
			if is_instance_valid(hm) and hm is Humanoid and hm.mode != "walk":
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
	_update_village_beaches(pp, day)


# Beachwear for a beach-goer: swimsuit (women a bikini, men swim shorts),
# barefoot. face_down: lying on the chest with the top undone, so the back
# is bare; the front is against the towel (nothing else shows).
func _beach_look(look: Dictionary, r: RandomNumberGenerator, face_down := false) -> Dictionary:
	var l := look.duplicate()
	l.erase("garments")
	var sk: Color = l.get("skin", Color("d9a77e"))
	var swim_cols := [Color("e53935"), Color("1e88e5"), Color("00897b"), Color("fdd835"), Color("8e24aa"), Color("fb8c00"), Color("263238")]
	l["top"] = 9 if l.get("female", false) else 6
	l["bottom"] = 5
	l["pants"] = swim_cols[r.randi() % swim_cols.size()]
	l["shirt"] = l["pants"] if r.randf() < 0.7 else swim_cols[r.randi() % swim_cols.size()]
	l["pattern"] = 0
	l["shoe"] = 2
	l["shoes"] = sk
	l["hat"] = 0
	l["acc"] = {}
	if face_down:
		l["top"] = 9
		l["shirt"] = sk
		l["glasses"] = 0
	return l


func _lie(hm, at: Vector3, yaw: float, face_down: bool) -> void:
	hm.global_position = main.people._ground(at) + Vector3.UP * 0.12
	hm.rotation = Vector3(-PI * 0.5 if face_down else PI * 0.5, yaw, 0)


func _towel(at: Vector3, yaw: float, col: Color) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.9, 0.03, 1.9)
	mi.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	mi.material_override = m
	add_child(mi)
	mi.global_position = main.people._ground(at) + Vector3.UP * 0.02
	mi.rotation.y = yaw
	_tourists.append(mi)


func _add_walker(look: Dictionary, a: Vector3, b: Vector3, r: RandomNumberGenerator, store: Array) -> void:
	var hm = Humanoid.new()
	add_child(hm)
	hm.build(_beach_look(look, r))
	var p0: Vector3 = a.lerp(b, r.randf())
	hm.global_position = main.people._ground(p0)
	hm.mode = "walk"
	store.append(hm)
	_walkers.append([hm, a, b, r.randf() < 0.5])


func _update_walkers(delta: float) -> void:
	for w in _walkers:
		var hm = w[0]
		if not is_instance_valid(hm):
			continue
		var tgt: Vector3 = w[2] if w[3] else w[1]
		var d: Vector3 = tgt - hm.global_position
		d.y = 0
		if d.length() < 1.0:
			w[3] = not w[3]
			continue
		var step: Vector3 = d.normalized() * 1.1 * delta
		var np: Vector3 = hm.global_position + step
		np.y = main.terrain.height(np.x, np.z)
		hm.global_position = np
		hm.rotation.y = lerp_angle(hm.rotation.y, atan2(-d.x, -d.z), 1.0 - exp(-6.0 * delta))
		hm.mode = "walk"
		hm.animate(delta)


func _build_tourists() -> void:
	_built = true
	var r := RandomNumberGenerator.new()
	r.seed = main.game_day
	var n: int = [10, 16, 22][clampi(main.settings.quality, 0, 2)]
	var b := Basis(Vector3.UP, paradise.yaw)
	var sea: float = main.terrain.SEA
	for i in n:
		var look: Dictionary = main.npcs._look("civ", -1, paradise.pos)
		var role := i % 7
		if role == 5:
			# Strolling along the water's edge in swimwear.
			var zz := r.randf_range(36.0, 42.0)
			_add_walker(look, paradise.pos + b * Vector3(-38, 0, zz), paradise.pos + b * Vector3(38, 0, zz), r, _tourists)
			continue
		if role in [1, 6]:
			# Sunbathing on the chest, top undone: bare back to the sun.
			var hd = Humanoid.new()
			add_child(hd)
			hd.build(_beach_look(look, r, true))
			var ux2 := (r.randi_range(-4, 4)) * 8.0 + 4.8
			var lp := Vector3(ux2, 0, 9.0 + r.randi_range(0, 2) * 9.0)
			var yw: float = paradise.yaw + r.randf_range(-0.3, 0.3)
			_towel(paradise.pos + b * lp, yw, [Color("ff7043"), Color("4fc3f7"), Color("fff176"), Color("ba68c8")][i % 4])
			_lie(hd, paradise.pos + b * lp, yw, true)
			_tourists.append(hd)
			continue
		if role != 3:
			look = _beach_look(look, r)
		var hm = Humanoid.new()
		add_child(hm)
		hm.build(look)
		var local := Vector3(r.randf_range(-34, 34), 0, r.randf_range(6, 30))
		match role:
			0:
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
	_prune_walkers()


func _prune_walkers() -> void:
	var keep: Array = []
	for w in _walkers:
		if is_instance_valid(w[0]) and not w[0].is_queued_for_deletion():
			keep.append(w)
	_walkers = keep


# The seaside villages' beaches: a few sunbathers (some on the chest with a
# bare back), strollers in swimwear and a swimmer, in the daytime while
# you're near.
func _update_village_beaches(pp: Vector3, day: bool) -> void:
	var T = main.terrain
	for v in T.villages:
		if (v.sea as Vector2).length() < 0.5 or v.biome == "snow":
			continue
		var sh := village_shore(v)
		var c := Vector2(sh.x, sh.z)
		var near: bool = Vector2(pp.x, pp.z).distance_to(c) < 150.0 and day and not main.interiors.inside()
		var have: bool = _village_beach.has(v.name)
		if near and not have:
			_village_beach[v.name] = _build_village_beach(v, c)
		elif have and not near:
			for hm in _village_beach[v.name]:
				if is_instance_valid(hm):
					hm.queue_free()
			_village_beach.erase(v.name)
			_prune_walkers()


# The dry sand just above the waterline in front of a seaside village.
func village_shore(v: Dictionary) -> Vector3:
	var T = main.terrain
	var sea := Vector3(v.sea.x, 0, v.sea.y)
	var p := Vector3(v.pos.x, 0, v.pos.y)
	for k in 150:
		var q := p + sea * 2.0
		if T.height(q.x, q.z) < T.SEA + 0.5:
			break
		p = q
	p.y = T.height(p.x, p.z)
	return p


func _build_village_beach(v: Dictionary, c: Vector2) -> Array:
	var T = main.terrain
	var out: Array = []
	var r := RandomNumberGenerator.new()
	r.seed = hash(v.name) + main.game_day
	var sea3 := Vector3(v.sea.x, 0, v.sea.y)
	var along := Vector3(-sea3.z, 0, sea3.x)
	var yaw := atan2(-sea3.x, -sea3.z)
	var shore := Vector3(c.x, 0, c.y)
	# dry sand just above the water, clear of roads, houses and piers
	var spots: Array = []
	for k in 200:
		var q: Vector3 = shore - sea3 * r.randf_range(-6.0, 26.0) + along * r.randf_range(-70.0, 70.0)
		var h: float = T.height(q.x, q.z)
		if h < T.SEA + 0.4 or h > T.SEA + 3.0 or T.on_road(q.x, q.z) or T.on_road(q.x + 3.0, q.z) or T.on_road(q.x, q.z + 3.0):
			continue
		var clear := true
		for hi in T._house_grid.get(Vector2i(floori(q.x / T.CHUNK), floori(q.z / T.CHUNK)), []):
			var hd: Array = T.houses[hi]
			if Vector2(hd[0].x - q.x, hd[0].z - q.z).length() < maxf(hd[3].x, hd[3].z) * 0.6 + 3.0:
				clear = false
				break
		for o in spots:
			if (o as Vector3).distance_to(q) < 3.5:
				clear = false
		if clear:
			spots.append(q)
		if spots.size() >= 10:
			break
	var n: int = [4, 6, 8][clampi(main.settings.quality, 0, 2)]
	for i in mini(n, spots.size()):
		var look: Dictionary = main.npcs._look("civ", -1, Vector3(c.x, 0, c.y))
		var face_down := i % 2 == 0
		var hm = Humanoid.new()
		add_child(hm)
		hm.build(_beach_look(look, r, face_down))
		var yw: float = yaw + PI + r.randf_range(-0.4, 0.4)
		_towel(spots[i], yw, [Color("ff7043"), Color("4fc3f7"), Color("fff176"), Color("81c784")][i % 4])
		out.append(_tourists.pop_back())       # the towel belongs to this beach
		_lie(hm, spots[i], yw, face_down)
		out.append(hm)
	# strollers between two of the sunbathing spots (both on dry sand)
	var nw := 0
	for i in range(spots.size() - 1, 0, -1):
		if nw >= 2:
			break
		var a: Vector3 = spots[i] - sea3 * 2.0
		var b: Vector3 = spots[0] - sea3 * 2.0
		if a.distance_to(b) < 12.0:
			continue
		var ok := true
		for k in 11:
			var q: Vector3 = a.lerp(b, k / 10.0)
			if T.height(q.x, q.z) < T.SEA + 0.3:
				ok = false
		if ok:
			_add_walker(main.npcs._look("civ", -1, a), a, b, r, out)
			nw += 1
	# one swimmer
	var wp: Vector3 = shore + sea3 * 18.0
	if T.height(wp.x, wp.z) < T.SEA - 0.8:
		var hs = Humanoid.new()
		add_child(hs)
		hs.build(_beach_look(main.npcs._look("civ", -1, wp), r))
		hs.global_position = Vector3(wp.x, T.SEA - 1.2, wp.z)
		hs.mode = "swim"
		hs.rotation.y = r.randf() * TAU
		out.append(hs)
	return out



# ---------------------------------------------------------------- couples
# Couples out together: in the park, on the beaches and in the villages, never
# on a road. Mostly strolling hand in hand or a hug; a quick kiss now and then;
# a slow dance at the beach in the evening. They're solid: bump into them and
# they say so; push your luck (a punch, a shot) and they run off, and hitting
# people in public brings the police. They leave when there's trouble.
var couples: Array = []      # {a, b, act, t, dir}
var _cpl_t := 0.0


func _update_couples(delta: float) -> void:
	for c in couples:
		var a: Node3D = c.a
		var b: Node3D = c.b
		if not is_instance_valid(a) or not is_instance_valid(b):
			continue
		c.t -= delta
		if c.t <= 0.0 and c.act == "flee":
			c["gone"] = true        # ran off: removed below
		elif c.t <= 0.0:
			# Change what they're doing every few seconds.
			c.t = randf_range(5.0, 10.0)
			var opts: Array = ["stroll", "stroll", "stroll", "hug", "kiss"]
			var h: float = main.sky.hour
			if c.dancer or h >= 18.0:
				opts.append("dance")
			c.act = opts[randi() % opts.size()]
			c.dir = c.dir.rotated(Vector3.UP, randf_range(-1.0, 1.0))
			a.clear()
			b.clear()
		match c.act:
			"flee":
				# Upset: hurry away from you, then go home.
				var away: Vector3 = a.global_position - main.player.global_position
				away.y = 0.0
				var dn: Vector3 = away.normalized() if away.length() > 0.1 else c.dir
				for n in [a, b]:
					var q: Vector3 = n.global_position + dn * 3.6 * delta
					q.y = main.people._ground(q).y
					n.global_position = q
					n.rotation.y = atan2(-dn.x, -dn.z)
					n.mode = "run"
					n.speed = 3.6
			"stroll":
				var np: Vector3 = a.global_position + c.dir * 0.9 * delta
				if main.terrain.is_water(np.x, np.z) or _road_here(np) or _road_here(np + Vector3(c.dir.z, 0, -c.dir.x) * 0.55) or _blocked_ahead(a, c.dir):
					c.dir = -c.dir
				else:
					np.y = main.people._ground(np).y
					a.global_position = np
				a.rotation.y = atan2(-c.dir.x, -c.dir.z)
				var side := Vector3(c.dir.z, 0, -c.dir.x)
				if _road_here(a.global_position + side * 0.55):
					side = -side            # partner walks on the pavement side
				var bp: Vector3 = a.global_position + side * 0.55
				bp.y = a.global_position.y
				b.global_position = bp
				b.rotation.y = a.rotation.y
				a.mode = "walk"
				b.mode = "walk"
				a.speed = 0.9
				b.speed = 0.9
				if a.overlay != "hold_hand":
					a.hold("hold_hand")
					b.hold("hold_hand_l")
			_:
				# Face each other, close together.
				a.mode = "idle"
				b.mode = "idle"
				a.speed = 0.0
				b.speed = 0.0
				var fwd := Vector3(-sin(a.rotation.y), 0, -cos(a.rotation.y))
				var gap: float = 0.42 if c.act in ["kiss", "hug"] else 0.5
				if _road_here(a.global_position + fwd * gap):
					a.rotation.y += PI      # turn so both stand off the road
					fwd = -fwd
				var bp2: Vector3 = a.global_position + fwd * gap
				bp2.y = a.global_position.y
				b.global_position = bp2
				b.rotation.y = a.rotation.y + PI
				var want: String = {"kiss": "kiss", "hug": "hug", "dance": "slow_dance"}[c.act]
				if c.act == "kiss":
					# Just a quick kiss, then a hug and on their way.
					want = "kiss" if c.t > 4.0 and c.t < 5.5 else "hug"
					if c.t < 2.5:
						c.t = 0.0
				if a.overlay != want:
					a.hold(want)
					b.hold(want)
		a.animate(delta)
		b.animate(delta)
		for k in 2:
			var body = c.bodies[k]
			if is_instance_valid(body):
				body.global_position = [a, b][k].global_position + Vector3.UP * 0.9
		_couple_bump(c)
	_cpl_t -= delta
	if _cpl_t > 0.0:
		return
	_cpl_t = 2.5
	var pp: Vector3 = main.player.global_position
	var danger: bool = main.npcs.wanted > 0
	for i in range(couples.size() - 1, -1, -1):
		var c2: Dictionary = couples[i]
		var far: bool = not is_instance_valid(c2.a) or c2.a.global_position.distance_to(pp) > 120.0
		if far or c2.get("gone", false) or (danger and c2.act != "flee"):
			for n in [c2.a, c2.b] + c2.bodies:
				if is_instance_valid(n):
					n.queue_free()
			couples.remove_at(i)
	var h2: float = main.sky.hour
	if danger or h2 < 8.0 or h2 > 23.0 or main.interiors.inside() or couples.size() >= 2 or main.player.is_driving():
		return
	var T = main.terrain
	var ch: float = main.world.city_half()
	var in_city: bool = absf(pp.x) < ch and absf(pp.z) < ch
	var park: bool = in_city and pp.distance_to(main.world.spawn_point) < 90.0
	var beach: bool = (paradise != null and pp.distance_to(paradise.pos) < 120.0) or (not in_city and T.biome_at(pp.x, pp.z) == "coast")
	var village: bool = not in_city and T.near_settlement(pp.x, pp.z, 120.0)
	if not (park or beach or village) or randf() > 0.5:
		return
	var ang := randf() * TAU
	var at: Vector3 = pp + Vector3(cos(ang), 0, sin(ang)) * randf_range(12.0, 30.0)
	if T.is_water(at.x, at.z) or _road_here(at) or _road_here(at + Vector3(0.6, 0, 0)) or _road_here(at - Vector3(0.6, 0, 0)):
		return
	at = main.people._ground(at)
	# Mostly a man and a woman, sometimes two women or two men.
	var r := randf()
	var wa: bool = r < 0.1
	var wb: bool = r < 0.1 or r >= 0.2
	var la: Dictionary = _look_of(wa, at)
	var lb: Dictionary = _look_of(wb, at)
	var na = Humanoid.new()
	add_child(na)
	na.build(la)
	na.global_position = at
	na.rotation.y = randf() * TAU
	var nb = Humanoid.new()
	add_child(nb)
	nb.build(lb)
	nb.global_position = at + Vector3(0.5, 0, 0)
	var c := {"a": na, "b": nb, "act": "stroll", "t": randf_range(3.0, 7.0), "dir": Vector3(cos(ang + 1.6), 0, sin(ang + 1.6)), "dancer": beach, "bodies": [], "bumped": 0.0}
	for n in [na, nb]:
		var sb = SceneryBody.new()
		var cs := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.25
		cap.height = 1.75
		cs.shape = cap
		sb.add_child(cs)
		sb.add_to_group("damageable")
		add_child(sb)
		sb.global_position = n.global_position + Vector3.UP * 0.9
		sb.on_hit = func(_amt, from): _couple_hit(c, from)
		c.bodies.append(sb)
	couples.append(c)


const SceneryBody = preload("res://scripts/scenery_body.gd")


# Roads and city streets: couples keep to the pavement, the grass, the sand.
# A wall, a stall or a tree right in front (so walkers turn instead of
# pressing into it).
func _blocked_ahead(n: Node3D, dir: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(n.global_position + Vector3.UP * 0.8, n.global_position + Vector3.UP * 0.8 + dir * 0.9)
	q.collide_with_areas = false
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	if r.is_empty():
		return false
	var c = r.collider
	return not (c is CharacterBody3D) and not (c is StaticBody3D and c.get_parent() == self and c.get_child_count() == 1 and c.get_child(0) is CollisionShape3D and c.get_child(0).shape is CapsuleShape3D)


func _road_here(p: Vector3) -> bool:
	return main.terrain.on_road(p.x, p.z) or main.world.on_street(p.x, p.z)


# Walking into them: "Excuse us!" (they're solid; you can't walk through).
func _couple_bump(c: Dictionary) -> void:
	if c.act == "flee":
		return
	c.bumped = maxf(0.0, float(c.bumped) - get_process_delta_time())
	var pp: Vector3 = main.player.global_position
	for n in [c.a, c.b]:
		if is_instance_valid(n) and n.global_position.distance_to(pp) < 0.75 and main.player.velocity.length() > 1.0 and c.bumped <= 0.0:
			c.bumped = 6.0
			n.play("point", 1.0)
			main.ui.toast(["Excuse us!", "Hey, watch where you're going!", "Do you mind?"][randi() % 3])
			return


# A punch or a shot: they run off; hitting people in public is a crime.
func _couple_hit(c: Dictionary, from) -> void:
	if c.act == "flee":
		return
	c.act = "flee"
	c.t = 7.0
	for n in [c.a, c.b]:
		if is_instance_valid(n):
			n.clear()
			n.play("hit", 0.4)
	main.ui.toast("Hey! Leave us alone!")
	if from == main.player and main.npcs.wanted == 0:
		main.npcs.set_wanted(1)


func _look_of(female: bool, at: Vector3) -> Dictionary:
	var l: Dictionary = {}
	for k in 12:
		l = main.npcs._look("civ", -1, at)
		if bool(l.get("female", false)) == female:
			return l
	return l



# ---------------------------------------------------------------- street life in the park
# A hot dog cart and a busker in the start park (9:00-21:00). Scenery you can
# use: buy a snack, tip the busker.
var _vendor = null
var _busker = null
var _street_props: Node3D
var _sl_t := 0.0


func _update_street_life(delta: float) -> void:
	for n in [_vendor, _busker]:
		if n != null and is_instance_valid(n):
			n.animate(delta)
	_sl_t -= delta
	if _sl_t > 0.0:
		return
	_sl_t = 1.5
	var sp: Vector3 = main.world.spawn_point
	var pp: Vector3 = main.player.global_position
	var h: float = main.sky.hour
	var want: bool = h >= 9.0 and h < 21.0 and pp.distance_to(sp) < 110.0 and not main.interiors.inside() and main.npcs.wanted == 0 and not main.npcs.raining()
	if want and _street_props == null:
		_street_props = Node3D.new()
		add_child(_street_props)
		var cart_at: Vector3 = main.people._ground(sp + Vector3(7.0, 0, 7.0))
		var mb = preload("res://scripts/mesh_builder.gd").new()
		mb.add_box(Vector3(0, 0.55, 0), Vector3(1.6, 0.9, 0.8), Color("eceff1"))
		mb.add_box(Vector3(0, 0.75, 0.41), Vector3(1.5, 0.3, 0.02), Color("e53935"))
		for wx in [-0.6, 0.6]:
			mb.add_box(Vector3(wx, 0.15, 0.42), Vector3(0.3, 0.3, 0.08), Color("212121"))
		mb.add_box(Vector3(0.6, 1.4, 0), Vector3(0.05, 1.8, 0.05), Color("9e9e9e"))
		mb.add_box(Vector3(0.6, 2.3, 0), Vector3(1.8, 0.08, 1.8), Color("ffca28"))
		var mi := MeshInstance3D.new()
		mi.mesh = mb.build(preload("res://scripts/mesh_builder.gd").vc_material())
		mi.position = cart_at
		_street_props.add_child(mi)
		_vendor = Humanoid.new()
		_street_props.add_child(_vendor)
		_vendor.build({"top": 0, "shirt": Color("fafafa"), "pants": Color("37474f"), "hat": 1, "hat_color": Color("e53935"), "skin": Color("b07a52")})
		_vendor.global_position = cart_at + Vector3(0, 0, -0.9)
		_vendor.rotation.y = PI
		_vendor.hold("cook")
		var busk_at: Vector3 = main.people._ground(sp + Vector3(-7.0, 0, 6.0))
		_busker = Humanoid.new()
		_street_props.add_child(_busker)
		_busker.build({"top": 13, "pattern": 2, "shirt": Color("26a69a"), "pants": Color("5d4037"), "hair_style": 6, "facial": 4, "skin": Color("d9a77e")})
		_busker.global_position = busk_at
		_busker.rotation.y = -PI * 0.25
		_busker.set_held("guitar")
		_busker.play("dance2", 9999.0)
		var case_mb = preload("res://scripts/mesh_builder.gd").new()
		case_mb.add_box(Vector3(0, 0.05, 0), Vector3(0.9, 0.1, 0.35), Color("212121"))
		case_mb.add_box(Vector3(0, 0.08, 0), Vector3(0.8, 0.04, 0.28), Color("b71c1c"))
		var cm := MeshInstance3D.new()
		cm.mesh = case_mb.build(preload("res://scripts/mesh_builder.gd").vc_material())
		cm.position = busk_at + Vector3(-0.6, 0, -0.6)
		_street_props.add_child(cm)
	elif not want and _street_props != null:
		_street_props.queue_free()
		_street_props = null
		_vendor = null
		_busker = null


func _tip_busker() -> void:
	if main.money < 2:
		main.ui.toast("You've got no change.")
		return
	main.money -= 2
	main.life.reputation += 1
	_busker.play("wave", 1.2)
	main.ui.toast(["\"Cheers, friend!\"", "\"This one's for you!\"", "\"You're a legend.\""][randi() % 3])


func _buy_hotdog() -> void:
	if main.money < 4:
		main.ui.toast("Not enough money.")
		return
	main.money -= 4
	main.player.heal(15.0)
	if main.life.has_method("on_ate"):
		main.life.on_ate()
	main.ui.toast("Hot dog!  +15 health")
