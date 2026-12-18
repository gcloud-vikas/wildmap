extends Node
# Swim to the bank and walk out, at many river and coast spots around the
# island. Fails where the player does not get onto dry land, or flips between
# back into the water once out (swim / walk / climb ping-pong).
var main
var f := 0
var spots: Array = []     # [water point, land point]
var si := 0
var st := 0
var t := 0.0
var flips := 0
var last_state := -1
var bad := 0
var bad_list: Array = []
var ok_t := 0.0
var trace := ""
var only := -1


func _physics_process(d):
	f += 1
	if main == null:
		main = get_tree().current_scene
		return
	if f == 5:
		main.menu.home_active = false
		main.exit_menu()
		main.papps.set_airplane(true)
		main.story._t = 9999.0
		_find_spots()
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--only="):
				var xz := a.substr(7).split(",")
				var keep: Array = []
				for sp in spots:
					if Vector2(sp[0].x - float(xz[0]), sp[0].z - float(xz[1])).length() < 5.0:
						keep.append(sp)
				spots = keep
		print("SHORE spots %d" % spots.size())
		return
	if f < 6:
		return
	if si >= spots.size():
		for b in bad_list:
			print("SHORE LIST ", b)
		print("SHORE %d/%d stuck" % [bad, spots.size()])
		print("SHORE: " + ("PASS" if bad == 0 else "FAIL"))
		main.ui.test_move = null
		get_tree().quit()
		return
	var P = main.player
	var w: Vector3 = spots[si][0]
	var l: Vector3 = spots[si][1]
	if st == 0:
		main.terrain.ensure_loaded(w)
		main.terrain.ensure_loaded(l)
		st = 1
		t = 0.0
		return
	if st == 1:
		t += d
		if t < 0.3:
			return
		P.global_position = Vector3(w.x, main.terrain.SEA - 1.35, w.z)
		P.velocity = Vector3.ZERO
		P._start_swim()
		st = 2
		t = 0.0
		flips = 0
		trace = ""
		last_state = P.state
		ok_t = 0.0
		return
	# Head for the land point.
	var to: Vector3 = l - P.global_position
	to.y = 0
	main.cam_rig.yaw = atan2(-to.x, -to.z)
	main.ui.test_move = Vector2(0, 1) if to.length() > 1.0 else Vector2.ZERO
	if P.state != last_state:
		if P.state == P.SWIM:
			flips += 1          # fell back into the water after getting out
		last_state = P.state
		if trace.length() < 400:
			trace += " %d@%.1f(y%.2f)" % [P.state, t, P.global_position.y]
	t += d
	var gp: Vector3 = P.global_position
	var dry: bool = P.state == P.NORMAL and gp.y > main.terrain.SEA - 0.4 and not main.terrain.is_water(gp.x, gp.z)
	ok_t = ok_t + d if dry else 0.0
	if ok_t > 1.0 or t > 25.0:
		# still climbing a tall cliff face steadily counts too (not stuck)
		var good: bool = (ok_t > 1.0 or (P.state == P.CLIMB and gp.y > main.terrain.SEA + 3.0)) and flips <= 1
		if not good:
			bad += 1
			bad_list.append("at (%.0f, %.0f) -> (%.0f, %.0f): state %d, y %.2f, flips %d, ground %.2f, slope n.y %.2f" % [w.x, w.z, l.x, l.z, P.state, gp.y, flips, main.terrain.height(gp.x, gp.z), _ny(gp)] + trace)
		main.ui.test_move = null
		si += 1
		st = 0


func _ny(p: Vector3) -> float:
	var T = main.terrain
	var e := 1.0
	var n := Vector3(T.height(p.x - e, p.z) - T.height(p.x + e, p.z), 2.0 * e, T.height(p.x, p.z - e) - T.height(p.x, p.z + e))
	return n.normalized().y


func _find_spots() -> void:
	var T = main.terrain
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var tries := 0
	while spots.size() < 70 and tries < 40000:
		tries += 1
		var x := rng.randf_range(-4200.0, 4200.0)
		var z := rng.randf_range(-4200.0, 4200.0)
		if absf(x) < T.city_half + 50.0 and absf(z) < T.city_half + 50.0:
			continue
		if T.height(x, z) > T.SEA - 2.0:
			continue
		# nearest land in 8 directions within 30 m
		var best = null
		var bd := 1e9
		for k in 16:
			var a := k * TAU / 16.0
			var dv := Vector2(cos(a), sin(a))
			for r in range(2, 31):
				var q := Vector2(x, z) + dv * r
				if T.height(q.x, q.y) > T.SEA + 0.4:
					if r < bd:
						bd = r
						best = Vector3(q.x, 0, q.y) + Vector3(dv.x, 0, dv.y) * 4.0
					break
		if best == null or bd < 6:
			continue
		if T.on_road(best.x, best.z):
			continue
		var far := true
		for s in spots:
			if Vector2(s[0].x - x, s[0].z - z).length() < 300.0:
				far = false
				break
		if far:
			spots.append([Vector3(x, 0, z), best])
