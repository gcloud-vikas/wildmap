# Speed + full steering: does the vehicle stay on its wheels?   -- --flip
extends Node
var main
var t := 0.0
var types := ["sedan", "sports", "bus", "dirtbike", "bike"]
var i := -1
var car
var min_up := 1.0
var max_v := 0.0
func _physics_process(delta: float) -> void:
	t += delta
	if t < 3.0:
		main.traffic.count = 0
		for c in main.traffic.cars:
			if is_instance_valid(c.node):
				c.node.queue_free()
		main.traffic.cars.clear()
		main.npcs.set_physics_process(false)
		return
	if car == null or t > 11.0:
		if car != null:
			print("FLIP %s min_up=%.2f top_speed=%.1f %s" % [types[i], min_up, max_v, "FLIPPED" if min_up < 0.3 else "ok"])
			main.player._exit_vehicle()
			car.queue_free()
		i += 1
		if i >= types.size():
			get_tree().quit()
			return
		t = 3.0
		min_up = 1.0
		max_v = 0.0
		var x := 600.0
		for a in OS.get_cmdline_user_args():
			if String(a).begins_with("--fx="):
				x = float(String(a).substr(5))
		main.teleport(Vector3(x, main.terrain.ground_height(x, 0) + 1.0, 4))
		car = main.story._make_vehicle(types[i], Vector3(x, main.terrain.ground_height(x, 0) + 1.0, 0))
		car.rotation.y = PI * 0.5
		main.player.global_position = car.global_position + Vector3(0, 0, 2)
		main.player._try_enter_vehicle()
		return
	var ui = main.ui
	ui.test_move = Vector2(0, 1) if t < 7.0 else Vector2(1, 1)
	if car.global_basis.y.y < min_up - 0.001 and car.global_basis.y.y < 0.6:
		print("  dip %.2f at t=%.1f pos=%s on_road=%s" % [car.global_basis.y.y, t, car.global_position.snapped(Vector3.ONE), main.terrain.on_road(car.global_position.x, car.global_position.z) if main.terrain.has_method("on_road") else "?"])
	if types[i] == "sports" and "--flipdbg" in OS.get_cmdline_user_args() and int(t * 60) % 15 == 0 and t > 6.8:
		print("  t=%.2f spd=%.1f fwd=%.1f steer=%.3f yaw=%.3f want=%.3f up=%.2f slip=%.2f" % [t, car.linear_velocity.length(), car.forward_speed(), car.steering, car.angular_velocity.dot(car.global_basis.y), car.forward_speed() * tan(car.steering) / 2.6, car.global_basis.y.y, car.linear_velocity.dot(car.global_basis.x)])
	min_up = minf(min_up, car.global_basis.y.y)
	max_v = maxf(max_v, car.linear_velocity.length())
