# Spawns and directs everyone in the streets: pedestrians, cops, gangs.
# Also handles the wanted level, cash drops, ambushes and car hits.
extends Node3D

const NPC = preload("res://scripts/npc.gd")
const MB = preload("res://scripts/mesh_builder.gd")
const W = preload("res://scripts/weapons.gd")

var civ_count := 14
const SPAWN_R := 75.0
const DESPAWN_R := 115.0

const SKINS := [Color("f1c7a5"), Color("d9a77e"), Color("b07a52"), Color("8a5a3b"), Color("5e3b26")]
const HAIRS := [Color("1a120b"), Color("3b2414"), Color("6b4a2b"), Color("b8915a"), Color("777777")]
const SHIRTS := [Color("e74c3c"), Color("3498db"), Color("2ecc71"), Color("f1c40f"), Color("9b59b6"), Color("ecf0f1"), Color("e67e22"), Color("1abc9c"), Color("34495e"), Color("ff7eb6")]
const PANTS := [Color("2c3e50"), Color("3d3d3d"), Color("6d5a46"), Color("1f3a5f"), Color("7f8c8d")]

var main
var world
var player
var wanted := 0
var crime_pos := Vector3.ZERO      # where the police are looking for you
var _unseen := 0.0
var _rng := RandomNumberGenerator.new()
var _pickups: Array = []      # [node, kind, value]
var _ambush_t := 200.0
var _in_turf := -1
var _turf_t := 0.0
var _had_hostiles := false
var _pickup_mesh: ArrayMesh
var _gun_mesh: ArrayMesh


func _ready() -> void:
	_rng.randomize()
	_ambush_t = _rng.randf_range(150.0, 300.0)
	var mb := MB.new()
	mb.add_box(Vector3.ZERO, Vector3(0.35, 0.2, 0.22), Color("3fb34f"))
	mb.add_box(Vector3(0, 0.0, 0), Vector3(0.12, 0.22, 0.24), Color("f1c40f"))
	_pickup_mesh = mb.build(MB.vc_material())
	var gb := MB.new()
	gb.add_box(Vector3.ZERO, Vector3(0.12, 0.15, 0.5), Color("2b2b2b"))
	gb.add_box(Vector3(0, 0.15, 0), Vector3(0.5, 0.06, 0.06), Color("f1c40f"))
	_gun_mesh = gb.build(MB.vc_material())


func npcs() -> Array:
	return get_tree().get_nodes_in_group("npcs")


func hostiles() -> Array:
	var out := []
	for n in npcs():
		if n.state == "attack" and n.target == player:
			out.append(n)
	return out


func cheat(id: String) -> bool:
	return main.cheats.get(id, false)


# ---------------------------------------------------------------- spawning

const LIGHT_SHIRTS := [Color("f5f0e1"), Color("e8d5b5"), Color("ffffff"), Color("d7ccc8"), Color("ffe0b2")]
const BEACH_SHIRTS := [Color("ff7043"), Color("29b6f6"), Color("ffee58"), Color("66bb6a"), Color("ec407a"), Color("ffffff")]
const WINTER := [Color("b71c1c"), Color("0d47a1"), Color("263238"), Color("1b5e20"), Color("4a148c"), Color("ef6c00")]


# Passers-by come from a set of 20 looks per kind and area, so their body meshes
# are built once and shared (Humanoid caches meshes per look).
const LOOK_POOL := 20
var _look_pool := {}


func _look(kind: String, gang := -1, pos := Vector3.ZERO) -> Dictionary:
	var ch: float = world.city_half()
	var area: String = "city" if (absf(pos.x) < ch and absf(pos.z) < ch) else main.terrain.biome_at(pos.x, pos.z)
	var pk := "%s:%d:%s" % [kind, gang, area]
	var pool: Array = _look_pool.get(pk, [])
	if pool.size() < LOOK_POOL:
		var l := _make_look(kind, gang, pos)
		l["width"] = snappedf(l.get("width", 1.0), 0.05)
		if kind == "civ":
			# Variety: textured hair, prints on tees, belts.
			if _rng.randf() < 0.35:
				l["hair_tex"] = 1 + _rng.randi() % 3
			if _rng.randf() < 0.4:
				l["hair_type"] = 1 + _rng.randi() % 2
			if _rng.randf() < 0.25:
				l["print"] = 1 + _rng.randi() % 5
			if _rng.randf() < 0.3:
				l["belt"] = 1 + _rng.randi() % 3
		pool.append(l)
		_look_pool[pk] = pool
		return l.duplicate(true)
	# Prefer a look whose body is already built (others are still being made in the background).
	for tries in 6:
		var cand: Dictionary = pool[_rng.randi() % pool.size()]
		if HumanoidScript.is_ready(cand):
			return cand.duplicate(true)
	return pool[_rng.randi() % pool.size()].duplicate(true)


func _make_look(kind: String, gang := -1, pos := Vector3.ZERO) -> Dictionary:
	var l := {
		"skin": SKINS[_rng.randi() % SKINS.size()],
		"hair": HAIRS[_rng.randi() % HAIRS.size()],
		"hair_style": _rng.randi() % 3,
		"shirt": SHIRTS[_rng.randi() % SHIRTS.size()],
		"pants": PANTS[_rng.randi() % PANTS.size()],
		"width": _rng.randf_range(0.9, 1.15),
	}
	var female := _rng.randf() < 0.45 and kind != "cop"
	l["female"] = female
	if female:
		l.hair_style = [1, 3, 4, 7, 5, 8, 10, 11, 12, 13, 14, 17, 0, 9][_rng.randi() % 14]
		l["bottom"] = 2 if _rng.randf() < 0.3 else 0
		l.width = minf(l.width, 1.0)
		l["top"] = [0, 0, 1, 2, 3, 6, 7, 5, 8][_rng.randi() % 9]
		if _rng.randf() < 0.4:
			l["acc"] = {"earrings": true, "necklace": _rng.randf() < 0.5}
		l["shoe"] = [0, 0, 2, 3][_rng.randi() % 4]
	else:
		l.hair_style = [0, 2, 5, 6, 0, 0, 9, 10, 15, 16, 17, 18, 1, 11][_rng.randi() % 14]
		l["facial"] = [0, 0, 0, 1, 2, 3, 4, 5][_rng.randi() % 8]
		l["top"] = [0, 0, 0, 1, 1, 2, 3, 4, 5, 6][_rng.randi() % 10]
		l["shoe"] = [0, 0, 1, 4][_rng.randi() % 4]
	if _rng.randf() < 0.12:
		l["glasses"] = 1 + _rng.randi() % 2
	if _rng.randf() < 0.15:
		l["acc"] = l.get("acc", {}).duplicate()
		l["acc"]["watch"] = true
	if kind == "cop":
		l.shirt = Color("1f3b73")
		l.pants = Color("16213a")
		l.hair_style = 2
		l["hat"] = 1
		l["hat_color"] = Color("16213a")
		l["bottom"] = 0
		l["top"] = 1
		l["shoe"] = 1
		return l
	elif kind == "gang":
		l.shirt = world.GANGS[gang].color
		l.pants = Color("1b1b1b")
		l["bottom"] = 0
		if _rng.randf() < 0.35:
			l["hat"] = [1, 2][_rng.randi() % 2]
			l["hat_color"] = world.GANGS[gang].color.darkened(0.3)
		return l
	# Clothes that fit the place: beachwear, desert hats, winter jackets.
	var ch: float = world.city_half()
	var biome: String = "city" if (absf(pos.x) < ch and absf(pos.z) < ch) else main.terrain.biome_at(pos.x, pos.z)
	var r := _rng.randf()
	match biome:
		"coast":
			l.shirt = BEACH_SHIRTS[_rng.randi() % BEACH_SHIRTS.size()]
			l["bottom"] = 1 if r < 0.7 else l.get("bottom", 0)
			l["top"] = [0, 6, 9, 0][_rng.randi() % 4]
			if l.top == 9 and not female:
				l["bottom"] = 5
			l["shoe"] = 2
			if _rng.randf() < 0.4:
				l["glasses"] = 1
			if _rng.randf() < 0.45:
				l["hat"] = 3 if _rng.randf() < 0.6 else 1
				l["hat_color"] = [Color("f5e6c8"), Color("ffffff"), Color("29b6f6")][_rng.randi() % 3]
		"desert":
			l.shirt = LIGHT_SHIRTS[_rng.randi() % LIGHT_SHIRTS.size()]
			l.pants = Color("c9b48a")
			l["top"] = [0, 1, 5][_rng.randi() % 3]
			if r < 0.6:
				l["hat"] = 3 if _rng.randf() < 0.5 else 4
				l["hat_color"] = Color("d7b98e")
		"dry", "farm":
			if _rng.randf() < 0.3:
				l["top"] = [1, 5][_rng.randi() % 2]
				if not female and _rng.randf() < 0.3:
					l["bottom"] = 4
			if r < 0.35:
				l["hat"] = 4 if _rng.randf() < 0.6 else 1
				l["hat_color"] = [Color("6d4c41"), Color("8d6e63"), Color("c62828")][_rng.randi() % 3]
			l["bottom"] = 0 if not female else l.get("bottom", 0)
		"snow":
			l.shirt = WINTER[_rng.randi() % WINTER.size()]
			l["top"] = 11
			l["bottom"] = 0
			l["shoe"] = 1
			l["acc"] = {"scarf": _rng.randf() < 0.6, "gloves": _rng.randf() < 0.7, "scarf_color": WINTER[_rng.randi() % WINTER.size()]}
			if r < 0.75:
				l["hat"] = 2
				l["hat_color"] = WINTER[_rng.randi() % WINTER.size()].lightened(0.2)
		"forest":
			l["top"] = 3 if r < 0.35 else ([0, 1, 2][_rng.randi() % 3])
			l["bottom"] = 0
			l["shoe"] = 1
			if _rng.randf() < 0.35:
				l["hat"] = [1, 2][_rng.randi() % 2]
				l["hat_color"] = [Color("2e7d32"), Color("6d4c41"), Color("ef6c00")][_rng.randi() % 3]
		_:
			if r < 0.15:
				l["hat"] = 1
				l["hat_color"] = SHIRTS[_rng.randi() % SHIRTS.size()]
	# Now and then a mum-to-be, in a comfy maternity dress.
	if female and kind == "civ" and _rng.randf() < 0.05:
		l["pregnant"] = true
		if l.get("top", 0) != 11:       # in the snow she keeps her winter coat
			l["top"] = 7
			l["shoe"] = 2
	return l


func spawn(kind: String, pos: Vector3, gang := -1, weapon := "fist", look_over := {}):
	var n = NPC.new()
	n.kind = kind
	n.gang = gang
	n.weapon = weapon
	n.manager = self
	n.world = world
	add_child(n)
	var lk := _look(kind, gang, pos)
	lk.merge(look_over, true)
	n.setup(lk)
	if absf(pos.x) > world.city_half() or absf(pos.z) > world.city_half():
		n.roam_center = pos
		n.roam_r = 12.0
	n.global_position = pos
	n.facing = _rng.randf() * TAU
	n.start_wander(world.block_index(pos))
	return n


func _random_corner_near(center: Vector3, min_d: float, max_d: float, only_blocks := []):
	var bi: Vector2i = world.block_index(center)
	for tries in 12:
		var b := bi + Vector2i(_rng.randi_range(-2, 2), _rng.randi_range(-2, 2))
		if only_blocks.size() > 0:
			b = only_blocks[_rng.randi() % only_blocks.size()]
		if not world.has_block(b):
			continue
		var c: Vector3 = world.block_center_of(b)
		var p := c + Vector3((1 if _rng.randf() < 0.5 else -1) * world.RING, 0.05, _rng.randf_range(-world.RING, world.RING))
		if _rng.randf() < 0.5:
			p = c + Vector3(_rng.randf_range(-world.RING, world.RING), 0.05, (1 if _rng.randf() < 0.5 else -1) * world.RING)
		var d := p.distance_to(center)
		if d >= min_d and d <= max_d:
			return p
	return null


func _road_point_around(center: Vector3, dist: float):
	# Finds open ground (street or pavement, not a roof) roughly dist away.
	var space := get_world_3d().direct_space_state
	var a0 := _rng.randf() * TAU
	for i in 36:
		var a := a0 + i * TAU / 12.0
		var scale: float = [1.0, 0.7, 1.35][i / 12]
		var p := center + Vector3(cos(a), 0, sin(a)) * dist * scale
		var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, 80.0, p.z), Vector3(p.x, -5.0, p.z))
		var r := space.intersect_ray(q)
		if not r.is_empty() and r.position.y < main.terrain.ground_height(p.x, p.z) + 0.5 and r.position.y > main.terrain.SEA:
			return r.position + Vector3.UP * 0.1
	return null       # nowhere sensible (e.g. out at sea): spawn nobody


# ---------------------------------------------------------------- events

func set_wanted(v: int) -> void:
	if cheat("never_wanted"):
		v = 0
	v = clampi(v, 0, 5)
	if v > wanted:
		_unseen = 0.0
	if v > 0 and v >= wanted:
		crime_pos = player.global_position     # the latest crime is where they look
	if v == 0 and wanted > 0:
		for n in npcs():
			if n.kind == "cop" and n.state == "attack":
				n.start_wander(world.block_index(n.global_position))
	wanted = v


func on_gunshot(pos: Vector3, shooter) -> void:
	var witnessed := false
	for n in npcs():
		if n.state == "dead":
			continue
		var d: float = n.global_position.distance_to(pos)
		if d < 35.0:
			witnessed = true
			if n.kind == "civ" and not n.brave:
				n.flee_from(pos)
			elif n.kind == "cop" and shooter == player:
				n.attack(player)
	if witnessed and shooter == player:
		set_wanted(maxi(wanted, 1))


func on_player_attack(npc) -> void:
	if npc == null or not npc.is_in_group("npcs"):
		return
	if npc.has_meta("bounty"):
		return
	match npc.kind:
		"civ":
			set_wanted(maxi(wanted, 1))
		"cop":
			set_wanted(maxi(wanted + (1 if wanted < 2 else 0), 2))
		"gang":
			_gang_war(npc.gang)


func _gang_war(g: int) -> void:
	for n in npcs():
		if n.kind == "gang" and n.gang == g and n.state != "dead":
			if n.global_position.distance_to(player.global_position) < 60.0:
				n.attack(player)


func on_npc_killed(npc, killer) -> void:
	var cash := 0
	match npc.kind:
		"civ":
			cash = _rng.randi_range(5, 30)
		"cop":
			cash = _rng.randi_range(20, 50)
		"gang":
			cash = _rng.randi_range(30, 90)
	_drop(npc.global_position + Vector3(0.4, 0.4, 0.2), "cash", cash)
	if npc.weapon != "fist":
		_drop(npc.global_position + Vector3(-0.4, 0.4, -0.2), npc.weapon, int(W.DATA[npc.weapon].get("pickup", 12)))
	if npc.has_meta("bounty"):
		if killer == player:
			main.money += int(npc.get_meta("bounty"))
			main.ui.toast("Thief stopped! Reward +%d vix" % npc.get_meta("bounty"))
		return
	if killer == player:
		if npc.kind == "civ":
			set_wanted(wanted + 1 if wanted > 0 else 1)
		elif npc.kind == "cop":
			set_wanted(wanted + 1)
		elif npc.kind == "gang":
			_gang_war(npc.gang)


func on_lost_target(_npc) -> void:
	pass


func _drop(pos: Vector3, kind: String, value: int) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _pickup_mesh if kind == "cash" else _gun_mesh
	add_child(mi)
	mi.global_position = pos
	_pickups.append([mi, kind, value, 60.0])


func reset_after_death() -> void:
	set_wanted(0)
	for n in npcs():
		if n.state == "attack":
			n.start_wander(world.block_index(n.global_position))
	_had_hostiles = false


# ---------------------------------------------------------------- update

# One look per frame for the area you're in, until its set of 20 is ready:
# spreads the mesh building out instead of paying it when people spawn.
func _warm_looks() -> void:
	if main == null or main.player == null:
		return
	var p: Vector3 = main.player.global_position
	var ch: float = world.city_half()
	var area: String = "city" if (absf(p.x) < ch and absf(p.z) < ch) else main.terrain.biome_at(p.x, p.z)
	for kind in ["civ", "cop"]:
		var pool: Array = _look_pool.get("%s:%d:%s" % [kind, -1, area], [])
		if pool.size() < LOOK_POOL:
			HumanoidScript.warm_async(_look(kind, -1, p))
			return


const HumanoidScript := preload("res://scripts/humanoid.gd")


# At load: fill the city's set of looks (and the spot you start in) up front,
# so the first minutes have no look-building at all.
func prewarm(at: Vector3) -> void:
	for pos in [Vector3.ZERO, at]:
		for kind in ["civ", "cop"]:
			for i in LOOK_POOL:
				HumanoidScript.warm_async(_look(kind, -1, pos))


func _physics_process(delta: float) -> void:
	HumanoidScript.flush_warm()
	_warm_looks()
	if player == null:
		return
	var ppos: Vector3 = main.world_pos() if main != null and main.has_method("world_pos") else player.global_position
	var all := npcs()

	# Despawn far or long-dead people.
	for n in all:
		var d: float = n.global_position.distance_to(ppos)
		if (n.state == "dead" and n._state_t > 25.0) or (d > DESPAWN_R and n.state != "attack" and n.state != "waiting"):
			n.queue_free()

	# Pedestrians.
	var civs := 0
	for n in all:
		if n.kind == "civ" and n.state != "dead":
			civs += 1
	if civs < crowd_target():
		var p = _random_corner_near(ppos, 22.0, SPAWN_R)
		if p != null:
			var role := _pick_role()
			var over: Dictionary = {}
			if role == "jogger":
				over = {"top": 29, "bottom": 1, "shoe": 0, "hat": 0, "glasses": 0, "shirt": [Color("e53935"), Color("1e88e5"), Color("43a047"), Color("212121")][_rng.randi() % 4], "pants": Color("212121")}
			var n = spawn("civ", p, -1, "fist", over)
			if n != null:
				n.role = role
				if role in ["phone", "coffee"]:
					n.human.set_held(role)
					if role == "phone":
						n.human.hold("phone")

	# Villagers in the settlements around the island.
	_update_villagers(ppos, all)

	# Gang members on their turf.
	for g in world.GANGS.size():
		var turf: Array = world.GANGS[g].blocks
		var near := false
		for b in turf:
			if world.block_center_of(b).distance_to(ppos) < 100.0:
				near = true
		if not near:
			continue
		var count := 0
		for n in all:
			if n.kind == "gang" and n.gang == g and n.state != "dead":
				count += 1
		if count < 7:
			var p = _random_corner_near(ppos, 18.0, 110.0, turf)
			if p != null:
				spawn("gang", p, g, ["fist", "bat", "pistol", "smg"][_rng.randi() % 4])

	_update_turf(delta)
	_update_cops(delta, all)
	_update_ambush(delta)
	_update_pickups(delta)
	_update_car_hits()

	var h := hostiles().size()
	if h > 0:
		_had_hostiles = true
	elif _had_hostiles and wanted == 0 and not player.is_dead():
		_had_hostiles = false
		main.ui.toast("You escaped")


func _update_villagers(ppos: Vector3, all: Array) -> void:
	for v in main.terrain.villages:
		var c := Vector3(v.pos.x, 0, v.pos.y)
		if Vector2(c.x - ppos.x, c.z - ppos.z).length() > 100.0:
			continue
		var count := 0
		for n in all:
			if n.has_meta("village") and n.get_meta("village") == v.name and n.state != "dead":
				count += 1
		if count >= 5:
			return
		var a := _rng.randf() * TAU
		var p := c + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(8.0, 30.0)
		p.y = main.terrain.height(p.x, p.z) + 0.4
		if p.y < main.terrain.SEA + 0.5 or not main.terrain.has_collision_at(p) or p.distance_to(ppos) < 12.0:
			return
		var n = spawn("civ", p)
		n.roam_center = Vector3(c.x, p.y, c.z)
		n.roam_r = 38.0
		n.set_meta("village", v.name)
		n.start_wander(Vector2i.ZERO)
		return


func _update_turf(delta: float) -> void:
	var g: int = world.gang_at(player.global_position)
	if g != _in_turf:
		_in_turf = g
		_turf_t = 0.0
		if g >= 0:
			main.ui.toast("%s turf - watch out" % world.GANGS[g].name)
	if g >= 0 and not cheat("calm_gangs") and not player.is_dead():
		_turf_t += delta
		if _turf_t > 4.0:
			for n in npcs():
				if n.kind == "gang" and n.gang == g and n.state == "wander" and n.global_position.distance_to(player.global_position) < 30.0 and n._line_of_sight(player):
					n.attack(player)


func _update_cops(delta: float, all: Array) -> void:
	if cheat("never_wanted") and wanted > 0:
		set_wanted(0)
	if wanted <= 0:
		return
	var cops := []
	for n in all:
		if n.kind == "cop" and n.state == "attack":
			cops.append(n)
	var pp: Vector3 = player.global_position
	var away: bool = pp.distance_to(crime_pos) > 250.0
	# Cops only come after you near the trouble, not anywhere on the island.
	if cops.size() < mini(wanted * 2, 8) and not away and not player.is_swimming():
		var p = _road_point_around(pp, _rng.randf_range(30.0, 45.0))
		if p != null:
			var c = spawn("cop", p, -1, "pistol" if wanted < 4 else "smg")
			c.attack(player)
	var seen := false
	for c in cops:
		var d: float = c.global_position.distance_to(pp)
		if d < 60.0 and c._unseen < 0.5:
			seen = true
		elif d > 160.0:
			c.start_wander(world.block_index(c.global_position))
	_unseen = 0.0 if seen else _unseen + delta
	# Out of sight, the stars drop one at a time - faster once you've left the area.
	var step := 3.0 if away else 6.0
	if _unseen > 4.0 + step:
		_unseen = 4.0
		set_wanted(wanted - 1)
		if wanted == 0:
			main.ui.toast("Lost the cops")
		else:
			main.ui.toast("Wanted level dropping")


# Random street life: something different each time, at random moments and
# places (often nothing at all). Replaces the old fixed ambush timer.
var _event := {}


func _update_ambush(delta: float) -> void:
	_check_event()
	if cheat("calm_gangs") or player.is_dead() or main.in_menu or main.interiors.inside():
		return
	_ambush_t -= delta
	if _ambush_t > 0.0:
		return
	_ambush_t = _rng.randf_range(70.0, 260.0)
	if not _event.is_empty() or wanted > 0 or hostiles().size() > 0 or player.is_swimming() or player.is_driving() or main.jobs.active != "":
		return
	var pp: Vector3 = player.global_position
	var in_city: bool = absf(pp.x) < world.city_half() and absf(pp.z) < world.city_half()
	var night: bool = main.sky.hour < 6.0 or main.sky.hour > 20.5
	var near_town: bool = main.terrain.near_settlement(pp.x, pp.z, 140.0)
	var w := {"nothing": 40.0, "cash": 7.0}
	if in_city:
		w["ambush"] = 16.0 if night else 8.0
		w["mugging"] = 12.0
		w["thief"] = 12.0
		w["gangfight"] = 7.0
	else:
		w["bandits"] = 14.0 if night else 6.0
		if near_town:
			w["mugging"] = 8.0
	var total := 0.0
	for k in w:
		total += w[k]
	var r := _rng.randf() * total
	var pick := "nothing"
	for k in w:
		r -= w[k]
		if r <= 0.0:
			pick = k
			break
	start_event(pick)


func _point_near_player(dmin: float, dmax: float):
	for i in 4:
		var p = _road_point_around(player.global_position, _rng.randf_range(dmin, dmax))
		if p != null and (p as Vector3).distance_to(player.global_position) > dmin * 0.6:
			return p
	return null


func start_event(kind: String) -> void:
	match kind:
		"ambush", "bandits":
			var g: int = _rng.randi() % world.GANGS.size()
			var n_foes := _rng.randi_range(1, 4)
			var weapons := ["fist", "bat", "pistol", "smg", "shotgun"]
			var spawned := 0
			for i in n_foes:
				var p = _point_near_player(14.0, 28.0)
				if p == null:
					continue
				var over := {}
				if kind == "bandits":
					over = {"shirt": Color("5d4037"), "pants": Color("3e2723")}
				var n = spawn("gang", p, g, weapons[_rng.randi() % weapons.size()], over)
				n.attack(player)
				spawned += 1
			if spawned > 0:
				var lines := ["%s spotted you!" % world.GANGS[g].name, "Watch out - %s looking for trouble" % world.GANGS[g].name, "You've got company. Fight or run!"]
				if kind == "bandits":
					lines = ["Bandits on the road! Fight or run", "Robbers jump out of the bushes!"]
				main.ui.toast(lines[_rng.randi() % lines.size()])
		"mugging":
			var p = _point_near_player(18.0, 30.0)
			if p == null:
				return
			var victim = spawn("civ", p)
			victim.state = "waiting"
			var foes: Array = []
			for i in _rng.randi_range(1, 2):
				var q: Vector3 = (p as Vector3) + Vector3(_rng.randf_range(-3, 3), 0.3, _rng.randf_range(-3, 3))
				var f = spawn("gang", q, _rng.randi() % world.GANGS.size(), ["fist", "bat"][i % 2])
				f.attack(victim)
				foes.append(f)
			_event = {"type": "mugging", "victim": victim, "foes": foes, "t": 0.0}
			main.ui.toast("Someone is being mugged nearby - help them!")
		"thief":
			var p = _point_near_player(22.0, 32.0)
			if p == null:
				return
			var th = spawn("civ", p, -1, "fist", {"shirt": Color("212121"), "pants": Color("263238"), "hair_style": 2})
			th.set_meta("bounty", 300)
			th.brave = true
			th.flee_from((p as Vector3) + ((p as Vector3) - player.global_position).normalized() * -10.0)
			th._goal = player.global_position + (player.global_position - (p as Vector3)).normalized() * 45.0
			for i in 2:
				var q: Vector3 = (p as Vector3) + ((p as Vector3) - player.global_position).normalized() * (8.0 + i * 3.0)
				q.y = (p as Vector3).y
				var c = spawn("cop", q, -1, "fist")
				c.attack(th)
			_event = {"type": "thief", "thief": th, "t": 0.0}
			main.ui.toast("Stop, thief! Catch him for a 300 vix reward")
		"gangfight":
			if world.GANGS.size() < 2:
				return
			var p = _point_near_player(25.0, 40.0)
			if p == null:
				return
			var a: Array = []
			var b: Array = []
			for i in 3:
				a.append(spawn("gang", (p as Vector3) + Vector3(-3, 0.3, i * 1.5), 0, ["bat", "pistol", "fist"][i]))
				b.append(spawn("gang", (p as Vector3) + Vector3(3, 0.3, i * 1.5), 1, ["fist", "bat", "pistol"][i]))
			for i in 3:
				a[i].attack(b[i])
				b[i].attack(a[i])
			main.ui.toast("A gang fight broke out nearby. Stay out of it - or don't")
		"cash":
			var p = _point_near_player(10.0, 22.0)
			if p == null:
				return
			_drop((p as Vector3) + Vector3.UP * 0.4, "cash", _rng.randi_range(40, 220))
			main.ui.toast("Someone dropped their wallet nearby")


func _check_event() -> void:
	if _event.is_empty():
		return
	_event.t += get_physics_process_delta_time()
	match _event.type:
		"mugging":
			var v = _event.victim
			var alive_foes := 0
			for f in _event.foes:
				if is_instance_valid(f) and not f.is_dead():
					alive_foes += 1
			if not is_instance_valid(v) or v.is_dead():
				_event = {}
			elif alive_foes == 0:
				main.money += 150
				main.life.reputation += 2
				main.ui.toast("\"Thank you!\" +150 vix, reputation up")
				v.start_wander(Vector2i.ZERO)
				_event = {}
			elif _event.t > 90.0:
				_event = {}
		"thief":
			if not is_instance_valid(_event.thief) or _event.t > 90.0:
				_event = {}
			elif _event.thief.is_dead():
				_event = {}


func _update_pickups(delta: float) -> void:
	for i in range(_pickups.size() - 1, -1, -1):
		var pk: Array = _pickups[i]
		var mi: MeshInstance3D = pk[0]
		mi.rotation.y += delta * 2.5
		pk[3] -= delta
		if player.state != player.DEAD and mi.global_position.distance_to(player.global_position + Vector3.UP * 0.4) < 1.4:
			if pk[1] == "cash":
				main.money += int(pk[2])
				main.ui.toast("+%d vix" % pk[2])
			else:
				player.give_weapon(pk[1], int(pk[2]))
				main.ui.toast("Picked up %s" % W.DATA[pk[1]].name)
			pk[3] = 0.0
		if pk[3] <= 0.0:
			mi.queue_free()
			_pickups.remove_at(i)


func _update_car_hits() -> void:
	for car in get_tree().get_nodes_in_group("vehicles"):
		var v: Vector3 = car.linear_velocity
		var sp := v.length()
		if sp < 7.0:
			continue
		var fwd: Vector3 = car.global_basis.z
		for n in get_tree().get_nodes_in_group("damageable"):
			if n.has_method("is_dead") and n.is_dead():
				continue
			if n == player and (player.is_driving() or player._exited_car == car):
				continue
			var rel: Vector3 = n.global_position - car.global_position
			rel.y = 0.0
			var along := rel.dot(fwd)
			var side := absf(rel.dot(car.global_basis.x))
			if absf(along) < 2.6 and side < 1.3:
				var now := Time.get_ticks_msec()
				if now - int(n.get_meta("car_hit", 0)) < 700:
					continue
				n.set_meta("car_hit", now)
				n.take_damage(sp * 3.0, car.driver)
				if n.has_method("is_dead") and car.driver == player and n.is_in_group("npcs"):
					on_player_attack(n)
				if "velocity" in n:
					n.velocity += v.normalized() * 6.0 + Vector3.UP * 4.0



# ---------------------------------------------------------------- street life
# Busy in the rush hours, quiet at night, fewer people out in the rain.
func crowd_target() -> int:
	var h: float = main.sky.hour if main != null and main.sky != null else 12.0
	var f := 1.0
	if h < 5.0:
		f = 0.3
	elif h < 7.0:
		f = 0.5
	elif h < 10.0:
		f = 1.0
	elif h < 17.0:
		f = 0.85
	elif h < 20.0:
		f = 1.0
	elif h < 23.0:
		f = 0.6
	else:
		f = 0.4
	if raining():
		f *= 0.6
	return maxi(2, int(round(civ_count * f)))


func raining() -> bool:
	return main != null and main.sky != null and main.sky.weather == "rain"


# Joggers in the morning and evening, people on their phones or with a coffee.
func _pick_role() -> String:
	var h: float = main.sky.hour
	var jog_chance: float = 0.18 if (h > 6.0 and h < 9.5) or (h > 17.0 and h < 20.0) else 0.05
	var r := _rng.randf()
	if not raining() and r < jog_chance:
		return "jogger"
	if r < jog_chance + 0.15:
		return "phone"
	if r < jog_chance + 0.25 and h > 6.0 and h < 12.0:
		return "coffee"
	return ""


func _exit_tree() -> void:
	HumanoidScript.wait_all()
