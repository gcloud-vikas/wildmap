extends Node
# Per-system CPU time while driving (each system's _process/_physics_process is
# called from here with a timer around it). Run with --fixed-fps 60:
#   godot --headless --fixed-fps 60 --path . -- --tscript=profile_sys
var main
var t := 0.0
var car
var frames := 0
var cost := {}
var peak := {}
var spikes := {}
var systems := {}
var groups := ["npcs", "vehicles"]
var x0 := -300.0

func _process(delta: float) -> void:
	t += delta
	if t < 6.0:
		return
	if car == null:
		car = main.story._make_vehicle("sedan", main.player.global_position + Vector3(2, 1, 0))
		main.player._try_enter_vehicle()
		main.sky.set_hour(12.0)
		for n in ["npcs", "traffic", "wildlife", "people", "landmarks", "audio", "lights", "places", "life", "boards", "party", "story", "jobs", "terrain", "water", "sky", "nav", "ui", "phone", "papps", "weekend", "collection", "player", "cam_rig", "net", "diag", "interiors", "cutscene", "boats_mgr"]:
			if n in main and main.get(n) is Node:
				systems[n] = main.get(n)
		for n in systems:
			systems[n].process_mode = Node.PROCESS_MODE_DISABLED
		return
	var dt := 1.0 / 60.0
	var x: float = x0 + frames * 30.0 * dt
	car.global_position = Vector3(x, main.terrain.height(x, 6.0) + 0.8, 6.0)
	car.rotation = Vector3(0, PI * 0.5, 0)
	car.linear_velocity = Vector3(30, 0, 0)
	for n in systems:
		var s: Node = systems[n]
		if not is_instance_valid(s):
			continue
		var t0 := Time.get_ticks_usec()
		if s.has_method("_physics_process"):
			s._physics_process(dt)
		if s.has_method("_process"):
			s._process(dt)
		var us := Time.get_ticks_usec() - t0
		cost[n] = cost.get(n, 0) + us
		peak[n] = maxi(peak.get(n, 0), us)
		if us > 2000:
			spikes[n] = spikes.get(n, 0) + 1
	for g in groups:
		var t1 := Time.get_ticks_usec()
		for node in get_tree().get_nodes_in_group(g):
			if node == car or node == main.player:
				continue
			node.process_mode = Node.PROCESS_MODE_DISABLED
			if node.has_method("_physics_process"):
				node._physics_process(dt)
			if node.has_method("_process"):
				node._process(dt)
		var ug := Time.get_ticks_usec() - t1
		cost["group:" + g] = cost.get("group:" + g, 0) + ug
		peak["group:" + g] = maxi(peak.get("group:" + g, 0), ug)
		if ug > 2000:
			spikes["group:" + g] = spikes.get("group:" + g, 0) + 1
	frames += 1
	if frames >= 60 * 40:
		var rows := []
		var total := 0.0
		for k in cost:
			rows.append([cost[k] / 1000.0 / frames, k])
			total += cost[k] / 1000.0 / frames
		rows.sort()
		rows.reverse()
		for r in rows.slice(0, 16):
			print("SYS %-16s %.3f ms/frame  worst %.1f ms  frames>2ms %d" % [r[1], r[0], peak[r[1]] / 1000.0, spikes.get(r[1], 0)])
		print("SYS total %.2f ms/frame (npcs=%d)" % [total, get_tree().get_nodes_in_group("npcs").size()])
		get_tree().quit()
