# Drivable low-poly car. Built entirely in code: no model or texture files.
# Drives along its +Z axis.
extends VehicleBody3D

const MB = preload("res://scripts/mesh_builder.gd")

const ENGINE := 5200.0
const BRAKE := 60.0
const MAX_SPEED := 38.0      # m/s (~137 km/h)
const MAX_REVERSE := 10.0

var driver = null
var throttle := 0.0   # -1..1 (joystick up/down)
var steer_in := 0.0   # -1..1 (joystick left/right, +1 = right)
var handbrake := false
var body_color := Color("c0392b")

var _steer := 0.0
var _flip_t := 0.0


func _ready() -> void:
	add_to_group("vehicles")
	mass = 1000.0
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, 0.3, 0)
	angular_damp = 0.4

	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(1.8, 0.7, 4.2)
	cs.shape = b
	cs.position = Vector3(0, 0.8, 0)
	add_child(cs)
	var cs2 := CollisionShape3D.new()
	var b2 := BoxShape3D.new()
	b2.size = Vector3(1.6, 0.55, 2.1)
	cs2.shape = b2
	cs2.position = Vector3(0, 1.42, -0.3)
	add_child(cs2)

	var mb := MB.new()
	var dark := Color("1d2329")
	mb.add_box(Vector3(0, 0.78, 0), Vector3(1.8, 0.6, 4.2), body_color)
	mb.add_box(Vector3(0, 1.36, -0.3), Vector3(1.58, 0.56, 2.1), dark)
	mb.add_box(Vector3(0, 1.67, -0.3), Vector3(1.64, 0.08, 1.95), body_color)
	mb.add_box(Vector3(0, 0.6, 2.12), Vector3(1.84, 0.22, 0.1), Color("555555"))
	mb.add_box(Vector3(0, 0.6, -2.12), Vector3(1.84, 0.22, 0.1), Color("555555"))
	for sx in [-0.65, 0.65]:
		mb.add_box(Vector3(sx, 0.86, 2.11), Vector3(0.36, 0.16, 0.06), Color("fff6c8"))
		mb.add_box(Vector3(sx, 0.86, -2.11), Vector3(0.36, 0.16, 0.06), Color("d0201a"))
	var mi := MeshInstance3D.new()
	mi.mesh = mb.build(MB.vc_material())
	add_child(mi)

	var wheel_mesh := CylinderMesh.new()
	wheel_mesh.top_radius = 0.38
	wheel_mesh.bottom_radius = 0.38
	wheel_mesh.height = 0.28
	wheel_mesh.radial_segments = 10
	wheel_mesh.rings = 1
	var wmat := StandardMaterial3D.new()
	wmat.albedo_color = Color("222222")
	wheel_mesh.material = wmat
	for p in [Vector3(0.85, 0.5, 1.35), Vector3(-0.85, 0.5, 1.35), Vector3(0.85, 0.5, -1.35), Vector3(-0.85, 0.5, -1.35)]:
		var w := VehicleWheel3D.new()
		w.position = p
		w.wheel_radius = 0.38
		w.wheel_rest_length = 0.22
		w.suspension_travel = 0.25
		w.suspension_stiffness = 45.0
		w.suspension_max_force = 20000.0
		w.damping_compression = 0.5
		w.damping_relaxation = 0.7
		w.wheel_friction_slip = 3.0
		w.wheel_roll_influence = 0.2
		w.use_as_steering = p.z > 0.0
		w.use_as_traction = p.z < 0.0
		var wm := MeshInstance3D.new()
		wm.mesh = wheel_mesh
		wm.rotation.z = PI / 2.0
		w.add_child(wm)
		add_child(w)


func forward_speed() -> float:
	return linear_velocity.dot(global_basis.z)


func _physics_process(delta: float) -> void:
	var fwd := forward_speed()
	var spd := linear_velocity.length()
	var max_steer := lerpf(0.55, 0.16, clampf(spd / MAX_SPEED, 0.0, 1.0))
	_steer = move_toward(_steer, -steer_in * max_steer, 2.5 * delta)
	steering = _steer

	var ef := 0.0
	var br := 0.0
	if driver == null:
		br = BRAKE
	elif throttle > 0.05:
		if fwd < -1.0:
			br = BRAKE * throttle
		elif fwd < MAX_SPEED:
			ef = ENGINE * throttle
	elif throttle < -0.05:
		if fwd > 1.0:
			br = BRAKE * -throttle
		elif fwd > -MAX_REVERSE:
			ef = ENGINE * 0.6 * throttle
	else:
		br = 3.0
	if handbrake:
		br = BRAKE
	engine_force = ef
	brake = br

	# Put the car back on its wheels if it ends up on its side or roof.
	if global_basis.y.y < 0.3 and spd < 2.0:
		_flip_t += delta
		if _flip_t > 2.0:
			_flip_t = 0.0
			var f := global_basis.z
			f.y = 0.0
			if f.length() < 0.1:
				f = Vector3.FORWARD
			global_transform = Transform3D(Basis.looking_at(-f.normalized(), Vector3.UP), global_position + Vector3.UP * 1.5)
			linear_velocity = Vector3.ZERO
			angular_velocity = Vector3.ZERO
	else:
		_flip_t = 0.0
