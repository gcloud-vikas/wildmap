# Road traffic: cars, taxis, vans, buses, trucks and bikes driving the city
# streets and the island roads around the player. They keep to their lane,
# round the corners, slow down for bends and stop for people and cars ahead.
# Traffic is moved kinematically (cheap); when you crash into one or take it,
# it turns into a normal physics vehicle. Dirt tracks are left to the player.
extends Node

const CAR = preload("res://scripts/car.gd")
const Humanoid = preload("res://scripts/humanoid.gd")

const LANE := 2.6
const SPAWN_MIN := 70.0
const SPAWN_MAX := 170.0
const DESPAWN := 240.0

var main
var count := 9                       # set from the quality setting
var nodes: Array = []                # Vector3 (y = road surface)
var edges: Array = []                # per node: [neighbour indices]
var _key := {}
var cars: Array = []                 # dictionaries, see _spawn()
var _rng := RandomNumberGenerator.new()
var _spawn_t := 0.0

const CITY_MIX := ["sedan", "sedan", "sedan", "taxi", "taxi", "van", "van", "sports", "convertible", "bike", "bike", "bus", "truck", "police"]
const ISLAND_MIX := ["sedan", "sedan", "van", "van", "truck", "truck", "bike", "sports", "convertible", "bus"]
const COLORS := [Color("c0392b"), Color("2471a3"), Color("1e8449"), Color("f2f2f2"), Color("212121"), Color("7f8c8d"), Color("d68910"), Color("6c3483"), Color("1abc9c")]


func setup() -> void:
	_rng.randomize()
	var w = main.world
	var t = main.terrain
	var cs: Array = []
	for k in w.BLOCKS + 1:
		cs.append(w._road_center(k))
	for i in cs.size():
		for j in cs.size():
			var a := _node(Vector3(cs[i], 0.0, cs[j]))
			if i + 1 < cs.size():
				_link(a, _node(Vector3(cs[i + 1], 0.0, cs[j])))
			if j + 1 < cs.size():
				_link(a, _node(Vector3(cs[i], 0.0, cs[j + 1])))
	var city_nodes := nodes.size()
	for si in t.roads.size():
		if t.road_dirt[si]:
			continue
		var seg: Array = t.roads[si]
		_link(_node(seg[0] + Vector3.UP * 0.12), _node(seg[1] + Vector3.UP * 0.12))
	# Highways begin at the city edge: join them to the nearest street corner.
	var ch: float = w.city_half()
	for i in range(city_nodes, nodes.size()):
		var p: Vector3 = nodes[i]
		var m := maxf(absf(p.x), absf(p.z))
		if m > ch - 2.0 and m < ch + 16.0:
			var best := -1
			var bd := INF
			for j in city_nodes:
				var d: float = (nodes[j] as Vector3).distance_to(p)
				if d < bd:
					bd = d
					best = j
			if best >= 0:
				_link(i, best)


func _node(p: Vector3) -> int:
	var k := Vector2i(roundi(p.x), roundi(p.z))
	if _key.has(k):
		return _key[k]
	var i := nodes.size()
	nodes.append(p)
	edges.append([])
	_key[k] = i
	return i


func _link(a: int, b: int) -> void:
	if a == b or b in edges[a]:
		return
	edges[a].append(b)
	edges[b].append(a)


func clear_all() -> void:
	for c in cars:
		if is_instance_valid(c.node):
			c.node.queue_free()
		if c.rider != null and is_instance_valid(c.rider):
			c.rider.queue_free()
	cars.clear()


# ---------------------------------------------------------------- spawning

func _in_city(p: Vector3) -> bool:
	var ch: float = main.world.city_half()
	return absf(p.x) < ch and absf(p.z) < ch


func _spawn(near: Vector3) -> void:
	var cand: Array = []
	for i in nodes.size():
		var q: Vector3 = nodes[i]
		var dq := Vector2(q.x - near.x, q.z - near.z).length()
		if dq >= SPAWN_MIN and dq <= SPAWN_MAX and not edges[i].is_empty():
			cand.append(i)
	if cand.is_empty():
		return
	for attempt in 6:
		var a: int = cand[_rng.randi() % cand.size()]
		var pa: Vector3 = nodes[a]
		# Don't drop a car right on top of another one.
		var clash := false
		for o in cars:
			if is_instance_valid(o.node) and o.node.global_position.distance_to(pa) < 14.0:
				clash = true
		if clash:
			continue
		var b: int = edges[a][_rng.randi() % edges[a].size()]
		var mix: Array = CITY_MIX if _in_city(pa) else ISLAND_MIX
		var vt: String = mix[_rng.randi() % mix.size()]
		var car = CAR.new()
		car.vtype = vt
		car.body_color = COLORS[_rng.randi() % COLORS.size()]
		if vt == "bus":
			car.body_color = [Color("f9a825"), Color("1565c0"), Color("c62828")][_rng.randi() % 3]
		car.ai = true
		car.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		car.freeze = true
		main.add_child(car)
		var c := {"node": car, "from": a, "to": b, "s": 0.0, "turn": false, "u": 0.0, "tlen": 1.0,
			"p0": Vector3.ZERO, "p1": Vector3.ZERO, "p2": Vector3.ZERO, "nxt": -1,
			"speed": 0.0, "stuck": 0.0, "rider": null, "pos": Vector3.ZERO, "lane": LANE, "lane_to": LANE, "ovt": 0.0,
			"len": 6.0 if not (vt in ["bus", "truck"]) else 11.0, "bike": car.is_bike}
		if car.is_bike or car.is_open:
			var h = Humanoid.new()
			main.add_child(h)
			h.build(main.npcs._look("civ", -1, pa))
			h.mode = "ride"
			c.rider = h
		_place(c, 0.0)
		cars.append(c)
		if main.diag != null:
			main.diag.log_event("traffic +%s (%d)" % [vt, cars.size()])
		return


# ---------------------------------------------------------------- moving

func _dir(a: int, b: int) -> Vector3:
	var d: Vector3 = nodes[b] - nodes[a]
	d.y = 0.0
	return d.normalized()


func _right(d: Vector3) -> Vector3:
	return Vector3(-d.z, 0, d.x)


func _seg_len(a: int, b: int) -> float:
	var pa: Vector3 = nodes[a]
	var pb: Vector3 = nodes[b]
	return Vector2(pb.x - pa.x, pb.z - pa.z).length()


func _lane_point(a: int, b: int, s: float, lane := LANE) -> Vector3:
	var pa: Vector3 = nodes[a]
	var pb: Vector3 = nodes[b]
	var L := _seg_len(a, b)
	var t := clampf(s / maxf(L, 0.01), 0.0, 1.0)
	return pa.lerp(pb, t) + _right(_dir(a, b)) * lane


func _corner_r(a: int, b: int, c: int) -> float:
	return minf(7.0, minf(_seg_len(a, b), _seg_len(b, c)) * 0.45)


func _pick_next(from: int, at: int, c = null) -> int:
	var opts: Array = []
	for n in edges[at]:
		if n != from:
			opts.append(n)
	if opts.is_empty():
		return from
	# Giving you a lift: head your way (mostly - the driver has plans too).
	if c != null and c.get("lift", false) and main.nav.destination != null and _rng.randf() < 0.85:
		var dest: Vector3 = main.nav.destination
		var bestn: int = opts[0]
		var bdist := INF
		for n in opts:
			var dd: float = Vector2(nodes[n].x - dest.x, nodes[n].z - dest.z).length()
			if dd < bdist:
				bdist = dd
				bestn = n
		return bestn
	# Mostly keep going roughly straight, sometimes turn.
	var d := _dir(from, at)
	var best: int = opts[_rng.randi() % opts.size()]
	if _rng.randf() < 0.55:
		var bd := -2.0
		for n in opts:
			var dd := d.dot(_dir(at, n))
			if dd > bd:
				bd = dd
				best = n
	return best


func _start_turn(c: Dictionary) -> void:
	var a: int = c.from
	var b: int = c.to
	if c.nxt < 0:
		c.nxt = _pick_next(a, b, c)
	var n: int = c.nxt
	var r := _corner_r(a, b, n)
	var d1 := _dir(a, b)
	var d2 := _dir(b, n)
	c.p0 = _lane_point(a, b, _seg_len(a, b) - r)
	c.p2 = _lane_point(b, n, r)
	var pb: Vector3 = nodes[b]
	if d1.dot(d2) < -0.9:
		c.p1 = pb + d1 * 6.0          # dead end: loop round
	elif d1.dot(d2) > 0.98:
		c.p1 = (c.p0 + c.p2) * 0.5
	else:
		# Where the two lane lines meet.
		var o1: Vector3 = pb + _right(d1) * LANE
		var o2: Vector3 = pb + _right(d2) * LANE
		var den := d1.x * d2.z - d1.z * d2.x
		var w := o2 - o1
		var tt := (w.x * d2.z - w.z * d2.x) / den
		c.p1 = o1 + d1 * tt
		c.p1.y = pb.y
	c.tlen = maxf(1.0, c.p0.distance_to(c.p1) + c.p1.distance_to(c.p2))
	c.u = 0.0
	c.turn = true


func _bez(c: Dictionary, u: float) -> Vector3:
	var a: Vector3 = c.p0.lerp(c.p1, u)
	var b: Vector3 = c.p1.lerp(c.p2, u)
	return a.lerp(b, u)


func _advance(c: Dictionary, dist: float) -> void:
	var guard := 0
	while dist > 0.0 and guard < 6:
		guard += 1
		if c.turn:
			var du: float = dist / c.tlen
			if c.u + du < 1.0:
				c.u += du
				return
			dist -= (1.0 - c.u) * c.tlen
			# Finished the corner: now on the next segment.
			var r := _corner_r(c.from, c.to, c.nxt)
			c.from = c.to
			c.to = c.nxt
			c.nxt = -1
			c.s = r
			c.turn = false
		else:
			var L := _seg_len(c.from, c.to)
			if c.nxt < 0:
				c.nxt = _pick_next(c.from, c.to, c)
			var r := _corner_r(c.from, c.to, c.nxt)
			if c.s + dist < L - r:
				c.s += dist
				return
			dist -= maxf(0.0, L - r - c.s)
			_start_turn(c)


func _place(c: Dictionary, delta: float) -> void:
	var p: Vector3
	var ahead: Vector3
	if c.turn:
		p = _bez(c, c.u)
		ahead = _bez(c, minf(1.0, c.u + 0.08)) - p
		if ahead.length() < 0.01:
			ahead = c.p2 - c.p1
	else:
		p = _lane_point(c.from, c.to, c.s, c.lane)
		ahead = nodes[c.to] - nodes[c.from]
	var car = c.node
	var flat := Vector3(ahead.x, 0, ahead.z).normalized()
	if flat.length() < 0.5:
		flat = Vector3.BACK
	var pitch := atan2(ahead.y, Vector2(ahead.x, ahead.z).length()) if not c.turn else 0.0
	var b := Basis.looking_at(-flat, Vector3.UP) * Basis(Vector3.RIGHT, -pitch)
	var y_off := 0.03 if c.bike else 0.08
	c.pos = p
	car.global_transform = Transform3D(b, p + Vector3.UP * y_off)
	if c.rider != null and is_instance_valid(c.rider):
		c.rider.global_transform = car.seat_transform()
		c.rider.animate(delta)


# Anything in our way ahead? Returns [distance from our front bumper (INF if
# clear), whether the thing ahead is standing still (a parked car, a stopped
# player) so we may pass it].
func _blocked(c: Dictionary) -> Array:
	var car = c.node
	var pos: Vector3 = car.global_position
	var fwd: Vector3 = car.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var side := Vector3(-fwd.z, 0, fwd.x)
	var half: float = c.len * 0.5
	var look: float = half + 8.0 + c.speed * 1.2
	var best := INF
	var still := false
	# People.
	var pl = main.player
	var targets: Array = []
	if not pl.is_driving() and not pl.is_dead():
		targets.append([pl.global_position, 0.4, 0.0])
	for n in main.npcs.npcs():
		if n.state != "dead" and (n.global_position - pos).length_squared() < look * look:
			targets.append([n.global_position, 0.4, 0.0])
	# Every other vehicle: traffic, parked, crashed, yours.
	for v in get_tree().get_nodes_in_group("vehicles"):
		if v == car:
			continue
		var vp: Vector3 = v.global_position
		if (vp - pos).length_squared() > (look + 8.0) * (look + 8.0):
			continue
		var vlen := 2.4
		var vt = v.get("vtype")
		if vt in ["bus", "truck"]:
			vlen = 5.5
		elif v.get("is_bike"):
			vlen = 1.1
		var vspd: float = 0.0
		if v.get("ai"):
			var oc = info_for(v)
			vspd = oc.speed if oc != null else 0.0
			# Ignore traffic coming the other way in its own lane.
			if v.global_basis.z.dot(fwd) < -0.3:
				continue
		else:
			vspd = (v.linear_velocity as Vector3).length()
		targets.append([vp, vlen, vspd])
	for tg in targets:
		var rel: Vector3 = tg[0] - pos
		rel.y = 0.0
		var along := rel.dot(fwd) - half - float(tg[1])
		if along < -half or along > look:
			continue
		if absf(rel.dot(side)) < 1.7 + (0.45 if tg[1] > 1.0 else 0.0):
			if along < best:
				best = along
				still = float(tg[2]) < 0.6
	return [best, still]


func _physics_process(delta: float) -> void:
	if main == null or main.in_menu or nodes.is_empty():
		return
	var pp: Vector3 = main.player.global_position
	_spawn_t -= delta
	# Let the ground around you finish loading before cars come (spreads the work).
	if main.terrain.pending_jobs() > 6:
		_spawn_t = maxf(_spawn_t, 0.3)
	if _spawn_t <= 0.0:
		# One car at a time (spread out) so spawning never piles up into one slow frame.
		_spawn_t = 0.17
		if cars.size() < count:
			_spawn(pp)
	_cleanup_abandoned(pp)
	for i in range(cars.size() - 1, -1, -1):
		var c: Dictionary = cars[i]
		var car = c.node
		if not is_instance_valid(car):
			_drop_rider(c)
			cars.remove_at(i)
			continue
		if not car.ai:
			# Taken over by physics (crash or carjack): no longer traffic.
			_drop_rider(c)
			abandoned.append(car)
			cars.remove_at(i)
			continue
		var dpl: float = car.global_position.distance_to(pp)
		if dpl > DESPAWN or (c.stuck > 14.0 and dpl > 60.0):
			car.queue_free()
			_drop_rider(c)
			cars.remove_at(i)
			continue
		var in_city := _in_city(car.global_position)
		var target: float = 11.0 if in_city else 19.0
		if car.vtype in ["bus", "truck"]:
			target *= 0.8
		if main.npcs.raining():
			target *= 0.8         # careful on wet roads
		if c.turn:
			target = minf(target, 6.5)
		c.tick = int(c.get("tick", i)) + 1
		if c.tick % 3 == 0 or not c.has("bl"):
			c.bl = _blocked(c)
		var bl: Array = c.bl
		var obst: float = bl[0]
		if obst < INF:
			# Stop a couple of metres behind whatever is ahead - never push it.
			target = minf(target, maxf(0.0, (obst - 2.0) * 0.9))
			if obst < 1.0:
				c.speed = 0.0
		if c.speed < 0.3 and obst < INF:
			c.stuck += delta
			# Honk at whatever is blocking the road (once in a while).
			if c.stuck > 2.0 and c.stuck - delta <= 2.0 and randf() < 0.6 and main.audio != null:
				main.audio.at("horn", c.node.global_position, -4.0, randf_range(0.85, 1.1))
		else:
			c.stuck = maxf(0.0, c.stuck - delta * 2.0)
		# Go round something parked in our lane (after waiting a moment).
		var left: float = _seg_len(c.from, c.to) - c.s
		if not c.turn and bl[1] and c.stuck > 2.5 and left > 35.0 and c.lane > 0.0 and _opposite_clear(c):
			c.lane_to = -LANE * 0.85
			c.ovt = 4.0
		if c.ovt > 0.0 and obst == INF:
			c.ovt -= delta
		if (c.ovt <= 0.0 or left < 25.0 or c.turn) and c.lane_to < 0.0:
			c.lane_to = LANE
		c.lane = move_toward(c.lane, c.lane_to, 2.2 * delta)
		if c.get("lift", false):
			target *= 1.25
			if _update_lift(c, delta):
				target = 0.0
		if obst < INF:
			# Plan the stop: a speed you can still stop from comfortably (no
			# sudden slam unless something cuts right in front).
			target = minf(target, sqrt(maxf(0.0, 2.0 * 4.0 * (obst - 3.0))))
		var acc := (5.0 if c.get("lift", false) else 3.0) if target > c.speed else (9.0 if obst < 6.0 else 4.5)
		c.speed = move_toward(c.speed, target, acc * delta)
		# Indicators before a turn (and while turning).
		var ind := 0
		if c.nxt >= 0 and (c.turn or left < 30.0):
			var d1 := _dir(c.from, c.to) if not c.turn else _dir(c.from, c.to)
			var d2 := _dir(c.to, c.nxt)
			if d1.angle_to(d2) > 0.45:
				ind = 1 if d2.dot(_right(d1)) > 0.0 else -1
		if c.lane_to < 0.0 and c.lane > -LANE * 0.5:
			ind = -1      # pulling out to overtake
		car.set_indicator(ind)
		_advance(c, c.speed * delta)
		_place(c, delta)
		_check_crash(c)


# ---------------------------------------------------------------- lifts

# A car near you that could give you a lift (you're on foot, with a marker set).
func lift_candidate():
	var pl = main.player
	if pl.is_driving() or main.nav.destination == null:
		return null
	var pp: Vector3 = pl.global_position
	var best = null
	var bd := 14.0
	for c in cars:
		if not is_instance_valid(c.node) or c.get("lift", false) or c.get("refused", 0.0) > Time.get_ticks_msec() / 1000.0:
			continue
		var d: float = c.node.global_position.distance_to(pp)
		if d < bd:
			bd = d
			best = c
	return best


func ask_lift(c: Dictionary) -> void:
	if not is_instance_valid(c.node):
		return
	main.player.human.play("wave", 1.0)
	var roll := _rng.randf()
	if roll < 0.2:
		c["refused"] = Time.get_ticks_msec() / 1000.0 + 60.0
		main.ui.toast(["\"Sorry, not going that way.\"", "\"No, I'm in a hurry.\"", "The driver ignores you."][_rng.randi() % 3])
		return
	var fee := 0
	if roll < 0.35:
		fee = 10 + _rng.randi() % 3 * 5
		if main.money < fee:
			main.ui.toast("\"%d vix for petrol, mate.\" You don't have it." % fee)
			return
		main.money -= fee
	c["lift"] = true
	c["lift_left"] = _rng.randf_range(500.0, 2500.0)
	c["lift_best"] = INF
	c["lift_worse"] = 0.0
	c.speed = 0.0
	c.nxt = -1
	main.player.board_lift(c.node)
	main.ui.toast("Hop in!" + (" (-%d vix for petrol)" % fee if fee > 0 else ""))


# Returns true while the car should wait (not used now: it drives off at once).
func _update_lift(c: Dictionary, delta: float) -> bool:
	var pl = main.player
	if not pl.passenger or pl.vehicle != c.node:
		c["lift"] = false
		return false
	c.lift_left -= c.speed * delta
	var dest = main.nav.destination
	var dd: float = 0.0
	if dest != null:
		dd = Vector2(c.node.global_position.x - dest.x, c.node.global_position.z - dest.z).length()
		if dd < c.lift_best:
			c.lift_best = dd
			c.lift_worse = 0.0
		elif dd > c.lift_best + 40.0:
			c.lift_worse += delta
	if dest == null or dd < 45.0:
		end_lift(true)
	elif c.lift_left <= 0.0 or c.lift_worse > 6.0:
		end_lift(false)
	return false


func end_lift(arrived: bool) -> void:
	var pl = main.player
	if not pl.passenger:
		return
	var car = pl.vehicle
	for c in cars:
		if c.node == car:
			c["lift"] = false
			c["refused"] = Time.get_ticks_msec() / 1000.0 + 30.0
			c.speed = 0.0
	pl.leave_lift()
	if arrived:
		main.ui.toast("\"Here you are!\" You've arrived.")
		main.nav.clear_destination()
	else:
		main.ui.toast("\"I'm turning off here.\" Ask another car for a lift, or go on yourself.")


func _opposite_clear(c: Dictionary) -> bool:
	var car = c.node
	var fwd: Vector3 = car.global_basis.z
	for o in cars:
		if o == c or not is_instance_valid(o.node):
			continue
		var rel: Vector3 = o.node.global_position - car.global_position
		if rel.dot(fwd) > -5.0 and rel.dot(fwd) < 60.0 and o.node.global_basis.z.dot(fwd) < -0.3:
			return false
	return true


# Vehicles taken out of traffic (crashed, stolen and left) are removed once
# you're far away, so they don't pile up and slow the game down.
var abandoned: Array = []


func _cleanup_abandoned(pp: Vector3) -> void:
	for i in range(abandoned.size() - 1, -1, -1):
		var v = abandoned[i]
		if not is_instance_valid(v):
			abandoned.remove_at(i)
		elif v.driver == null and v.global_position.distance_to(pp) > 260.0:
			v.queue_free()
			abandoned.remove_at(i)


func _drop_rider(c: Dictionary) -> void:
	if c.rider != null and is_instance_valid(c.rider):
		c.rider.queue_free()
	c.rider = null


# The player crashing into traffic turns it into a real physics car.
func _check_crash(c: Dictionary) -> void:
	var pl = main.player
	if not pl.is_driving() or pl.passenger:
		return
	var v = pl.vehicle
	var car = c.node
	if not is_instance_valid(v) or not is_instance_valid(car):
		return
	var reach: float = c.len * 0.5 + 2.6
	if v.global_position.distance_to(car.global_position) > reach:
		return
	var rel: Vector3 = v.linear_velocity - car.global_basis.z * c.speed
	if rel.length() > 3.0:
		release(c, true)


func release(c: Dictionary, crashed: bool) -> void:
	var car = c.node
	car.ai = false
	car.freeze = false
	car.linear_velocity = car.global_basis.z * c.speed
	if c.rider != null and is_instance_valid(c.rider):
		var p: Vector3 = car.global_position + car.global_basis.x * 1.5 + Vector3.UP * 0.3
		_drop_rider(c)
		var n = main.npcs.spawn("civ", p)
		if crashed:
			n.take_damage(10.0, null)
		n.flee_from(car.global_position)


func info_for(car):
	for c in cars:
		if c.node == car:
			return c
	return null


# Player takes a traffic vehicle: the driver jumps out and runs.
func carjack(car) -> void:
	var c = info_for(car)
	if c == null:
		car.ai = false
		car.freeze = false
		return
	var had_rider: bool = c.rider != null
	c.speed = 0.0
	release(c, false)
	if not had_rider:
		var p: Vector3 = car.global_position - car.global_basis.x * 1.8 + Vector3.UP * 0.3
		var n = main.npcs.spawn("civ", p)
		n.flee_from(car.global_position)
	main.ui.toast("You took the %s" % CAR.TYPES.get(car.vtype, {"name": "vehicle"}).name.to_lower())
