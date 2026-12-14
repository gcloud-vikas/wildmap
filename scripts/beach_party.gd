# Night beach party at Sunny Bay: a bonfire, coloured lights and people
# dancing from 8pm to 2am. Walk up to the fire to dance (and slow dance with
# your partner if they came with you).
extends Node3D

const Humanoid = preload("res://scripts/humanoid.gd")
const MB = preload("res://scripts/mesh_builder.gd")

var main
var spot := Vector3.ZERO
var _built := false
var _dancers: Array = []
var _fire: OmniLight3D
var _flames: MeshInstance3D
var _t := 0.0


func setup() -> void:
	var a = main.story.anchor("beach:Sunny Bay")
	if a is Vector3:
		spot = a + Vector3(0, 0, 0)


func is_on() -> bool:
	var h: float = main.sky.hour
	return spot != Vector3.ZERO and (h >= 20.0 or h < 2.0)


func near_fire() -> bool:
	return _built and main.player.global_position.distance_to(spot) < 6.0 and not main.player.is_driving()


func context_label() -> String:
	return "DANCE" if near_fire() else ""


func activate() -> bool:
	if not near_fire():
		return false
	main.interiors._dance_menu()
	return true


func _process(delta: float) -> void:
	if main == null or main.player == null or spot == Vector3.ZERO:
		return
	_t -= delta
	if _built:
		for d in _dancers:
			if is_instance_valid(d):
				d.animate(delta)
		if _fire != null:
			_fire.light_energy = 2.4 + sin(Time.get_ticks_msec() * 0.013) * 0.5 + randf() * 0.3
			_flames.scale.y = 1.0 + sin(Time.get_ticks_msec() * 0.02) * 0.15
	if _t > 0.0:
		return
	_t = 1.0
	var want: bool = is_on() and main.player.global_position.distance_to(spot) < 150.0 and not main.interiors.inside()
	if want and not _built:
		_build()
	elif not want and _built:
		_clear()
	if _built:
		# Keep the music going: dancers change moves now and then.
		for d in _dancers:
			if is_instance_valid(d) and randf() < 0.15:
				d.play(["dance1", "dance2", "dance3"][randi() % 3], 30.0)


func _build() -> void:
	_built = true
	global_position = main.people._ground(spot)
	spot = global_position
	var mb := MB.new()
	for i in 6:
		var a := TAU * i / 6.0
		mb.add_box(Vector3(cos(a) * 0.35, 0.15, sin(a) * 0.35), Vector3(0.9, 0.14, 0.14), Color("5d4037"), Basis(Vector3.UP, -a))
	for i in 8:
		var a := TAU * i / 8.0
		mb.add_box(Vector3(cos(a) * 0.9, 0.1, sin(a) * 0.9), Vector3(0.25, 0.2, 0.25), Color("757575"))
	var logs := MeshInstance3D.new()
	logs.mesh = mb.build(MB.vc_material())
	add_child(logs)
	var fm := MB.new()
	fm.add_box(Vector3(0, 0.55, 0), Vector3(0.5, 0.8, 0.5), Color("ff9800"))
	fm.add_box(Vector3(0, 0.75, 0), Vector3(0.3, 0.9, 0.3), Color("ffeb3b"), Basis(Vector3.UP, 0.7))
	var fmat := MB.vc_material()
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flames = MeshInstance3D.new()
	_flames.mesh = fm.build(fmat)
	add_child(_flames)
	_fire = OmniLight3D.new()
	_fire.light_color = Color("ffb74d")
	_fire.omni_range = 14.0
	_fire.position = Vector3(0, 1.2, 0)
	add_child(_fire)
	# A ring of coloured party lights on poles.
	var cols := [Color("e91e63"), Color("00bcd4"), Color("ffeb3b"), Color("7c4dff")]
	var pm := MB.new()
	for i in 4:
		var a := TAU * i / 4.0 + 0.4
		var p := Vector3(cos(a) * 9.0, 0, sin(a) * 9.0)
		pm.add_box(p + Vector3(0, 1.6, 0), Vector3(0.1, 3.2, 0.1), Color("424242"))
		pm.add_box(p + Vector3(0, 3.3, 0), Vector3(0.35, 0.35, 0.35), cols[i])
		var l := OmniLight3D.new()
		l.light_color = cols[i]
		l.light_energy = 1.6
		l.omni_range = 9.0
		l.position = p + Vector3(0, 3.0, 0)
		add_child(l)
	var poles := MeshInstance3D.new()
	var pmat := MB.vc_material()
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	poles.mesh = pm.build(pmat)
	add_child(poles)
	var lbl := Label3D.new()
	lbl.text = "BEACH PARTY"
	lbl.font_size = 64
	lbl.pixel_size = 0.01
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.modulate = Color("ff80ab")
	lbl.outline_size = 10
	lbl.position = Vector3(0, 4.2, 0)
	add_child(lbl)
	# Dancers.
	var n: int = [6, 9, 12][clampi(main.settings.quality, 0, 2)]
	for i in n:
		var a := TAU * i / n + randf() * 0.3
		var r := randf_range(3.0, 7.0)
		var hm = Humanoid.new()
		add_child(hm)
		var look: Dictionary = main.npcs._look("civ", -1, spot)
		if randf() < 0.5:
			look["top"] = 8 if look.get("female", false) else 6
		hm.build(look)
		hm.global_position = main.people._ground(spot + Vector3(cos(a) * r, 0, sin(a) * r))
		hm.rotation.y = atan2(cos(a), sin(a)) + PI * 0.5
		hm.play(["dance1", "dance2", "dance3"][i % 3], 30.0)
		_dancers.append(hm)


func _clear() -> void:
	_built = false
	_dancers.clear()
	_fire = null
	_flames = null
	for c in get_children():
		c.queue_free()
