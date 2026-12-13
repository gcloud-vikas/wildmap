# Arcade helicopter. Left stick: fly forward/back and turn.
# UP / DOWN buttons climb and descend. Lands anywhere flat.
extends CharacterBody3D

const MB = preload("res://scripts/mesh_builder.gd")

const MAX_SPEED := 42.0
const CLIMB := 9.0
const TURN := 1.3
const GRAVITY := 14.0

var vtype := "heli"
var rare_id := ""
var is_bike := false
var body_color := Color("e0e4e8")
var driver = null
var throttle := 0.0
var steer_in := 0.0
var handbrake := false
var lift := 0.0                  # -1..1 from UP/DOWN buttons

var linear_velocity: Vector3:
	get:
		return velocity

var _rotor: Node3D
var _tail: Node3D
var _visual: Node3D
var _spin := 0.0


func _ready() -> void:
	add_to_group("vehicles")
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(2.2, 2.0, 4.0)
	cs.shape = b
	cs.position = Vector3(0, 1.2, 0)
	add_child(cs)
	floor_max_angle = deg_to_rad(40.0)
	_visual = Node3D.new()
	add_child(_visual)
	var mb := MB.new()
	var dark := Color("1d2329")
	mb.add_box(Vector3(0, 1.3, 0.3), Vector3(2.0, 1.6, 3.0), body_color)
	mb.add_box(Vector3(0, 1.45, 1.75), Vector3(1.7, 1.1, 0.4), dark)
	for sx in [-1.01, 1.01]:
		mb.add_box(Vector3(sx, 1.5, 0.9), Vector3(0.02, 0.8, 1.2), dark)
	mb.add_box(Vector3(0, 1.6, -2.8), Vector3(0.35, 0.35, 3.6), body_color)
	mb.add_box(Vector3(0, 2.2, -4.4), Vector3(0.1, 1.0, 0.6), Color("c0392b"))
	mb.add_box(Vector3(0, 2.25, 0.3), Vector3(0.4, 0.5, 0.4), dark)
	for sx in [-0.8, 0.8]:
		mb.add_box(Vector3(sx, 0.12, 0.3), Vector3(0.1, 0.1, 3.2), dark)
		mb.add_box(Vector3(sx, 0.35, 0.9), Vector3(0.08, 0.45, 0.08), dark)
		mb.add_box(Vector3(sx, 0.35, -0.3), Vector3(0.08, 0.45, 0.08), dark)
	mb.add_box(Vector3(0, 1.3, 0.3), Vector3(2.04, 0.18, 3.04), Color("c0392b"))
	var mi := MeshInstance3D.new()
	mi.mesh = mb.build(MB.vc_material())
	_visual.add_child(mi)
	_rotor = Node3D.new()
	_rotor.position = Vector3(0, 2.55, 0.3)
	_visual.add_child(_rotor)
	var rb := MB.new()
	rb.add_box(Vector3.ZERO, Vector3(9.0, 0.06, 0.3), dark)
	rb.add_box(Vector3.ZERO, Vector3(0.3, 0.06, 9.0), dark)
	var rm := MeshInstance3D.new()
	rm.mesh = rb.build(MB.vc_material())
	_rotor.add_child(rm)
	_tail = Node3D.new()
	_tail.position = Vector3(0.12, 2.2, -4.4)
	_visual.add_child(_tail)
	var tb := MB.new()
	tb.add_box(Vector3.ZERO, Vector3(0.04, 1.4, 0.18), dark)
	var tm := MeshInstance3D.new()
	tm.mesh = tb.build(MB.vc_material())
	_tail.add_child(tm)


func forward_speed() -> float:
	return velocity.dot(global_basis.z)


func seat_transform() -> Transform3D:
	return global_transform


func _physics_process(delta: float) -> void:
	var flying := driver != null
	_spin = lerpf(_spin, 1.0 if flying else 0.0, delta * 0.6)
	_rotor.rotation.y += _spin * 22.0 * delta
	_tail.rotation.x += _spin * 30.0 * delta
	var fwd := global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	if flying and _spin > 0.5:
		rotation.y -= steer_in * TURN * delta
		var target := fwd * throttle * MAX_SPEED
		velocity.x = move_toward(velocity.x, target.x, 14.0 * delta)
		velocity.z = move_toward(velocity.z, target.z, 14.0 * delta)
		var vy := lift * CLIMB
		if is_on_floor() and lift <= 0.0:
			vy = 0.0
			velocity.x = move_toward(velocity.x, 0.0, 20.0 * delta)
			velocity.z = move_toward(velocity.z, 0.0, 20.0 * delta)
		velocity.y = move_toward(velocity.y, vy, 12.0 * delta)
	else:
		velocity.x = move_toward(velocity.x, 0.0, (20.0 if is_on_floor() else 2.0) * delta)
		velocity.z = move_toward(velocity.z, 0.0, (20.0 if is_on_floor() else 2.0) * delta)
		velocity.y -= GRAVITY * delta
	move_and_slide()
	# Lean the body with speed and turning for a sense of flight.
	var fs := forward_speed()
	_visual.rotation.x = lerpf(_visual.rotation.x, clampf(fs / MAX_SPEED, -1.0, 1.0) * 0.22, 1.0 - exp(-4.0 * delta))
	_visual.rotation.z = lerpf(_visual.rotation.z, steer_in * 0.2 * clampf(absf(fs) / 10.0, 0.0, 1.0), 1.0 - exp(-4.0 * delta))
