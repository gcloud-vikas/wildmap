# The player: walk, run, jump, climb, mantle, sit, drive, fight, shoot, eat,
# emote and dance. Uses the shared skinned humanoid body.
extends CharacterBody3D

const W = preload("res://scripts/weapons.gd")
const Humanoid = preload("res://scripts/humanoid.gd")

enum { NORMAL, CLIMB, MANTLE, SIT, DRIVE, DEAD, SWIM }

const SEA := -3.0
const SWIM_SPEED := 3.0
const SWIM_FAST := 2.0      # hold RUN in the water: front crawl, twice as fast

const WALK := 4.5
const RUN := 9.0
const JUMP_V := 7.0
const GRAVITY := 20.0
const CLIMB_SPEED := 3.5
const STEP_H := 0.45
const HIP_Y := 0.95

var ui
var cam
var world
var main
var state := NORMAL
var facing := 0.0
var vehicle = null

var health := 100.0
var armor := 0.0
var ammo := {"fist": -1}          # weapon -> rounds (-1 = unlimited)
var weapon := "fist"

var human
var model: Node3D                 # the humanoid node
var _shape: CollisionShape3D
var _mantle_from := Vector3.ZERO
var _mantle_mid := Vector3.ZERO
var _mantle_to := Vector3.ZERO
var _mantle_t := 0.0
var _climb_normal := Vector3.BACK
var _sit_bench := false
var _sit_return := Vector3.ZERO
var _cool := 0.0
var _combo := 0
var _eat_t := 0.0
var _dead_t := 0.0
var _emote := ""
var _exited_car = null
var _exit_t := 0.0


func _ready() -> void:
	add_to_group("damageable")
	add_to_group("player")
	_shape = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.8
	_shape.shape = cap
	_shape.position.y = 0.9
	add_child(_shape)
	floor_snap_length = 0.5
	floor_max_angle = deg_to_rad(62.0)     # trek up steep hills (slowly)
	human = Humanoid.new()
	add_child(human)
	human.build({})
	model = human


var body_look := {}          # the look the body was last built with


func rebuild_body(look: Dictionary) -> void:
	body_look = look
	var t: Transform3D = human.transform
	var vis: bool = human.visible
	human.queue_free()
	human = Humanoid.new()
	add_child(human)
	human.build(look)
	human.transform = t
	human.visible = vis
	human.set_held(weapon)
	model = human


# ---------------------------------------------------------------- queries

func facing_dir() -> Vector3:
	return Vector3(-sin(facing), 0, -cos(facing))


func is_driving() -> bool:
	return state == DRIVE and vehicle != null and is_instance_valid(vehicle)


func is_sitting() -> bool:
	return state == SIT


func is_dead() -> bool:
	return state == DEAD


func cheat(id: String) -> bool:
	return main != null and main.cheats.get(id, false)


func _ray(from: Vector3, to: Vector3):
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = [get_rid()]
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	return null if r.is_empty() else r


func _ray_forward(height: float, dist: float):
	var from := global_position + Vector3.UP * height
	return _ray(from, from + facing_dir() * dist)


func nearest_vehicle(max_d := 4.0):
	var best = null
	var bd := max_d
	for c in get_tree().get_nodes_in_group("vehicles"):
		if c.driver != null:
			continue
		var d: float = c.global_position.distance_to(global_position)
		if d < bd:
			bd = d
			best = c
	return best


# The nearest free boat (jet ski or speedboat) within max_d metres.
func nearest_boat(max_d := 3.5):
	var best = null
	var bd := max_d
	for c in get_tree().get_nodes_in_group("vehicles"):
		if c.driver != null or not (c.get("vtype") in ["jetski", "speedboat"]):
			continue
		var d: float = c.global_position.distance_to(global_position)
		if d < bd:
			bd = d
			best = c
	return best


# From the water into a boat: out of the swim, dripping, and at the wheel.
func _climb_into_boat(bt) -> void:
	if bt == null or not is_instance_valid(bt) or bt.driver != null:
		return
	human.clear()
	if _try_enter_vehicle_at(bt):
		var au = get_tree().get_first_node_in_group("audio")
		if au != null:
			au.at("splash", global_position, 0.0)


func nearest_kiosk(max_d := 2.6):
	if world == null:
		return null
	for k in world.kiosks:
		if (k as Vector3).distance_to(global_position) < max_d:
			return k
	return null


# Label for the context button, or "" when there is nothing to do.
const ACTION_IDS := ["action", "action2", "action3"]
var passenger := false        # riding in someone else's car (a lift)
var auto := false             # auto drive along the GPS route (cheat)
var _auto_stuck := 0.0
var _auto_turn := 0.0
var _auto_tries := 0
var _auto_back := 0.0


# Up to three things you can do right now, each with its own button.
func context_actions() -> Array:
	var out: Array = []
	if state == DRIVE:
		if passenger:
			return [["GET OUT", func(): main.traffic.end_lift(false)]]
		out.append(["EXIT", _exit_vehicle])
		if cheat("autodrive") and main.nav.destination != null and not (vehicle.vtype in ["heli", "jetski", "speedboat"]):
			out.append(["STOP AUTO" if auto else "AUTO", func(): set_auto(not auto)])
		return out
	# Swimming next to a free jet ski or speedboat: climb aboard from the water.
	if state == SWIM and main != null:
		var bt = nearest_boat(3.5)
		if bt != null:
			out.append(["CLIMB IN", func(): _climb_into_boat(bt)])
		return out
	if state != NORMAL or main == null:
		return out
	if nearest_vehicle() != null:
		out.append(["ENTER", func(): _try_enter_vehicle()])
	if main.nav.destination != null:
		var lc = main.traffic.lift_candidate()
		if lc != null:
			out.append(["ASK A LIFT", func(): main.traffic.ask_lift(lc)])
	if main.life != null:
		out.append_array(main.life.actions())
	return out.slice(0, 3)


func context_label() -> String:
	var a := context_actions()
	return a[0][0] if not a.is_empty() else ""


func _take_action() -> bool:
	for k in 3:
		if ui.consume(ACTION_IDS[k]):
			var acts := context_actions()
			if k < acts.size():
				acts[k][1].call()
				return true
	return false


# Riding as a passenger in a traffic car (a lift).
func board_lift(car) -> void:
	vehicle = car
	passenger = true
	state = DRIVE
	_shape.disabled = true
	human.clear()
	human.visible = car.is_bike or car.get("is_open") == true
	velocity = Vector3.ZERO
	if human.visible:
		human.global_transform = car.seat_transform(true)
		human.mode = "ride"
	if main != null and main.diag != null:
		main.diag.log_event("lift " + str(car.vtype))
	cam.set_target(car)


func leave_lift() -> void:
	var car = vehicle
	passenger = false
	vehicle = null
	state = NORMAL
	_shape.disabled = false
	human.visible = true
	human.rotation = Vector3(0, facing, 0)
	human.position = Vector3.ZERO
	human.mode = "idle"
	if car != null and is_instance_valid(car):
		var side: Vector3 = car.global_basis.x
		var p: Vector3 = car.global_position - side * 2.4
		if _ray(p + Vector3.UP * 0.8, p + Vector3.UP * 0.8 + side * 0.01) != null:
			p = car.global_position + side * 2.4
		global_position = p + Vector3.UP * 0.4
		facing = car.rotation.y + PI
	velocity = Vector3.ZERO
	if main != null:
		main.cam_rig.set_target(self)


func set_auto(on: bool) -> void:
	auto = on and state == DRIVE and main.nav.destination != null
	if vehicle != null and "speed_mul" in vehicle:
		vehicle.speed_mul = 1.6 if auto else 1.0
	main.ui.toast("Auto drive on - touch the controls to take over" if auto else "Auto drive off")


func _find_ledge(need_wall: bool, min_h: float, max_h: float):
	var fwd := facing_dir()
	var base := global_position
	var wall_d := 0.6
	if need_wall:
		var found := false
		for h in [0.6, 1.1, 1.6]:
			var from: Vector3 = base + Vector3.UP * h
			var hit = _ray(from, from + fwd * 1.1)
			if hit != null:
				wall_d = Vector2(hit.position.x - base.x, hit.position.z - base.z).length()
				found = true
				break
		if not found:
			return null
	var probe := base + fwd * (wall_d + 0.4) + Vector3.UP * (max_h + 0.2)
	var down = _ray(probe, Vector3(probe.x, base.y + min_h - 0.05, probe.z))
	if down == null or down.normal.y < 0.7:
		return null
	var top: Vector3 = down.position
	var dh := top.y - base.y
	if dh < min_h or dh > max_h:
		return null
	if _ray(top + Vector3.UP * 0.1, top + Vector3.UP * 1.85) != null:
		return null
	return top + fwd * 0.15


# ---------------------------------------------------------------- health

var last_hit_from = null       # Vector3 where the last attacker was
var last_hit_t := -100.0


# Which way you're heading on the map (your vehicle's heading when driving).
func heading() -> float:
	if state == DRIVE and vehicle != null:
		var f: Vector3 = vehicle.global_basis.z
		if vehicle.vtype == "heli":
			f = -vehicle.global_basis.z
		return atan2(-f.x, -f.z)
	return facing


func take_damage(amount: float, _from = null) -> void:
	if "--verbose" in OS.get_cmdline_user_args():
		print("player hit %.0f from %s" % [amount, _from])
	if state == DEAD or cheat("god"):
		return
	if _from is Node3D and is_instance_valid(_from):
		last_hit_from = (_from as Node3D).global_position
		last_hit_t = Time.get_ticks_msec() / 1000.0
		# Cover: something solid right between you and the shooter (a car, a
		# low wall, a corner) takes most of the hit.
		var to_att: Vector3 = (_from as Node3D).global_position - global_position
		to_att.y = 0.0
		if to_att.length() > 2.5:
			var cp = _ray(global_position + Vector3.UP * 0.8, global_position + Vector3.UP * 0.8 + to_att.normalized() * 1.6)
			if cp != null and cp.collider != _from and not cp.collider.is_in_group("terrain"):
				amount *= 0.4
	if armor > 0.0:
		var a := minf(armor, amount * 0.7)
		armor -= a
		amount -= a
	health -= amount
	if state == NORMAL and _emote == "" and not human.overlay.begins_with("aim"):
		human.play("hit", 0.25)
	var fx = get_tree().get_first_node_in_group("fx")
	if fx:
		fx.blood(global_position + Vector3.UP * 1.3)
	if health <= 0.0:
		health = 0.0
		_die()


func heal(amount: float) -> void:
	health = minf(100.0, health + amount)


func _die() -> void:
	if main != null and main.diag != null:
		main.diag.log_event("died at %s" % str(global_position.snapped(Vector3.ONE)))
	if state == DRIVE:
		_exit_vehicle()
	if state == SIT and _sit_bench:
		global_position = _sit_return
	state = DEAD
	_dead_t = 0.0
	_shape.disabled = true
	human.clear()
	human.mode = "dead"
	velocity = Vector3.ZERO


func revive_at(pos: Vector3) -> void:
	state = NORMAL
	health = 100.0
	_shape.disabled = false
	human.rotation = Vector3(0, facing, 0)
	human.position = Vector3.ZERO
	human.mode = "idle"
	global_position = pos
	velocity = Vector3.ZERO


func give_weapon(w: String, rounds: int) -> void:
	if W.is_melee(w):
		ammo[w] = -1
	else:
		ammo[w] = int(ammo.get(w, 0)) + rounds


func next_weapon() -> void:
	var owned: Array = []
	for w in W.ORDER:
		if ammo.has(w):
			owned.append(w)
	var i := owned.find(weapon)
	weapon = owned[(i + 1) % owned.size()]
	human.set_held(weapon)
	human.clear()


func eat_meal() -> void:
	if _eat_t > 0.0 or main == null:
		return
	if main.money < 5:
		main.ui.toast("Not enough money")
		return
	main.money -= 5
	_eat_t = 1.6
	if main.story != null:
		main.story.note("ate")
	human.set_held("food")
	human.play("eat", 1.6)


func emote(name: String) -> void:
	if state != NORMAL:
		return
	if name == "sit":
		_start_sit()
		return
	_emote = name
	human.set_held("")
	if name.begins_with("dance"):
		human.hold(name)
	else:
		human.play(name, 2.5)


# ---------------------------------------------------------------- main loop

# If the vehicle you're in disappears (removed by a mission, traffic or a
# cheat), step out safely instead of using a deleted object.
func _vehicle_gone() -> void:
	if main != null and main.diag != null:
		main.diag.log_event("vehicle vanished under the player")
	vehicle = null
	passenger = false
	auto = false
	state = NORMAL
	_shape.disabled = false
	human.visible = true
	human.clear()
	human.mode = "idle"
	velocity = Vector3.ZERO
	if main != null and main.terrain != null:
		global_position.y = maxf(global_position.y, main.terrain.ground_height(global_position.x, global_position.z) + 0.3)
	cam.set_target(self)


func _physics_process(delta: float) -> void:
	_cool = maxf(0.0, _cool - delta)
	if state == DRIVE and (vehicle == null or not is_instance_valid(vehicle)):
		_vehicle_gone()
	if _exited_car != null:
		_exit_t -= delta
		if _exit_t <= 0.0:
			if is_instance_valid(_exited_car):
				remove_collision_exception_with(_exited_car)
			_exited_car = null
	_update_swimwear(delta)
	# Deep in the water on foot (dropped there by a teleport, a cab, a mission or
	# an early return in _do_normal): always swim, never walk on the sea bed.
	if state in [NORMAL, SIT] and global_position.y < SEA - 1.15:
		_start_swim()
	match state:
		NORMAL:
			_do_normal(delta)
		CLIMB:
			_do_climb(delta)
		MANTLE:
			_do_mantle(delta)
		SIT:
			_do_sit(delta)
		DRIVE:
			_do_drive(delta)
		SWIM:
			_do_swim(delta)
		DEAD:
			_dead_t += delta
			human.rotation.x = lerpf(human.rotation.x, -PI / 2.0, 1.0 - exp(-8.0 * delta))
			human.position.y = lerpf(human.position.y, 0.15, 1.0 - exp(-8.0 * delta))
			if _dead_t > 3.0 and main != null:
				main.player_died()
	_animate(delta)
	if global_position.y < -30.0:
		respawn()


func respawn() -> void:
	if state == DRIVE:
		_exit_vehicle()
	revive_at(world.spawn_point)


var aim_target = null          # who the aim assist is locked on (for the HUD reticle)


func _aim_target(w: String):
	var d: Dictionary = W.DATA[w]
	# Sticky: keep the same target while it stays roughly in front and in view,
	# so the aim doesn't flick between people in a crowd.
	if aim_target != null and is_instance_valid(aim_target) and not (aim_target.has_method("is_dead") and aim_target.is_dead()):
		var tv: Vector3 = aim_target.global_position - global_position
		var fw0: Vector3 = cam.forward_flat() if cam else facing_dir()
		if tv.length() <= maxf(float(d.range), 3.0) and fw0.dot(Vector3(tv.x, 0, tv.z).normalized()) > 0.55:
			var h0 = _ray(global_position + Vector3.UP * 1.4, aim_target.global_position + Vector3.UP * 1.2)
			if h0 == null or h0.collider == aim_target:
				return aim_target
	var fwd: Vector3 = cam.forward_flat() if cam else facing_dir()
	var best = null
	var best_score := INF
	var rng: float = maxf(float(d.range), 3.0)
	for n in get_tree().get_nodes_in_group("damageable"):
		if n == self or (n.has_method("is_dead") and n.is_dead()):
			continue
		var v: Vector3 = n.global_position - global_position
		var dist := v.length()
		if dist > rng or dist < 0.3:
			continue
		var flat := Vector3(v.x, 0, v.z).normalized()
		var dot := fwd.dot(flat)
		if dot < 0.8:
			continue
		var hit = _ray(global_position + Vector3.UP * 1.4, n.global_position + Vector3.UP * 1.2)
		if hit != null and hit.collider != n:
			continue
		var score := dist * (2.0 - dot)
		# Prefer whoever is actually fighting you.
		if n.get("state") == "attack" and n.get("target") == self:
			score *= 0.5
		if score < best_score:
			best_score = score
			best = n
	aim_target = best
	return best


# Returns true while attacking (facing then follows the aim, not the stick).
func _do_attack(delta: float, held: bool, pressed: bool) -> bool:
	var d: Dictionary = W.DATA[weapon]
	if W.is_melee(weapon):
		if pressed and _cool <= 0.0:
			_cool = d.rate
			_combo += 1
			var anim := "kick" if (_combo % 3 == 0 and weapon == "fist") else ("punch_r" if _combo % 2 == 1 else "punch_l")
			human.play(anim, 0.45 if anim == "kick" else 0.32)
			var t = _aim_target(weapon)
			if t != null and global_position.distance_to(t.global_position) < 3.0:
				var v: Vector3 = t.global_position - global_position
				facing = atan2(-v.x, -v.z)
			var hit = W.melee(self, facing_dir(), weapon)
			if hit != null and main:
				main.npcs.on_player_attack(hit)
			return true
		return false
	if not held and not pressed:
		if human.overlay.begins_with("aim"):
			human.clear()
		aim_target = null
		return false
	human.hold(d.pose)
	var target = _aim_target(weapon)
	var origin := global_position + Vector3.UP * 1.45
	var dir: Vector3
	if target != null:
		dir = (target.global_position + Vector3.UP * 1.2 - origin).normalized()
	else:
		dir = cam.aim_dir() if cam else facing_dir()
	facing = lerp_angle(facing, atan2(-dir.x, -dir.z), 1.0 - exp(-25.0 * delta))
	if _cool <= 0.0 and (pressed or d.get("auto", false) or held):
		var left: int = ammo.get(weapon, 0)
		if left == 0 and not cheat("inf_ammo"):
			if main:
				main.ui.toast("Out of ammo")
			next_weapon()
			return false
		_cool = d.rate if (d.get("auto", false) or pressed) else maxf(d.rate, 0.45)
		if not cheat("inf_ammo") and left > 0:
			ammo[weapon] = left - 1
		var muzzle := origin + facing_dir() * 0.6
		var ends := W.fire(self, muzzle, dir, weapon, [get_rid()])
		var fx = get_tree().get_first_node_in_group("fx")
		for e in ends:
			if fx:
				fx.tracer(muzzle, e)
		if main:
			main.npcs.on_gunshot(global_position, self)
			if target != null:
				main.npcs.on_player_attack(target)
	return true


func _do_normal(delta: float) -> void:
	var mv: Vector2 = ui.get_move()
	var yaw: float = cam.yaw
	var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
	var right := Vector3(cos(yaw), 0, -sin(yaw))
	var dir := fwd * mv.y + right * mv.x
	var mag := minf(dir.length(), 1.0)
	if mag > 0.05:
		dir = dir.normalized()

	if _eat_t > 0.0:
		_eat_t -= delta
		mag = 0.0
		if _eat_t <= 0.0:
			heal(35.0)
			if main:
				main.life.on_ate()
			human.set_held(weapon)
			if main:
				main.ui.toast("Ate a meal  +35 health")

	if _emote != "":
		var still_playing: bool = human.overlay == _emote
		if mag > 0.3 or not still_playing:
			human.clear()
			_emote = ""
			human.set_held(weapon)

	var run_speed := RUN * (1.6 if cheat("fast_run") else 1.0)
	if main and main.papps != null:
		run_speed *= main.papps.run_speed_bonus()     # fitter = faster
	if main and main.settings.needs and main.life.energy <= 0.0:
		run_speed = WALK      # too tired to run
	elif main and main.life.too_full():
		run_speed = WALK * 1.15   # bursting for the toilet: no sprinting
	var speed := (run_speed if ui.is_held("run") else WALK) * mag
	# Trekking: uphill on steep ground is slower, like a real climb on foot.
	if is_on_floor() and mag > 0.05:
		var fn := get_floor_normal()
		var slope := rad_to_deg(acos(clampf(fn.y, -1.0, 1.0)))
		if slope > 28.0 and dir.dot(Vector3(fn.x, 0, fn.z)) < 0.0:
			speed *= lerpf(1.0, 0.4, clampf((slope - 28.0) / 34.0, 0.0, 1.0))
	var accel := 30.0 if is_on_floor() else 8.0
	velocity.x = move_toward(velocity.x, dir.x * speed, accel * delta)
	velocity.z = move_toward(velocity.z, dir.z * speed, accel * delta)

	var attacking := false
	if _eat_t <= 0.0:
		attacking = _do_attack(delta, ui.is_held("attack"), ui.consume("attack"))
	if mag > 0.05 and not attacking:
		facing = lerp_angle(facing, atan2(-dir.x, -dir.z), 1.0 - exp(-12.0 * delta))
	if not is_on_floor():
		velocity.y -= GRAVITY * delta

	if _take_action():
		return
	if ui.consume("weapon"):
		next_weapon()
	if ui.consume("sit") and is_on_floor():
		_start_sit()
		return
	if ui.consume("jump") and is_on_floor():
		var ledge = _find_ledge(true, 0.6, 2.4)
		if ledge != null:
			_start_mantle(ledge)
			return
		velocity.y = JUMP_V * (1.8 if cheat("super_jump") else 1.0)

	if mag > 0.3 and not attacking:
		var hit = _ray_forward(0.8, 0.75)
		if hit != null and _climbable(hit) and facing_dir().dot(dir) > 0.6:
			_start_climb(hit)
			return
		if not is_on_floor() and velocity.y < 3.0:
			var l = _find_ledge(true, 0.8, 2.3)
			if l != null:
				_start_mantle(l)
				return

	var hv := Vector3(velocity.x, 0, velocity.z)
	move_and_slide()
	if is_on_floor() and is_on_wall() and hv.length() > 0.5:
		_try_step(hv, delta)
	# Too steep to stand on: slide down it smoothly instead of hanging in mid-air.
	if not is_on_floor() and is_on_wall():
		var wn := get_wall_normal()
		if wn.y > 0.15:
			var down := Vector3(wn.x, 0, wn.z).normalized()
			velocity.x = move_toward(velocity.x, down.x * 5.0, 20.0 * delta)
			velocity.z = move_toward(velocity.z, down.z * 5.0, 20.0 * delta)
			velocity.y = minf(velocity.y, -2.0)
	if global_position.y < SEA - 1.15:
		_start_swim()


func is_swimming() -> bool:
	return state == SWIM


var _in_swimwear := false
var _dry_t := 0.0


# Swimwear: put on at a changing room (stays on until you change back there),
# or, if "Swimwear in the water" is on in Settings, on its own in the water.
var swim_changed := false


func change_swimwear(on: bool) -> void:
	swim_changed = on
	if on:
		rebuild_body(_swim_look())
		_in_swimwear = true
	else:
		rebuild_body(main.avatar.look)
		_in_swimwear = false
	_dry_t = 0.0


func _swim_look() -> Dictionary:
	# Your own choice of swimwear (set at the home wardrobe), if any.
	var so: Dictionary = main.life.swim_outfit if main.life != null else {}
	if not so.is_empty() and main.avatar.is_swim_outfit(so):
		return main.avatar.look_in(so)
	var l: Dictionary = main.avatar.look.duplicate(true)
	l["top"] = 9
	l["bottom"] = 5
	l["hat"] = 0
	l["shoe"] = 2
	l["acc"] = {}
	# Already in Needleworks swimwear? Swim in it.
	var un_sw: Array = main.avatar.worn_swim()
	if not un_sw.is_empty():
		l["garments"] = un_sw
	else:
		l["glasses"] = 0
		l.erase("garments")        # Needleworks pieces come off for a swim too
	return l


func _update_swimwear(delta: float) -> void:
	if main.settings == null or main.avatar == null or swim_changed:
		return
	if not main.settings.auto_swimwear:
		if _in_swimwear and state == NORMAL:
			rebuild_body(main.avatar.look)
			_in_swimwear = false
		return
	if state == SWIM and not _in_swimwear:
		rebuild_body(_swim_look())
		_in_swimwear = true
		_dry_t = 0.0
	elif _in_swimwear and state == NORMAL:
		_dry_t += delta
		if _dry_t > 1.5 and is_on_floor():
			rebuild_body(main.avatar.look)
			_in_swimwear = false


func _start_swim() -> void:
	state = SWIM
	var au = get_tree().get_first_node_in_group("audio")
	if au != null:
		au.at("splash", global_position, 0.0)
	human.clear()
	_emote = ""
	velocity.y = minf(velocity.y, 0.0) * 0.3


func _do_swim(delta: float) -> void:
	var mv: Vector2 = ui.get_move()
	var yaw: float = cam.yaw
	var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
	var right := Vector3(cos(yaw), 0, -sin(yaw))
	var dir := fwd * mv.y + right * mv.x
	var mag := minf(dir.length(), 1.0)
	if mag > 0.05:
		dir = dir.normalized()
		facing = lerp_angle(facing, atan2(-dir.x, -dir.z), 1.0 - exp(-6.0 * delta))
	var fast: bool = ui.is_held("run")
	var sp := SWIM_SPEED * (SWIM_FAST if fast else 1.0) * mag
	velocity.x = move_toward(velocity.x, dir.x * sp, (9.0 if fast else 6.0) * delta)
	velocity.z = move_toward(velocity.z, dir.z * sp, (9.0 if fast else 6.0) * delta)
	# Float with the head just above the surface.
	var target_y := SEA - 1.35
	velocity.y = clampf((target_y - global_position.y) * 4.0, -4.0, 3.0)
	ui.consume("jump")
	ui.consume("attack")
	move_and_slide()
	if is_on_wall() and mag > 0.3:
		_try_step(Vector3(velocity.x, 0, velocity.z), delta)
	# Climb out where the ground comes up close to the surface.
	# (Out only where it is shallow enough not to drop straight back in: the
	# way back in is deeper than SEA - 1.15, the way out shallower than
	# SEA - 0.95, so you never flip between swimming and walking.)
	var below = _ray(global_position + Vector3.UP * 1.0, global_position + Vector3.DOWN * 0.6)
	if below != null and below.position.y > SEA - 0.95:
		state = NORMAL
		global_position.y = below.position.y + 0.05
		return
	# Swimming into a bank: pull yourself up onto it (river banks, quays, rocks).
	if mag > 0.3:
		var fdir := Vector3(-sin(facing), 0, -cos(facing))
		for reach in [0.7, 1.2, 1.8]:
			var top = _ray(global_position + fdir * reach + Vector3.UP * 4.0, global_position + fdir * reach + Vector3.DOWN * 1.5)
			if top != null and top.position.y > SEA - 0.95 and top.position.y < global_position.y + 4.2 and top.normal.y > 0.47:
				if _ray(top.position + Vector3.UP * 0.1, top.position + Vector3.UP * 1.8) == null:
					state = NORMAL
					velocity = Vector3.ZERO
					global_position = top.position + Vector3.UP * 0.05
					return
		# A rock face or cliff too high to pull up onto: climb it.
		var wall = _ray_forward(0.9, 0.9)
		if wall != null and _climbable(wall):
			_start_climb(wall)
			return


func _try_step(hv: Vector3, delta: float) -> void:
	var motion := hv.normalized() * maxf(hv.length() * delta, 0.08)
	var t := global_transform
	if test_move(t, Vector3.UP * STEP_H):
		return
	var up_t := t.translated(Vector3.UP * STEP_H)
	if test_move(up_t, motion):
		return
	global_position = up_t.origin + motion


# ---------------------------------------------------------------- climb / mantle

# Ladders and rock faces are always climbable; terrain only where it is steep.
func _ground_below(d: float) -> bool:
	return _ray(global_position + Vector3.UP * 0.2, global_position + Vector3.DOWN * d) != null


func _climbable(hit: Dictionary) -> bool:
	if not hit.collider.is_in_group("climbable"):
		return false
	if hit.collider.is_in_group("terrain"):
		# Steeper than you can stand on (floor_max_angle 62 deg, n.y 0.47) is
		# a climb; anything gentler is walked. No band in between where you
		# can do neither (that left you stuck at river banks).
		return hit.normal.y < 0.5
	return true


func _start_climb(hit: Dictionary) -> void:
	state = CLIMB
	human.clear()
	var n: Vector3 = hit.normal
	n.y = 0.0
	_climb_normal = n.normalized()
	facing = atan2(_climb_normal.x, _climb_normal.z)
	var p: Vector3 = hit.position + _climb_normal * 0.4
	global_position = Vector3(p.x, global_position.y, p.z)
	velocity = Vector3.ZERO


func _do_climb(_delta: float) -> void:
	var mv: Vector2 = ui.get_move()
	if ui.consume("jump"):
		state = NORMAL
		velocity = _climb_normal * 4.0 + Vector3.UP * 4.0
		facing = atan2(-_climb_normal.x, -_climb_normal.z)
		return
	# Look a little further ahead than the 0.4 m gap: on a slanted face (a
	# steep river bank) the face leans away as you go up, and a short ray lost
	# it every few steps (climb, drop, climb, drop...).
	var hit = _ray_forward(1.2, 1.6)
	if hit == null or not _climbable(hit):
		var low = _ray_forward(0.3, 1.2)
		if low != null and _climbable(low) and hit == null:
			hit = low
	if hit == null or not _climbable(hit):
		var l = _find_ledge(false, -0.3, 2.0)
		if l != null:
			_start_mantle(l)
		else:
			state = NORMAL
			# The face levelled off into a walkable slope: step onto it
			# instead of dropping back down (into the river).
			if hit != null and mv.y > 0.1:
				var top = _ray(hit.position - _climb_normal * 0.5 + Vector3.UP * 1.5, hit.position - _climb_normal * 0.5 + Vector3.DOWN * 1.0)
				if top != null and top.normal.y >= 0.47:
					global_position = top.position + Vector3.UP * 0.05
					velocity = Vector3.ZERO
		return
	var right := Vector3(cos(facing), 0, -sin(facing))
	velocity = Vector3.UP * mv.y * CLIMB_SPEED + right * mv.x * 1.5 - _climb_normal * 1.5   # stay against a face that leans away
	move_and_slide()
	if mv.y < -0.1 and is_on_floor():
		state = NORMAL


func _start_mantle(top: Vector3) -> void:
	state = MANTLE
	human.clear()
	_shape.disabled = true
	velocity = Vector3.ZERO
	_mantle_from = global_position
	_mantle_to = top + Vector3.UP * 0.05
	_mantle_mid = Vector3(_mantle_from.x, _mantle_to.y, _mantle_from.z)
	_mantle_t = 0.0


func _do_mantle(delta: float) -> void:
	_mantle_t += delta / 0.5
	if _mantle_t < 0.6:
		global_position = _mantle_from.lerp(_mantle_mid, _mantle_t / 0.6)
	else:
		global_position = _mantle_mid.lerp(_mantle_to, minf((_mantle_t - 0.6) / 0.4, 1.0))
	if _mantle_t >= 1.0:
		_shape.disabled = false
		state = NORMAL


# ---------------------------------------------------------------- sit

func _start_sit() -> void:
	velocity = Vector3.ZERO
	human.clear()
	_emote = ""
	_sit_return = global_position
	var best = null
	var bd := 1.8
	for s in world.seats:
		var d: float = (s.pos as Vector3).distance_to(global_position + Vector3.UP * 0.5)
		if d < bd:
			bd = d
			best = s
	state = SIT
	if best != null:
		_sit_bench = true
		_shape.disabled = true
		facing = best.yaw
		global_position = best.pos - Vector3.UP * (HIP_Y - 0.06)
		_sit_return = best.stand
	else:
		_sit_bench = false


func _do_sit(_delta: float) -> void:
	if ui.consume("sit") or ui.consume("jump") or ui.get_move().length() > 0.6:
		if _sit_bench:
			global_position = _sit_return
		_shape.disabled = false
		state = NORMAL


# ---------------------------------------------------------------- vehicles

func _try_enter_vehicle() -> bool:
	return _try_enter_vehicle_at(nearest_vehicle())


func _try_enter_vehicle_at(car) -> bool:
	if car == null:
		return false
	if "ai" in car and car.ai:
		main.traffic.carjack(car)
	vehicle = car
	car.driver = self
	if main != null and main.diag != null:
		main.diag.log_event("drive " + str(vehicle.vtype if vehicle != null else "?"))
	state = DRIVE
	_shape.disabled = true
	human.visible = car.is_bike or car.get("is_open") == true
	human.set_held("")
	human.clear()
	_emote = ""
	velocity = Vector3.ZERO
	cam.set_target(car)
	return true


func _do_drive(_delta: float) -> void:
	# A car (not a boat or helicopter) that sinks: get out and swim up.
	if vehicle is VehicleBody3D and vehicle.global_position.y < SEA - 1.6:
		var was_passenger := passenger
		if was_passenger:
			main.traffic.end_lift(false)
		else:
			_exit_vehicle()
		global_position = Vector3(global_position.x, SEA - 1.35, global_position.z)
		velocity = Vector3.ZERO
		_start_swim()
		if main != null:
			main.ui.toast("The car sank! Swim for it")
			if main.diag != null:
				main.diag.log_event("car sank: swimming")
		return
	global_position = vehicle.global_position
	if passenger:
		if vehicle.is_bike or vehicle.get("is_open") == true:
			human.global_transform = vehicle.seat_transform(true)
		_take_action()
		return
	var mv: Vector2 = ui.get_move()
	if auto:
		if mv.length() > 0.25 or ui.is_held("jump"):
			set_auto(false)
		elif main.nav.destination == null:
			# Arrived: brake to a stop and park (handbrake on).
			var sp: float = vehicle.forward_speed()
			mv = Vector2(0, -1.0 if sp > 0.6 else 0.0)
			vehicle.handbrake = absf(sp) < 4.0
			if absf(sp) < 0.4:
				vehicle.handbrake = true
				auto = false
				vehicle.speed_mul = 1.0
				main.ui.toast("Parked")
		else:
			mv = _autopilot()
	vehicle.throttle = mv.y
	vehicle.steer_in = mv.x
	if vehicle.vtype == "heli":
		vehicle.lift = float(ui.is_held("jump")) - float(ui.is_held("attack"))
	else:
		vehicle.handbrake = ui.is_held("jump")
	if vehicle.is_bike or vehicle.get("is_open") == true:
		human.global_transform = vehicle.seat_transform()
	_take_action()


# Auto drive: follow the GPS route fast, slow for sharp corners, steer round
# anything in the way. Returns [steer, throttle] as a move vector.
func _autopilot() -> Vector2:
	var v = vehicle
	var route: PackedVector3Array = main.nav.route
	if route.size() < 2:
		return Vector2.ZERO
	var pos: Vector3 = v.global_position
	var fwd: Vector3 = v.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var spd: float = v.forward_speed()
	# Closest point on the route, then a point further along it.
	var bi := 0
	var bd := INF
	for i in route.size() - 1:
		var c := Geometry3D.get_closest_point_to_segment(pos, route[i], route[i + 1])
		var d := Vector2(c.x - pos.x, c.z - pos.z).length_squared()
		if d < bd:
			bd = d
			bi = i
	var look := 9.0 + absf(spd) * 0.55
	var target: Vector3 = Geometry3D.get_closest_point_to_segment(pos, route[bi], route[bi + 1])
	var left := look
	var k := bi + 1
	var bend := 0.0
	var prev_dir := Vector2(fwd.x, fwd.z)
	while k < route.size() and left > 0.0:
		var seg: Vector3 = route[k] - target
		var l := Vector2(seg.x, seg.z).length()
		if l >= left:
			target += seg * (left / l)
			left = 0.0
		else:
			left -= l
			target = route[k]
			k += 1
	# Keep to the right-hand lane like the traffic does (2.6 m right of the
	# road's middle; less on a narrow track), not on the centre line where it
	# met oncoming cars head-on.
	var sd: Vector3 = route[mini(k, route.size() - 1)] - route[maxi(k - 1, 0)]
	sd.y = 0.0
	if sd.length() > 0.5:
		var lane := 2.6
		var rd = main.terrain._road_info(target.x, target.z) if main.terrain != null else null
		if rd != null:
			lane = minf(2.6, float(rd[2]) * 0.25)
		target += Vector3(-sd.z, 0, sd.x).normalized() * lane
	# How sharp is the road ahead (for braking)?
	var probe := mini(k + 2, route.size() - 1)
	var ahead_dir := Vector2(route[probe].x - pos.x, route[probe].z - pos.z)
	if ahead_dir.length() > 1.0:
		bend = absf(prev_dir.angle_to(ahead_dir.normalized()))
	# Something in the way? Aim to the left of it.
	var hit = _ray(pos + Vector3.UP * 0.8 + fwd * 2.6, pos + Vector3.UP * 0.8 + fwd * (8.0 + absf(spd) * 1.6))
	var to := target - pos
	to.y = 0.0
	# (ground and the road's own surface on a slope don't count: only things
	# standing up in the way, like a parked car, a wall or a post)
	var block := -1.0
	if hit != null and not hit.collider.is_in_group("terrain") and (hit.normal as Vector3).y < 0.6:
		to += Vector3(-fwd.z, 0, fwd.x) * -4.0
		block = (hit.position as Vector3).distance_to(pos + Vector3.UP * 0.8)
	var left_m: float = main.nav.distance_left()
	if left_m < 45.0:
		to += Vector3(-fwd.z, 0, fwd.x) * 1.0
	var ang := Vector2(fwd.x, fwd.z).angle_to(Vector2(to.x, to.z))
	var steer := clampf(ang * 2.2, -1.0, 1.0)
	var want := lerpf(48.0, 12.0, clampf(bend / 1.2, 0.0, 1.0))
	# Slow down early so the car stops at the marker, not past it
	# (braking about 5 m/s² from far enough out), and pull over to the right.
	want = minf(want, sqrt(2.0 * 3.0 * maxf(left_m - 14.0, 0.0)) + 1.0)
	# Brake for it too (about 6 m/s², stopping a few metres short), never just
	# swerve at full speed into it.
	if block >= 0.0:
		want = minf(want, sqrt(2.0 * 6.0 * maxf(block - 4.0, 0.0)) + 2.0)
	var thr := clampf((want - spd) * 0.25, -1.0, 1.0)
	# The route is behind us and we're slow (e.g. parked facing the wrong way):
	# a three-point turn, reversing with the wheels the other way, instead of a
	# wide forward circle that can run into walls and kerbs.
	if absf(ang) > 2.0 and spd < 5.0 and _auto_back <= 0.0:
		_auto_turn += get_physics_process_delta_time()
		if _auto_turn < 2.5:
			return Vector2(-signf(ang), -0.8 if spd > -4.0 else 0.0)
		if _auto_turn > 4.5:
			_auto_turn = 0.0
	else:
		_auto_turn = 0.0
	# Stuck against something: back up and turn, then try again.
	# Each new try backs up a little longer and swings the other way, so the car
	# doesn't drive back into the same post again and again.
	if _auto_back > 0.0:
		_auto_back -= get_physics_process_delta_time()
		return Vector2(-steer if _auto_tries % 2 == 1 else (1.0 if steer >= 0.0 else -1.0), -1.0)
	if spd > 8.0:
		_auto_tries = 0
	if thr > 0.5 and absf(spd) < 0.6:
		_auto_stuck += get_physics_process_delta_time()
		if _auto_stuck > 1.5:
			_auto_stuck = 0.0
			_auto_tries += 1
			_auto_back = 1.2 + 0.6 * mini(_auto_tries, 4)
	else:
		_auto_stuck = 0.0
	return Vector2(steer, thr)


func _exit_vehicle() -> void:
	if passenger:
		main.traffic.end_lift(false)
		return
	auto = false
	if vehicle != null and "speed_mul" in vehicle:
		vehicle.speed_mul = 1.0
	if main != null and main.diag != null:
		main.diag.log_event("exit vehicle")
	var car = vehicle
	car.driver = null
	car.throttle = 0.0
	car.steer_in = 0.0
	car.handbrake = false
	var b: Basis = car.global_basis
	var spots := [Vector3(2.1, 0.3, 0.3), Vector3(-2.1, 0.3, 0.3), Vector3(0, 0.3, -3.4), Vector3(0, 0.3, 3.4), Vector3(0, 2.6, 0)]
	var chosen: Vector3 = car.global_position + Vector3.UP * 2.3
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _shape.shape
	q.exclude = [get_rid()]
	var space := get_world_3d().direct_space_state
	for s in spots:
		var p: Vector3 = car.global_position + b * s
		p.y = car.global_position.y + s.y
		q.transform = Transform3D(Basis.IDENTITY, p + Vector3.UP * 0.9)
		if space.intersect_shape(q, 1).is_empty():
			chosen = p
			break
	global_position = chosen
	var f: Vector3 = b.z
	facing = atan2(-f.x, -f.z)
	vehicle = null
	state = NORMAL
	# Never collide with the car we just left until we are clear of it,
	# otherwise any overlap would fling the car away.
	add_collision_exception_with(car)
	_exited_car = car
	_exit_t = 1.0
	_shape.disabled = false
	human.visible = true
	human.transform = Transform3D(Basis(Vector3.UP, facing), Vector3.ZERO)
	human.set_held(weapon)
	cam.set_target(self)


# ---------------------------------------------------------------- animation

func _animate(delta: float) -> void:
	if state == DRIVE:
		if vehicle != null and (vehicle.is_bike or vehicle.get("is_open") == true):
			human.mode = "ride"
			human.animate(delta)
		return
	if state != DEAD:
		human.rotation.y = facing
		var swim_tilt := -1.25 if (state == SWIM and Vector2(velocity.x, velocity.z).length() > 0.4) else 0.0
		human.rotation.x = lerpf(human.rotation.x, swim_tilt, 1.0 - exp(-6.0 * delta))
		human.position.y = lerpf(human.position.y, 1.0 if swim_tilt != 0.0 else 0.0, 1.0 - exp(-6.0 * delta))
	var hs := Vector2(velocity.x, velocity.z).length()
	match state:
		NORMAL:
			if is_on_floor() or (velocity.y <= 0.0 and _ground_below(0.6)):
				human.mode = "idle" if hs < 0.3 else ("run" if hs > 6.0 else "walk")
			else:
				human.mode = "jump" if velocity.y > 0.0 else "fall"
		CLIMB:
			human.mode = "climb"
			hs = absf(velocity.y)
		MANTLE:
			human.mode = "mantle"
		SIT:
			human.mode = "sit_bench" if _sit_bench else "sit_ground"
		SWIM:
			human.mode = "swim" if hs > 0.4 else "tread"
		DEAD:
			human.mode = "dead"
	human.speed = hs
	human.animate(delta)
