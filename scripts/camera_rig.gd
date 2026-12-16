# Third-person camera. Drag on the right side of the screen to look around.
# In a vehicle it follows the vehicle's turns but keeps the angle you chose
# (drag once to look over a bus roof, and it stays that way).
extends Node3D

var ui
var target: Node3D
var yaw := 0.0
var pitch := -0.3
var arm: SpringArm3D
var cam: Camera3D
var _since_drag := 10.0
var _off_yaw := 0.0          # your chosen angle relative to the vehicle
var _user_pitch := -0.22
var _last_v := 0.0
var _shake := 0.0


func _ready() -> void:
	arm = SpringArm3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.25
	arm.shape = sh
	arm.spring_length = 5.5
	arm.margin = 0.2
	add_child(arm)
	cam = Camera3D.new()
	cam.far = 1400.0
	cam.fov = 70.0
	arm.add_child(cam)
	cam.current = true
	top_level = true


func set_target(t: Node3D) -> void:
	target = t
	_off_yaw = 0.0
	_user_pitch = -0.22 if not (t != null and t.get("vtype") in ["bus", "truck"]) else -0.38
	arm.clear_excluded_objects()
	if t is CollisionObject3D:
		arm.add_excluded_object(t.get_rid())
	if t != null:
		global_position = _focus()
	set_process(t != null)


func forward_flat() -> Vector3:
	return Vector3(-sin(yaw), 0, -cos(yaw))


func aim_dir() -> Vector3:
	var d := Vector3(-sin(yaw) * cos(pitch + 0.25), sin(pitch + 0.25), -cos(yaw) * cos(pitch + 0.25))
	return d.normalized()


func _is_car() -> bool:
	return target != null and target.is_in_group("vehicles")


func _veh_size() -> Vector2:
	# [arm length, focus height] for the vehicle being followed.
	var vt = target.get("vtype")
	if vt in ["bus", "truck"]:
		return Vector2(13.0, 3.6)
	if vt == "heli":
		return Vector2(11.0, 2.2)
	if target.get("is_bike"):
		return Vector2(6.0, 1.5)
	return Vector2(8.0, 1.7)


func _focus() -> Vector3:
	return target.global_position + Vector3.UP * (_veh_size().y if _is_car() else 1.6)


func _process(delta: float) -> void:
	if target == null:
		return
	var d: Vector2 = ui.take_cam_delta() if ui else Vector2.ZERO
	if d != Vector2.ZERO:
		_since_drag = 0.0
		var sens: float = 1.0
		var inv := 1.0
		if ui and ui.main and ui.main.settings:
			sens = ui.main.settings.cam_sens
			inv = -1.0 if ui.main.settings.invert_y else 1.0
		yaw -= d.x * 0.006 * sens
		pitch = clampf(pitch - d.y * 0.005 * sens * inv, -1.25, 0.35)
	else:
		_since_drag += delta

	if _is_car():
		arm.spring_length = lerpf(arm.spring_length, _veh_size().x, 1.0 - exp(-3.0 * delta))
		var v: Vector3 = target.linear_velocity
		var f: Vector3 = target.global_basis.z
		var heading := atan2(-f.x, -f.z)
		if d != Vector2.ZERO:
			_off_yaw = wrapf(yaw - heading, -PI, PI)
			_user_pitch = pitch
		elif _since_drag > 0.4 and Vector2(v.x, v.z).length() > 3.0:
			var spd: float = Vector2(v.x, v.z).length()
			# After a few seconds without touching the camera, drift back behind
			# the car (like GTA) when driving properly.
			if _since_drag > 3.5 and spd > 10.0:
				_off_yaw = lerpf(_off_yaw, 0.0, 1.0 - exp(-0.8 * delta))
			# Look a little into the turn.
			var avl = target.get("angular_velocity")
			var lead: float = clampf(-(avl as Vector3).y * 0.18, -0.25, 0.25) if avl is Vector3 else 0.0
			var rev: float = PI if target.forward_speed() < -1.0 and absf(_off_yaw) < 0.5 else 0.0
			yaw = lerp_angle(yaw, heading + _off_yaw + rev + lead, 1.0 - exp(-2.5 * delta))
			pitch = lerpf(pitch, _user_pitch, 1.0 - exp(-1.5 * delta))
		# Sense of speed: a wider view and a slightly longer arm when fast.
		var sp2: float = Vector2(v.x, v.z).length()
		cam.fov = lerpf(cam.fov, 70.0 + clampf((sp2 - 15.0) / 30.0, 0.0, 1.0) * 12.0, 1.0 - exp(-2.0 * delta))
		arm.spring_length += clampf((sp2 - 20.0) / 30.0, 0.0, 1.0) * 1.5 * (1.0 - exp(-3.0 * delta))
		# A jolt when the car hits something hard.
		var dv: float = _last_v - sp2
		_last_v = sp2
		if dv > 6.0:
			_shake = minf(0.35, dv * 0.03)
	else:
		cam.fov = lerpf(cam.fov, 70.0, 1.0 - exp(-3.0 * delta))
		var want := 5.5
		var it = ui.main.interiors if ui != null and ui.main != null else null
		if it != null and it.inside():
			want = minf(want, it.max_cam_dist(_focus(), global_basis.z))
		arm.spring_length = minf(lerpf(arm.spring_length, want, 1.0 - exp(-3.0 * delta)), want)

	global_position = global_position.lerp(_focus(), 1.0 - exp(-18.0 * delta))
	rotation = Vector3(pitch, yaw, 0.0)
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta)
		rotation += Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * _shake * 0.12
	# Never let the camera dip under the sea surface.
	var under: float = (-3.0 + 0.45) - cam.global_position.y
	if under > 0.0:
		global_position.y += under
