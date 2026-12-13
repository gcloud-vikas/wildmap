# Third-person camera. Drag on the right side of the screen to look around.
# In a car it swings back behind the car after a moment without dragging.
extends Node3D

var ui
var target: Node3D
var yaw := 0.0
var pitch := -0.3
var arm: SpringArm3D
var cam: Camera3D
var _since_drag := 10.0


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


func _focus() -> Vector3:
	return target.global_position + Vector3.UP * (1.7 if _is_car() else 1.6)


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
		arm.spring_length = lerpf(arm.spring_length, 8.0, 1.0 - exp(-3.0 * delta))
		var v: Vector3 = target.linear_velocity
		if _since_drag > 1.2 and Vector2(v.x, v.z).length() > 3.0:
			var f: Vector3 = target.global_basis.z
			if target.forward_speed() < 0.0:
				f = -f
			var want := atan2(-f.x, -f.z)
			yaw = lerp_angle(yaw, want, 1.0 - exp(-2.5 * delta))
			pitch = lerpf(pitch, -0.22, 1.0 - exp(-1.5 * delta))
	else:
		arm.spring_length = lerpf(arm.spring_length, 5.5, 1.0 - exp(-3.0 * delta))

	global_position = global_position.lerp(_focus(), 1.0 - exp(-18.0 * delta))
	rotation = Vector3(pitch, yaw, 0.0)
	# Never let the camera dip under the sea surface.
	var under: float = (-3.0 + 0.45) - cam.global_position.y
	if under > 0.0:
		global_position.y += under
