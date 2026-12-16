extends Node
# Drives through the city and out along the east road at 30 m/s and reports
# frame CPU time (avg, p95, worst). Switch systems off to see what they cost:
#   godot --headless --path . -- --tscript=profile_drive [--off=traffic,npcs,wildlife,people,landmarks,audio]
var main
var t := 0.0
var car
var last := 0
var times: PackedFloat32Array = []
var off: Array = []
var start_x := -300.0

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if String(a).begins_with("--off="):
			off = String(a).substr(6).split(",")

func _process(delta: float) -> void:
	t += delta
	if t < 2.0:
		Engine.max_fps = 0
		OS.low_processor_usage_mode = false
		OS.low_processor_usage_mode_sleep_usec = 0
		return
	if car == null:
		_switch_off()
		car = main.story._make_vehicle("sedan", main.player.global_position + Vector3(2, 1, 0))
		main.player._try_enter_vehicle()
		main.sky.set_hour(12.0)
		last = Time.get_ticks_usec()
		return
	var now := Time.get_ticks_usec()
	var ms := (now - last) / 1000.0
	last = now
	var dt := 1.0 / 60.0  # simulated step, independent of how slow the frame was
	var x: float = start_x + times.size() * 30.0 * dt
	car.global_position = Vector3(x, main.terrain.height(x, 6.0) + 0.8, 6.0)
	car.rotation = Vector3(0, PI * 0.5, 0)
	car.linear_velocity = Vector3(30, 0, 0)
	if times.size() > 30:
		times.append(ms)
	else:
		times.append(0.0)
	if times.size() >= 60 * 45:
		var s := Array(times.slice(30))
		s.sort()
		var sum := 0.0
		for v in s:
			sum += v
		var over := 0
		for v in s:
			if v > 33.0:
				over += 1
		print("PROFILE off=%s avg=%.2fms p95=%.2fms worst=%.1fms frames>33ms=%d nodes=%d" % [",".join(off), sum / s.size(), s[int(s.size() * 0.95)], s[-1], over, Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
		get_tree().quit()

func _switch_off() -> void:
	if "traffic" in off:
		main.traffic.count = 0
		main.traffic.set_process(false)
		main.traffic.set_physics_process(false)
		for c in main.traffic.cars:
			if is_instance_valid(c.node):
				c.node.queue_free()
		main.traffic.cars.clear()
	if "npcs" in off:
		main.npcs.set_process(false)
		main.npcs.set_physics_process(false)
		for n in get_tree().get_nodes_in_group("npcs"):
			n.queue_free()
	for sysname in ["wildlife", "people", "landmarks", "audio", "lights", "places", "life", "boards", "party", "story", "jobs"]:
		if sysname in off and sysname in main:
			var sys = main.get(sysname)
			if sys != null:
				sys.process_mode = Node.PROCESS_MODE_DISABLED
