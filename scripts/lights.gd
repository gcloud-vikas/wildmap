# Night lighting: street lamp heads glow everywhere (one MultiMesh for the
# whole island), a few real lights follow the lamps nearest to you, and the
# vehicle you drive gets real headlights. Cheap enough for phones.
extends Node3D

const Glow = preload("res://scripts/glow.gd")
const POOL := 6

var main
var lamps: Array = []          # Vector3 lamp head positions (city + island)
var _mmi: MultiMeshInstance3D
var _pool: Array = []
var _beam: SpotLight3D
var _t := 0.0
var night := 0.0
var max_lights := POOL


func setup() -> void:
	lamps = main.world.lamps.duplicate()
	lamps.append_array(main.terrain.lamps)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var bm := BoxMesh.new()
	bm.size = Vector3(0.7, 0.16, 0.4)
	bm.material = Glow.lamp()
	mm.mesh = bm
	mm.instance_count = lamps.size()
	for i in lamps.size():
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, lamps[i]))
	_mmi = MultiMeshInstance3D.new()
	_mmi.multimesh = mm
	_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mmi)
	for i in POOL:
		var l := OmniLight3D.new()
		l.light_color = Color("ffd98a")
		l.omni_range = 20.0
		l.light_energy = 0.0
		l.shadow_enabled = false
		l.visible = false
		add_child(l)
		_pool.append(l)
	_beam = SpotLight3D.new()
	_beam.light_color = Color("fff4cf")
	_beam.spot_range = 45.0
	_beam.spot_angle = 32.0
	_beam.light_energy = 0.0
	_beam.shadow_enabled = false
	_beam.visible = false
	add_child(_beam)


func _process(delta: float) -> void:
	if main == null or main.world == null:
		return
	var n: float = main.world._bld_mat.get_shader_parameter("night")
	night = clampf((n - 0.25) / 0.5, 0.0, 1.0)
	Glow.set_night(night)
	# Headlights on the vehicle you're driving.
	var pl = main.player
	if night > 0.01 and pl != null and pl.is_driving() and pl.vehicle.vtype != "heli":
		var v = pl.vehicle
		_beam.visible = true
		_beam.light_energy = 4.0 * night
		var f: Vector3 = v.global_basis.z
		_beam.global_transform = Transform3D(Basis.looking_at(f + Vector3.DOWN * 0.18, Vector3.UP), v.global_position + Vector3.UP * 1.0 + f * 2.0)
	else:
		_beam.visible = false
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.5
	if night < 0.01:
		for l in _pool:
			l.visible = false
		return
	# Real light from the lamps nearest the camera.
	var cp: Vector3 = main.cam_rig.cam.global_position
	var near: Array = []
	for p in lamps:
		var d := (p as Vector3).distance_squared_to(cp)
		if d < 3600.0:
			near.append([d, p])
	near.sort_custom(func(a, b): return a[0] < b[0])
	for i in POOL:
		var l: OmniLight3D = _pool[i]
		if i < near.size() and i < max_lights:
			l.visible = true
			l.light_energy = 2.6 * night
			l.global_position = (near[i][1] as Vector3) + Vector3.DOWN * 0.6
		else:
			l.visible = false
