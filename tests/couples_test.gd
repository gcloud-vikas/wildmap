extends Node
# Street couples: never spawn or walk on roads; solid (you can't walk
# through); a punch makes them run off (and calls the police).
var main
var f := 0
var ok := true
var on_road := 0
var samples := 0
func _check(what: String, c: bool) -> void:
	print("CPL %s %s" % ["ok  " if c else "FAIL", what])
	ok = ok and c
func _process(_d):
	f += 1
	if main == null:
		main = get_tree().current_scene
		return
	var L = main.landmarks
	if f == 5:
		main.menu.home_active = false
		main.exit_menu()
		main.papps.set_airplane(true)
		main.story._t = 9999.0
		main.sky.set_hour(17.0)
		main.npcs.set_wanted(0)
		# couples stroll in the park by the start: begin there whatever the saved game says
		main.player.global_position = main.world.spawn_point + Vector3.UP * 0.5
	if f > 5 and f < 3000 and L.couples.size() < 2:
		L._cpl_t = 0.0
	if f > 10 and f % 10 == 0:
		for c in L.couples:
			for n in [c.a, c.b]:
				if is_instance_valid(n):
					samples += 1
					if L._road_here(n.global_position):
						on_road += 1
	if f == 3000:
		_check("couples appeared (%d)" % L.couples.size(), L.couples.size() > 0)
		_check("never on a road (%d of %d samples)" % [on_road, samples], on_road == 0 and samples > 50)
		var c = L.couples[0]
		_check("each has a solid body", c.bodies.size() == 2 and c.bodies[0].is_in_group("damageable"))
		set_meta("c0", c)
	if f > 3000 and f < 3060 and not has_meta("c"):
		var c = get_meta("c0")
		var body: Node3D = c.bodies[0]
		var tgt: Vector3 = body.global_position
		main.player.global_position = Vector3(tgt.x + 0.9, tgt.y - 0.9 + 0.1, tgt.z)
		var fwd := Vector3(-1, 0, 0)
		var hit = preload("res://scripts/weapons.gd").melee(main.player, fwd, "fist")
		if hit != null:
			main.npcs.on_player_attack(hit)
			print("CPL hit: ", hit, " is body: ", hit in c.bodies)
		if f == 3059 or c.act == "flee":
			_check("a punch reaches them", c.act == "flee")
			_check("they run off", c.act == "flee")
			_check("police are called", main.npcs.wanted >= 1)
			set_meta("c", c)
	if f == 3700:
		var c = get_meta("c0")
		_check("then they're gone", not (c in L.couples))
		main.npcs.set_wanted(0)
		print("CPL: ", "PASS" if ok else "FAIL")
		get_tree().quit()
