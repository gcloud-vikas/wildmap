# Walk-in interiors: your home (bed, fridge, wardrobe, furniture upgrades,
# TV), the hospital, gun shop, clothes shop, café and the Wildmap Mall (shops,
# salon, supermarket, food court, café and cinema).
# Like GTA, going through a door fades to black and puts you in the room,
# which is built far away from the island; leaving puts you back outside.
extends Node3D

const MB = preload("res://scripts/mesh_builder.gd")
const Humanoid = preload("res://scripts/humanoid.gd")
const Logo = preload("res://scripts/logo.gd")
const Signs = preload("res://scripts/signs.gd")

const ORIGIN := Vector3(7000, 2, 7000)      # out past the edge of the map

var main
var current := ""                # "" = outside
var place := {}                  # the door you came in by: {pos, yaw, kind, id, name}
var stations: Array = []         # [pos, radius, label, callable]
var _root: Node3D
var _fade: ColorRect
var _movie: Control
var _people: Array = []

# Furniture levels for your homes.
const LEVELS := [
	{"name": "Basic", "price": 0},
	{"name": "Cozy", "price": 2500},
	{"name": "Modern", "price": 7500},
	{"name": "Luxury", "price": 18000},
]
const MOVIES := [
	["Neon Highway", "A street racer's last ride", Color("ff4081")],
	["The Frozen Peak", "Lost on the mountain in a blizzard", Color("4fc3f7")],
	["Pirates of Saltwater Cove", "Treasure, a shipwreck and a storm", Color("ffb300")],
]


func setup() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 50
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_fade)
	_movie = preload("res://scripts/movie_screen.gd").new()
	_movie.visible = false
	layer.add_child(_movie)


func inside() -> bool:
	return current != ""


# ---------------------------------------------------------------- enter / exit

func enter(kind: String, door: Vector3, face: Vector3, info := {}) -> void:
	if main.diag != null:
		main.diag.log_event("enter " + kind)
	if main.player.is_driving():
		return
	place = {"pos": door, "face": face, "kind": kind}
	place.merge(info, true)
	_flash()
	_clear()
	current = kind
	_root = Node3D.new()
	add_child(_root)
	_root.global_position = ORIGIN
	stations.clear()
	match kind:
		"home":
			_build_home()
		"hospital":
			_build_hospital()
		"gun":
			_build_shop("gun")
		"clothes":
			_build_shop("clothes")
		"boutique":
			_build_boutique()
		"life":
			_build_life()
		"cafe":
			_build_cafe()
		"pub":
			_build_pub()
		"mall":
			_build_mall()
	var p = main.player
	p.velocity = Vector3.ZERO
	p.global_position = ORIGIN + _spawn_local()
	main.people.bring_followers()
	p.facing = PI
	main.cam_rig.yaw = PI
	main.cam_rig.pitch = -0.25
	_indoor_view(true)
	main.ui.toast(place.get("name", ""))


func _spawn_local() -> Vector3:
	return Vector3(0, 0.1, -_size().z / 2.0 + 2.0)


func leave() -> void:
	if current == "":
		return
	_flash()
	var p = main.player
	_clear()
	current = ""
	_indoor_view(false)
	var f: Vector3 = place.face
	main.teleport((place.pos as Vector3) + f * 1.2)
	p.facing = atan2(-f.x, -f.z)
	main.people.bring_followers()
	main.cam_rig.yaw = p.facing


# Where to put you if the game is saved while you're inside.
func outside_pos() -> Vector3:
	return (place.pos as Vector3) + (place.face as Vector3) * 1.2 if current != "" else main.player.global_position


func _clear() -> void:
	if main != null and main.people != null:
		for gid in main.people._home_guests:
			main.people._despawn(gid)
		main.people._home_guests.clear()
		main.people._home_guest = ""
	for n in _people:
		if is_instance_valid(n):
			n.queue_free()
	_people.clear()
	_life.clear()
	_escalators.clear()
	if _root != null and is_instance_valid(_root):
		_root.queue_free()
	_root = null
	stations.clear()
	_indoor_view(false)


# Black out for a moment (a toilet visit, a quick nap), run cb in the dark.
func fade(cb: Callable, hold := 1.2) -> void:
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 0.35)
	tw.tween_callback(cb)
	tw.tween_interval(hold)
	tw.tween_property(_fade, "color:a", 0.0, 0.45)


# Indoors you must never see the sea or the sky: the rooms are built far out
# over the water, so the camera gets a plain indoor backdrop and the sea is
# hidden until you step out again.
func _indoor_view(on: bool) -> void:
	if main == null or main.cam_rig == null:
		return
	var cam: Camera3D = main.cam_rig.cam
	if on:
		var e: Environment = null
		if main.sky != null and main.sky.env != null:
			e = (main.sky.env as Environment).duplicate()
		else:
			e = Environment.new()
		e.background_mode = Environment.BG_COLOR
		e.background_color = Color("2a2622")
		e.fog_enabled = false
		cam.environment = e
	else:
		cam.environment = null
	if main.water != null and main.water is Node3D:
		(main.water as Node3D).visible = not on


# Keep a point inside the current room (for the try-on camera).
func clamp_inside(pt: Vector3, margin := 0.35) -> Vector3:
	if current == "":
		return pt
	var l := pt - ORIGIN
	var hs := _size() / 2.0
	l.x = clampf(l.x, -hs.x + margin, hs.x - margin)
	l.z = clampf(l.z, -hs.z + margin, hs.z - margin)
	l.y = clampf(l.y, 0.4, _size().y - margin)
	return ORIGIN + l


func _flash() -> void:
	_fade.color.a = 1.0
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 0.0, 0.45)


# ---------------------------------------------------------------- building helpers

var _mb: MB
var _body: StaticBody3D
var _room_size := Vector3(16, 3.2, 12)


func _size() -> Vector3:
	return _room_size


func _begin(size: Vector3, wall: Color, floor_col: Color) -> void:
	_room_size = size
	_mb = MB.new()
	_body = StaticBody3D.new()
	_root.add_child(_body)
	var w := size.x
	var h := size.y
	var d := size.z
	_box(Vector3(0, -0.1, 0), Vector3(w, 0.2, d), floor_col)
	_box(Vector3(0, h + 0.1, 0), Vector3(w, 0.2, d), wall.lightened(0.3))
	_box(Vector3(-w / 2.0 - 0.1, h / 2.0, 0), Vector3(0.2, h, d), wall)
	_box(Vector3(w / 2.0 + 0.1, h / 2.0, 0), Vector3(0.2, h, d), wall)
	_box(Vector3(0, h / 2.0, d / 2.0 + 0.1), Vector3(w, h, 0.2), wall.darkened(0.04))
	# Front wall with the door you came in by.
	_box(Vector3(-(w / 4.0 + 0.6), h / 2.0, -d / 2.0 - 0.1), Vector3(w / 2.0 - 1.2, h, 0.2), wall.darkened(0.04))
	_box(Vector3(w / 4.0 + 0.6, h / 2.0, -d / 2.0 - 0.1), Vector3(w / 2.0 - 1.2, h, 0.2), wall.darkened(0.04))
	_box(Vector3(0, (h + 2.2) / 2.0, -d / 2.0 - 0.1), Vector3(2.4, h - 2.2, 0.2), wall.darkened(0.04))
	_box(Vector3(0, 1.1, -d / 2.0 - 0.25), Vector3(2.4, 2.2, 0.1), Color("3a2a1a"))
	_station(Vector3(0, 0, -d / 2.0 + 1.0), 1.6, "EXIT", leave)
	# Skirting and ceiling lights.
	_box(Vector3(0, 0.05, d / 2.0 - 0.02), Vector3(w, 0.1, 0.04), wall.darkened(0.3), false)
	var nl := 2 if w < 20 else 4
	for i in nl:
		var lx := -w / 2.0 + w * (i + 0.5) / nl
		_box(Vector3(lx, h - 0.03, 0), Vector3(1.2, 0.05, 1.2), Color("fff8e1"), false)
		var l := OmniLight3D.new()
		l.omni_range = maxf(w, d) * 0.75
		l.light_energy = 1.3
		l.light_color = Color("fff3e0")
		_root.add_child(l)
		l.position = Vector3(lx, h - 0.4, 0)


# How far the camera can go from p in direction dir and stay inside the room.
func max_cam_dist(p: Vector3, dir: Vector3) -> float:
	var lo := ORIGIN + Vector3(-_room_size.x / 2.0 + 0.35, 0.25, -_room_size.z / 2.0 + 0.35)
	var hi := ORIGIN + Vector3(_room_size.x / 2.0 - 0.35, _room_size.y - 0.25, _room_size.z / 2.0 - 0.35)
	var best := 99.0
	for i in 3:
		if absf(dir[i]) > 0.0001:
			var bound: float = hi[i] if dir[i] > 0.0 else lo[i]
			var t: float = (bound - p[i]) / dir[i]
			if t >= 0.0:
				best = minf(best, t)
	return maxf(0.6, best)


func _box(c: Vector3, s: Vector3, col: Color, solid := true, basis := Basis.IDENTITY) -> void:
	_mb.add_box(c, s, col, basis)
	if solid:
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = s
		cs.shape = b
		cs.transform = Transform3D(basis, c)
		_body.add_child(cs)


func _end() -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _mb.build(MB.vc_material())
	_root.add_child(mi)


func _station(local: Vector3, r: float, label: String, call: Callable) -> void:
	if current == "home" and place.has("guest_level") and label != "EXIT":
		return
	stations.append([ORIGIN + local, r, label, call])


func _label(text: String, local: Vector3, normal: Vector3, h: float, col := Color.WHITE) -> void:
	var l := Signs.on_wall(_root, text, ORIGIN + local, normal, h, col)
	l.visibility_range_end = 0.0


func _person(local: Vector3, yaw: float, look: Dictionary, mode := "idle") -> Node3D:
	var hm = Humanoid.new()
	_root.add_child(hm)
	hm.build(look)
	hm.position = local
	hm.rotation.y = yaw
	hm.mode = mode
	_people.append(hm)
	# Solid, and they react: bump = a look and a word, a punch = they back off.
	var sb = SceneryBody.new()
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.25
	cap.height = 1.7
	cs.shape = cap
	sb.add_child(cs)
	sb.add_to_group("damageable")
	_root.add_child(sb)
	sb.position = local + Vector3.UP * 0.9
	var lf := {"hm": hm, "body": sb, "kind": "statue" if look.get("mannequin", false) else "keeper", "yaw0": yaw, "t": randf_range(2.0, 6.0), "target": local, "pts": [], "bumped": 0.0, "upset": 0.0, "waved": false}
	sb.on_hit = func(_a, _f):
		if lf.kind != "statue":
			_upset(lf)
	_life.append(lf)
	return hm


const SceneryBody = preload("res://scripts/scenery_body.gd")
var _life: Array = []        # {hm, body, kind: keeper/walker/diner, ...}


# A shopper who walks the loop round the fountain, steps off to look in a
# shop window (from the nearest point of the loop), checks a phone, pauses.
func _walker(ring: Array, fronts: Array, look: Dictionary) -> void:
	var i0 := randi() % ring.size()
	var hm := _person(ring[i0], randf() * TAU, look)
	var lf: Dictionary = _life[_life.size() - 1]
	lf.kind = "walker"
	lf.pts = ring
	lf["fronts"] = fronts
	lf["idx"] = i0
	lf["dir"] = 1 if randf() < 0.5 else -1
	lf["queue"] = []
	lf.target = ring[(i0 + int(lf.dir) + ring.size()) % ring.size()]
	lf.t = 0.0
	hm.mode = "walk"


func _walker_next(lf: Dictionary) -> void:
	var ring: Array = lf.pts
	var q: Array = lf.queue
	if not q.is_empty():
		lf.target = q.pop_front()
		return
	var here: Vector3 = ring[int(lf.idx)]
	if randf() < 0.35:
		# the shop window nearest to this point of the loop, and back
		var best = null
		var bd := 1e9
		for fp in lf.fronts:
			var dd: float = (fp as Vector3).distance_to(here)
			if dd < bd:
				bd = dd
				best = fp
		var back_i := 0
		var bd2 := 1e9
		for k in ring.size():
			var d2: float = (ring[k] as Vector3).distance_to(best)
			if d2 < bd2:
				bd2 = d2
				back_i = k
		if back_i == int(lf.idx):
			lf.target = best
			lf.queue = [here]
			return
	lf.idx = (int(lf.idx) + int(lf.dir) + ring.size()) % ring.size()
	lf.target = ring[int(lf.idx)]


# Someone eating at a table (sits on the chair at side -1 or 1 of _table).
func _diner(table: Vector3, side: int, look: Dictionary) -> void:
	var seat := table + Vector3(0.8 * side, 0, 0)
	var hm := _person(seat + Vector3(0, 0.46 - 0.88, 0), -PI / 2.0 * -side if side != 0 else 0.0, look)
	hm.rotation.y = (-PI / 2.0) if side < 0 else (PI / 2.0)
	hm.mode = "sit_bench"
	hm.hold("eat")
	var lf: Dictionary = _life[_life.size() - 1]
	lf.kind = "diner"
	lf.body.position = seat + Vector3.UP * 0.6


func _upset(lf: Dictionary) -> void:
	if float(lf.upset) > 0.0:
		return
	lf.upset = 4.0
	var hm: Node3D = lf.hm
	hm.play("hit", 0.4)
	main.ui.toast(["Hey! Security!", "What is wrong with you?!", "Get away from me!"][randi() % 3])
	if lf.kind == "walker":
		# back away from you
		var away: Vector3 = hm.position - (main.player.global_position - ORIGIN)
		away.y = 0
		lf.target = hm.position + away.normalized() * 4.0
		lf.t = 0.0


func _update_life(delta: float) -> void:
	if main == null or main.player == null:
		return
	var pp: Vector3 = main.player.global_position - ORIGIN
	var moving: bool = main.player.velocity.length() > 1.0
	for lf in _life:
		var hm: Node3D = lf.hm
		if not is_instance_valid(hm):
			continue
		lf.upset = maxf(0.0, float(lf.upset) - delta)
		lf.bumped = maxf(0.0, float(lf.bumped) - delta)
		var to_me: Vector3 = pp - hm.position
		to_me.y = 0
		var d: float = to_me.length()
		if lf.kind == "statue":
			continue
		if d < 0.8 and moving and lf.bumped <= 0.0 and lf.upset <= 0.0:
			lf.bumped = 6.0
			hm.play("point", 1.0)
			main.ui.toast(["Excuse me!", "Watch it!", "Oh! Sorry..."][randi() % 3])
		match lf.kind:
			"keeper":
				# Turn to greet you when you come up to the counter.
				if d < 4.0:
					hm.rotation.y = lerp_angle(hm.rotation.y, atan2(to_me.x, to_me.z) + PI, 1.0 - exp(-4.0 * delta))
					if not lf.waved:
						lf.waved = true
						hm.play("wave", 1.2)
				else:
					lf.waved = false if d > 6.0 else lf.waved
					hm.rotation.y = lerp_angle(hm.rotation.y, float(lf.yaw0), 1.0 - exp(-2.0 * delta))
					lf.t = float(lf.t) - delta
					if lf.t <= 0.0:
						lf.t = randf_range(4.0, 9.0)
						hm.play(["point", "laugh", "wave"][randi() % 3], 1.0)
			"walker":
				var tg: Vector3 = lf.target
				var dv := tg - hm.position
				dv.y = 0
				if lf.t > 0.0:
					lf.t = float(lf.t) - delta
					hm.mode = "idle"
					if lf.t <= 0.0:
						hm.clear()
						_walker_next(lf)
				elif dv.length() < 0.3:
					if randf() < 0.3 or not (lf.queue as Array).is_empty():
						lf.t = randf_range(2.0, 6.0)        # a pause (or a look in the window)
						hm.mode = "idle"
						if randf() < 0.4:
							hm.hold("phone")
					else:
						_walker_next(lf)
				else:
					var spd := 1.2 if lf.upset <= 0.0 else 2.6
					hm.position += dv.normalized() * minf(dv.length(), spd * delta)
					hm.rotation.y = lerp_angle(hm.rotation.y, atan2(-dv.x, -dv.z), 1.0 - exp(-8.0 * delta))
					hm.mode = "walk" if lf.upset <= 0.0 else "run"
					hm.speed = spd
				var body: Node3D = lf.body
				body.position = hm.position + Vector3.UP * 0.9


func _process(delta: float) -> void:
	for hm in _people:
		if is_instance_valid(hm) and hm.has_method("animate"):
			hm.animate(delta)
	if current != "":
		_update_life(delta)
		_update_escalators(delta)
	# Safety net: if you ever slip out of a room, you're put back inside.
	if main == null or current == "" or main.player == null or main.player.is_driving():
		return
	var pp: Vector3 = main.player.global_position - ORIGIN
	if pp.y < -1.5 or absf(pp.x) > _room_size.x / 2.0 + 0.5 or absf(pp.z) > _room_size.z / 2.0 + 0.5:
		main.player.global_position = ORIGIN + _spawn_local()
		main.player.velocity = Vector3.ZERO


# ---------------------------------------------------------------- context button

func context_label() -> String:
	if current == "":
		return ""
	var pp: Vector3 = main.player.global_position
	var best := ""
	var bd := INF
	for st in stations:
		var d := Vector2(st[0].x - pp.x, st[0].z - pp.z).length()
		if d < st[1] and d < bd and absf(st[0].y - pp.y) < 2.0:      # same floor
			bd = d
			best = st[2]
	return best


func activate() -> bool:
	if current == "":
		return false
	var pp: Vector3 = main.player.global_position
	var best = null
	var bd := INF
	for st in stations:
		var d := Vector2(st[0].x - pp.x, st[0].z - pp.z).length()
		if d < st[1] and d < bd and absf(st[0].y - pp.y) < 2.0:      # same floor
			bd = d
			best = st
	if best == null:
		return false
	(best[3] as Callable).call()
	return true


func station_pos(label: String) -> Vector3:
	for st in stations:
		if st[2] == label:
			return st[0]
	return Vector3.ZERO


# ---------------------------------------------------------------- home

func home_level() -> int:
	if place.has("guest_level"):
		return int(place.guest_level)
	return int(main.life.furniture.get(place.get("id", ""), 0))


# Visiting a real player's home (Play together): you see their furniture, but
# their fridge, bed, wardrobe and laptop are theirs, so only the door works.
func is_guest() -> bool:
	return current == "home" and place.has("guest_level")


func _build_home() -> void:
	var lv := home_level()
	var walls: Color = [Color("e8e0d0"), Color("f3e5d0"), Color("eceff1"), Color("f5f0e6")][lv]
	var floors: Color = [Color("a1887f"), Color("bc8f6a"), Color("5d4037"), Color("e8e4dc")][lv]
	_begin(Vector3(16, 3.2, 12), walls, floors)
	var W := 8.0
	# Kitchen along the right wall: fridge, counter, stove.
	_box(Vector3(W - 0.5, 0.45, -3.2), Vector3(0.9, 0.9, 3.2), [Color("efebe9"), Color("d7ccc8"), Color("37474f"), Color("263238")][lv])
	_box(Vector3(W - 0.5, 0.92, -2.4), Vector3(0.7, 0.04, 0.7), Color("212121"), false)
	_box(Vector3(W - 0.55, 1.0, -5.0), Vector3(0.9, 2.0, 0.9), Color("eceff1") if lv < 2 else Color("90a4ae"))
	_box(Vector3(W - 1.02, 1.3, -4.75), Vector3(0.04, 0.5, 0.05), Color("9e9e9e"), false)
	_station(Vector3(W - 1.4, 0, -4.8), 1.4, "FRIDGE", _fridge_menu)
	# Washroom in the front-left corner: shower behind frosted glass, bathtub, sink.
	var tile := Color("e0f2f1") if lv < 3 else Color("f5f5f5")
	_box(Vector3(-4.6, 1.6, -4.3), Vector3(0.15, 3.2, 3.4), tile)
	_box(Vector3(-6.8, 1.6, -2.6), Vector3(2.4, 3.2, 0.15), tile)
	_box(Vector3(-6.3, 0.012, -4.3), Vector3(3.3, 0.02, 3.3), Color("b0bec5"), false)
	_box(Vector3(-7.3, 0.04, -5.25), Vector3(1.2, 0.06, 1.2), Color("eceff1"), false)
	_box(Vector3(-7.8, 1.2, -5.8), Vector3(0.05, 2.0, 0.05), Color("9e9e9e"), false)
	_box(Vector3(-7.5, 2.15, -5.6), Vector3(0.3, 0.05, 0.3), Color("bdbdbd"), false)
	_frosted(Vector3(-7.3, 1.0, -4.62), Vector3(1.2, 2.0, 0.04))
	_frosted(Vector3(-6.68, 1.0, -5.25), Vector3(0.04, 2.0, 1.2))
	_box(Vector3(-5.5, 0.3, -5.45), Vector3(1.7, 0.6, 0.9), Color("fafafa"))
	_box(Vector3(-5.5, 0.56, -5.45), Vector3(1.5, 0.04, 0.72), Color("81d4fa"), false)
	_box(Vector3(-4.78, 0.85, -3.4), Vector3(0.2, 0.15, 0.6), Color("fafafa"))
	_box(Vector3(-4.69, 1.6, -3.4), Vector3(0.03, 0.8, 0.5), Color("b3e5fc"), false)
	_station(Vector3(-5.6, 0, -3.6), 1.3, "WASHROOM", _washroom_menu)
	# Living area on the left: sofa facing the TV.
	var sofa: Color = [Color("6d4c41"), Color("1e88e5"), Color("78909c"), Color("f5f5f5")][lv]
	# (seat 0.7 deep, so a seated person's knees reach its front edge and the
	# lower legs hang in front of it, not inside it)
	_box(Vector3(-3.85, 0.25, 1.0), Vector3(0.7, 0.5, 2.6 if lv < 2 else 3.4), sofa)
	_box(Vector3(-3.6, 0.7, 1.0), Vector3(0.25, 0.6, 2.6 if lv < 2 else 3.4), sofa.darkened(0.1))
	var tv_w: float = [1.0, 1.4, 2.2, 2.8][lv]
	_box(Vector3(-W + 0.12, 1.4, 1.0), Vector3(0.08, tv_w * 0.58, tv_w), Color("111111"), false)
	_box(Vector3(-W + 0.4, 0.3, 1.0), Vector3(0.6, 0.6, 2.0), Color("4e342e"))
	_station(Vector3(-4.6, 0, 1.0), 1.4, "WATCH TV", _watch_tv)
	if lv >= 1:
		_box(Vector3(-5.6, 0.01, 1.0), Vector3(3.2, 0.02, 3.6), Color("8e24aa") if lv == 1 else Color("b0bec5"), false)
		for pz in [-1.6, 5.2]:
			_box(Vector3(-W + 0.5, 0.35, pz), Vector3(0.5, 0.7, 0.5), Color("795548"))
			_box(Vector3(-W + 0.5, 1.0, pz), Vector3(0.7, 0.7, 0.7), Color("43a047"), false)
	# Dining table by the kitchen (every home), with a chair on each side.
	var tcol: Color = [Color("8d6e63"), Color("a1887f"), Color("3e2723"), Color("fafafa")][lv]
	var ccol: Color = [Color("6d4c41"), Color("5d4037"), Color("212121"), Color("bcaaa4")][lv]
	var tw: float = 1.2 if lv < 2 else 1.8
	_box(Vector3(3.5, 0.75, -2.0), Vector3(tw, 0.06, 0.9), tcol)
	for lx in [-tw * 0.5 + 0.08, tw * 0.5 - 0.08]:
		for lz in [-0.37, 0.37]:
			_box(Vector3(3.5 + lx, 0.36, -2.0 + lz), Vector3(0.06, 0.72, 0.06), tcol.darkened(0.25), false)
	for sx in ([0.0] if lv < 2 else [-0.45, 0.45]):
		for sz in [-0.8, 0.8]:
			_box(Vector3(3.5 + sx, 0.45, -2.0 + sz), Vector3(0.42, 0.06, 0.42), ccol)
			_box(Vector3(3.5 + sx, 0.22, -2.0 + sz), Vector3(0.36, 0.44, 0.36), ccol.darkened(0.2), false)
			_box(Vector3(3.5 + sx, 0.75, -2.0 + sz * 1.25), Vector3(0.42, 0.55, 0.05), ccol)
	_box(Vector3(3.5 - tw * 0.25, 0.79, -2.0), Vector3(0.24, 0.02, 0.24), Color("eeeeee"), false)
	_box(Vector3(3.5 + tw * 0.25, 0.79, -2.0), Vector3(0.24, 0.02, 0.24), Color("eeeeee"), false)
	if lv >= 2:
		for px in [-2.0, 0.5]:
			_box(Vector3(px, 1.8, 5.88), Vector3(1.2, 0.8, 0.04), [Color("ff7043"), Color("26a69a")][int(px > 0)], false)
	if lv >= 3:
		# Aquarium, piano and a chandelier.
		_box(Vector3(-2.0, 0.9, 5.4), Vector3(2.4, 1.0, 0.6), Color("4fc3f7"))
		_box(Vector3(-2.0, 0.35, 5.4), Vector3(2.5, 0.7, 0.7), Color("212121"))
		_box(Vector3(5.0, 0.5, -0.5), Vector3(1.6, 1.0, 0.7), Color("111111"))
		_box(Vector3(5.0, 1.02, -0.75), Vector3(1.4, 0.04, 0.2), Color("fafafa"), false)
		_box(Vector3(0, 2.8, 0), Vector3(0.8, 0.5, 0.8), Color("ffd54f"), false)
	# Bedroom at the back: bed, wardrobe, desk with the laptop.
	var bed_w: float = [1.0, 1.6, 1.8, 2.2][lv]
	var bed_col: Color = [Color("90caf9"), Color("f48fb1"), Color("eceff1"), Color("c9a227")][lv]
	_box(Vector3(3.0, 0.3, 4.6), Vector3(bed_w, 0.6, 2.2), Color("5d4037"))
	_box(Vector3(3.0, 0.62, 4.5), Vector3(bed_w - 0.06, 0.08, 1.9), bed_col, false)
	_box(Vector3(3.0, 0.68, 5.45), Vector3(bed_w - 0.2, 0.12, 0.4), Color("ffffff"), false)
	_box(Vector3(3.0, 0.9, 5.75), Vector3(bed_w + 0.1, 1.2, 0.1), Color("4e342e"))
	_station(Vector3(3.0, 0, 3.0), 1.5, "SLEEP", _sleep_menu)
	_box(Vector3(W - 0.4, 1.1, 3.5), Vector3(0.7, 2.2, 1.8), Color("6d4c41") if lv < 3 else Color("fafafa"))
	_box(Vector3(W - 0.76, 1.1, 3.5), Vector3(0.02, 2.0, 0.02), Color("212121"), false)
	_station(Vector3(W - 1.4, 0, 3.5), 1.4, "WARDROBE", _wardrobe_menu)
	_box(Vector3(-6.0, 0.72, 5.3), Vector3(1.6, 0.06, 0.8), Color("8d6e63"))
	_box(Vector3(-6.0, 0.8, 5.35), Vector3(0.45, 0.04, 0.32), Color("37474f"), false)
	_box(Vector3(-6.0, 0.95, 5.55), Vector3(0.45, 0.3, 0.03), Color("263238"), false, Basis(Vector3.RIGHT, -0.3))
	_station(Vector3(-6.0, 0, 4.4), 1.4, "LAPTOP", _laptop_menu)
	_label(main.life.home_name(place.get("id", "")).to_upper(), Vector3(0, 2.6, 5.88), Vector3.FORWARD, 0.35, Color("5d4037"))
	# Partners who live here, if they're home right now, each doing their own
	# thing: cooking, eating, TV, laptop, reading, a nap, a bath or shower,
	# getting changed, a workout... (it changes through the day).
	var spot := 0
	var used: Array = []
	var hid: String = place.get("id", "")
	var notes: Array = []
	for pid in ([] if place.has("guest_level") else main.people.home_partners(hid)):
		if main.people.is_following(pid):
			continue
		if main.people.whereabouts(pid) != "home" and main.people.force_acts.is_empty():
			continue
		main.people._despawn(pid)
		var act: String = main.people.home_activity(pid, used)
		used.append(act)
		var look: Dictionary = main.people.look_of(pid)
		var h: float = main.sky.hour
		if act in ["sleep", "nap", "changing"] or h < 8.5 or h >= 22.0:
			look = main.people.sleep_look(look, pid)
		if act in ["bath", "shower"]:
			look = look.duplicate(true)
			look["top"] = 9
			look["bottom"] = 5
			look["shoe"] = 5
			look["hat"] = 0
			look["glasses"] = 0
		var pos := ORIGIN
		var yaw := 0.0
		var mode := "idle"
		var ov := ""
		var hold_ov := ""
		var sx: float = spot * 0.9
		match act:
			"cook":
				pos += Vector3(W - 1.25 - sx, 0.0, -2.6)
				yaw = -PI * 0.5
				hold_ov = "cook"
			"eat", "laptop":
				# On a dining chair, at the table.
				var cz: float = -2.8 if spot % 2 == 0 else -1.2
				pos += Vector3(3.5 + (0.45 * (spot / 2) if lv >= 2 else 0.0), -0.4, cz)
				yaw = PI if cz < -2.0 else 0.0
				mode = "sit_bench"
				hold_ov = "eat" if act == "eat" else "cook"
				if act == "laptop":
					_box(Vector3(3.5, 0.8, cz + (0.45 if cz < -2.0 else -0.45)), Vector3(0.4, 0.03, 0.3), Color("37474f"), false)
					_box(Vector3(3.5, 0.94, cz + (0.62 if cz < -2.0 else -0.62)), Vector3(0.4, 0.28, 0.03), Color("263238"), false)
			"tv", "phone":
				pos += Vector3(-3.8, -0.38, 0.4 + sx)
				yaw = PI * 0.5
				mode = "sit_bench"
				hold_ov = "phone" if act == "phone" else ""
			"read":
				pos += Vector3(3.0 - bed_w * 0.25 + spot * 0.5, -0.22, 3.9)
				yaw = 0.0
				mode = "sit_bench"
				hold_ov = "phone"
			"desk":
				pos += Vector3(-6.0 + sx * 0.5, 0.0, 4.55)
				yaw = PI
				hold_ov = "cook"
			"workout":
				pos += Vector3(-1.2 - sx, 0.0, -0.4)
				yaw = randf() * TAU
				_box(Vector3(-1.2 - sx, 0.01, -0.4), Vector3(0.7, 0.02, 1.8), Color("ab47bc"), false)
				ov = ["dance1", "dance2", "cheer"][spot % 3]
			"bath":
				# In the tub, covered by foam.
				pos += Vector3(-5.5, 0.1, -5.45)
				yaw = 0.0
				mode = "sit_ground"
				for k in 7:
					_box(Vector3(-6.05 + k * 0.18, 0.66 + (k % 2) * 0.05, -5.45 + (0.12 if k % 3 == 0 else -0.1)), Vector3(0.3, 0.16, 0.5), Color("fafafa"), false)
				notes.append("%s is having a bubble bath" % main.people.name_of(pid))
			"shower":
				# Behind the frosted glass.
				pos += Vector3(-7.3, 0.04, -5.3)
				yaw = randf() * TAU
				notes.append("%s is in the shower" % main.people.name_of(pid))
			"changing":
				pos += Vector3(W - 1.25, 0.0, 3.5 + sx * 0.5)
				yaw = -PI * 0.5
				hold_ov = "carry"
				notes.append("%s is getting changed" % main.people.name_of(pid))
			_:
				# Sleeping (at night) or a nap (in the day), under the blanket.
				pos += Vector3(3.0 - bed_w * 0.25 + spot * 0.5, 0.72, 3.75)
				mode = "sleeping"
				# (the blanket comes down to the mattress, so it never hovers over it)
				_box(Vector3(3.0 - bed_w * 0.25 + spot * 0.5, 0.78, 4.35), Vector3(0.62, 0.25, 1.5), bed_col.darkened(0.1), false)
		var g = main.people._spawn(pid, pos, look)
		# _spawn drops people onto the floor: put them on the seat / bed / in the tub.
		g.global_position = pos
		g.rotation.y = yaw
		if mode == "sleeping":
			g.rotation = Vector3(PI * 0.5, 0, 0)
		else:
			g.mode = mode
		g.set_meta("pose", mode)
		g.set_meta("activity", act)
		if hold_ov != "":
			g.hold(hold_ov)
		elif ov != "":
			g.play(ov, 9999.0)
		main.people._home_guest = pid
		main.people._home_guests.append(pid)
		spot += 1
	if not notes.is_empty():
		var nt: String = ", ".join(notes)
		get_tree().create_timer(0.8).timeout.connect(func(): main.ui.toast(nt))
	_end()


func _frosted(c: Vector3, s: Vector3) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.9, 0.95, 1.0, 0.75)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var b := BoxMesh.new()
	b.size = s
	var mi := MeshInstance3D.new()
	mi.mesh = b
	mi.material_override = m
	mi.position = c
	_root.add_child(mi)
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = s
	cs.shape = bs
	sb.add_child(cs)
	sb.position = c
	_root.add_child(sb)


func _washroom_menu() -> void:
	var hp: Array = main.people.home_partners(place.get("id", ""))
	var rows: Array = [
		{"label": "Take a shower", "sub": "Fresh and clean, some energy back", "call": func():
			main.dialog.close()
			main.people.scene("shower", "", [], func():
				main.life.energy = minf(100.0, main.life.energy + 15.0)
				main.ui.toast("Fresh and clean"))},
		main.life.toilet_row("home"),
		main.life.swim_change_rows()[0],
		{"label": "Bubble bath", "sub": "Relax: energy back", "call": func():
			main.dialog.close()
			main.people.scene("bath", "", [], func():
				main.sky.set_hour(fmod(main.sky.hour + 1.0, 24.0))
				main.life.energy = minf(100.0, main.life.energy + 30.0)
				main.ui.toast("So relaxed"))},
	]
	for pid in hp:
		var p2: String = pid
		var n: String = main.people.name_of(p2)
		rows.append({"label": "Shower together", "sub": "With %s" % n, "call": func():
			main.dialog.close()
			main.people.scene("shower_together", p2, [], func():
				main.life.energy = minf(100.0, main.life.energy + 15.0)
				main.people.add_close(p2, 4)
				main.people.remember("Shower together with %s" % n))})
		rows.append({"label": "Bath together", "sub": "Bubbles for two, with %s" % n, "call": func():
			main.dialog.close()
			main.people.scene("bath_together", p2, [], func():
				main.sky.set_hour(fmod(main.sky.hour + 1.0, 24.0))
				main.life.energy = minf(100.0, main.life.energy + 30.0)
				main.people.add_close(p2, 5)
				main.people.remember("Bubble bath with %s" % n))})
	rows.append({"label": "Not now", "call": func(): main.dialog.close()})
	main.dialog.open("Washroom", rows, "")


func _sleep_menu() -> void:
	var hp2: Array = main.people.home_partners(place.get("id", ""))
	if not hp2.is_empty():
		var pid2: String = hp2[0]
		main.dialog.open("Bed", [
			{"label": "Goodnight", "sub": "Sleep until morning with %s" % main.people.name_of(pid2), "call": func():
				main.dialog.close()
				main.people.together(pid2, "night")},
			{"label": "Cuddle up", "sub": "Lights off, just the two of you", "call": func():
				main.dialog.close()
				main.people.together(pid2, "love")},
			{"label": "Nap for 2 hours", "sub": "Some energy back", "call": func():
				main.dialog.close()
				main.sky.set_hour(fmod(main.sky.hour + 2.0, 24.0))
				main.life.energy = minf(100.0, main.life.energy + 30.0)
				main.ui.toast("Feeling rested")},
			{"label": "Save game", "call": func():
				main.dialog.close()
				main.save_now(true)},
			{"label": "Not now", "call": func(): main.dialog.close()},
		], "")
		return
	main.dialog.open("Bed", [
		{"label": "Sleep until morning", "sub": "Restores health and energy, then saves", "call": func():
			main.dialog.close()
			# With a partner at home: goodnight scene, then morning.
			var hp: Array = main.people.home_partners(place.get("id", ""))
			if not hp.is_empty():
				main.people.together(hp[0], "night")
			else:
				main.places.sleep_until_morning()},
		{"label": "Nap for 2 hours", "sub": "Some energy back", "call": func():
			main.dialog.close()
			main.sky.set_hour(fmod(main.sky.hour + 2.0, 24.0))
			main.life.energy = minf(100.0, main.life.energy + 30.0)
			main.ui.toast("Feeling rested")},
		{"label": "Save game", "call": func():
			main.dialog.close()
			main.save_now(true)},
		{"label": "Not now", "call": func(): main.dialog.close()},
	], "")


func _fridge_menu() -> void:
	var n: int = main.life.fridge
	main.dialog.open("Fridge", [
		{"label": "Eat a meal", "sub": "%d meal%s inside" % [n, "" if n == 1 else "s"], "enabled": n > 0, "call": func():
			main.life.fridge -= 1
			main.dialog.close()
			main.money += 5         # stored food is already paid for
			main.player.eat_meal()},
		{"label": "Close", "call": func(): main.dialog.close()},
	], "Buy meal packs at FreshMart in the Wildmap Mall or take away from a café, and they wait here.")


func _wardrobe_menu() -> void:
	var rows: Array = []
	rows.append({"label": "Change clothes", "sub": "Free at home", "call": func(): main.avatar.open("Wardrobe", 0, Callable(), "clothes")})
	rows.append({"label": "Save this outfit", "sub": "%d / %d saved" % [main.life.outfits.size(), main.life.MAX_OUTFITS], "call": func():
		main.life.store_outfit(main.avatar.to_save())
		main.ui.toast("Outfit saved")
		_wardrobe_menu()})
	rows.append({"label": "Needleworks pieces", "sub": "Untitled Needleworks clothes you own", "call": func(): main.avatar.un_menu(false, _wardrobe_menu)})
	# Swimwear worn underneath your clothes: pick any saved swimwear outfit
	# (< > to pick) and you are in it whenever you swim. "None" = the plain
	# standard swimwear.
	var swims: Array = [{}]
	for o in main.life.outfits:
		if main.avatar.is_swim_outfit(o):
			swims.append(o)
	var cur: int = 0
	for k in range(1, swims.size()):
		if swims[k] == main.life.swim_outfit:
			cur = k
	var swim_name := func(k: int) -> String:
		if k == 0:
			return "None"
		return "Outfit %d" % (main.life.outfits.find(swims[k]) + 1)
	var pick := func(step: int):
		var n: int = (cur + step + swims.size()) % swims.size()
		main.life.swim_outfit = (swims[n] as Dictionary).duplicate(true)
		main.ui.toast("Nothing underneath" if n == 0 else swim_name.call(n) + " on underneath: you'll swim in it")
		_wardrobe_menu()
	rows.append({"label": "Swimwear underneath", "value": swim_name.call(cur),
		"sub": ("Save a swimwear outfit to wear it underneath" if swims.size() == 1 else "Worn under your clothes: you swim in it"),
		"call": func(): pick.call(1), "prev": func(): pick.call(-1)})
	for i in main.life.outfits.size():
		var idx: int = i
		var row := {"label": "Wear outfit %d" % (i + 1), "call": func():
			main.avatar.wear(main.life.outfits[idx])
			main.ui.toast("Changed clothes")
			_wardrobe_menu()}
		if main.avatar.is_swim_outfit(main.life.outfits[idx]):
			row["sub"] = "Swimwear"
		rows.append(row)
	rows.append({"label": "Close", "call": func(): main.dialog.close()})
	main.dialog.open("Wardrobe", rows, "Clothes you buy are kept here too.")


func _laptop_menu() -> void:
	var id: String = place.get("id", "")
	var lv := home_level()
	var rows: Array = []
	for i in range(1, LEVELS.size()):
		var target: int = i
		var price: int = LEVELS[i].price
		var have := lv >= i
		rows.append({"label": "%s furniture" % LEVELS[i].name, "value": "Owned" if have else "%d vix" % price,
			"enabled": not have and lv == i - 1 and main.money >= price, "call": func():
				main.money -= price
				main.life.furniture[id] = target
				main.dialog.close()
				main.ui.toast("New %s furniture delivered!" % LEVELS[target].name.to_lower())
				enter("home", place.pos, place.face, {"id": id, "name": place.get("name", "")})
				main.save_now(false)})
	if not main.people.dog:
		rows.append({"label": "Adopt a dog", "value": "200 vix", "sub": "A best friend who follows you everywhere", "enabled": main.money >= 200, "call": func():
			main.money -= 200
			main.people.dog = true
			main.people.remember("Adopted a dog")
			main.dialog.close()
			main.ui.toast("Meet your new dog!")
			main.people.scene("new_dog", "", [])})
	rows.append({"label": "Close", "call": func(): main.dialog.close()})
	main.dialog.open("Home upgrades", rows, "Now: %s. Each upgrade changes the whole place." % LEVELS[lv].name)


func _watch_tv() -> void:
	main.dialog.open("TV", [
		{"label": "Watch for an hour", "sub": "Relax: energy up, time passes", "call": func():
			main.dialog.close()
			# On your own sofa at home.
			main.people.scene("home_tv", "", [], func():
				main.sky.set_hour(fmod(main.sky.hour + 1.0, 24.0))
				main.life.energy = minf(100.0, main.life.energy + 15.0)
				main.ui.toast("That was a good show"))},
		{"label": "Not now", "call": func(): main.dialog.close()},
	], "")


# ---------------------------------------------------------------- hospital

func _build_hospital() -> void:
	_begin(Vector3(18, 3.4, 14), Color("f1f8f9"), Color("cfd8dc"))
	_box(Vector3(0, 0.55, -1.5), Vector3(4.0, 1.1, 0.8), Color("80cbc4"))
	_box(Vector3(0, 1.12, -1.5), Vector3(4.1, 0.06, 0.9), Color("eceff1"), false)
	_person(Vector3(0, 0, -0.6), 0.0, {"shirt": Color("e0f7fa"), "pants": Color("4db6ac"), "female": true, "hair_style": 4, "skin": Color("d9a77e")})
	_station(Vector3(0, 0, -2.6), 1.6, "DOCTOR", _hospital_menu)
	for i in 3:
		var bx := -5.5 + i * 5.5
		_box(Vector3(bx, 0.35, 5.3), Vector3(1.1, 0.7, 2.2), Color("b0bec5"))
		_box(Vector3(bx, 0.72, 5.2), Vector3(1.0, 0.06, 1.8), Color("ffffff"), false)
		_box(Vector3(bx + 0.9, 1.2, 6.2), Vector3(0.1, 2.4, 0.1), Color("90a4ae"), false)
	for i in 4:
		_box(Vector3(-8.3, 0.25, -4.5 + i * 1.0), Vector3(0.6, 0.5, 0.6), Color("4db6ac"))
	_label("HOSPITAL", Vector3(0, 2.6, 6.88), Vector3.FORWARD, 0.6, Color("d32f2f"))
	_end()


func _hospital_menu() -> void:
	var p = main.player
	var price := 50 if main.money >= 50 else 0
	main.dialog.open("Doctor", [
		{"label": "Get treated", "value": "%d vix" % price if price > 0 else "Free", "sub": "Back to full health", "enabled": p.health < 100.0, "call": func():
			main.money -= price
			p.health = 100.0
			main.dialog.close()
			main.ui.toast("All patched up")},
		{"label": "Leave", "call": func(): main.dialog.close()},
	], "Health %d / 100" % int(p.health))


# ---------------------------------------------------------------- shops

func _build_shop(kind: String) -> void:
	var gun := kind == "gun"
	_begin(Vector3(12, 3.2, 10), Color("cfd8dc") if gun else Color("fce4ec"), Color("546e7a") if gun else Color("d7ccc8"))
	_box(Vector3(0, 0.55, 1.6), Vector3(5.0, 1.1, 0.8), Color("4e342e") if gun else Color("f8bbd0"))
	_box(Vector3(0, 1.12, 1.6), Vector3(5.1, 0.06, 0.9), Color("212121") if gun else Color("ffffff"), false)
	_person(Vector3(0, 0, 2.6), 0.0, {"shirt": Color("37474f") if gun else Color("ad1457"), "female": not gun, "hair_style": 1 if not gun else 2, "beard": gun, "skin": Color("b07a52")})
	_station(Vector3(0, 0, 0.5), 1.8, "BUY", _shop_menu)
	if gun:
		for i in 6:
			_box(Vector3(-4.0 + i * 1.6, 1.6, 4.85), Vector3(1.0, 0.1, 0.2), Color("212121"), false)
			_box(Vector3(-4.0 + i * 1.6, 2.2, 4.85), Vector3(1.2, 0.12, 0.2), Color("4a3326"), false)
		_box(Vector3(0, 1.9, 4.95), Vector3(11.0, 2.2, 0.05), Color("8d6e63"), false)
		_label(place.get("name", "GUN STORE").to_upper(), Vector3(0, 2.75, 4.88), Vector3.FORWARD, 0.4, Color("ffcdd2"))
	else:
		for r in 3:
			var rx := -4.0 + r * 4.0
			_box(Vector3(rx, 1.4, -2.0), Vector3(2.4, 0.05, 0.05), Color("9e9e9e"), false)
			for k in 6:
				var cc: Color = [Color("e53935"), Color("1e88e5"), Color("43a047"), Color("fdd835"), Color("8e24aa"), Color("212121")][(k + r) % 6]
				_box(Vector3(rx - 1.0 + k * 0.4, 1.0, -2.0), Vector3(0.12, 0.75, 0.5), cc, false)
		_box(Vector3(-5.9, 1.2, 3.0), Vector3(0.05, 2.0, 1.0), Color("b3e5fc"), false)
		_label(place.get("name", "CLOTHES").to_upper(), Vector3(0, 2.6, 4.88), Vector3.FORWARD, 0.4, Color("880e4f"))
	_end()


# Untitled Needleworks: Vikas's fashion house. Warm cream and tan, the leather
# patch on the back wall, the collection on mannequins, rails of denim and linen.
# ---------------------------------------------------------------- Wildmap Life
# Two floors like the mall. Ground: Ink Studio and a juice bar.
# Upstairs: Iron Gym and the yoga studio.

func _build_life() -> void:
	_begin(Vector3(32, 7.2, 24), Color("f1f8e9"), Color("d7ccc8"))
	var U := UPPER_Y
	_upper_floor(5.0, [[Vector3(9, U, 7), 2.0], [Vector3(-6, U, -7), 2.2]])
	_escalator(Vector3(9, 0, 0.6), Vector3(9, U, 7), true)
	_stairs(Vector3(-6, 0, -0.4), Vector3(-6, U, -7))
	# plants and a bench in the atrium
	for o in [Vector3(-3, 0, 3), Vector3(3, 0, 3)]:
		_box(o + Vector3(0, 0.4, 0), Vector3(0.8, 0.8, 0.8), Color("795548"))
		_box(o + Vector3(0, 1.3, 0), Vector3(1.2, 1.2, 1.2), Color("43a047"), false)
	_box(Vector3(0, 0.25, 3), Vector3(2.6, 0.5, 1.0), Color("8d6e63"))
	var fronts := [
		["INK STUDIO", Color("212121"), Vector3(-15.9, 0, 3), Vector3.RIGHT, func(): main.avatar.ink_menu()],
		["JUICE BAR", Color("7cb342"), Vector3(15.9, 0, -3), Vector3.LEFT, _juice_menu],
		["IRON GYM", Color("37474f"), Vector3(-15.9, U, 3), Vector3.RIGHT, func(): main.life.gym_menu()],
		["YOGA STUDIO", Color("00897b"), Vector3(15.9, U, 0), Vector3.LEFT, func(): main.life.yoga_menu()],
		["SERENE SPA", Color("a1887f"), Vector3(15.9, 0, 7), Vector3.LEFT, func(): main.life.spa_menu()],
	]
	for f in fronts:
		_shop_front(f)
	_label("WILDMAP LIFE", Vector3(4, U + 2.0, -11.88), Vector3.BACK, 0.9, Color("2e7d32"))
	_end()
	var ring: Array = []
	for k in 10:
		var a := k * TAU / 10.0
		ring.append(Vector3(cos(a) * 5.0, 0, 3 + sin(a) * 3.2))
	var windows: Array = []
	for f in fronts:
		if (f[2] as Vector3).y < 0.5:
			windows.append((f[2] as Vector3) + (f[3] as Vector3) * 4.0)
	for i in 3:
		_walker(ring, windows, {"shirt": Color.from_hsv(randf(), 0.5, 0.85), "female": i % 2 == 0, "hair_style": randi() % 8, "top": 6 if i == 1 else 0})


func _juice_menu() -> void:
	var rows: Array = []
	for it in [["Green smoothie", 4, "Energy +25"], ["Mango lassi", 4, "Energy +25"], ["Protein shake", 6, "Energy +35"]]:
		var item: Array = it
		rows.append({"label": item[0], "value": "%d vix" % item[1], "sub": item[2], "enabled": main.money >= int(item[1]), "call": func():
			main.money -= int(item[1])
			main.dialog.close()
			main.life.energy = minf(100.0, main.life.energy + (35.0 if int(item[1]) == 6 else 25.0))
			main.ui.toast("%s: refreshing!" % item[0])})
	rows.append({"label": "Close", "call": func(): main.dialog.close()})
	main.dialog.open("Juice Bar", rows, "Fresh and cold.")


func _build_boutique() -> void:
	_begin(Vector3(14, 3.6, 11), Color("f3e9dc"), Color("8d6e63"))
	# Vikas's logo (patch + wordmark) on the back wall, exactly as drawn.
	_logo(Logo.UN, Vector3(0, 2.3, 5.44), Vector3.BACK * -1.0, 1.6, 6.0)
	# Counter.
	_box(Vector3(0, 0.55, 2.8), Vector3(4.0, 1.1, 0.8), Color("c77d2e"))
	_box(Vector3(0, 1.12, 2.8), Vector3(4.1, 0.06, 0.9), Color("3e2723"), false)
	_person(Vector3(0, 0, 3.7), 0.0, {"female": true, "hair_style": 12, "skin": Color("b07a52"), "garments": [["f_kurti", 0], ["f_jeans", 0], ["f_necklace", 0]]})
	_station(Vector3(0, 0, 1.7), 1.8, "SHOP", func(): main.avatar.un_menu(true))
	# Mannequins wearing the whole collection, mixed into looks, on little plinths:
	# women's looks along the left wall, men's along the right.
	const LOOKS := [
		[true, ["f_cap", "f_crop_shirt", "f_denim_shorts", "f_sneakers"]],
		[true, ["f_halter_dress", "f_necklace", "f_bangles"]],
		[true, ["f_kurti", "f_jeans"]],
		[true, ["f_crop_hoodie", "f_cargo_jeans", "f_sneakers"]],
		[true, ["f_crop_sweater", "f_jeans", "f_bangles"]],
		[true, ["f_plunge_dress", "f_necklace"]],
		[false, ["m_cap", "m_polo", "m_jeans", "m_sneakers"]],
		[false, ["m_tuxedo", "m_chain"]],
		[false, ["m_hoodie", "m_cargo_jeans", "m_bracelet", "m_sneakers"]],
		[false, ["m_henley", "m_linen_trousers"]],
		[false, ["m_knit_vest", "m_jeans", "m_chain"]],
		[false, ["m_camp_shirt", "m_linen_trousers", "m_bracelet"]],
	]
	var nf := 0
	var nm := 0
	for lk_ in LOOKS:
		var fem: bool = lk_[0]
		var side := -1.0 if fem else 1.0
		var n := nf if fem else nm
		if fem:
			nf += 1
		else:
			nm += 1
		var zz := -4.4 + n * 1.65
		var px := side * 5.8
		_box(Vector3(px, 0.1, zz), Vector3(0.9, 0.2, 0.9), Color("efebe9"))
		var g := []
		for id in lk_[1]:
			g.append([id, 0])
		var mq := {"female": fem, "skin": Color("cfd8dc"), "hair_style": 2, "hair": Color("cfd8dc"), "facial": 0, "lips": Color("cfd8dc"), "eyes": Color("cfd8dc"), "mannequin": true, "shoes": Color("cfd8dc"), "garments": g}
		_person(Vector3(px, 0.2, zz), PI * 0.5 * side, mq)
	# Rails.
	for r in 2:
		var rx := -2.2 + r * 4.4
		_box(Vector3(rx, 1.5, -2.5), Vector3(2.2, 0.05, 0.05), Color("9e9e9e"), false)
		for k in 5:
			var cc: Color = [Color("4a6fa5"), Color("2c3e66"), Color("e8dcc4"), Color("b8732e"), Color("f5e6d3")][(k + r) % 5]
			_box(Vector3(rx - 0.8 + k * 0.4, 1.1, -2.5), Vector3(0.12, 0.75, 0.5), cc, false)
	_end()


# A brand logo picture on a wall, facing direction n (in room space).
func _logo(path: String, local: Vector3, n: Vector3, h: float, max_w := 0.0) -> void:
	var q := Logo.quad(path, h, max_w)
	_root.add_child(q)
	q.position = local
	q.look_at(_root.to_global(local) - n, Vector3.UP)


# Where to stand for the outfit preview, with a clear view (the racks have no
# collision, so the camera can't find them by itself).
func preview_spot() -> Dictionary:
	if current == "clothes":
		return {"pos": ORIGIN + Vector3(-4.6, 0.05, -0.3), "facing": -PI / 2.0, "dist": 3.1}
	return {}


func _shop_menu() -> void:
	if current == "gun":
		main.life._gun_shop({"name": place.get("name", "Gun Store")})
	else:
		main.avatar.open(place.get("name", "Clothes"), 50, Callable(), "clothes")


# ---------------------------------------------------------------- café

func _build_cafe() -> void:
	_begin(Vector3(14, 3.2, 10), Color("efebe9"), Color("8d6e63"))
	_cafe_counter(Vector3(0, 0, 3.0), Vector3.FORWARD)
	for t in [Vector3(-4, 0, -1.5), Vector3(4, 0, -1.5), Vector3(-4, 0, 1.0), Vector3(4, 0, 1.0)]:
		_table(t)
	_diner(Vector3(-4, 0, -1.5), -1, {"shirt": Color("8d6e63"), "female": true, "hair_style": 5})
	_diner(Vector3(-4, 0, -1.5), 1, {"shirt": Color("5c6bc0"), "female": false, "hair_style": 2})
	_diner(Vector3(4, 0, 1.0), 1, {"shirt": Color("26a69a"), "female": true, "hair_style": 7})
	_label(place.get("name", "CAFE").to_upper(), Vector3(0, 2.6, 4.88), Vector3.FORWARD, 0.45, Color("4e342e"))
	_end()


func _cafe_counter(local: Vector3, facing: Vector3) -> void:
	_box(local + Vector3(0, 0.55, 0), Vector3(4.0, 1.1, 0.8), Color("5d4037"))
	_box(local + Vector3(0, 1.12, 0), Vector3(4.1, 0.06, 0.9), Color("d7ccc8"), false)
	_box(local + Vector3(-1.3, 1.35, 0), Vector3(0.5, 0.45, 0.4), Color("424242"), false)
	_person(local - facing * 1.0, atan2(-facing.x, -facing.z), {"shirt": Color("4e342e"), "female": true, "hair_style": 3, "skin": Color("f1c7a5")})
	_station(local + facing * 1.2, 1.8, "ORDER", _cafe_menu)


func _table(local: Vector3) -> void:
	_box(local + Vector3(0, 0.74, 0), Vector3(1.0, 0.06, 1.0), Color("6d4c41"))
	_box(local + Vector3(0, 0.37, 0), Vector3(0.1, 0.74, 0.1), Color("3e2723"), false)
	for o in [Vector3(-0.8, 0, 0), Vector3(0.8, 0, 0)]:
		_box(local + o + Vector3(0, 0.23, 0), Vector3(0.45, 0.46, 0.45), Color("a1887f"))


func _cafe_menu() -> void:
	var rows: Array = []
	for it in [["Coffee", 3, "Energy +30"], ["Sandwich", 6, "A quick meal"], ["Cake", 5, "Sweet treat"]]:
		var item: Array = it
		rows.append({"label": item[0], "value": "%d vix" % item[1], "sub": item[2], "enabled": main.money >= int(item[1]), "call": func():
			main.money -= int(item[1])
			main.dialog.close()
			main.life.on_drink()
			if item[0] == "Coffee":
				main.life.energy = minf(100.0, main.life.energy + 30.0)
				main.ui.toast("Ahh, coffee")
			else:
				main.money += 5
				main.player.eat_meal()})
	rows.append({"label": "Meal to take away", "value": "5 vix", "sub": "Goes in your fridge at home", "enabled": main.money >= 5, "call": func():
		main.money -= 5
		main.life.fridge += 1
		main.ui.toast("Meal packed for your fridge")})
	rows.append(main.life.toilet_row())
	rows.append_array(main.life.swim_change_rows())
	rows.append({"label": "Close", "call": func(): main.dialog.close()})
	main.dialog.open(place.get("name", "Café"), rows, "")


# ---------------------------------------------------------------- pub

func _build_pub() -> void:
	_begin(Vector3(16, 3.4, 12), Color("4e342e"), Color("3e2723"))
	_box(Vector3(0, 0.55, 3.8), Vector3(7.0, 1.1, 0.8), Color("6d4c41"))
	_box(Vector3(0, 1.12, 3.8), Vector3(7.1, 0.06, 0.9), Color("8d6e63"), false)
	for i in 6:
		_box(Vector3(-2.5 + i, 1.6, 5.85), Vector3(0.3, 0.6, 0.2), [Color("2e7d32"), Color("c62828"), Color("f9a825")][i % 3], false)
	_person(Vector3(0, 0, 4.7), 0.0, {"shirt": Color("212121"), "female": false, "facial": 4, "top": 1})
	_station(Vector3(0, 0, 2.6), 1.8, "ORDER", _pub_menu)
	_box(Vector3(-4.5, 0.01, -1.5), Vector3(5.0, 0.02, 5.0), Color("1a237e"), false)
	for k in 3:
		var l := OmniLight3D.new()
		l.light_color = [Color("ff4081"), Color("00e5ff"), Color("ffea00")][k]
		l.omni_range = 5.0
		l.light_energy = 1.5
		_root.add_child(l)
		l.position = Vector3(-6.0 + k * 1.5, 2.8, -1.5)
	_station(Vector3(-4.5, 0, -1.5), 2.5, "DANCE", _dance_menu)
	_box(Vector3(-7.5, 0.8, 2.5), Vector3(0.6, 1.6, 1.0), Color("ff6f00"))
	for t in [Vector3(4, 0, -2), Vector3(4, 0, 0.5)]:
		_table(t)
	_diner(Vector3(4, 0, -2), -1, {"shirt": Color("455a64"), "female": false, "hair_style": 1, "facial": 2})
	_diner(Vector3(4, 0, -2), 1, {"shirt": Color("c2185b"), "female": true, "hair_style": 4})
	for i in 4:
		var hm := _person(Vector3(-5.5 + (i % 2) * 2.0, 0, -2.5 + int(i / 2) * 2.0), randf() * TAU, {"shirt": Color.from_hsv(randf(), 0.6, 0.85), "female": i % 2 == 0, "hair_style": randi() % 8, "top": randi() % 8})
		hm.hold(["dance1", "dance2", "dance3"][i % 3])
		_life[_life.size() - 1].kind = "dancer"
	_label(place.get("name", "PUB").to_upper(), Vector3(0, 2.7, 5.88), Vector3.FORWARD, 0.4, Color("ffcc80"))
	_end()


func _pub_menu() -> void:
	var rows: Array = []
	for it in [["Soda", 3, "Energy +10"], ["Fresh juice", 4, "Energy +15"], ["Burger & fries", 9, "A meal"]]:
		var item: Array = it
		rows.append({"label": item[0], "value": "%d vix" % item[1], "sub": item[2], "enabled": main.money >= int(item[1]), "call": func():
			main.money -= int(item[1])
			main.dialog.close()
			main.life.on_drink()
			if String(item[0]).begins_with("Burger"):
				main.money += 5
				main.player.eat_meal()
			else:
				main.life.energy = minf(100.0, main.life.energy + (10.0 if item[0] == "Soda" else 15.0))
				main.ui.toast("Cheers!")})
	rows.append(main.life.toilet_row())
	rows.append_array(main.life.swim_change_rows())
	rows.append({"label": "Close", "call": func(): main.dialog.close()})
	main.dialog.open(place.get("name", "Pub"), rows, "")


func _dance_menu() -> void:
	var rows: Array = []
	for d in [["dance1", "Groove"], ["dance2", "Party"], ["dance3", "Robot"]]:
		var dd: Array = d
		rows.append({"label": dd[1], "call": func():
			main.dialog.close()
			main.player.human.play(dd[0], 8.0)
			for id in main.people.followers:
				var fh = main.people.node_of(id)
				if fh != null:
					fh.play(dd[0], 8.0)
			main.life.energy = maxf(0.0, main.life.energy - 5.0)
			main.ui.toast("Dancing!")})
	var pid: String = main.people.partner_id()
	if pid != "" and main.people.is_following(pid):
		rows.append({"label": "Slow dance with %s" % main.people.name_of(pid), "call": func():
			main.dialog.close()
			main.people.moment(pid, "slow_dance")})
	rows.append({"label": "Close", "call": func(): main.dialog.close()})
	main.dialog.open("Dance floor", rows, "")


# ---------------------------------------------------------------- mall

func _build_mall() -> void:
	# Two floors like a real mall: an open atrium round the fountain, the
	# upper floor round the walls (glass railing), escalators up and down and
	# a staircase. Ground: clothes, salon, grocery, café, restrooms.
	# Upstairs: food court, gift shop, cinema.
	_begin(Vector3(44, 7.2, 34), Color("eceff1"), Color("e0e0e0"))
	var U := UPPER_Y
	_upper_floor(6.0, [[Vector3(13, U, 11), 2.0], [Vector3(-13, U, 11), 2.0], [Vector3(-8, U, -11), 2.2]])
	_escalator(Vector3(13, 0, 4.6), Vector3(13, U, 11), true)
	_escalator(Vector3(-13, 0, 4.6), Vector3(-13, U, 11), false)
	_stairs(Vector3(-8, 0, -4.4), Vector3(-8, U, -11))
	# Fountain and benches in the middle.
	_box(Vector3(0, 0.3, 2), Vector3(6, 0.6, 6), Color("b0bec5"))
	_box(Vector3(0, 0.62, 2), Vector3(5.2, 0.05, 5.2), Color("4fc3f7"), false)
	_box(Vector3(0, 1.4, 2), Vector3(0.6, 2.2, 0.6), Color("cfd8dc"), false)
	for o in [Vector3(-6, 0, 2), Vector3(6, 0, 2)]:
		_box(o + Vector3(0, 0.25, 0), Vector3(1.0, 0.5, 2.6), Color("8d6e63"))
	for o in [Vector3(-10, 0, -6), Vector3(10, 0, -6), Vector3(-10, 0, 9), Vector3(10, 0, 9)]:
		_box(o + Vector3(0, 0.4, 0), Vector3(0.8, 0.8, 0.8), Color("795548"))
		_box(o + Vector3(0, 1.3, 0), Vector3(1.2, 1.2, 1.2), Color("43a047"), false)
	# Shop fronts: [label, colour, front point (y = floor), wall normal, callable]
	var fronts := [
		["THREADS", Color("8e24aa"), Vector3(-21.9, 0, -6), Vector3.RIGHT, func(): main.avatar.open("Threads Clothing", 50, Callable(), "clothes")],
		["GLAMOUR SALON", Color("ec407a"), Vector3(-21.9, 0, 6), Vector3.RIGHT, func(): main.avatar.open("Glamour Salon", 30, Callable(), "hair")],
		["FRESHMART", Color("2e7d32"), Vector3(21.9, 0, -6), Vector3.LEFT, _grocery_menu],
		["BEAN CAFE", Color("5d4037"), Vector3(21.9, 0, 6), Vector3.LEFT, _cafe_menu],
		["RESTROOMS", Color("0277bd"), Vector3(-13, 0, -16.9), Vector3.BACK, func(): main.dialog.open("Restrooms", [main.life.toilet_row()] + main.life.swim_change_rows() + [{"label": "Close", "call": func(): main.dialog.close()}], "")],
		["FOOD COURT", Color("ef6c00"), Vector3(21.9, U, -4), Vector3.LEFT, _food_court],
		["GIFT SHOP", Color("ad1457"), Vector3(-2, U, 16.9), Vector3.FORWARD, _gift_menu],
		["STARLIGHT CINEMA", Color("1a237e"), Vector3(-15, U, -16.9), Vector3.BACK, _cinema_menu],
	]
	for f in fronts:
		_shop_front(f)
	_label("WILDMAP MALL", Vector3(8, U + 2.0, -16.88), Vector3.BACK, 1.0, Color("00838f"))
	# Movie posters beside the cinema (upstairs), and a VI6 Games poster.
	var cin := Vector3(-15, U, -16.9)
	var cn := Vector3.BACK
	var clat := Vector3(cn.z, 0, -cn.x)
	var cbas := Basis(clat, Vector3.UP, cn)
	var pk := 0
	for off in [-5.6, 5.6]:
		var mv: Array = MOVIES[pk % MOVIES.size()]
		var pc: Vector3 = cin + clat * off + cn * 0.08 + Vector3(0, 1.6, 0)
		_box(pc, Vector3(1.5, 2.2, 0.06), Color("212121"), false, cbas)
		_box(pc + cn * 0.04, Vector3(1.3, 2.0, 0.04), (mv[2] as Color).darkened(0.45), false, cbas)
		_box(pc + cn * 0.07 + Vector3(0, 0.25, 0), Vector3(1.0, 0.9, 0.02), mv[2], false, cbas)
		_label("NOW SHOWING", pc + cn * 0.1 + Vector3(0, 0.85, 0), cn, 0.14, Color("ffd54f"))
		_label(mv[0], pc + cn * 0.1 + Vector3(0, -0.5, 0), cn, 0.17, Color.WHITE)
		pk += 1
	var fwd := Vector3.FORWARD
	var fbas := Basis(Vector3(fwd.z, 0, -fwd.x), Vector3.UP, fwd)
	var vp := Vector3(6.0, U + 1.6, 16.82)
	_box(vp, Vector3(1.5, 2.2, 0.06), Color("311b92"), false, fbas)
	_logo(Logo.VI, vp + fwd * 0.05 + Vector3(0, 0.2, 0), fwd, 0.28, 1.3)
	_label("Playhouse in the city centre", vp + fwd * 0.1 + Vector3(0, -0.7, 0), fwd, 0.08, Color("ffca28"))
	# Food court tables upstairs.
	for t in [Vector3(18.2, U, 2.0), Vector3(18.2, U, 6.5), Vector3(18.2, U, -9.5)]:
		_table(t)
	_end()
	# Shoppers walk round the fountain, stop at shop windows and benches.
	var ring: Array = []
	for k in 12:
		var a := k * TAU / 12.0
		ring.append(Vector3(cos(a) * 8.0, 0, 2 + sin(a) * 6.3))
	var windows: Array = []
	for f in fronts:
		if (f[2] as Vector3).y < 0.5:
			windows.append((f[2] as Vector3) + (f[3] as Vector3) * 4.0)
	for i in 8:
		_walker(ring, windows, {"shirt": Color.from_hsv(randf(), 0.6, 0.85), "female": i % 2 == 0, "hair_style": randi() % 8, "bottom": randi() % 3 if i % 2 == 0 else 0})
	_diner(Vector3(18.2, U, 2.0), -1, {"shirt": Color("ef5350"), "female": true, "hair_style": 2})
	_diner(Vector3(18.2, U, 2.0), 1, {"shirt": Color("42a5f5"), "female": false, "hair_style": 1})
	_diner(Vector3(18.2, U, 6.5), 1, {"shirt": Color("66bb6a"), "female": true, "hair_style": 6})
	_diner(Vector3(18.2, U, -9.5), -1, {"shirt": Color("ffa726"), "female": false, "hair_style": 3})


# ---------------------------------------------------------------- two-floor buildings
const UPPER_Y := 3.6
var _escalators: Array = []      # {a, b, up, treads}


# A shop front on a wall, on either floor (f: label, colour, point, normal, call).
func _shop_front(f: Array) -> void:
	var c: Vector3 = f[2]
	var n: Vector3 = f[3]
	var bas := Basis(Vector3(n.z, 0, -n.x), Vector3.UP, n)
	_box(c + Vector3(0, 2.95, 0) + n * 0.12, Vector3(8.0, 0.75, 0.25), f[1], false, bas)
	_box(c + Vector3(0, 1.3, 0) + n * 0.06, Vector3(6.5, 2.6, 0.1), Color("90caf9"), false, bas)
	_box(c + Vector3(0, 0.6, 0) + n * 1.2, Vector3(3.0, 1.2, 0.7), f[1].darkened(0.2), true, bas)
	_label(f[0], c + Vector3(0, 2.95, 0) + n * 0.28, n, 0.45)
	if f[0] != "RESTROOMS":          # no attendant at the restrooms
		_person(c + n * 0.2, atan2(-n.x, -n.z), {"shirt": f[1], "female": randf() < 0.5, "hair_style": randi() % 8})
	_station(c + n * 2.3, 2.0, f[0].split(" ")[0], f[4])


# The upper floor: a walkway round the walls (depth d), its edge railed in
# glass except where the escalators and stairs arrive (gaps: [point, width]).
func _upper_floor(d: float, gaps: Array) -> void:
	var sz := _room_size
	var hw := sz.x / 2.0
	var hd := sz.z / 2.0
	var U := UPPER_Y
	var col := Color("d7ccc8")
	_box(Vector3(0, U - 0.125, -hd + d / 2.0), Vector3(sz.x, 0.25, d), col)
	_box(Vector3(0, U - 0.125, hd - d / 2.0), Vector3(sz.x, 0.25, d), col)
	_box(Vector3(-hw + d / 2.0, U - 0.125, 0), Vector3(d, 0.25, sz.z - 2.0 * d), col)
	_box(Vector3(hw - d / 2.0, U - 0.125, 0), Vector3(d, 0.25, sz.z - 2.0 * d), col)
	# railing along the four inner edges, in 1 m pieces, skipping the gaps
	var ix := hw - d
	var iz := hd - d
	var edges := [[Vector3(-ix, U, -iz), Vector3(ix, U, -iz)], [Vector3(-ix, U, iz), Vector3(ix, U, iz)],
		[Vector3(-ix, U, -iz), Vector3(-ix, U, iz)], [Vector3(ix, U, -iz), Vector3(ix, U, iz)]]
	for e in edges:
		var a: Vector3 = e[0]
		var b: Vector3 = e[1]
		var L := a.distance_to(b)
		var n := int(L)
		for k in n:
			var p := a.lerp(b, (k + 0.5) / n)
			var skip := false
			for g in gaps:
				if Vector2(p.x - g[0].x, p.z - g[0].z).length() < float(g[1]) * 0.5 + 0.5:
					skip = true
			if skip:
				continue
			var along := (b - a).normalized()
			var sz2 := Vector3(L / n if absf(along.x) > 0.5 else 0.08, 1.0, L / n if absf(along.z) > 0.5 else 0.08)
			# solid to walk into, but drawn as a light railing: a post, a
			# handrail and a middle rail (you see across the atrium)
			_col_only(p + Vector3(0, 0.5, 0), sz2)
			_box(p - along * (L / n) * 0.5 + Vector3(0, 0.5, 0), Vector3(0.06, 1.0, 0.06), Color("78909c"), false)
			_box(p + Vector3(0, 1.0, 0), Vector3(sz2.x + 0.02, 0.07, sz2.z + 0.02), Color("90a4ae"), false)
			_box(p + Vector3(0, 0.5, 0), Vector3(maxf(sz2.x, 0.03) if sz2.x > 0.5 else 0.03, 0.04, maxf(sz2.z, 0.03) if sz2.z > 0.5 else 0.03), Color("b0bec5"), false)


func _col_only(c: Vector3, sz: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = sz
	cs.shape = bx
	cs.position = c
	_body.add_child(cs)


# A collision-only slope (stairs and escalators are walked as ramps).
func _ramp(a: Vector3, b: Vector3, width: float) -> void:
	var d := b - a
	var L := d.length()
	var bas := Basis.looking_at(d / L, Vector3.UP)
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(width, 0.2, L + 0.4)
	cs.shape = bx
	cs.transform = Transform3D(bas, (a + b) * 0.5 + bas.y * -0.1)
	_body.add_child(cs)


func _stairs(foot: Vector3, top: Vector3) -> void:
	var w := 2.0
	_ramp(foot, top, w)
	var steps := int(round((top.y - foot.y) / 0.2))
	var hz := top - foot
	hz.y = 0
	var dir := hz.normalized()
	var side := Vector3(dir.z, 0, -dir.x)
	var bas := Basis(side, Vector3.UP, dir)
	for k in steps:
		var t := (k + 0.5) / steps
		var p := foot.lerp(top, t)
		_box(Vector3(p.x, (k + 0.5) * (top.y - foot.y) / steps / 2.0 + foot.y, p.z), Vector3(w, (k + 0.5) * (top.y - foot.y) / steps, hz.length() / steps), Color("b0bec5"), false, bas)
	for sd in [-1.0, 1.0]:
		var m: Vector3 = (foot + top) * 0.5 + side * sd * (w / 2.0 + 0.05)
		_box(m + Vector3(0, 0.55, 0), Vector3(0.06, 0.06, hz.length()), Color("90a4ae"), false, Basis.looking_at((top - foot).normalized(), Vector3.UP))


# An escalator that carries you (up or down) with moving steps.
func _escalator(foot: Vector3, top: Vector3, up: bool) -> void:
	var w := 1.3
	_ramp(foot, top, w)
	var d := top - foot
	var bas := Basis.looking_at(d.normalized(), Vector3.UP)
	var hz := d
	hz.y = 0
	var side := Vector3(hz.normalized().z, 0, -hz.normalized().x)
	for sd in [-1.0, 1.0]:
		_box((foot + top) * 0.5 + side * sd * (w / 2.0 + 0.08) + Vector3(0, 0.45, 0), Vector3(0.14, 1.1, d.length() + 0.6), Color("37474f"), true, bas)
		_box((foot + top) * 0.5 + side * sd * (w / 2.0 + 0.08) + Vector3(0, 1.02, 0), Vector3(0.18, 0.08, d.length() + 0.7), Color("212121"), false, bas)
	_box((foot + top) * 0.5 + Vector3(0, -0.35, 0), Vector3(w + 0.3, 0.5, d.length()), Color("546e7a"), false, bas)
	var e := {"a": foot, "b": top, "up": up, "treads": [], "t": 0.0}
	var tm := BoxMesh.new()
	tm.size = Vector3(w - 0.05, 0.05, 0.4)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("b0bec5")
	tm.material = mat
	for k in 16:
		var mi := MeshInstance3D.new()
		mi.mesh = tm
		mi.basis = bas
		_root.add_child(mi)
		e.treads.append(mi)
	_escalators.append(e)
	_label("UP" if up else "DOWN", foot + Vector3(0, 1.3, 0) - hz.normalized() * 0.4, -hz.normalized(), 0.25, Color("ffd54f"))


func _update_escalators(delta: float) -> void:
	if _escalators.is_empty() or main.player == null:
		return
	var pp: Vector3 = main.player.global_position - ORIGIN
	for e in _escalators:
		var a: Vector3 = e.a
		var b: Vector3 = e.b
		var dir: Vector3 = (b - a).normalized() if e.up else (a - b).normalized()
		e.t = fmod(float(e.t) + delta * 0.5, 1.0)
		var n: int = e.treads.size()
		for k in n:
			var u := fmod((k + float(e.t)) / n, 1.0)
			if not e.up:
				u = 1.0 - u
			(e.treads[k] as Node3D).position = a.lerp(b, u) + Vector3(0, 0.03, 0)
		# carry you along while you stand on it
		var ab := b - a
		var t := (pp - a).dot(ab) / ab.length_squared()
		if t > -0.05 and t < 1.02:
			var on := a.lerp(b, clampf(t, 0.0, 1.0))
			var lat := Vector2(pp.x - on.x, pp.z - on.z).length()
			if lat < 0.7 and absf(pp.y - on.y) < 0.8:
				main.player.global_position += dir * 1.1 * delta


func _gift_menu() -> void:
	var rows: Array = []
	for g in main.people.GIFTS:
		var gg: Array = g
		rows.append({"label": gg[1], "value": "%d vix" % gg[2], "sub": "You have %d" % int(main.people.gifts.get(gg[0], 0)), "enabled": main.money >= int(gg[2]), "call": func():
			main.money -= int(gg[2])
			main.people.gifts[gg[0]] = int(main.people.gifts.get(gg[0], 0)) + 1
			main.ui.toast("Bought %s" % String(gg[1]).to_lower())
			_gift_menu()})
	rows.append({"label": "Close", "call": func(): main.dialog.close()})
	main.dialog.open("Gift Shop", rows, "Give gifts to friends and partners (TALK → Give a gift).")


func _grocery_menu() -> void:
	main.dialog.open("FreshMart", [
		{"label": "Meal pack x3", "value": "12 vix", "sub": "Kept in your fridge at home", "enabled": main.money >= 12, "call": func():
			main.money -= 12
			main.life.fridge += 3
			main.ui.toast("3 meals added to your fridge")},
		{"label": "Meal pack x6", "value": "22 vix", "sub": "Kept in your fridge at home", "enabled": main.money >= 22, "call": func():
			main.money -= 22
			main.life.fridge += 6
			main.ui.toast("6 meals added to your fridge")},
		{"label": "Energy drink", "value": "4 vix", "sub": "Energy +40 now", "enabled": main.money >= 4, "call": func():
			main.money -= 4
			main.life.energy = minf(100.0, main.life.energy + 40.0)
			main.ui.toast("Buzzing!")},
		{"label": "Close", "call": func(): main.dialog.close()},
	], "Fridge: %d meal%s" % [main.life.fridge, "" if main.life.fridge == 1 else "s"])


func _food_court() -> void:
	main.dialog.open("Food Court", [
		{"label": "Burger meal", "value": "8 vix", "enabled": main.money >= 8, "call": func():
			main.money -= 3
			main.dialog.close()
			main.player.eat_meal()},
		{"label": "Noodles", "value": "7 vix", "enabled": main.money >= 7, "call": func():
			main.money -= 2
			main.dialog.close()
			main.player.eat_meal()},
		{"label": "Close", "call": func(): main.dialog.close()},
	], "")


func _cinema_menu() -> void:
	var rows: Array = []
	for m in MOVIES:
		var mv: Array = m
		rows.append({"label": mv[0], "sub": mv[1], "value": "12 vix", "enabled": main.money >= 12, "call": func():
			main.money -= 12
			main.dialog.close()
			# You watch it in the cinema hall itself (a scene in the hall).
			main.people.scene("cinema_show", "", [], func():
				main.sky.set_hour(fmod(main.sky.hour + 2.0, 24.0))
				main.ui.toast("What a movie!"), [], {"movie": mv[0]})})
	rows.append({"label": "Close", "call": func(): main.dialog.close()})
	main.dialog.open("Starlight Cinema", rows, "Now showing")
