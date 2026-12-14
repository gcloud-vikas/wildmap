# Drive along the east highway and report CPU time per frame.
#   godot --headless --path . -- --perf
extends Node

var main
var t := 0.0
var acc := 0.0
var acc_p := 0.0
var n := 0
var mx := 0.0
var car


func _process(delta: float) -> void:
	t += delta
	if t < 3.0:
		return
	if car == null and t < 3.1:
		var a := OS.get_cmdline_user_args()
		if "--notraffic" in a:
			main.traffic.count = 0
			for c in main.traffic.cars:
				if is_instance_valid(c.node):
					c.node.queue_free()
			main.traffic.cars.clear()
		if "--nonpc" in a:
			main.npcs.set_process(false)
			main.npcs.set_physics_process(false)
	if car == null:
		car = main.story._make_vehicle("sedan", main.player.global_position + Vector3(2, 1, 0))
		main.player._try_enter_vehicle()
		car.global_position = Vector3(300, main.terrain.height(300, 0) + 1.0, 0)
		car.rotation = Vector3(0, PI * 0.5, 0)
		return
	# Hold the car on the highway at 30 m/s heading +x.
	var x: float = car.global_position.x + 30.0 * delta
	car.global_position = Vector3(x, main.terrain.height(x, 0) + 0.8, 0)
	car.linear_velocity = Vector3(30, 0, 0)
	var pt: float = Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	var ph: float = Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	acc += pt
	acc_p += ph
	mx = maxf(mx, pt)
	n += 1
	if n >= 120:
		print("x=%d process avg=%.1fms max=%.1fms physics=%.1fms objs=%d nodes=%d" % [x, acc / n, mx, acc_p / n, Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
		acc = 0.0
		acc_p = 0.0
		mx = 0.0
		n = 0
	if x > 1400.0:
		get_tree().quit()
