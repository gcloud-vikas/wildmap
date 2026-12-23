extends Node
# Auto drive check on its own (the suite's flaky one): logs the distance left each
# second for 14 s. Run a few times: godot --headless --path . -- --tscript=autodrive_probe
var main
var f := 0
var t0 := 0.0
var car
var d0 := 0.0
var last := -1


func _process(_d: float) -> void:
	f += 1
	if f < 40:
		return
	var p = main.player
	if f == 40:
		main.dialog.close()
		main.cheats["autodrive"] = true
		main.teleport(main.world.spawn_point)
		car = main.story._make_vehicle("sedan", main.world.spawn_point + Vector3(0, 1, 3))
		car.rotation.y = float(OS.get_environment("YAW")) if OS.get_environment("YAW") != "" else car.rotation.y
		p.global_position = car.global_position + Vector3(1.6, 0, 0)
		main.nav.set_destination(main.world.spawn_point + Vector3(300, 0, 250))
		t0 = Time.get_ticks_msec() / 1000.0
		return
	var t: float = Time.get_ticks_msec() / 1000.0 - t0
	if last < 0 and t > 0.8:
		p._try_enter_vehicle()
		p.set_auto(true)
		d0 = main.nav.distance_left()
		last = 0
		print("AUTOPROBE start d=%d pos=%s" % [d0, p.global_position])
		return
	if last >= 0 and t > 5.5 and t < 8.0 and OS.get_environment("FINE") != "":
		var vv = p.vehicle
		print("AUTOFINE t=%.2f st=%d veh=%s vpos=%s vvel=%s ppos=%s" % [t, p.state, vv != null and is_instance_valid(vv), vv.global_position.round() if vv != null and is_instance_valid(vv) else "-", vv.linear_velocity.round() if vv != null and is_instance_valid(vv) else "-", p.global_position.round()])
	if last >= 0 and int(t) > last:
		last = int(t)
		var v: Vector3 = p.vehicle.linear_velocity if p.vehicle != null else Vector3.ZERO
		print("AUTOPROBE t=%d d=%d auto=%s speed=%.1f pos=%s" % [last, main.nav.distance_left(), p.auto, v.length(), p.global_position.round()])
	if t > 14.0:
		print("AUTOPROBE end %d -> %d" % [d0, main.nav.distance_left()])
		get_tree().quit()
