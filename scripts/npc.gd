# A person in the street: civilian, cop or gang member.
# Civilians walk the pavements, cross streets and flee from danger.
# Cops and gang members chase, fight and shoot. Anyone can be fought or escaped.
extends CharacterBody3D

const W = preload("res://scripts/weapons.gd")
const Humanoid = preload("res://scripts/humanoid.gd")

const GRAVITY := 20.0
const STEP_H := 0.45

var kind := "civ"            # civ | cop | gang
var gang := -1
var manager
var world
var hp := 50.0
var weapon := "fist"
var state := "wander"        # wander | flee | attack | dead
var target = null
var human
var facing := 0.0
var brave := false           # civilians that fight back
var roam_center := Vector3.ZERO   # outside the city: wander around this point
var roam_r := 0.0

var _goal := Vector3.ZERO
var _block := Vector2i.ZERO
var _corner := 0
var _dir := 1
var _crossing := false
var _cool := 0.0
var _state_t := 0.0
var _unseen := 0.0
var _shape: CollisionShape3D
var _dropped := false
var _rng := RandomNumberGenerator.new()
var _anim_acc := 0.0
var _anim_n := 0
var _stagger := 0.0          # knocked back by a hit: no shooting for a moment
var _push := Vector3.ZERO
var _strafe := 1.0
var _strafe_t := 0.0
var _move := Vector3.ZERO     # set by _do_attack: strafe / back off instead of walking at the target
var _max_hp := 50.0
var role := ""                # "" | jogger | phone | coffee (street life)
var _rain_on := false


var female := false


func setup(look: Dictionary) -> void:
	female = bool(look.get("female", false))
	_rng.randomize()
	add_to_group("damageable")
	add_to_group("npcs")
	_shape = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.32
	cap.height = 1.8
	_shape.shape = cap
	_shape.position.y = 0.9
	add_child(_shape)
	floor_snap_length = 0.5
	floor_max_angle = deg_to_rad(62.0)
	human = Humanoid.new()
	add_child(human)
	human.build(look)
	# Medium: passers-by cast no shadow (the phone draws every shadow caster twice).
	if preload("res://scripts/mesh_builder.gd").detail <= 1:
		for m in human.find_children("*", "MeshInstance3D", true, false):
			(m as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	human.set_held(weapon)
	match kind:
		"cop":
			hp = 80.0
		"gang":
			hp = 70.0
		_:
			hp = 45.0
			brave = _rng.randf() < 0.2
	_max_hp = hp


func is_dead() -> bool:
	return state == "dead"


func start_wander(block: Vector2i) -> void:
	state = "wander"
	target = null
	_block = block
	_corner = _rng.randi() % 4
	_dir = 1 if _rng.randf() < 0.5 else -1
	_goal = _corner_pos(_block, _corner)
	if roam_r > 0.0:
		_goal = _roam_point()
	human.clear()
	human.set_held(weapon if kind != "civ" else "")


func _roam_point() -> Vector3:
	for tries in 6:
		var a := _rng.randf() * TAU
		var p := roam_center + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(roam_r * 0.2, roam_r)
		# Somewhere you can walk straight to (not behind a wall or a stall).
		if not _wet(p) and (not is_inside_tree() or not _line_blocked(p)):
			return p
	return roam_center


# Stuck against a wall (pushed off the pavement, a corner in the way): after
# 2 s without getting closer, turn back the other way; still stuck after a
# few tries -> back to the pavement corner, only when you aren't looking.
var _best_d := 1e9
var _stuck_t := 0.0
var _stuck_n := 0
var _wall_t := 0.0


func _check_stuck(d: float, delta: float) -> void:
	if d < _best_d - 0.3:
		_best_d = d
		_stuck_t = 0.0
		return
	_stuck_t += delta
	if _stuck_t < 2.0:
		return
	_stuck_t = 0.0
	_best_d = 1e9
	_stuck_n += 1
	var far: bool = manager == null or manager.player == null or global_position.distance_to(manager.player.global_position) > 30.0
	if _stuck_n >= 3 and far:
		_stuck_n = 0
		if roam_r > 0.0:
			global_position = roam_center + Vector3.UP * 0.3
		else:
			global_position = _corner_pos(_block, _corner) + Vector3.UP * 0.3
		velocity = Vector3.ZERO
	_dir = -_dir
	_next_wander_goal()


func _wet(p: Vector3) -> bool:
	var m = manager.main if manager != null else null
	return m != null and m.terrain != null and m.terrain.is_water(p.x, p.z)


func attack(t) -> void:
	if state == "dead" or t == null:
		return
	state = "attack"
	target = t
	_state_t = 0.0
	_unseen = 0.0
	human.set_held(weapon)


func flee_from(pos: Vector3) -> void:
	if state == "dead" or state == "attack":
		return
	state = "flee"
	_state_t = 0.0
	var away := global_position - pos
	away.y = 0.0
	if away.length() < 0.1:
		away = Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1))
	_goal = global_position + away.normalized() * 40.0


func take_damage(amount: float, from = null) -> void:
	if state == "dead":
		return
	hp -= amount
	var fx = get_tree().get_first_node_in_group("fx")
	if fx:
		fx.blood(global_position + Vector3.UP * 1.3)
	if hp <= 0.0:
		_die(from)
		return
	human.play("hit", 0.25)
	# Hit reaction: a short stagger and a push away from the attacker.
	_stagger = 0.35
	if from is Node3D and is_instance_valid(from):
		var away: Vector3 = global_position - (from as Node3D).global_position
		away.y = 0.0
		if away.length() > 0.01:
			_push = away.normalized() * clampf(amount * 0.12, 1.5, 4.0)
	if from != null:
		if kind != "civ" or brave:
			attack(from)
		else:
			flee_from(from.global_position)


func _die(killer) -> void:
	state = "dead"
	_state_t = 0.0
	velocity = Vector3.ZERO
	_shape.disabled = true
	remove_from_group("damageable")
	human.clear()
	human.mode = "dead"
	if manager != null:
		manager.on_npc_killed(self, killer)


func _corner_pos(b: Vector2i, i: int) -> Vector3:
	var c: Vector3 = world.block_center_of(b)
	var sx := 1.0 if (i == 0 or i == 3) else -1.0
	var sz := 1.0 if (i == 0 or i == 1) else -1.0
	return c + Vector3(sx * world.RING, 0, sz * world.RING)


func _next_wander_goal() -> void:
	_best_d = 1e9
	_stuck_t = 0.0
	if roam_r > 0.0:
		_goal = _roam_point()
		return
	if _crossing:
		_crossing = false
		_goal = _corner_pos(_block, _corner)
		return
	# Sometimes cross the street to the next block, otherwise walk to the next corner.
	if _rng.randf() < 0.3:
		var i := _corner
		var sx := 1 if (i == 0 or i == 3) else -1
		var sz := 1 if (i == 0 or i == 1) else -1
		var along_x := _rng.randf() < 0.5
		var nb := _block + (Vector2i(sx, 0) if along_x else Vector2i(0, sz))
		if world.has_block(nb):
			_block = nb
			var nsx := -sx if along_x else sx
			var nsz := sz if along_x else -sz
			_corner = [0, 1, 2, 3].filter(func(k): return (1 if (k == 0 or k == 3) else -1) == nsx and (1 if (k == 0 or k == 1) else -1) == nsz)[0]
			_crossing = true
			_goal = _corner_pos(_block, _corner)
			return
	_corner = (_corner + _dir + 4) % 4
	_goal = _corner_pos(_block, _corner)


func _line_of_sight(to: Node3D) -> bool:
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 1.5, to.global_position + Vector3.UP * 1.3)
	q.exclude = [get_rid()]
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	return r.is_empty() or r.collider == to or (to.has_method("is_driving") and to.is_driving() and r.collider == to.vehicle)


func _physics_process(delta: float) -> void:
	_state_t += delta
	_cool = maxf(0.0, _cool - delta)
	var want := Vector3.ZERO
	var spd := 0.0
	match state:
		"dead":
			human.rotation.x = lerpf(human.rotation.x, -PI / 2.0, 1.0 - exp(-8.0 * delta))
			human.position.y = lerpf(human.position.y, 0.15, 1.0 - exp(-8.0 * delta))
			human.animate(delta)
			return
		"wander":
			var to := _goal - global_position
			to.y = 0.0
			if to.length() < 0.8:
				_stuck_n = 0
				_next_wander_goal()
			else:
				_check_stuck(to.length(), delta)
				want = to.normalized()
				spd = 1.4 if kind == "civ" else 1.6
				if role == "jogger":
					spd = 3.4
				elif kind == "civ" and manager != null and manager.raining():
					spd = 2.1          # hurrying out of the rain
			if kind == "civ" and role != "jogger" and manager != null:
				var r: bool = manager.raining()
				if r != _rain_on:
					_rain_on = r
					if r:
						human._umb_col = [Color("1565c0"), Color("c62828"), Color("2e7d32"), Color("212121"), Color("f9a825")][_rng.randi() % 5]
						human.set_held("umbrella")
						human.hold("phone")      # arm up holding the handle
					else:
						human.set_held(role if role in ["phone", "coffee"] else "")
						human.clear()
		"flee":
			var to := _goal - global_position
			to.y = 0.0
			want = to.normalized() if to.length() > 1.0 else Vector3.ZERO
			spd = 5.5
			if _state_t > 9.0:
				start_wander(world.block_index(global_position))
		"attack":
			_move = Vector3.ZERO
			if _stagger > 0.0:
				_stagger -= delta
				spd = 0.0
			else:
				spd = _do_attack(delta)
			if state != "attack":
				return
			if target == null or not is_instance_valid(target):
				# The one we were fighting is gone (despawned): stop.
				start_wander(world.block_index(global_position))
				return
			var tv: Vector3 = target.global_position - global_position
			tv.y = 0.0
			want = tv.normalized() if tv.length() > 0.01 else Vector3.ZERO
			if _move != Vector3.ZERO:
				# Strafing / backing off: keep facing the target while moving.
				want = _move
				spd = _move.length()
				want = want.normalized()
				if tv.length() > 0.01:
					facing = lerp_angle(facing, atan2(-tv.x, -tv.z), 1.0 - exp(-10.0 * delta))
			elif spd == 0.0 and tv.length() > 0.01:
				facing = lerp_angle(facing, atan2(-tv.x, -tv.z), 1.0 - exp(-10.0 * delta))

	if want != Vector3.ZERO and spd > 0.0 and _move == Vector3.ZERO:
		facing = lerp_angle(facing, atan2(-want.x, -want.z), 1.0 - exp(-8.0 * delta))
	# People on foot never walk into the sea, a river or a lake: they stop at
	# the water's edge (and wanderers pick somewhere else to go).
	if want != Vector3.ZERO and spd > 0.0 and _wet(global_position + want * 0.9):
		spd = 0.0
		if state == "wander":
			_next_wander_goal()
		elif state == "flee":
			_goal = global_position - want * 20.0
	velocity.x = want.x * spd + _push.x
	velocity.z = want.z * spd + _push.z
	_push = _push.move_toward(Vector3.ZERO, 12.0 * delta)
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	var hv := Vector3(velocity.x, 0, velocity.z)
	move_and_slide()
	if is_on_floor() and is_on_wall() and hv.length() > 0.5:
		_try_step(hv, delta)
	# Walking into a wall and not getting anywhere: turn away from it within
	# about half a second (instead of standing pressed against it).
	if state == "wander" and hv.length() > 0.5 and is_on_wall() and get_real_velocity().length() < 0.4:
		_wall_t += delta
		if _wall_t > 0.5:
			_wall_t = 0.0
			var wn := get_wall_normal()
			wn.y = 0.0
			_dir = -_dir
			_next_wander_goal()
			if wn.length() > 0.1 and (_goal - global_position).dot(wn) < 0.0:
				# the new goal is still through the wall: walk away from it first
				_goal = global_position + wn.normalized() * 3.0 + Vector3(wn.z, 0, -wn.x).normalized() * _rng.randf_range(-3.0, 3.0)
	else:
		_wall_t = 0.0

	human.rotation.y = facing
	var hs := hv.length()
	human.mode = "idle" if hs < 0.3 else ("run" if hs > 4.0 else "walk")
	human.speed = hs
	# Far-away people are animated less often (saves time on phones).
	_anim_acc += delta
	_anim_n += 1
	var far: bool = manager != null and manager.player != null and global_position.distance_squared_to(manager.player.global_position) > 2025.0
	if not far or _anim_n % 3 == 0:
		human.animate(_anim_acc)
		_anim_acc = 0.0


# Returns the move speed for this frame (0 = stand and shoot/punch).
func _do_attack(_delta: float) -> float:
	if target == null or not is_instance_valid(target) or (target.has_method("is_dead") and target.is_dead()):
		start_wander(world.block_index(global_position))
		return 0.0
	var dist := global_position.distance_to(target.global_position)
	var sees := _line_of_sight(target)
	_unseen = 0.0 if sees else _unseen + get_physics_process_delta_time()
	if dist > 80.0 or _unseen > 8.0:
		if manager:
			manager.on_lost_target(self)
		start_wander(world.block_index(global_position))
		return 0.0
	var d: Dictionary = W.DATA[weapon]
	if W.is_melee(weapon):
		if dist < 1.6:
			if _cool <= 0.0:
				_cool = float(d.rate) + 0.35
				human.play("punch_r" if _rng.randf() < 0.5 else "punch_l", 0.32)
				var fwd := Vector3(-sin(facing), 0, -cos(facing))
				W.melee(self, fwd, weapon)
			return 0.0
		return 5.0
	# Ranged: close in until in range with a clear view, then shoot.
	if dist > float(d.range) * 0.6 or not sees:
		human.clear()
		return 5.0
	# Badly hurt gang members run for it (cops hold their ground).
	if kind == "gang" and hp < _max_hp * 0.25 and _rng.randf() < 0.01:
		state = "attack"
		flee_from_hurt()
		return 0.0
	human.hold(d.pose)
	# Don't stand still: side-step while shooting, back off if you get too close.
	_strafe_t -= get_physics_process_delta_time()
	if _strafe_t <= 0.0:
		_strafe_t = _rng.randf_range(1.2, 2.8)
		_strafe = -_strafe if _rng.randf() < 0.7 else _strafe
	var tv2: Vector3 = target.global_position - global_position
	tv2.y = 0.0
	var side := Vector3(-tv2.z, 0, tv2.x).normalized() * _strafe
	if dist < float(d.range) * 0.2:
		_move = (-tv2.normalized() * 2.2 + side * 0.8)
	elif _rng.randf() < 0.85:
		_move = side * 1.6
	var ahead: Vector3 = global_position + _move.normalized() * 1.2
	if _move != Vector3.ZERO and _line_blocked(ahead):
		_strafe = -_strafe
		_move = Vector3.ZERO
	if _cool <= 0.0:
		_cool = float(d.rate) * 2.5 + _rng.randf_range(0.2, 0.8)
		var origin := global_position + Vector3.UP * 1.45
		var aim: Vector3 = target.global_position + Vector3.UP * 1.1 - origin
		# NPCs miss more at range so fights stay fair.
		var miss := clampf(dist / 40.0, 0.05, 0.5)
		aim += Vector3(_rng.randf_range(-miss, miss), _rng.randf_range(-miss, miss) * 0.5, _rng.randf_range(-miss, miss)) * aim.length()
		var muzzle := origin + Vector3(-sin(facing), 0, -cos(facing)) * 0.6
		var ends := W.fire(self, muzzle, aim.normalized(), weapon, [get_rid()])
		var fx = get_tree().get_first_node_in_group("fx")
		for e in ends:
			if fx:
				fx.tracer(muzzle, e)
	return 0.0


func flee_from_hurt() -> void:
	state = "wander"
	flee_from(target.global_position if target != null and is_instance_valid(target) else global_position)


# Would a step to p walk into a wall (or off into water)?
func _line_blocked(p: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.9, p + Vector3.UP * 0.9)
	q.exclude = [get_rid()]
	return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _try_step(hv: Vector3, delta: float) -> void:
	var motion := hv.normalized() * maxf(hv.length() * delta, 0.08)
	var t := global_transform
	if test_move(t, Vector3.UP * STEP_H):
		return
	var up_t := t.translated(Vector3.UP * STEP_H)
	if test_move(up_t, motion):
		return
	global_position = up_t.origin + motion
