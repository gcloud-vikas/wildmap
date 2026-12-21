extends Node
# Memory leak check: carry the player round a big loop at driving speed for a
# while (chunks stream in and out again and again) and print memory every 20 s.
# Memory should level off. env MIN (minutes, default 5), SPD (m/s, default 50),
# CAR=sports: carry a car along the road where memory climbed on the phone (fast
# driving, with the look-ahead). Watch the process RSS from outside (ps).
#   godot --path . -- --tscript=leak_drive
var main
var t := 0.0
var ang := 0.0
var last := 0.0

func _physics_process(delta: float) -> void:
	if main == null or main.player == null:
		return
	t += delta
	if t < 3.0:
		return
	if OS.get_environment("CAR") != "":
		_drive(delta)
		return
	var spd := float(OS.get_environment("SPD")) if OS.get_environment("SPD") != "" else 50.0
	var r := 1400.0
	ang += spd * delta / r
	var x := cos(ang) * r + 300.0
	var z := sin(ang) * r + 300.0
	main.player.global_position = Vector3(x, main.terrain.height(x, z) + 1.5, z)
	main.player.velocity = Vector3.ZERO
	if t - last > 20.0:
		last = t
		print("LEAK t=%d rss=%dMB lap=%.2f %s res=%d mesh=%d" % [t, _rss(), ang / TAU, main.diag.heartbeat(),
			Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
			Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)])
	var mins := float(OS.get_environment("MIN")) if OS.get_environment("MIN") != "" else 5.0
	if t > mins * 60.0:
		get_tree().quit()


# CAR=sedan: really drive (full throttle, gentle weaving) instead of carrying.
var _tried := false
var _n_enter := 0
func _drive(delta: float) -> void:
	var p = main.player
	if not p.is_driving():
		if t < 8.0:
			return
		if not _tried:
			_tried = true
			main.spawn_vehicle(OS.get_environment("CAR"))
		elif main._spawned_cars.size() > 0 and is_instance_valid(main._spawned_cars.back()):
			p.global_position = main._spawned_cars.back().global_position + Vector3(1.5, 0, 0)
		if _tried and p._try_enter_vehicle():
			_n_enter += 1
			if _n_enter < 4:
				print("LEAK entered ", p.vehicle.vtype)

		if t > 30.0 and not p.is_driving():
			print("LEAK could not enter")
			get_tree().quit()
		return
	# carry the car round the loop at driving speed, facing and moving forward
	var v = p.vehicle
	var spd := float(OS.get_environment("SPD")) if OS.get_environment("SPD") != "" else 50.0
	# ping-pong along the road Vikas drove when memory climbed on his phone
	var A := Vector3(395, 0, 580)
	var B := Vector3(888, 0, 1347)
	var L := A.distance_to(B)
	ang += spd * delta
	var u := fposmod(ang, 2.0 * L)
	var f := u / L if u < L else 2.0 - u / L
	var x := lerpf(A.x, B.x, f)
	var z := lerpf(A.z, B.z, f)
	var dir := (B - A).normalized() * (1.0 if u < L else -1.0)
	v.global_transform = Transform3D(Basis.looking_at(-dir, Vector3.UP), Vector3(x, main.terrain.height(x, z) + 0.8, z))
	v.linear_velocity = dir * spd
	if t - last > 20.0:
		last = t
		print("LEAK t=%d %s res=%d spd=%.0f" % [t, main.diag.heartbeat(), Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT), v.linear_velocity.length()])
	var mins := float(OS.get_environment("MIN")) if OS.get_environment("MIN") != "" else 5.0
	if t > mins * 60.0:
		get_tree().quit()


static func _rss() -> int:
	var f := FileAccess.open("/proc/self/status", FileAccess.READ)
	if f == null:
		return -1
	for l in f.get_as_text().split("\n"):
		if l.begins_with("VmRSS:"):
			return int(l.split(":")[1].strip_edges().split(" ")[0]) / 1024
	return -1
