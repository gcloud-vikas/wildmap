# The player: walk, run, jump, climb (ladders and rock faces), mantle onto
# ledges, sit (benches or ground) and drive cars. The body is built from boxes
# and animated in code, so there are no model or animation files.
extends CharacterBody3D

const MB = preload("res://scripts/mesh_builder.gd")

enum { NORMAL, CLIMB, MANTLE, SIT, DRIVE }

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
var state := NORMAL
var facing := 0.0
var vehicle = null

var model: Node3D
var parts := {}
var _shape: CollisionShape3D
var _anim_t := 0.0
var _mantle_from := Vector3.ZERO
var _mantle_mid := Vector3.ZERO
var _mantle_to := Vector3.ZERO
var _mantle_t := 0.0
var _climb_normal := Vector3.BACK
var _sit_bench := false
var _sit_return := Vector3.ZERO


func _ready() -> void:
	_shape = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.8
	_shape.shape = cap
	_shape.position.y = 0.9
	add_child(_shape)
	floor_snap_length = 0.5
	floor_max_angle = deg_to_rad(50.0)
	_build_model()


# ---------------------------------------------------------------- model

func _part(pname: String, parent: Node3D, pivot: Vector3, center: Vector3, size: Vector3, col: Color) -> Node3D:
	var p := Node3D.new()
	p.position = pivot
	parent.add_child(p)
	var mb := MB.new()
	mb.add_box(center, size, col)
	var mi := MeshInstance3D.new()
	mi.mesh = mb.build(MB.vc_material())
	p.add_child(mi)
	parts[pname] = p
	return p


func _build_model() -> void:
	model = Node3D.new()
	add_child(model)
	var skin := Color("d9a77e")
	var shirt := Color("2f6db5")
	var pants := Color("2c3240")
	var shoes := Color("1a1a1a")
	var torso := _part("torso", model, Vector3(0, HIP_Y, 0), Vector3(0, 0.3, 0), Vector3(0.5, 0.62, 0.28), shirt)
	var head := _part("head", torso, Vector3(0, 0.62, 0), Vector3(0, 0.16, 0), Vector3(0.3, 0.32, 0.3), skin)
	var hair := MB.new()
	hair.add_box(Vector3(0, 0.34, 0.02), Vector3(0.32, 0.08, 0.32), Color("2a1b10"))
	hair.add_box(Vector3(0, 0.18, -0.155), Vector3(0.18, 0.05, 0.02), Color("1a1a1a"))
	var hm := MeshInstance3D.new()
	hm.mesh = hair.build(MB.vc_material())
	head.add_child(hm)
	for side in [-1.0, 1.0]:
		var sname := "l" if side < 0.0 else "r"
		_part("arm_" + sname, torso, Vector3(0.33 * side, 0.56, 0), Vector3(0, -0.3, 0), Vector3(0.15, 0.62, 0.15), shirt)
		var thigh := _part("thigh_" + sname, model, Vector3(0.12 * side, HIP_Y, 0), Vector3(0, -0.23, 0), Vector3(0.2, 0.48, 0.22), pants)
		var shin := _part("shin_" + sname, thigh, Vector3(0, -0.47, 0), Vector3(0, -0.22, 0), Vector3(0.18, 0.46, 0.2), pants)
		var foot := MB.new()
		foot.add_box(Vector3(0, -0.44, -0.05), Vector3(0.19, 0.08, 0.3), shoes)
		var fm := MeshInstance3D.new()
		fm.mesh = foot.build(MB.vc_material())
		shin.add_child(fm)


# ---------------------------------------------------------------- helpers

func facing_dir() -> Vector3:
	return Vector3(-sin(facing), 0, -cos(facing))


func is_driving() -> bool:
	return state == DRIVE


func is_sitting() -> bool:
	return state == SIT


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


# Finds a ledge in front whose top is between min_h and max_h above the feet.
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


# ---------------------------------------------------------------- main loop

func _physics_process(delta: float) -> void:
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
	_animate(delta)
	if global_position.y < -30.0:
		respawn()


func respawn() -> void:
	if state == DRIVE:
		_exit_vehicle()
	state = NORMAL
	_shape.disabled = false
	global_position = world.spawn_point
	velocity = Vector3.ZERO


func _do_normal(delta: float) -> void:
	var mv: Vector2 = ui.get_move()
	var yaw: float = cam.yaw
	var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
	var right := Vector3(cos(yaw), 0, -sin(yaw))
	var dir := fwd * mv.y + right * mv.x
	var mag := minf(dir.length(), 1.0)
	if mag > 0.05:
		dir = dir.normalized()
	var speed := (RUN if ui.is_held("run") else WALK) * mag
	var accel := 30.0 if is_on_floor() else 8.0
	velocity.x = move_toward(velocity.x, dir.x * speed, accel * delta)
	velocity.z = move_toward(velocity.z, dir.z * speed, accel * delta)
	if mag > 0.05:
		facing = lerp_angle(facing, atan2(-dir.x, -dir.z), 1.0 - exp(-12.0 * delta))
	if not is_on_floor():
		velocity.y -= GRAVITY * delta

	if ui.consume("action"):
		if _try_enter_vehicle():
			return
	if ui.consume("sit") and is_on_floor():
		_start_sit()
		return
	if ui.consume("jump") and is_on_floor():
		var ledge = _find_ledge(true, 0.6, 2.4)
		if ledge != null:
			_start_mantle(ledge)
			return
		velocity.y = JUMP_V

	if mag > 0.3:
		var hit = _ray_forward(0.8, 0.75)
		if hit != null and hit.collider.is_in_group("climbable") and facing_dir().dot(dir) > 0.6:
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

func _start_climb(hit: Dictionary) -> void:
	state = CLIMB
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
	var hit = _ray_forward(1.2, 0.9)
	if hit == null or not hit.collider.is_in_group("climbable"):
		var l = _find_ledge(false, -0.3, 2.0)
		if l != null:
			_start_mantle(l)
		else:
			state = NORMAL
		return
	var right := Vector3(cos(facing), 0, -sin(facing))
	velocity = Vector3.UP * mv.y * CLIMB_SPEED + right * mv.x * 1.5 - _climb_normal * 0.5
	move_and_slide()
	if mv.y < -0.1 and is_on_floor():
		state = NORMAL


func _start_mantle(top: Vector3) -> void:
	state = MANTLE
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
	var car = nearest_vehicle()
	if car == null:
		return false
	vehicle = car
	car.driver = self
	state = DRIVE
	_shape.disabled = true
	model.visible = false
	velocity = Vector3.ZERO
	cam.set_target(car)
	return true


func _do_drive(_delta: float) -> void:
	global_position = vehicle.global_position
	var mv: Vector2 = ui.get_move()
	vehicle.throttle = mv.y
	vehicle.steer_in = mv.x
	vehicle.handbrake = ui.is_held("jump")
	if ui.consume("action"):
		_exit_vehicle()


func _exit_vehicle() -> void:
	var car = vehicle
	car.driver = null
	car.throttle = 0.0
	car.steer_in = 0.0
	car.handbrake = false
	var b: Basis = car.global_basis
	var spots := [Vector3(1.7, 0.3, 0.3), Vector3(-1.7, 0.3, 0.3), Vector3(0, 0.3, -3.2), Vector3(0, 2.3, 0)]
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
	_shape.disabled = false
	model.visible = true
	cam.set_target(self)


# ---------------------------------------------------------------- animation

func _pose(pname: String, x: float, k: float) -> void:
	var p: Node3D = parts[pname]
	p.rotation.x = lerpf(p.rotation.x, x, k)


func _animate(delta: float) -> void:
	model.rotation.y = facing
	var k := 1.0 - exp(-14.0 * delta)
	var hs := Vector2(velocity.x, velocity.z).length()
	var tl := 0.0
	var tr := 0.0
	var sl := 0.0
	var sr := 0.0
	var al := 0.0
	var ar := 0.0
	var model_y := 0.0
	match state:
		NORMAL:
			if is_on_floor() and hs > 0.3:
				_anim_t += delta * (4.0 + hs * 1.1)
				var amp := clampf(hs / 6.0, 0.35, 0.9)
				var s := sin(_anim_t) * amp
				tl = s
				tr = -s
				sl = -maxf(0.0, -sin(_anim_t)) * amp * 1.2
				sr = -maxf(0.0, sin(_anim_t)) * amp * 1.2
				al = -s * 0.9
				ar = s * 0.9
			elif not is_on_floor():
				tl = 0.6
				tr = -0.2
				sl = -0.8
				sr = -0.3
				al = 2.4
				ar = 2.4
		CLIMB:
			_anim_t += delta * absf(velocity.y) * 2.2
			var c := sin(_anim_t)
			al = 2.9 + c * 0.3
			ar = 2.9 - c * 0.3
			tl = 0.7 + c * 0.4
			tr = 0.7 - c * 0.4
			sl = -1.0
			sr = -1.0
		MANTLE:
			al = 2.6
			ar = 2.6
			tl = 1.2
			tr = 0.4
			sl = -1.4
			sr = -0.6
		SIT:
			tl = PI / 2.0
			tr = PI / 2.0
			al = 0.3
			ar = 0.3
			if _sit_bench:
				sl = -PI / 2.0
				sr = -PI / 2.0
			else:
				model_y = -(HIP_Y - 0.12)
	_pose("thigh_l", tl, k)
	_pose("thigh_r", tr, k)
	_pose("shin_l", sl, k)
	_pose("shin_r", sr, k)
	_pose("arm_l", al, k)
	_pose("arm_r", ar, k)
	model.position.y = lerpf(model.position.y, model_y, k)
