extends Node
var main
var f := 0
func _process(_d):
	f += 1
	if f != 30:
		return
	var tr = main.traffic
	print("nav nodes=", tr.nodes.size())
	var p: Vector3 = main.player.global_position
	var t0 := Time.get_ticks_usec()
	for i in 20:
		tr._spawn(p)
	print("traffic _spawn avg ms=", (Time.get_ticks_usec() - t0) / 20000.0)
	var t1 := Time.get_ticks_usec()
	for i in 20:
		var c = tr.CAR.new()
		c.vtype = "sedan"
		main.add_child(c)
		c.queue_free()
	print("car new+ready avg ms=", (Time.get_ticks_usec() - t1) / 20000.0)
	var t2 := Time.get_ticks_usec()
	for i in 20:
		var h = preload("res://scripts/humanoid.gd").new()
		add_child(h)
		h.build(main.npcs._look("civ", -1, p))
		h.queue_free()
	print("humanoid build (pooled looks) avg ms=", (Time.get_ticks_usec() - t2) / 20000.0)
	var lk: Dictionary = main.npcs._look("civ", -1, p)
	var H = preload("res://scripts/humanoid.gd")
	var hh = H.new()
	add_child(hh)
	hh.build(lk)
	var t3 := Time.get_ticks_usec()
	for i in 20:
		var h2 = H.new()
		add_child(h2)
		h2.build(lk)
		h2.queue_free()
	print("humanoid build SAME look avg ms=", (Time.get_ticks_usec() - t3) / 20000.0)
	var t4 := Time.get_ticks_usec()
	for i in 20:
		hh._build_mesh(lk, {}) if false else null
	var t5 := Time.get_ticks_usec()
	for i in 200:
		hh.animate(1.0 / 60.0)
	print("humanoid animate avg ms=", (Time.get_ticks_usec() - t5) / 200000.0)
	for i in 25:
		main.npcs._look("civ", -1, p)
	var t6 := Time.get_ticks_usec()
	for i in 20:
		var n = main.npcs.spawn("civ", p + Vector3(randf_range(-20, 20), 0, randf_range(-20, 20)))
		if n: n.queue_free()
	print("npc spawn civ (pool full) avg ms=", (Time.get_ticks_usec() - t6) / 20000.0)
	for m in ["_spawn_civ", "_spawn_one", "_spawn", "spawn_civilian"]:
		if main.npcs.has_method(m):
			print("npc spawn method: ", m)
	get_tree().quit()
