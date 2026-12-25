# The story engine. Missions are data (scripts/story_data.gd): a list of steps
# run one after another. Missions arrive as phone messages from the people of
# the island once they unlock (after earlier missions, a number of in-game
# days and enough reputation), and start from the Missions app or by talking
# to the person. Also runs dates, random mini stories and the Island
# Challenge (choices, alternate endings), and trophies.
#
# Step types (arrays, first item is the type):
#   ["talk", who, text]                 who: person id, "me" or "" (narration)
#   ["goto", anchor, objective, r=8]    walk/drive there
#   ["drive", anchor, objective]        be in a vehicle there
#   ["car", type, anchor]               a mission vehicle appears there
#   ["getin", objective]                get into the mission vehicle
#   ["deliver", anchor, objective]      bring the mission vehicle there
#   ["fight", kind, n, weapons, anchor, objective]   defeat everyone
#   ["wanted", n]                       police come after you
#   ["escape", objective]               lose the police
#   ["chase", type, from, to, objective]   catch the car before it gets away
#   ["follow", type, from, to, objective]  tail the car without losing it
#   ["race", type|"run"|"swim", [anchors...], objective, rival_speed]
#   ["collect", anchor, n, objective]   pick things up around there
#   ["photo", anchor, objective]        take a photo there
#   ["swim", anchor, objective]
#   ["escort", who, anchor, objective]  someone comes with you
#   ["bye", who]                        they stop following
#   ["survive", seconds, kind, objective]
#   ["hour", from, to, objective]       wait until that time of day
#   ["choice", question, [[label, flag], ...]]
#   ["if", flag, label] / ["label", name] / ["jump", label]
#   ["know", who] ["close", who, n] ["money", n] ["rep", n] ["flag", name]
#   ["gift", id, n] ["outfit", id] ["trophy", id] ["memory", text] ["moment", who, kind]
#   ["toast", text] ["sleep"]
extends Node

const DATA = preload("res://scripts/story_data.gd")
const Words = preload("res://scripts/words.gd")
const Humanoid = preload("res://scripts/humanoid.gd")
const CAR = preload("res://scripts/car.gd")

var main
var missions := {}            # id -> mission dict
var order: Array = []         # ids in story order
var done := {}                # id -> times done
var flags := {}
var _run_flags := {}          # choices made in the mission being played now
var offered := {}             # id -> true once its message was sent
var active := ""              # mission id
var step_i := 0
var objective := ""
var trophies := {}            # id -> true
var stats := {}               # counters for trophies

var _st := {}                 # runtime data of the current step
var _ring: MeshInstance3D
var _spawned: Array = []      # nodes made by the mission
var _vehicle = null           # the mission vehicle
var _t := 0.0
var _rng := RandomNumberGenerator.new()
var _mini_t := 240.0
var _notes := {}             # things that just happened ("ate", "bought_clothes") for note steps


# Something happened in the game (eating, buying clothes...).
func note(key: String) -> void:
	_notes[key] = true


func setup() -> void:
	_rng.randomize()
	_ring = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 3.0
	cyl.bottom_radius = 3.0
	cyl.height = 3.0
	cyl.radial_segments = 20
	cyl.cap_top = false
	cyl.cap_bottom = false
	_ring.mesh = cyl
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(0.7, 0.3, 1.0, 0.45)
	_ring.material_override = m
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.visible = false
	main.add_child(_ring)
	for m2 in DATA.all():
		missions[m2.id] = m2
		order.append(m2.id)


# ---------------------------------------------------------------- save

func to_save() -> Dictionary:
	return {"done": done, "flags": flags, "offered": offered, "trophies": trophies, "stats": stats, "waiting": waiting}


func from_save(d) -> void:
	reset()
	if d is Dictionary:
		for k in ["done", "flags", "offered", "trophies", "stats", "waiting"]:
			var v = d.get(k, {})
			if v is Dictionary:
				set(k, v.duplicate(true))


func reset() -> void:
	_cleanup()
	active = ""
	objective = ""
	done.clear()
	flags.clear()
	offered.clear()
	trophies.clear()
	stats.clear()
	waiting.clear()


func on_new_game() -> void:
	_t = 2.0
	play_intro(func():
		_first_job()
		if main.tutorial != null and not flags.get("tutorial_done", false):
			main.tutorial.start())


# After the opening (Sam met you at the pier, drove you to the park, you ate
# together and he gave you the taxi keys): "Welcome to Wildmap" is done and
# the game begins with the first job, the taxi shift, already in hand.
func _first_job() -> void:
	if done.has("c1_1") or active != "":
		return
	var P = main.people
	P.know("sam", true)
	done["c1_1"] = 1
	offered["c1_1"] = true
	main.money += int(missions["c1_1"].get("reward", {}).get("money", 0))
	if main.life != null:
		main.life.hunger = 100.0
	if missions.has("c1_3"):
		offered["c1_3"] = true
		start("c1_3")


# The opening film: the grey mainland, Sam's call, the ferry to the island,
# Sam at the pier, the drive into town and lunch in the park (first job).
# Tap to skip skips the whole intro. Watch it again from the Memories app.
func play_intro(done: Callable) -> void:
	var P = main.people
	var steps := ["intro_city", "intro_call", "intro_ferry", "arrival", "pickup_drive", "park_lunch"]
	_t = 9999.0
	var run: Array = []
	run.append(func(i: int):
		if i >= steps.size() or (i > 0 and main.cutscene.was_skipped):
			_t = 2.0
			if done.is_valid():
				done.call()
			return
		P.scene(steps[i], "", [], func(): run[0].call(i + 1)))
	run[0].call(0)


# ---------------------------------------------------------------- places by name

func anchor(a: String):
	var off := Vector3.ZERO
	if a.contains("+"):
		var parts := a.split("+")
		a = parts[0]
		var o := parts[1].split(",")
		off = Vector3(float(o[0]), 0, float(o[1]))
	var w = main.world
	var t = main.terrain
	var p = null
	# home:<id> = a particular home of yours.
	if a.begins_with("home:"):
		for h in main.life.homes:
			if h.id == a.substr(5):
				return h.door + off
		a = "home"
	match a:
		"spawn", "park":
			p = w.spawn_point
		"garage":
			p = w.garage_zone.get_center()
			p.y = w.spawn_point.y
		"hospital":
			p = w.hospital_point
		"police":
			p = w.police_point
		"mall", "cafe", "gun", "clothes", "pub":
			for s in main.life.shops:
				if s.type == a:
					p = s.door
					break
		"home":
			var hs: Array = main.life.owned_homes()
			p = hs[0].door if not hs.is_empty() else main.life.homes[0].door
		"gang0", "gang1":
			var g: Dictionary = w.GANGS[int(a.substr(4))]
			var c := Vector3.ZERO
			for b in g.blocks:
				c += w.block_center_of(b)
			p = c / g.blocks.size()
		"hw_n":
			p = Vector3(8, 0, -(w.city_half() + 220.0))
		"hw_s":
			p = Vector3(-8, 0, w.city_half() + 220.0)
		"hw_e":
			p = Vector3(w.city_half() + 220.0, 0, 8)
		"hw_w":
			p = Vector3(-(w.city_half() + 220.0), 0, -8)
		"fuel":
			p = t.fuel_stations[0] if not t.fuel_stations.is_empty() else w.spawn_point
		"tourist", "marina", "airport":
			p = main.landmarks.anchor(a)
		_:
			if a.begins_with("v:"):
				for v in t.villages:
					if v.name == a.substr(2):
						p = Vector3(v.pos.x, 0, v.pos.y)
			elif a.begins_with("p:"):
				var bits := a.substr(2).split(":")
				for pl in t.places:
					if pl.id == bits[0]:
						p = pl.pos
						if bits.size() > 1 and bits[1] == "stash" and pl.get("stash") != null:
							p = pl.stash
						elif bits.size() > 1 and bits[1] == "front":
							p = pl.pos + pl.front * (pl.r * 0.75 + 3.0)
			elif a.begins_with("beach:") or a.begins_with("sea:"):
				# The coast never moves: work each one out once.
				if _shore_cache.has(a):
					p = _shore_cache[a]
				else:
					var vn := a.split(":")[1]
					for v in t.villages:
						if v.name == vn:
							p = _shore(v.pos, a.begins_with("sea:"))
					_shore_cache[a] = p
			elif a.begins_with("x:"):
				var xz := a.substr(2).split(",")
				p = Vector3(float(xz[0]), 0, float(xz[1]))
	if p == null:
		return null
	p = (p as Vector3) + off
	if not a.begins_with("sea:"):
		p.y = t.ground_height(p.x, p.z) if absf(p.x) > w.city_half() or absf(p.z) > w.city_half() else maxf(p.y, 0.1)
	return p


var _shore_cache := {}


# ---------------------------------------------------------------- usable spots

# Mission points come from anchors plus offsets, which can land inside a
# building, in a river or on a slope. These helpers move a point to the
# nearest place where it actually works: a clear road lane for vehicles,
# open ground (or the pavement edge in the city) for things on foot.
const _NO_BLOCK := ["deco", "towel", "umbrella", "runway", "pool", "palm", "mudtrack", "pier", "boat", "campfire", "lift"]


func _in_city(p: Vector3, margin := 0.0) -> bool:
	var ch: float = main.world.city_half() + margin
	return absf(p.x) < ch and absf(p.z) < ch


# Is (x, z) inside the footprint of any island building or prop (plus margin)?
func blocked_at(p: Vector3, margin := 1.2) -> bool:
	var t = main.terrain
	var key := Vector2i(floori(p.x / t.CHUNK), floori(p.z / t.CHUNK))
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			var k2: Vector2i = key + Vector2i(dx, dz)
			if not t._house_grid.has(k2):
				continue
			for i in t._house_grid[k2]:
				var hd: Array = t.houses[i]
				if String(hd[4]) in _NO_BLOCK:
					continue
				var c: Vector3 = hd[0]
				var sz: Vector3 = hd[3]
				var local: Vector3 = Basis(Vector3.UP, hd[1]).inverse() * (p - c)
				if absf(local.x) < sz.x * 0.5 + margin and absf(local.z) < sz.z * 0.5 + margin:
					return true
	return false


# Nearest point on a road (city grid, highways, village roads or tracks) and
# the road's direction there.
func nearest_road(p: Vector3, max_d := 150.0) -> Array:
	var nav = main.nav
	var best := Vector3.INF
	var bdir := Vector3.FORWARD
	var bd := max_d
	var p2 := Vector2(p.x, p.z)
	for i in nav.nodes.size():
		var a: Vector3 = nav.nodes[i]
		if absf(a.x - p.x) > max_d + 400.0 or absf(a.z - p.z) > max_d + 400.0:
			continue
		for e in nav.edges[i]:
			if e[0] < i:
				continue
			var b: Vector3 = nav.nodes[e[0]]
			var q := Geometry2D.get_closest_point_to_segment(p2, Vector2(a.x, a.z), Vector2(b.x, b.z))
			var d := q.distance_to(p2)
			if d < bd:
				bd = d
				best = Vector3(q.x, 0, q.y)
				bdir = Vector3(b.x - a.x, 0, b.z - a.z).normalized()
	if best == Vector3.INF:
		return []
	return [best, bdir, bd]


func _ground_y(p: Vector3) -> float:
	return main.terrain.ground_height(p.x, p.z) if not _in_city(p) else 0.1


# A clear spot for a vehicle: on the nearest road, in the right-hand lane,
# away from buildings. Returns [position, yaw].
func vehicle_spot(p: Vector3) -> Array:
	var nr: Array = nearest_road(p, 220.0)
	if nr.is_empty():
		return [p, 0.0]
	var dir: Vector3 = nr[1]
	var right := Vector3(-dir.z, 0, dir.x)
	for k in 12:
		# Slide along the road until the spot is clear.
		var q: Vector3 = nr[0] + dir * (k * 6.0 * (1.0 if k % 2 == 0 else -1.0)) + right * 2.4
		if main.terrain.is_water(q.x, q.z) and not _in_city(q):
			continue
		if not _in_city(q) and blocked_at(q, 1.6):
			continue
		q.y = _ground_y(q)
		return [q, atan2(dir.x, dir.z)]
	var q2: Vector3 = nr[0]
	q2.y = _ground_y(q2)
	return [q2, atan2(dir.x, dir.z)]


# Doors and fixed landmarks are already good places; offsets, village and
# place centres and other computed points get checked.
func _needs_snap(a: String) -> bool:
	if a.contains("+"):
		return true
	if a.begins_with("home") or a in ["mall", "cafe", "clothes", "gun", "pub", "hospital", "police", "garage", "spawn", "park", "fuel", "tourist", "marina", "airport"]:
		return false
	return true


# A spot you can walk to (and stand on). In the city: the pavement edge of the
# nearest street. Outside: the point itself, or the nearest clear dry ground.
func foot_spot(p: Vector3, allow_water := false) -> Vector3:
	if _in_city(p, -2.0):
		var nr: Array = nearest_road(p, 80.0)
		# On a street, the pavement or a doorstep already: keep it.
		if not nr.is_empty() and float(nr[2]) < 10.5:
			return Vector3(p.x, maxf(p.y, 0.1), p.z)
		if not nr.is_empty():
			var dir: Vector3 = nr[1]
			var right := Vector3(-dir.z, 0, dir.x)
			var q: Vector3 = nr[0]
			# The side of the street the point was on.
			var side: float = signf(right.dot(p - q))
			if side == 0.0:
				side = 1.0
			q += right * side * 4.6
			q.y = 0.1
			return q
		return p
	var t = main.terrain
	var ok := func(q: Vector3) -> bool:
		return (allow_water or not t.is_water(q.x, q.z)) and not blocked_at(q, 1.0)
	if ok.call(p):
		return Vector3(p.x, t.ground_height(p.x, p.z), p.z)
	for r in range(1, 12):
		for k in 12:
			var a := k * TAU / 12.0
			var q := p + Vector3(cos(a), 0, sin(a)) * r * 4.0
			if ok.call(q):
				return Vector3(q.x, t.ground_height(q.x, q.z), q.z)
	return p


func _shore(c: Vector2, out: bool) -> Vector3:
	# The nearest stretch of real coast: water that goes on out to the open sea
	# (not a river or a pond), standing on the dry sand a few metres up the beach.
	var t = main.terrain
	var best := Vector3(c.x, 0, c.y)
	var bd := INF
	var fallback := Vector3(c.x, 0, c.y)
	var fd := INF
	for k in 36:
		var a := k * TAU / 36.0
		var dir := Vector2(cos(a), sin(a))
		for i in range(1, 70):
			var q := c + dir * i * 10.0
			if t.base_height(q.x, q.y) >= t.SEA + 0.3:
				continue
			var d := i * 10.0
			var open := true
			for far in [60.0, 140.0, 240.0]:
				var o: Vector2 = q + dir * far
				if t.base_height(o.x, o.y) > t.SEA - 0.5:
					open = false
					break
			if not open:
				if d < fd:
					fd = d
					fallback = Vector3(q.x, t.base_height(q.x, q.y), q.y)
				break
			if d < bd:
				bd = d
				if out:
					var o2 := q + dir * 60.0
					best = Vector3(o2.x, t.SEA - 0.2, o2.y)
				else:
					# Walk back up the beach to dry, gentle sand.
					# Far enough up the sand that a circle of people (or a
					# campfire party) round it stays dry.
					var land := q
					for s in range(2, 30):
						land = q - dir * s * 2.0
						if t.base_height(land.x, land.y) < t.SEA + 1.1:
							continue
						var dry := true
						for r in 8:
							var e: Vector2 = land + Vector2(cos(r * TAU / 8.0), sin(r * TAU / 8.0)) * 9.0
							if t.base_height(e.x, e.y) < t.SEA + 0.5:
								dry = false
								break
						if dry:
							break
					best = Vector3(land.x, t.base_height(land.x, land.y), land.y)
			break
	if bd == INF and not out:
		var dir2 := Vector2(fallback.x - c.x, fallback.z - c.y).normalized()
		var land2 := Vector2(fallback.x, fallback.z) - dir2 * 8.0
		return Vector3(land2.x, t.base_height(land2.x, land2.y), land2.y)
	return best


func where_text(p: Vector3) -> String:
	var best := "the island"
	var bd := INF
	for v in main.terrain.villages:
		var d := Vector2(v.pos.x - p.x, v.pos.y - p.z).length()
		if d < bd:
			bd = d
			best = v.name
	for pl in main.terrain.places:
		var d := Vector2(pl.pos.x - p.x, pl.pos.z - p.z).length()
		if d < bd:
			bd = d
			best = pl.name
	if absf(p.x) < main.world.city_half() and absf(p.z) < main.world.city_half():
		return "the city"
	return best


# ---------------------------------------------------------------- availability

func is_done(id: String) -> bool:
	return int(done.get(id, 0)) > 0


func available(id: String, ignore_cash := false) -> bool:
	var m: Dictionary = missions[id]
	if waiting.has(id):
		return false
	if is_done(id) and not m.get("repeat", false):
		return false
	for a in m.get("after", []):
		if not is_done(a):
			return false
	if m.has("any_after"):
		var any := false
		for a in m.any_after:
			if is_done(a):
				any = true
		if not any:
			return false
	if main.game_day < int(m.get("day", 0)):
		return false
	if main.life.reputation < int(m.get("rep", 0)):
		return false
	if not ignore_cash and not is_done(id) and main.money < cost_of(id):
		return false
	for f in m.get("need", []):
		var neg: bool = String(f).begins_with("!")
		var key: String = String(f).trim_prefix("!")
		if bool(flags.get(key, false)) == neg:
			return false
	var who: String = m.get("giver", "")
	if m.get("partner", false) and (who == "" or not main.people.rel[who].partner):
		return false
	var c := int(m.get("close", 0))
	if c > 0 and (who == "" or main.people.rel[who].close < c):
		return false
	return true


func offers() -> Array:
	var out: Array = []
	for id in order:
		if available(id) and missions[id].get("kind", "main") != "hidden":
			out.append(missions[id])
	return out


func offers_from(who: String) -> Array:
	return offers().filter(func(m): return m.get("giver", "") == who)


func busy_with(who: String) -> bool:
	return active != "" and who in _st.get("people", [])


# ---------------------------------------------------------------- running

# Cheat: play any mission again, as many times as you like, as either body.
func debug_menu(filter := "") -> void:
	var rows: Array = []
	var fem: bool = main.avatar.is_female()
	rows.append({"label": "Body: %s" % ("Female" if fem else "Male"), "sub": "Tap to switch, then pick a mission", "color": Color("6a1b9a"), "call": func():
		main.avatar._idx.female = 0 if fem else 1
		if main.avatar._idx.female == 1 and main.avatar._idx.style in [0, 2, 6]:
			main.avatar._idx.style = 1
		main.avatar._apply()
		debug_menu(filter)})
	if active != "":
		rows.append({"label": "Mark as completed: " + missions[active].title, "sub": "Skip the rest and finish it now", "color": Color("2e7d32"), "call": func():
			main.dialog.close()
			cheat_complete()})
		rows.append({"label": "Stop current: " + missions[active].title, "color": Color("b71c1c"), "call": func():
			cancel()
			debug_menu(filter)})
	var groups := [["main", "Story"], ["people", "Friends, family & partners"], ["challenge", "Island Challenge"], ["date", "Dates & plans"]]
	if filter == "":
		for g in groups:
			var gk: String = g[0]
			var n := 0
			for id in order:
				if missions[id].get("kind", "main") == gk:
					n += 1
			rows.append({"label": g[1], "value": "%d" % n, "call": func(): debug_menu(gk)})
		rows.append({"label": "Close", "call": func(): main.dialog.close()})
		main.dialog.open("Mission picker", rows, "Replay any mission. Your story progress isn't changed.")
		return
	for id in order:
		var m: Dictionary = missions[id]
		if m.get("kind", "main") != filter:
			continue
		var mid: String = id
		rows.append({"label": m.title, "sub": "%s  ·  from %s%s" % [id, main.people.name_of(m.giver), "  ·  done" if is_done(id) else ""], "call": func():
			main.dialog.close()
			if active != "":
				cancel()
			if m.giver != "" and main.people.rel.has(m.giver):
				main.people.know(m.giver, true)
				if m.get("partner", false):
					main.people.rel[m.giver].partner = true
			start(mid)})
	rows.append({"label": "Back", "call": func(): debug_menu("")})
	main.dialog.open("Mission picker", rows, "")


# Cheat: finish the mission being played right now. The steps left are
# skipped, but what they would leave behind still happens, so the story
# carries on as if you played them: homes become yours (free), choices take
# the first answer unless you already chose, flags, outfits, trophies,
# people met, closeness and memories. Then the normal ending (scene, reward).
func cheat_complete() -> void:
	if active == "":
		main.ui.toast("No mission running. Start one first.")
		return
	if waiting.has(active):
		waiting.erase(active)
	var steps: Array = missions[active].steps
	var chosen := not _run_flags.is_empty()
	for i in range(step_i, steps.size()):
		var st: Array = steps[i]
		match String(st[0]):
			"buy_home":
				var h = _home(st[1])
				if h != null and not h.owned:
					h.owned = true
					main.life._update_sign(h)
			"choice":
				if not chosen:
					var o: Array = st[2][0]
					flags[o[1]] = true
					_run_flags[o[1]] = true
					chosen = true
			"flag":
				flags[st[1]] = true
			"outfit":
				unlock_outfit(st[1])
			"trophy":
				give_trophy(st[1])
			"know":
				main.people.know(st[1])
			"close":
				if not replay:
					main.people.add_close(st[1], int(st[2]))
			"memory":
				if not replay:
					main.people.remember(_say(st[1]))
			"gift":
				main.people.gifts[st[1]] = int(main.people.gifts.get(st[1], 0)) + int(st[2])
	_cleanup()
	main.ui.toast("Mission marked as completed")
	step_i = steps.size()
	_complete()


# Checkpoints and replays: a failed mission can go again from its last
# checkpoint (the last step that sets the scene: a place, a car, a talk, a
# fight...). Steps with lasting effects (money, closeness, flags, memories)
# only ever happen once per attempt, and never in a replay.
var replay := false
var _side_done := {}
var _checkpoint := 0
const SIDE_STEPS := ["money", "close", "flag", "memory", "know", "trophy", "rep", "gift", "life"]
const CHECKPOINT_STEPS := ["car", "goto", "drive", "swim", "talk", "scene", "fight", "race", "collect", "survive"]


func start(id: String, from_step := 0, is_replay := false) -> void:
	if main.diag != null:
		main.diag.log_event("mission " + id)
	if active != "":
		main.ui.toast("Finish \"%s\" first" % missions[active].title)
		return
	if not missions.has(id):
		return
	if waiting.has(id):
		_resume(id)
		return
	active = id
	step_i = from_step
	replay = is_replay
	_earned = 0
	_spent = 0
	_money_seen = main.money
	if from_step == 0:
		_side_done.clear()
		_checkpoint = 0
		_run_flags.clear()
	_st = {"people": []}
	main.jobs.stop("")
	var m: Dictionary = missions[id]
	main.ui.toast(("Replay: %s" if replay else ("Mission: %s" if from_step == 0 else "Checkpoint: %s")) % m.title)
	var sc: String = SD.scene_for(id, "start") if from_step == 0 else ""
	if sc != "":
		main.people.scene(sc, _scene_who(m), [], func(): _begin_step())
	else:
		_begin_step()


func fail(why: String) -> void:
	if active == "":
		return
	var id := active
	var title: String = missions[id].title
	_cleanup()
	active = ""
	objective = ""
	var was_replay := replay
	var cp := _checkpoint
	var rows: Array = []
	if cp > 0:
		rows.append({"label": "Retry from checkpoint", "color": Color("6a1b9a"), "call": func():
			main.dialog.close()
			start(id, cp, was_replay)})
	rows.append({"label": "Restart mission" if cp > 0 else "Try again", "color": Color("4a148c") if cp > 0 else Color("6a1b9a"), "call": func():
		main.dialog.close()
		start(id, 0, was_replay)})
	rows.append({"label": "Later", "call": func(): main.dialog.close()})
	main.dialog.open("Mission failed", rows, "%s\n%s" % [title, why])


func cancel() -> void:
	_cleanup()
	active = ""
	objective = ""


const SD = preload("res://scripts/scenes_data.gd")


# The choices that decide a mission's end scene: those made in this run
# (a replay can choose differently), or all flags after loading mid-mission.
func _mission_flags() -> Dictionary:
	return _run_flags if not _run_flags.is_empty() else flags


# Who plays "partner" in a mission scene: the mission giver if they're someone you date.
func _scene_who(m: Dictionary) -> String:
	var g: String = m.get("giver", "")
	if g != "" and main.people.rel.has(g) and main.people.rel[g].partner:
		return g
	return ""


func _complete() -> void:
	var sc: String = SD.scene_for(active, "end")
	var sc_lines: Array = []
	# What you chose decides what you see.
	var cs: Array = SD.choice_scene(active, _mission_flags())
	if cs[0] != "":
		sc = cs[0]
		for ln in cs[1]:
			sc_lines.append([ln[0], _say(ln[1])])
	if sc != "" and not _scene_done:
		_scene_done = true
		main.people.scene(sc, _scene_who(missions[active]), sc_lines, func(): _complete())
		return
	_scene_done = false
	if main.audio != null:
		main.audio.sting()
	var id := active
	var m: Dictionary = missions[id]
	if replay:
		replay = false
		_cleanup()
		active = ""
		objective = ""
		main.dialog.open("Replay complete", [{"label": "OK", "call": func(): main.dialog.close()}], m.title)
		return
	done[id] = int(done.get(id, 0)) + 1
	_track_money()
	var r: Dictionary = m.get("reward", {})
	var parts: Array = []
	var got: int = _earned + int(r.get("money", 0))
	if r.has("money"):
		main.money += int(r.money)
	_money_seen = main.money
	if got > 0:
		parts.append("Earned +%d vix" % got)
	if _spent > 0:
		parts.append("Spent -%d vix" % _spent)
	if r.has("rep"):
		main.life.reputation += int(r.rep)
		parts.append("reputation +%d" % int(r.rep))
	_cleanup()
	active = ""
	objective = ""
	_bump("missions")
	if m.get("kind", "") == "mini":
		_bump("minis")
	if m.get("kind", "main") == "main":
		_bump("main_missions")
	main.dialog.open("Mission complete", [{"label": "OK", "call": func(): main.dialog.close()}], "%s\n%s" % [m.title, "  ".join(parts)])
	main.save_now(false)
	_check_trophies()


func _cleanup() -> void:
	for n in _spawned:
		if is_instance_valid(n):
			# Never delete a vehicle someone is sitting in (you, after the
			# mission ends): it becomes an ordinary parked car instead.
			if n.get("driver") != null or (main.player.vehicle == n):
				if main.traffic != null and not (n in main.traffic.abandoned):
					main.traffic.abandoned.append(n)
				continue
			n.queue_free()
	_spawned.clear()
	if _vehicle != null and is_instance_valid(_vehicle) and _vehicle.driver == null:
		_vehicle.queue_free()
	_vehicle = null
	for who in _st.get("people", []):
		if main.people.is_following(who) and not main.people.rel[who].partner:
			main.people.stop_follow(who)
	_st = {"people": []}
	_ring.visible = false
	main.nav.clear_destination()


func _step() -> Array:
	var steps: Array = missions[active].steps
	return steps[step_i] if step_i < steps.size() else ["end"]


func _next() -> void:
	step_i += 1
	_begin_step()


# ---------------------------------------------------------------- waiting missions
# "Wait for the evening / night" steps don't hold you: the mission is parked
# in `waiting` and you're free (other missions too). Only one mission is ever
# being played; a waiting one resumes when its time comes and you're free.
var waiting := {}          # id -> {step, side, cp, earned, spent, h0, h1, told}


func _in_hours(a: float, b: float) -> bool:
	var h: float = main.sky.hour
	return (h >= a and h < b) if a < b else (h >= a or h < b)


func _park() -> void:
	var id := active
	var s := _step()
	waiting[id] = {"step": step_i, "side": _side_done.keys(), "cp": _checkpoint, "earned": _earned, "spent": _spent,
		"h0": float(s[1]), "h1": float(s[2]), "what": objective, "told": false}
	_cleanup()
	active = ""
	objective = ""
	main.ui.toast("\"%s\" waits: %s. You're free till then." % [missions[id].title, waiting[id].what])


func _resume(id: String) -> void:
	var w: Dictionary = waiting[id]
	waiting.erase(id)
	active = id
	replay = false
	step_i = int(w.step)
	_side_done.clear()
	for k in w.get("side", []):
		_side_done[int(k)] = true
	_checkpoint = int(w.get("cp", 0))
	_earned = int(w.get("earned", 0))
	_spent = int(w.get("spent", 0))
	_money_seen = main.money
	_st = {"people": []}
	main.jobs.stop("")
	main.ui.toast("Back to \"%s\"" % missions[id].title)
	_begin_step()


# Every couple of seconds: a waiting mission whose time has come resumes if
# you're free, or tells you once that it's ready.
func _check_waiting() -> void:
	for id in waiting.keys():
		var w: Dictionary = waiting[id]
		if not _in_hours(float(w.h0), float(w.h1)):
			w.told = false
			continue
		if active == "" and not main.cutscene.playing and not main.dialog.is_open:
			_resume(id)
			return
		if not w.told and active != "":
			w.told = true
			var g: String = missions[id].get("giver", "")
			if g != "":
				main.people.message(g, "It's time for \"%s\". Come when you're done with what you're doing." % missions[id].title, "notify")


# ---------------------------------------------------------------- money in missions
# Missions that buy something (a home, a gift, a ring, a share) charge for it.
# They're only offered once you can afford them, and "Mission complete" shows
# both what you earned and what you spent during the mission.
var _earned := 0
var _spent := 0
var _money_seen := 0


func _track_money() -> void:
	if active == "":
		return
	var d: int = main.money - _money_seen
	if d > 0:
		_earned += d
	elif d < 0:
		_spent -= d
	_money_seen = main.money


# What a mission will charge (pay steps + homes you don't own yet).
func cost_of(id: String) -> int:
	var n := 0
	for st in missions[id].get("steps", []):
		var k: String = st[0]
		if k == "pay":
			n += int(st[1])
		elif k == "buy_home":
			var h = _home(st[1])
			if h != null and not h.owned:
				n += int(h.price)
	return n


func _home(id: String):
	for h in main.life.homes:
		if h.id == id:
			return h
	return null


func _try_pay() -> void:
	var s := _step()
	if _st.get("paid", false):
		return
	var amount := 0
	var what := ""
	var h = null
	if s[0] == "pay":
		amount = int(s[1])
		what = s[2]
	else:
		h = _home(s[1])
		if h == null or h.owned:
			_st["paid"] = true
			_next()
			return
		amount = int(h.price)
		what = h.name
	if replay:
		_st["paid"] = true
		_next()
		return
	if main.money < amount:
		objective = "You need %d vix for %s (you have %d vix). Earn it with jobs." % [amount, what, main.money]
		return
	_st["paid"] = true
	main.money -= amount
	if h != null:
		h.owned = true
		main.life._update_sign(h)
		main.ui.toast("You bought %s!  -%d vix" % [what, amount])
	else:
		main.ui.toast("%s  -%d vix" % [what, amount])
	_next()


func _jump(label: String) -> void:
	var steps: Array = missions[active].steps
	for i in steps.size():
		if steps[i][0] == "label" and steps[i][1] == label:
			step_i = i + 1
			_begin_step()
			return
	_next()


func _say(text: String, who := "") -> String:
	var pf: bool = who != "" and main.people.CAST.has(who) and main.people.is_female(who)
	return Words.fill(text, main.profile.player_name, main.avatar.is_female(), pf)


func _mark(p: Vector3, route := true) -> void:
	_ring.visible = true
	_ring.global_position = p + Vector3.UP * 1.2
	if route:
		main.nav.set_destination(p)


func _begin_step() -> void:
	if active == "":
		return
	var s := _step()
	var kind: String = s[0]
	if kind in SIDE_STEPS:
		if replay or _side_done.has(step_i):
			_next()
			return
		_side_done[step_i] = true
	if kind in CHECKPOINT_STEPS and step_i > 0:
		_checkpoint = step_i
	var keep_people: Array = _st.get("people", [])
	_st = {"people": keep_people, "t": 0.0}
	_ring.visible = false
	match kind:
		"end":
			_complete()
		"talk":
			var who: String = s[1]
			var name: String = main.profile.player_name if who == "me" else (main.people.name_of(who) if who != "" else "")
			if who != "" and who != "me":
				main.people.know(who, true)
			# The acted recording of the line, if there is one (the dialog then
			# doesn't read it with the phone's voice).
			if who != "" and main.voice != null:
				var fem: bool = main.avatar.is_female()
				var vid: String = ("player_f" if fem else "player_m") if who == "me" else who
				if main.people.CAST.has(who) and main.people.CAST[who][5]:
					vid = "partner_f" if main.people.is_female(who) else "partner_m"   # anyone you can date
				main.voice.play_line(vid, Words.fill(String(s[2]), "{name}", fem))
			main.dialog.open(name if name != "" else missions[active].title, [{"label": "Next", "call": func():
				main.dialog.close()
				_next()}], _say(s[2], who))
		"goto", "drive", "swim", "photo":
			var p = anchor(s[1])
			if p == null:
				_next()
				return
			if kind == "drive":
				p = vehicle_spot(p)[0]
			elif kind != "swim" and _needs_snap(String(s[1])):
				p = foot_spot(p)
			_st.p = p
			_st.r = float(s[3]) if s.size() > 3 and kind != "photo" else (4.0 if kind == "photo" else 9.0)
			objective = _say(s[2])
			_mark(p, kind != "swim")
		"car":
			var p = anchor(s[2])
			if p == null:
				p = main.player.global_position + Vector3(5, 0, 0)
			var vs: Array = vehicle_spot(p)
			if s[1] in ["heli"]:
				vs = [foot_spot(p), 0.0]
			_vehicle = _make_vehicle(s[1], (vs[0] as Vector3) + Vector3.UP * 0.8)
			_vehicle.rotation.y = float(vs[1])
			_next()
		"getin":
			objective = _say(s[1])
			if _vehicle != null:
				_mark(_vehicle.global_position, true)
		"deliver":
			var p = anchor(s[1])
			p = vehicle_spot(p)[0]
			_st.p = p
			_st.r = 10.0
			objective = _say(s[2])
			_mark(p)
		"fight":
			var p = anchor(s[4])
			if p == null:
				p = main.player.global_position
			p = foot_spot(p)
			_st.p = p
			_st.foes = []
			_st.spawned = false
			_st.kind = s[1]
			_st.n = int(s[2])
			_st.weapons = s[3]
			objective = _say(s[5])
			_mark(p)
		"wanted":
			main.npcs.set_wanted(int(s[1]))
			_next()
		"roadblock":
			# Police cars parked across the road part-way to the destination,
			# with officers beside them: find a way round (or through).
			var dest = anchor(s[1])
			if dest != null:
				var route: PackedVector3Array = main.nav.find_route(main.player.global_position, vehicle_spot(dest)[0])
				if route.size() >= 3:
					var k: int = clampi(int(route.size() * 0.4), 1, route.size() - 2)
					var at: Vector3 = route[k]
					var along: Vector3 = (route[k + 1] - route[k - 1])
					along.y = 0.0
					along = along.normalized() if along.length() > 0.1 else Vector3.FORWARD
					var side := Vector3(-along.z, 0, along.x)
					for sx in [-1.6, 1.6]:
						var pc = _make_vehicle("police", at + side * sx + Vector3.UP * 0.8)
						pc.rotation.y = atan2(-side.x, -side.z)
					for sx2 in [-3.5, 3.5]:
						var cop = main.npcs.spawn("cop", at + side * sx2 - along * 2.0, -1, "pistol")
						if cop != null:
							_spawned.append(cop)
					main.ui.toast("Roadblock ahead!")
			_next()
		"escape":
			objective = _say(s[1])
		"chase", "follow":
			var a = vehicle_spot(anchor(s[2]))[0]
			var b = vehicle_spot(anchor(s[3]))[0]
			_st.route = main.nav.find_route(a, b)
			if _st.route.size() < 2:
				_st.route = PackedVector3Array([a, b])
			_st.pos_i = 0.0
			_st.target = _make_vehicle(s[1], a + Vector3.UP * 0.8, true)
			_st.hold = 0.0
			_st.lost = 0.0
			objective = _say(s[4])
		"race":
			var pts: Array = []
			for an in s[2]:
				var q = anchor(an)
				if q != null:
					pts.append(foot_spot(q, s[1] == "swim") if s[1] in ["run", "swim"] else vehicle_spot(q)[0])
			_st.pts = pts
			_st.ci = 0
			_st.mode = s[1]
			_st.rival_d = 0.0
			_st.rival_speed = float(s[4]) if s.size() > 4 else 14.0
			_st.total = _path_len(pts)
			_st.rival = _make_rival(s[1], pts[0])
			objective = _say(s[3])
			_mark(pts[0], s[1] != "swim")
			if s[1] in ["run", "swim"]:
				pass
		"collect":
			var p = anchor(s[1])
			_st.items = []
			for i in int(s[2]):
				if String(s[1]).ends_with(":stash"):
					# Hidden in a particular spot (a cave's back wall, a stash).
					_st.items.append(_make_item(Vector3(p.x, main.terrain.ground_height(p.x, p.z), p.z)))
					continue
				var a := i * TAU / float(s[2]) + _rng.randf() * 0.5
				var q: Vector3 = p + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(6.0, 22.0)
				q = foot_spot(q, String(s[1]).begins_with("sea:"))
				_st.items.append(_make_item(q))
			objective = _say(s[3])
			_mark(p)
		"escort":
			var who: String = s[1]
			main.people.know(who, true)
			if not main.people.is_following(who):
				main.people.follow(who)
			_st.people.append(who)
			var p = anchor(s[2])
			if _needs_snap(String(s[2])):
				p = foot_spot(p)
			_st.p = p
			_st.r = 10.0
			_st.who = who
			objective = _say(s[3])
			_mark(p)
		"bye":
			var who: String = s[1]
			if main.people.is_following(who) and not main.people.rel[who].partner:
				main.people.stop_follow(who)
			_st.people.erase(who)
			_next()
		"survive":
			_st.left = float(s[1])
			_st.kind = s[2]
			_st.wave = 0.0
			objective = _say(s[3])
		"note":
			_notes.erase(s[1])
			objective = _say(s[2])
		"hour":
			_st.h0 = float(s[1])
			_st.h1 = float(s[2])
			objective = _say(s[3])
			# Not the right time yet: the mission steps aside and waits, so you
			# can do other missions meanwhile; it comes back on its own.
			if not replay and not _in_hours(float(s[1]), float(s[2])):
				_park()
		"together":
			# ["together", kind, who] — cook / tv / night / dress at home.
			main.people.together(s[2], s[1], func(): _next())
		"life":
			main.life.set(s[1], maxf(float(main.life.get(s[1])), float(s[2])))
			_next()
		"scene":
			# ["scene", kind, who, [[speaker, text], ...]] — a short "video".
			var lines: Array = []
			for ln in s[3]:
				lines.append([ln[0], _say(ln[1])])
			var extra: Array = main.people.parents_of(s[2]) if s[1] == "parents" else []
			main.people.scene(s[1], s[2], lines, func(): _next(), extra, (s[4] as Dictionary).duplicate() if s.size() > 4 else {})
		"choice":
			var rows: Array = []
			for opt in s[2]:
				var o: Array = opt
				var cost: int = int(o[2]) if o.size() > 2 else 0
				rows.append({"label": _say(o[0]), "sub": ("You have %d vix" % main.money) if cost > 0 else "", "enabled": main.money >= cost, "call": func():
					flags[o[1]] = true
					_run_flags[o[1]] = true
					if cost > 0:
						main.money -= cost
						main.ui.toast("-%d vix" % cost)
					main.dialog.close()
					_next()})
			main.dialog.open(missions[active].title, rows, _say(s[1]))
		"if":
			if flags.get(s[1], false):
				_jump(s[2])
			else:
				_next()
		"label":
			_next()
		"jump":
			_jump(s[1])
		"know":
			main.people.know(s[1])
			_next()
		"close":
			main.people.add_close(s[1], int(s[2]))
			_next()
		"money":
			main.money += int(s[1])
			main.ui.toast(("+%d vix" if int(s[1]) >= 0 else "-%d vix") % absi(int(s[1])))
			_next()
		"pay", "buy_home":
			# You pay for it now (["pay", amount, "what"] / ["buy_home", id]).
			# Short of cash (you spent it mid-mission)? The step waits.
			_st["paid"] = false
			_try_pay()
		"rep":
			main.life.reputation += int(s[1])
			_next()
		"flag":
			var first: bool = not flags.get(s[1], false)
			flags[s[1]] = true
			if first and String(s[1]).begins_with("biz_"):
				main.people.scene("business", "", [], func(): _next())
			else:
				_next()
		"gift":
			main.people.gifts[s[1]] = int(main.people.gifts.get(s[1], 0)) + int(s[2])
			_next()
		"outfit":
			unlock_outfit(s[1])
			_next()
		"trophy":
			give_trophy(s[1])
			_next()
		"memory":
			main.people.remember(_say(s[1]))
			_next()
		"moment":
			var who: String = s[1]
			if not main.people.is_following(who):
				main.people.follow(who)
			main.people.bring_followers()
			var k: String = s[2]
			await get_tree().create_timer(0.3).timeout
			main.people.moment(who, k)
			_next()
		"toast":
			main.ui.toast(_say(s[1]))
			_next()
		"sleep":
			main.places.sleep_until_morning()
			_next()
		"warp":
			# ["warp", anchor]: you wake up somewhere else (after a knock-out:
			# taken to hospital). Health back to full.
			var wp = anchor(s[1])
			if wp != null:
				main.teleport(foot_spot(wp) + Vector3.UP * 0.5)
			main.player.health = 100.0
			_next()
		"days":
			# Time away from the island: skip ahead, arrive back in the evening.
			main.sky.day += int(s[1])
			main.sky.set_hour(18.0)
			_next()
		_:
			_next()


func _physics_process(delta: float) -> void:
	if main == null or main.in_menu:
		return
	_track_money()
	_t -= delta
	if _t <= 0.0:
		_t = 2.0
		_check_waiting()
		# Let a beginner finish the tutorial before the calls start.
		if main.tutorial != null and main.tutorial.active():
			return
		_send_offers()
		_mini_stories(2.0)
		_partner_invites(2.0)
	if active == "":
		return
	if main.player.is_dead():
		fail("You were knocked out.")
		return
	var s := _step()
	var kind: String = s[0]
	var p = main.player
	var pp: Vector3 = p.global_position
	_st.t = float(_st.get("t", 0.0)) + delta
	_ring.rotation.y += delta
	match kind:
		"goto", "drive", "swim", "photo", "deliver", "escort":
			var target: Vector3 = _st.p
			var d := Vector2(target.x - pp.x, target.z - pp.z).length()
			var ok: bool = d < float(_st.r)
			if kind == "drive" and not p.is_driving():
				ok = false
			if kind == "swim" and not p.is_swimming():
				if ok and p.is_driving() and not _st.get("hop_hint", false):
					_st.hop_hint = true
					main.ui.toast("Hop out and swim the last bit!")
				ok = false
			if kind == "deliver":
				ok = _vehicle != null and is_instance_valid(_vehicle) and _vehicle.global_position.distance_to(target) < 12.0 and p.is_driving()
				if _vehicle == null or not is_instance_valid(_vehicle):
					fail("The vehicle was lost.")
					return
			if kind == "escort":
				var hm = main.people.node_of(_st.who)
				ok = ok and hm != null and hm.global_position.distance_to(pp) < 25.0
			if kind == "photo" and ok:
				return      # waits for the PHOTO button
			if ok:
				_next()
		"getin":
			if _vehicle != null and is_instance_valid(_vehicle) and p.is_driving() and p.vehicle == _vehicle:
				_next()
			elif _vehicle != null and is_instance_valid(_vehicle):
				_ring.global_position = _vehicle.global_position + Vector3.UP * 1.2
		"fight":
			var target: Vector3 = _st.p
			if not _st.spawned and pp.distance_to(target) < 55.0:
				_st.spawned = true
				_ring.visible = false
				main.nav.clear_destination()
				for i in int(_st.n):
					var a := i * TAU / float(_st.n)
					var q := target + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(4.0, 10.0)
					q = foot_spot(q) + Vector3.UP * 0.5
					var k: String = _st.kind
					var over := {}
					if k == "soldier":
						over = {"shirt": Color("556b2f"), "pants": Color("3b4a24"), "hat": 5, "hat_color": Color("4b5320"), "female": false}
						k = "gang"
					elif k == "bandit":
						over = {"shirt": Color("5d4037"), "pants": Color("3e2723"), "hat": 4, "hat_color": Color("6d4c41")}
						k = "gang"
					var ws: Array = _st.weapons
					var n = main.npcs.spawn(k if k != "cop" else "gang", q, int(flags.get("enemy_gang", 1)) % main.world.GANGS.size(), ws[i % ws.size()], over)
					n.set_meta("mission", true)
					n.attack(p)
					_st.foes.append(n)
				# Friends who fight beside you (["fight", ..., objective, [ids]]):
				# tough, never knocked out, always on the nearest rival.
				_st.allies = []
				if s.size() > 6:
					var k2 := 0
					for fid in s[6]:
						var q2: Vector3 = foot_spot(pp + Vector3(cos(k2 * 1.7), 0, sin(k2 * 1.7)) * 2.5) + Vector3.UP * 0.5
						var ov: Dictionary = main.people.look_of(String(fid)).duplicate()
						var al = main.npcs.spawn("civ", q2, -1, "fist", ov)
						al.brave = true
						al.hp = 100000.0
						al.set_meta("mission", true)
						al.set_meta("ally", true)
						_st.allies.append(al)
						_spawned.append(al)
						k2 += 1
			elif _st.spawned:
				var alive := 0
				for f in _st.foes:
					if is_instance_valid(f) and not f.is_dead():
						alive += 1
				objective = _say(s[5]) + "  (%d left)" % alive
				for al in _st.get("allies", []):
					if is_instance_valid(al) and (al.state != "attack" or al.target == null or not is_instance_valid(al.target) or al.target.is_dead()):
						var best = null
						var bd := 1e9
						for f in _st.foes:
							if is_instance_valid(f) and not f.is_dead():
								var dd: float = (f.global_position as Vector3).distance_to(al.global_position)
								if dd < bd:
									bd = dd
									best = f
						if best != null:
							al.attack(best)
				if alive == 0:
					_next()
		"escape":
			if main.npcs.wanted == 0:
				_next()
		"chase", "follow":
			_drive_target(delta, kind == "chase")
		"race":
			_run_race(delta)
		"collect":
			var left := 0
			for it in _st.items:
				if is_instance_valid(it):
					if it.global_position.distance_to(pp) < 2.2:
						it.queue_free()
						main.ui.toast("Got it!")
					else:
						left += 1
						it.rotation.y += delta * 2.0
			objective = _say(s[3]) + "  (%d left)" % left
			if left == 0:
				_next()
		"survive":
			_st.left = float(_st.left) - delta
			_st.wave = float(_st.wave) - delta
			if _st.wave <= 0.0:
				_st.wave = 14.0
				var foes := 0
				for n in main.npcs.hostiles():
					foes += 1
				if foes < 4:
					main.npcs.start_event("bandits" if _st.kind == "bandit" else "ambush")
			objective = _say(s[3]) + "  %ds" % int(_st.left)
			if _st.left <= 0.0:
				_next()
		"note":
			if _notes.has(s[1]):
				_notes.erase(s[1])
				_next()
		"pay", "buy_home":
			_try_pay()
		"hour":
			var h: float = main.sky.hour
			var a: float = _st.h0
			var b: float = _st.h1
			var inside: bool = (h >= a and h < b) if a < b else (h >= a or h < b)
			if inside:
				_next()


func context_label() -> String:
	if active == "":
		return ""
	var s := _step()
	if s[0] == "photo" and _st.has("p") and Vector2(_st.p.x - main.player.global_position.x, _st.p.z - main.player.global_position.z).length() < float(_st.r):
		return "PHOTO"
	return ""


func activate() -> bool:
	if context_label() == "PHOTO":
		main.player.human.play("photo", 1.2)
		main.ui.toast("Snap!")
		main.people.remember("Photo at %s" % where_text(main.player.global_position))
		_bump("photos")
		_next()
		return true
	return false


func status_text() -> String:
	if active == "":
		return ""
	var s := _step()
	var extra := ""
	if s[0] in ["goto", "drive", "deliver", "escort", "fight", "swim", "photo"] and _st.has("p"):
		var d: float = main.player.global_position.distance_to(_st.p)
		extra = "  %s" % (("%d m" % int(d)) if d < 1000.0 else ("%.1f km" % (d / 1000.0)))
	if s[0] == "race" and _st.has("pts"):
		extra = "  checkpoint %d/%d" % [int(_st.ci) + 1, _st.pts.size()]
	return "★ " + objective + extra


# ---------------------------------------------------------------- vehicles, rivals, items

func _make_vehicle(vtype: String, pos: Vector3, ai := false):
	var car = (main.HELI_SCRIPT if vtype == "heli" else CAR).new()
	car.vtype = vtype
	if vtype != "heli":
		car.body_color = Color.from_hsv(_rng.randf(), 0.6, 0.75)
		if ai:
			car.ai = true
			car.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
			car.freeze = true
	main.add_child(car)
	car.global_position = pos
	_spawned.append(car)
	return car


func _make_rival(mode: String, at: Vector3):
	if mode in ["run", "swim"]:
		var hm = Humanoid.new()
		main.add_child(hm)
		hm.build({"shirt": Color("ff7043"), "top": 9 if mode == "swim" else 0, "bottom": 5 if mode == "swim" else 1, "female": false, "hair_style": 2})
		hm.global_position = at
		_spawned.append(hm)
		return hm
	return _make_vehicle(mode, at + Vector3.UP * 0.8, true)


func _make_item(at: Vector3) -> Node3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.6, 0.6, 0.6)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("ffca28")
	mat.emission_enabled = true
	mat.emission = Color("ffb300")
	mat.emission_energy_multiplier = 0.8
	bm.material = mat
	mi.mesh = bm
	main.add_child(mi)
	mi.global_position = at + Vector3.UP * 0.6
	_spawned.append(mi)
	return mi


func _path_len(pts: Array) -> float:
	var L := 0.0
	for i in range(1, pts.size()):
		L += (pts[i] as Vector3).distance_to(pts[i - 1])
	return L


func _along(pts: Array, d: float) -> Array:
	# Point and direction at distance d along the path.
	for i in range(1, pts.size()):
		var seg: float = (pts[i] as Vector3).distance_to(pts[i - 1])
		if d <= seg or i == pts.size() - 1:
			var k := clampf(d / maxf(seg, 0.01), 0.0, 1.0)
			return [(pts[i - 1] as Vector3).lerp(pts[i], k), ((pts[i] as Vector3) - pts[i - 1]).normalized()]
		d -= seg
	return [pts[-1], Vector3.FORWARD]


func _place_mover(node: Node3D, pos: Vector3, dir: Vector3, water := false) -> void:
	var y: float = main.terrain.SEA - 0.4 if water else (main.terrain.ground_height(pos.x, pos.z) if absf(pos.x) > main.world.city_half() or absf(pos.z) > main.world.city_half() else 0.1)
	var flat := Vector3(dir.x, 0, dir.z).normalized()
	if flat.length() < 0.5:
		flat = Vector3.FORWARD
	if node is Humanoid:
		node.global_position = Vector3(pos.x, y, pos.z)
		node.rotation.y = atan2(-flat.x, -flat.z) + PI
	else:
		node.global_transform = Transform3D(Basis.looking_at(-flat, Vector3.UP), Vector3(pos.x, y + 0.1, pos.z))


func _run_race(delta: float) -> void:
	var pts: Array = _st.pts
	var pp: Vector3 = main.player.global_position
	var ci: int = _st.ci
	var mode: String = _st.mode
	# Rival moves along the course.
	_st.rival_d = float(_st.rival_d) + float(_st.rival_speed) * delta
	var rv = _st.rival
	if is_instance_valid(rv):
		var a := _along(pts, _st.rival_d)
		_place_mover(rv, a[0], a[1], mode == "swim")
		if rv is Humanoid:
			rv.mode = "swim" if mode == "swim" else "run"
			rv.speed = _st.rival_speed
			rv.animate(delta)
	if float(_st.rival_d) >= float(_st.total) + 2.0:
		fail("Your rival got there first.")
		return
	var target: Vector3 = pts[ci]
	if Vector2(target.x - pp.x, target.z - pp.z).length() < (12.0 if mode not in ["run", "swim"] else 6.0):
		_st.ci = ci + 1
		if _st.ci >= pts.size():
			_bump("races_won")
			if mode == "swim":
				_bump("swims_won")
			main.ui.toast("You win!")
			_next()
			return
		main.ui.toast("Checkpoint %d/%d" % [int(_st.ci), pts.size()])
		_mark(pts[_st.ci], mode != "swim")


func _drive_target(delta: float, chase: bool) -> void:
	var car = _st.target
	if not is_instance_valid(car):
		_next()
		return
	if not car.ai:
		# Rammed and stopped: caught.
		if chase:
			main.ui.toast("Got them!")
			_next()
		return
	var route: PackedVector3Array = _st.route
	var spd := 17.0 if chase else 11.0
	var pp: Vector3 = main.player.global_position
	var d: float = car.global_position.distance_to(pp)
	if not chase and d < 18.0:
		spd = 6.0          # don't get too close when tailing
	_st.pos_i = float(_st.pos_i) + spd * delta
	var a := _along(Array(route), _st.pos_i)
	_place_mover(car, a[0] + Vector3(a[1].z, 0, -a[1].x) * -2.8, a[1])
	_ring.visible = true
	_ring.global_position = car.global_position + Vector3.UP * 3.0
	if chase:
		if d < 9.0:
			_st.hold = float(_st.hold) + delta
			if _st.hold > 3.0:
				main.ui.toast("Got them!")
				_next()
				return
		else:
			_st.hold = 0.0
		if float(_st.pos_i) >= _path_len(Array(route)):
			fail("They got away.")
	else:
		if d > 140.0:
			_st.lost = float(_st.lost) + delta
			if _st.lost > 6.0:
				fail("You lost them.")
				return
		else:
			_st.lost = 0.0
		if d < 6.0:
			_st.close_t = float(_st.get("close_t", 0.0)) + delta
			if _st.close_t > 4.0:
				fail("They spotted you.")
				return
		if float(_st.pos_i) >= _path_len(Array(route)):
			_next()


# ---------------------------------------------------------------- offers (phone messages)

func _send_offers() -> void:
	if main.people == null:
		return
	for id in order:
		if offered.has(id):
			continue
		var m: Dictionary = missions[id]
		if m.get("kind", "main") in ["hidden", "date"]:
			continue
		# Needs money you don't have yet: the giver tells you once what to save.
		if not available(id) and not is_done(id) and available(id, true) and not flags.get("cash_hint_" + id, false) and main.dialog != null and not main.dialog.is_open:
			flags["cash_hint_" + id] = true
			var gw: String = m.get("giver", "")
			if gw != "":
				main.people.know(gw, true)
				main.people.message(gw, "%s: you'll need %d vix for this one. Save up (jobs, missions) and I'll call you." % [m.title, cost_of(id)], "notify")
		if available(id):
			var who: String = m.get("giver", "")
			# A real call needs a free screen. Busy (the "Mission complete" box,
			# a scene, the phone, another call)? Wait and ring when it's free -
			# never just a "...is calling" note you can't answer.
			if who != "" and main.papps != null and (main.dialog.is_open or main.cutscene.playing or active != "" or main.papps.ringing or main.phone.open):
				if active == "":
					return
			offered[id] = true
			if who != "":
				main.people.know(who, true)
				var mmsg: String = m.get("msg", "I've got something for you. Check Missions.")
				var mid: String = id
				if main.papps != null and not main.dialog.is_open and not main.cutscene.playing and active == "":
					# They ring you about it: pick up to hear the plan and start right away.
					main.people.message(who, mmsg, "notify")
					main.papps.incoming_call(who, _say(mmsg, who), [
						{"label": "I'm on it", "color": Color("6a1b9a"), "call": func():
							main.dialog.close()
							if active == "":
								start(mid)},
						{"label": "Later (it's in Missions)", "call": func(): main.dialog.close()},
					])
				else:
					main.people.message(who, mmsg, "notify")
			return      # one at a time


# ---------------------------------------------------------------- dates

const DATE_SPOTS := [
	["cafe", "Coffee at the café", "cafe", -1, -1, "coffee"],
	["cinema", "A movie at the mall", "mall", -1, -1, "movies"],
	["sunset", "Sunset on the beach", "beach:Sunny Bay", 17, 20, "the beach"],
	["picnic", "Picnic in the park", "park", 9, 18, "nature"],
	["stars", "Stargazing at the observatory", "p:observatory", 20, 4, "the stars"],
	["view", "Mountain view", "p:radio", 7, 19, "the mountains"],
	["dance", "Dancing at the pub", "pub", 19, 2, "dancing"],
	["lighthouse", "Walk to the lighthouse", "v:Lighthouse Point", 8, 20, "the beach"],
]


func date_menu(who: String) -> void:
	var rows: Array = []
	for ds in DATE_SPOTS:
		var spot: Array = ds
		var t := "any time" if spot[3] < 0 else "%d:00–%d:00" % [spot[3], spot[4]]
		rows.append({"label": spot[1], "sub": t, "call": func():
			main.dialog.close()
			_start_date(who, spot)})
	rows.append({"label": "Not now", "call": func(): main.dialog.close()})
	main.dialog.open("Where to?", rows, "%s likes %s." % [main.people.name_of(who), main.people.rel[who].likes])


func _start_date(who: String, spot: Array) -> void:
	var id := "date_%s_%s" % [who, spot[0]]
	var steps: Array = [["escort", who, spot[2], "Take %s to %s" % [main.people.name_of(who), spot[1].to_lower()]]]
	if spot[3] >= 0:
		steps.append(["hour", float(spot[3]), float(spot[4]), "Wait until %d:00 (sleep or pass time)" % spot[3]])
	var liked: bool = main.people.rel[who].likes == spot[5]
	steps.append(["talk", who, "This is perfect. %s" % ("I LOVE %s!" % spot[5] if liked else "Thanks for bringing me here.")])
	steps.append(["close", who, 12 if liked else 6])
	var together: bool = main.people.rel[who].partner
	steps.append(["choice", "How do you end the date?", [["Hold hands for a while", "d_hold"], ["A hug", "d_hug"], ["A kiss", "d_kiss"]] if together else [["Walk them home", "d_hold"], ["A hug", "d_hug"]]])
	steps.append(["if", "d_kiss", "kiss"])
	steps.append(["if", "d_hug", "hug"])
	steps.append(["moment", who, "slow_dance" if spot[0] == "dance" else "hug"])
	steps.append(["jump", "end"])
	steps.append(["label", "kiss"])
	steps.append(["moment", who, "kiss"])
	steps.append(["jump", "end"])
	steps.append(["label", "hug"])
	steps.append(["moment", who, "hug"])
	steps.append(["label", "end"])
	steps.append(["memory", "Date with %s: %s" % [main.people.name_of(who), spot[1].to_lower()]])
	missions[id] = {"id": id, "title": "Date: %s" % spot[1], "kind": "date", "giver": who, "steps": steps, "repeat": true, "reward": {}}
	flags.erase("d_hold")
	flags.erase("d_hug")
	flags.erase("d_kiss")
	main.people.rel[who].dates = int(main.people.rel[who].get("dates", 0)) + 1
	_bump("dates")
	start(id)


# ---------------------------------------------------------------- random mini stories

var _inv_t := 300.0
var _scene_done := false


# Your partners call or text with plans: cook at home, TV night, the cinema,
# dinner out, a sleepover, meeting their parents, a shopping trip.
func _partner_invites(dt: float) -> void:
	if active != "" or main.npcs.wanted > 0 or main.cutscene.playing:
		return
	_inv_t -= dt
	if _inv_t > 0.0:
		return
	_inv_t = _rng.randf_range(90.0, 240.0)
	# Plans come about once or twice a week per partner (a game day is 24 real
	# minutes), never more than one a day across all partners.
	var today: int = main.game_day
	if int(flags.get("last_inv_day", -9)) >= today:
		return
	var ps: Array = []
	for p in main.people.partners():
		var r: Dictionary = main.people.rel[p]
		if not r.has("next_inv"):
			r["next_inv"] = today + _rng.randi_range(1, 3)
		if int(r.next_inv) <= today:
			ps.append(p)
	if ps.is_empty():
		return
	var who: String = ps[_rng.randi() % ps.size()]
	main.people.rel[who]["next_inv"] = today + _rng.randi_range(3, 5)
	flags["last_inv_day"] = today
	var m = invite(who)
	if m == null:
		return
	missions[m.id] = m
	var call: bool = _rng.randf() < 0.5
	var yes := func():
		main.dialog.close()
		main.people.rel[who]["skips"] = 0
		main.people.add_close(who, 1)
		start(m.id)
	var no := func():
		main.dialog.close()
		_skipped_invite(who)
	if call:
		# A real phone call: answer it and talk, or let it ring out.
		main.papps.incoming_call(who, _say(m.msg, who), [
			{"label": "Yes! Let's do it", "color": Color("ad1457"), "call": yes},
			{"label": "Not now, sorry", "call": no},
		], func(): _skipped_invite(who))
		return
	main.people.message(who, m.msg, "notify")
	main.dialog.open("Message from %s" % main.people.name_of(who), [
		{"label": "Yes!", "color": Color("ad1457"), "call": yes},
		{"label": "Not now", "call": no},
	], _say(m.msg))


# Saying "Not now" once is fine (you may be busy with another mission). Only
# turning down their plans again, without saying yes in between, costs a heart.
func _skipped_invite(who: String) -> void:
	var r: Dictionary = main.people.rel[who]
	r["skips"] = int(r.get("skips", 0)) + 1
	var n: String = main.people.name_of(who)
	if int(r.skips) < 2:
		main.people.message(who, ["No worries, another time 🙂", "Okay! Next time then.", "Busy? That's fine, we'll do it soon."][_rng.randi() % 3])
		r["pending"] = maxi(0, int(r.get("pending", 0)) - 1)  # no reply needed
		return
	r["skips"] = 0
	main.people.ignored_invite(who)
	main.people.add_close(who, -20)
	main.people.message(who, "You keep saying not now... 😕")
	main.ui.toast("%s feels left out  (-1 ♥)" % n)


func invite(who: String, kind := "") -> Variant:
	var P = main.people
	var r: Dictionary = P.rel[who]
	var n: String = P.name_of(who)
	var h: float = main.sky.hour
	var hid: String = r.get("home", "")
	var home := "home:" + hid if hid != "" else "home"
	if kind == "":
		var opts: Array = ["movie", "dinner", "dress"]
		if r.living:
			opts.append("cook")
			opts.append("cook")
			if h >= 16.0 or h < 1.0:
				opts.append("tv")
				opts.append("tv")
		elif h >= 18.0 or h < 2.0:
			opts.append("sleepover")
		if not flags.get("met_parents_" + who, false) and r.close >= 75:
			opts.append("parents")
			opts.append("parents")
		kind = opts[_rng.randi() % opts.size()]
	var steps: Array = []
	var msg := ""
	var title := ""
	match kind:
		"cook":
			title = "Dinner at home"
			msg = "I'm cooking tonight! Come home and help me? 🍲"
			steps = [["goto", home, "Go home to %s" % n], ["together", "cook", who]]
		"tv":
			title = "TV night"
			msg = "Movie marathon on the sofa tonight? I've got snacks."
			steps = [["hour", 18.0, 23.9, "Wait for the evening"], ["goto", home, "Go home to %s" % n], ["together", "tv", who]]
		"sleepover":
			title = "Sleepover"
			msg = "Stay over tonight? I'll make breakfast in the morning ❤️"
			steps = [["escort", who, home, "Bring %s home" % n], ["hour", 20.0, 2.0, "Wait for the night"], ["together", "night", who]]
		"movie":
			title = "Movie date"
			msg = "There's a new film at Starlight Cinema. Take me? 🎬"
			steps = [["escort", who, "mall", "Take %s to the cinema at the mall" % n], ["money", -24],
				["scene", "cinema", who, [[1, "Popcorn, check. Your hand, check."], [-1, "The lights go down..."], [1, "Did you just jump?"], [0, "No. Maybe."]]],
				["close", who, 6], ["memory", "Went to the cinema with %s" % n]]
		"dinner":
			title = "Dinner date"
			msg = "Dinner tonight? Somewhere nice. Dress up 😉"
			steps = [["escort", who, "cafe", "Take %s to dinner at the café" % n], ["money", -40],
				["scene", "dinner_date", who, [[1, "You actually dressed up!"], [0, "Only for you."], [1, "So... what's your dream?"], [0, "This. Right here."]]],
				["close", who, 6], ["memory", "Dinner date with %s" % n]]
		"dress":
			title = "Shopping trip"
			msg = "Let me pick your outfit for once. Meet me at the clothes shop?"
			steps = [["escort", who, "clothes", "Go to the clothes shop with %s" % n], ["together", "dress", who]]
		"parents":
			var vs: Array = main.terrain.villages
			var v: Dictionary = vs[abs(who.hash()) % vs.size()]
			title = "Meet the parents"
			msg = "My parents want to meet you! Sunday lunch at their house in %s. Please be nice 😅" % v.name
			steps = [["escort", who, "v:" + v.name, "Take %s to the parents' house in %s" % [n, v.name]],
				["scene", "parents", who, [[2, "So YOU'RE the one we keep hearing about!"], [3, "What do you do for a living, then?"], [0, "A bit of everything, sir."], [2, "Have more food, you're too thin!"], [1, "They like you. I can tell."]]],
				["flag", "met_parents_" + who], ["close", who, 10], ["memory", "Met %s's parents in %s" % [n, v.name]]]
		_:
			return null
	return {"id": "inv_%s_%s_%d" % [who, kind, _rng.randi() % 100000], "title": title, "giver": who, "msg": msg,
		"steps": steps, "kind": "date", "reward": {}, "repeat": false}


func _mini_stories(dt: float) -> void:
	if active != "" or main.interiors.inside() or main.npcs.wanted > 0:
		return
	_mini_t -= dt
	if _mini_t > 0.0:
		return
	_mini_t = _rng.randf_range(300.0, 720.0)
	if _rng.randf() < 0.35:
		return
	var m = DATA.mini_story(_rng, self)
	if m == null:
		return
	missions[m.id] = m
	main.people.message(m.giver, m.msg)
	main.dialog.open(m.title, [
		{"label": "I'll help", "color": Color("6a1b9a"), "call": func():
			main.dialog.close()
			start(m.id)},
		{"label": "Not now", "call": func(): main.dialog.close()},
	], _say(m.msg))


# ---------------------------------------------------------------- outfits & trophies

func unlock_outfit(id: String) -> void:
	var o = DATA.OUTFITS.get(id, null)
	if o == null:
		return
	var lk: Dictionary = o.get("f", o.look) if main.avatar.is_female() else o.look
	main.life.store_outfit(lk)
	main.ui.toast("New outfit: %s (in your wardrobe)" % o.name)
	flags["outfit_" + id] = true


func _bump(k: String, n := 1) -> void:
	stats[k] = int(stats.get(k, 0)) + n


func give_trophy(id: String) -> void:
	if trophies.has(id) or not DATA.TROPHIES.has(id):
		return
	trophies[id] = true
	var t: Array = DATA.TROPHIES[id]
	main.money += int(t[2])
	if t.size() > 3 and t[3] != "":
		unlock_outfit(t[3])
	main.ui.toast("🏆 Trophy: %s  +%d vix" % [t[0], int(t[2])])


func _check_trophies() -> void:
	for id in DATA.TROPHIES:
		if not trophies.has(id) and DATA.trophy_met(id, self):
			give_trophy(id)


var _tc := 0.0


func _process(delta: float) -> void:
	_tc -= delta
	if _tc <= 0.0 and main != null and not main.in_menu:
		_tc = 5.0
		_check_trophies()
