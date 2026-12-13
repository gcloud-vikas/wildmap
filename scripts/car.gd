# Drivable low-poly car. Built entirely in code: no model or texture files.
# Drives along its +Z axis.
extends VehicleBody3D

const MB = preload("res://scripts/mesh_builder.gd")

const BRAKE := 60.0
const MAX_REVERSE := 10.0

# Vehicle types: size (w, body h, length), cabin (w, h, length, z offset),
# engine force, top speed in m/s, wheel radius.
const TYPES := {
	"sedan": {"name": "Sedan", "size": Vector3(1.8, 0.6, 4.2), "cabin": Vector4(1.58, 0.56, 2.1, -0.3), "engine": 5200.0, "top": 38.0, "wheel": 0.38},
	"sports": {"name": "Sports car", "size": Vector3(1.9, 0.45, 4.4), "cabin": Vector4(1.5, 0.42, 1.8, -0.4), "engine": 7800.0, "top": 55.0, "wheel": 0.36},
	"van": {"name": "Van", "size": Vector3(2.0, 0.8, 4.9), "cabin": Vector4(1.94, 1.05, 3.6, -0.5), "engine": 5000.0, "top": 30.0, "wheel": 0.4},
	"taxi": {"name": "Taxi", "size": Vector3(1.8, 0.6, 4.3), "cabin": Vector4(1.58, 0.56, 2.1, -0.3), "engine": 5200.0, "top": 38.0, "wheel": 0.38},
	"police": {"name": "Police car", "size": Vector3(1.85, 0.6, 4.4), "cabin": Vector4(1.6, 0.56, 2.1, -0.3), "engine": 6500.0, "top": 46.0, "wheel": 0.38},
	# Rare cars - hidden around the island.
	"hypercar": {"name": "Hypercar", "size": Vector3(2.0, 0.38, 4.6), "cabin": Vector4(1.4, 0.36, 1.6, -0.2), "engine": 11000.0, "top": 78.0, "wheel": 0.36, "rare": true},
	"supercar": {"name": "Supercar", "size": Vector3(1.95, 0.42, 4.5), "cabin": Vector4(1.45, 0.38, 1.7, -0.35), "engine": 9500.0, "top": 66.0, "wheel": 0.36, "rare": true},
	"muscle": {"name": "Muscle car", "size": Vector3(1.9, 0.6, 4.7), "cabin": Vector4(1.6, 0.48, 1.9, -0.5), "engine": 8500.0, "top": 56.0, "wheel": 0.4, "rare": true},
	"rally": {"name": "Rally car", "size": Vector3(1.85, 0.6, 4.2), "cabin": Vector4(1.6, 0.55, 2.0, -0.3), "engine": 8000.0, "top": 52.0, "wheel": 0.42, "grip": 4.5, "rare": true},
	"monster": {"name": "Monster truck", "size": Vector3(2.3, 0.9, 4.6), "cabin": Vector4(2.0, 0.8, 2.2, -0.2), "engine": 9000.0, "top": 40.0, "wheel": 0.85, "grip": 4.0, "rare": true},
	"classic": {"name": "Classic roadster", "size": Vector3(1.8, 0.55, 4.4), "cabin": Vector4(1.5, 0.3, 1.2, -0.4), "engine": 6500.0, "top": 48.0, "wheel": 0.4, "rare": true},
}

const SEA := -3.0
var rare_id := ""

var vtype := "sedan"
var ENGINE := 5200.0
var MAX_SPEED := 38.0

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

	var T: Dictionary = TYPES.get(vtype, TYPES.sedan)
	ENGINE = T.engine
	MAX_SPEED = T.top
	if vtype == "taxi":
		body_color = Color("f4c20d")
	elif vtype == "police":
		body_color = Color("f2f2f2")
	var sz: Vector3 = T.size
	var cb: Vector4 = T.cabin
	var body_y := 0.48 + sz.y / 2.0
	var cab_y := 0.48 + sz.y + cb.y / 2.0
	var hl := sz.z / 2.0

	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(sz.x, sz.y + 0.1, sz.z)
	cs.shape = b
	cs.position = Vector3(0, body_y, 0)
	add_child(cs)
	var cs2 := CollisionShape3D.new()
	var b2 := BoxShape3D.new()
	b2.size = Vector3(cb.x, cb.y, cb.z)
	cs2.shape = b2
	cs2.position = Vector3(0, cab_y, cb.w)
	add_child(cs2)

	var mb := MB.new()
	var dark := Color("1d2329")
	mb.add_box(Vector3(0, body_y, 0), sz, body_color)
	if vtype == "van":
		mb.add_box(Vector3(0, cab_y, cb.w), Vector3(cb.x, cb.y, cb.z), body_color)
		mb.add_box(Vector3(0, cab_y + 0.15, cb.w + cb.z / 2.0 + 0.01), Vector3(cb.x - 0.2, cb.y * 0.5, 0.02), dark)
		for sx in [-1.0, 1.0]:
			mb.add_box(Vector3(sx * (cb.x / 2.0 + 0.01), cab_y + 0.15, cb.w + cb.z / 2.0 - 0.5), Vector3(0.02, cb.y * 0.45, 0.8), dark)
	else:
		mb.add_box(Vector3(0, cab_y, cb.w), Vector3(cb.x, cb.y, cb.z), dark)
		mb.add_box(Vector3(0, cab_y + cb.y / 2.0 + 0.04, cb.w), Vector3(cb.x + 0.06, 0.08, cb.z - 0.15), body_color)
	if vtype == "police":
		mb.add_box(Vector3(0, body_y, 0), Vector3(sz.x + 0.02, sz.y * 0.4, sz.z * 0.5), Color("1f3b73"))
		mb.add_box(Vector3(-0.3, cab_y + cb.y / 2.0 + 0.16, cb.w), Vector3(0.5, 0.14, 0.3), Color("e53935"))
		mb.add_box(Vector3(0.3, cab_y + cb.y / 2.0 + 0.16, cb.w), Vector3(0.5, 0.14, 0.3), Color("1e88e5"))
	if vtype == "taxi":
		mb.add_box(Vector3(0, cab_y + cb.y / 2.0 + 0.18, cb.w), Vector3(0.7, 0.2, 0.3), Color("222222"))
	if vtype in ["sports", "hypercar", "supercar"]:
		mb.add_box(Vector3(0, body_y + sz.y / 2.0 + 0.12, -hl + 0.2), Vector3(sz.x - 0.1, 0.06, 0.35), dark)
	mb.add_box(Vector3(0, body_y - sz.y / 2.0 + 0.1, hl + 0.02), Vector3(sz.x + 0.04, 0.22, 0.1), Color("555555"))
	mb.add_box(Vector3(0, body_y - sz.y / 2.0 + 0.1, -hl - 0.02), Vector3(sz.x + 0.04, 0.22, 0.1), Color("555555"))
	for sx in [-0.65, 0.65]:
		mb.add_box(Vector3(sx, body_y + 0.08, hl + 0.01), Vector3(0.36, 0.16, 0.06), Color("fff6c8"))
		mb.add_box(Vector3(sx, body_y + 0.08, -hl - 0.01), Vector3(0.36, 0.16, 0.06), Color("d0201a"))
	var mi := MeshInstance3D.new()
	mi.mesh = mb.build(MB.vc_material())
	add_child(mi)

	if vtype == "muscle":
		mb.add_box(Vector3(0, body_y + sz.y / 2.0 + 0.08, hl * 0.55), Vector3(0.6, 0.16, 1.0), dark)
		for sx in [-0.35, 0.35]:
			mb.add_box(Vector3(sx, body_y + sz.y / 2.0 + 0.01, 0), Vector3(0.22, 0.02, sz.z), Color("f2f2f2"))
	if vtype == "rally":
		mb.add_box(Vector3(0, body_y + sz.y / 2.0 + 0.01, 0), Vector3(0.5, 0.02, sz.z), Color("f2f2f2"))
		mb.add_box(Vector3(0, cab_y + cb.y / 2.0 + 0.12, cb.w + 0.3), Vector3(1.2, 0.1, 0.25), Color("222222"))
	if vtype == "monster":
		mb.add_box(Vector3(0, body_y - sz.y / 2.0 - 0.3, 0), Vector3(1.2, 0.3, sz.z * 0.8), Color("333333"))
	if vtype == "hypercar":
		mb.add_box(Vector3(0, body_y + 0.05, 0), Vector3(sz.x + 0.02, 0.06, sz.z * 0.9), Color("111111"))
	var wr: float = T.wheel
	var wx := sz.x / 2.0 - 0.05
	var wz := sz.z / 2.0 - 0.75
	var wheel_mesh := CylinderMesh.new()
	wheel_mesh.top_radius = wr
	wheel_mesh.bottom_radius = wr
	wheel_mesh.height = 0.28
	wheel_mesh.radial_segments = 10
	wheel_mesh.rings = 1
	var wmat := StandardMaterial3D.new()
	wmat.albedo_color = Color("222222")
	wheel_mesh.material = wmat
	for p in [Vector3(wx, 0.5, wz), Vector3(-wx, 0.5, wz), Vector3(wx, 0.5, -wz), Vector3(-wx, 0.5, -wz)]:
		var w := VehicleWheel3D.new()
		w.position = p if vtype != "monster" else p + Vector3(0, 0.3, 0)
		w.wheel_radius = wr
		w.wheel_rest_length = 0.22
		w.suspension_travel = 0.25
		w.suspension_stiffness = 45.0
		w.suspension_max_force = 20000.0
		w.damping_compression = 1.2
		w.damping_relaxation = 1.6
		w.wheel_friction_slip = float(T.get("grip", 3.0))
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
	if global_position.y < SEA - 0.6:
		ef = 0.0          # flooded engine
		linear_damp = 2.0
	else:
		linear_damp = 0.0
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
