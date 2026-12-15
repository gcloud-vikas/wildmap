# Boats you rent at the Island Marina: a jet ski and a speedboat. They ride on
# the sea (and big rivers), bob on the waves, bump to a stop on the beach,
# and turn you back at the edge of the open ocean.
extends CharacterBody3D

const MB = preload("res://scripts/mesh_builder.gd")

var vtype := "jetski"
var rare_id := ""
var is_bike := false
var is_open := true
var body_color := Color("e53935")
var driver = null
var throttle := 0.0
var steer_in := 0.0
var handbrake := false
var main

var linear_velocity: Vector3:
	get:
		return velocity

var _visual: Node3D
var _spd := 0.0
var _t := 0.0
var _snd: AudioStreamPlayer3D
var _warn_t := 0.0
var _spray: CPUParticles3D

const SPECS := {
	"jetski": {"name": "Jet ski", "top": 24.0, "acc": 9.0, "turn": 1.9, "size": Vector3(1.1, 0.6, 3.0)},
	"speedboat": {"name": "Speedboat", "top": 30.0, "acc": 7.0, "turn": 1.2, "size": Vector3(2.4, 0.9, 6.5)},
}


func _ready() -> void:
	add_to_group("vehicles")
	var sp: Dictionary = SPECS[vtype]
	var sz: Vector3 = sp.size
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(sz.x, 1.0, sz.z)
	cs.shape = b
	cs.position = Vector3(0, 0.5, 0)
	add_child(cs)
	collision_mask = 1
	_visual = Node3D.new()
	add_child(_visual)
	var mb := MB.new()
	var white := Color("fafafa")
	if vtype == "jetski":
		mb.add_box(Vector3(0, 0.25, 0), Vector3(sz.x, 0.5, sz.z), body_color)
		mb.add_box(Vector3(0, 0.25, sz.z * 0.5 + 0.2), Vector3(sz.x * 0.6, 0.4, 0.5), body_color)
		mb.add_box(Vector3(0, 0.6, -0.2), Vector3(0.5, 0.2, 1.3), Color("212121"))
		mb.add_box(Vector3(0, 0.85, 0.75), Vector3(0.7, 0.12, 0.12), Color("212121"))
		mb.add_box(Vector3(0, 0.62, 0.75), Vector3(0.12, 0.4, 0.12), Color("424242"))
		mb.add_box(Vector3(0, 0.05, 0), Vector3(sz.x + 0.04, 0.1, sz.z + 0.04), white)
	else:
		mb.add_box(Vector3(0, 0.35, 0), Vector3(sz.x, 0.7, sz.z), white)
		mb.add_box(Vector3(0, 0.35, sz.z * 0.5 + 0.5), Vector3(sz.x * 0.55, 0.6, 1.0), white)
		mb.add_box(Vector3(0, 0.36, 0), Vector3(sz.x + 0.04, 0.16, sz.z + 0.04), body_color)
		mb.add_box(Vector3(0, 0.72, 0), Vector3(sz.x - 0.3, 0.06, sz.z - 0.6), Color("8d6e63"))
		mb.add_box(Vector3(0, 1.05, 1.0), Vector3(sz.x - 0.4, 0.6, 0.08), Color(0.6, 0.8, 1.0))
		mb.add_box(Vector3(0.45, 0.95, 0.4), Vector3(0.5, 0.45, 0.5), Color("37474f"))
		mb.add_box(Vector3(-0.45, 0.95, 0.4), Vector3(0.5, 0.45, 0.5), Color("37474f"))
		mb.add_box(Vector3(0, 0.95, -2.2), Vector3(sz.x - 0.4, 0.45, 0.6), Color("37474f"))
		mb.add_box(Vector3(0, 0.55, -sz.z * 0.5 - 0.25), Vector3(0.5, 0.8, 0.4), Color("212121"))
	var mi := MeshInstance3D.new()
	mi.mesh = mb.build(MB.vc_material())
	_visual.add_child(mi)
	_spray = CPUParticles3D.new()
	_spray.amount = 30
	_spray.lifetime = 0.6
	_spray.emitting = false
	_spray.position = Vector3(0, 0.2, -sz.z * 0.5)
	_spray.direction = Vector3(0, 1, -1)
	_spray.spread = 25.0
	_spray.initial_velocity_min = 3.0
	_spray.initial_velocity_max = 6.0
	var q := SphereMesh.new()
	q.radius = 0.12
	q.height = 0.24
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1, 1, 1, 0.7)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	q.material = m
	_spray.mesh = q
	add_child(_spray)
	_snd = AudioStreamPlayer3D.new()
	_snd.unit_size = 8.0
	_snd.max_distance = 80.0
	add_child(_snd)


func forward_speed() -> float:
	return _spd


func seat_transform(passenger := false) -> Transform3D:
	var z := -0.2 if vtype == "jetski" else 0.4
	var x := 0.0 if vtype == "jetski" else (0.45 if not passenger else -0.45)
	var y := 0.55 if vtype == "jetski" else 0.72
	if passenger and vtype == "jetski":
		z = -0.85
	return global_transform * Transform3D(Basis(Vector3.UP, PI), Vector3(x, y - 0.5, z))


func _physics_process(delta: float) -> void:
	_t += delta
	var sp: Dictionary = SPECS[vtype]
	var T = main.terrain if main != null else null
	var sea: float = T.SEA if T != null else -3.0
	var driving: bool = driver != null
	var want: float = throttle * sp.top if driving else 0.0
	if want < 0.0:
		want *= 0.35
	_spd = move_toward(_spd, want, (sp.acc if absf(want) > absf(_spd) else sp.acc * 1.4) * delta)
	if driving:
		rotation.y -= steer_in * sp.turn * delta * clampf(absf(_spd) / 6.0, 0.25, 1.0) * signf(_spd if absf(_spd) > 0.5 else 1.0)
	var fwd := global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var p := global_position
	# Bump to a stop where the water gets too shallow (the beach).
	if T != null:
		var ahead: Vector3 = p + fwd * (signf(_spd) * 3.5)
		if T.height(ahead.x, ahead.z) > sea - 0.4:
			_spd = move_toward(_spd, 0.0, 30.0 * delta)
			if absf(_spd) < 2.0 and T.height(ahead.x, ahead.z) > sea - 0.4:
				_spd = 0.0
		var lim: float = T.HALF + 350.0
		if absf(p.x) > lim or absf(p.z) > lim:
			var back := -Vector3(p.x, 0, p.z).normalized()
			if fwd.dot(back) < 0.3:
				_spd = minf(_spd, 6.0)
				_warn_t -= delta
				if _warn_t <= 0.0 and driving and main.ui != null:
					_warn_t = 6.0
					main.ui.toast("Open ocean ahead - turn back to the island")
	velocity = fwd * _spd
	velocity.y = 0.0
	# Float on the waves.
	var bob := sin(_t * 1.7 + p.x * 0.05) * 0.12
	var lift := clampf(absf(_spd) / sp.top, 0.0, 1.0)
	global_position.y = lerpf(global_position.y, sea - 0.05 + bob + lift * 0.15, 1.0 - exp(-6.0 * delta))
	move_and_slide()
	_visual.rotation.x = lerpf(_visual.rotation.x, -lift * 0.09 + sin(_t * 2.3) * 0.03, 1.0 - exp(-5.0 * delta))
	_visual.rotation.z = lerpf(_visual.rotation.z, (steer_in * 0.25 * lift if driving else 0.0) + sin(_t * 1.3) * 0.03, 1.0 - exp(-4.0 * delta))
	_spray.emitting = absf(_spd) > 6.0
	# Engine sound.
	if main != null and main.audio != null and main.audio.ready_ok and main.audio.streams.has("engine_bike"):
		if driving and not _snd.playing:
			_snd.stream = main.audio.streams.engine_bike
			_snd.play()
		elif not driving and _snd.playing:
			_snd.stop()
		_snd.pitch_scale = 0.7 + lift * 0.9
		_snd.volume_db = -14.0 + lift * 6.0
