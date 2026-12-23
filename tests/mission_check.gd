extends Node
# Checks every mission step that uses a place: the spot the game will use
# must be reachable (not inside a building, not in water unless swimming),
# and vehicles must have room on a road.
var main
var f := 0
var bad: Array = []
var n := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func _clear(p: Vector3, shape: Shape3D, xf: Transform3D) -> String:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = xf
	q.collision_mask = 1
	q.exclude = [main.player.get_rid()]
	var hits := get_viewport().get_world_3d().direct_space_state.intersect_shape(q, 8)
	for h in hits:
		var c = h.collider
		if c is Node and (c.is_in_group("terrain") or c.is_in_group("vehicles") or c.is_in_group("damageable")):
			continue
		if c is Node:
			var par: Node = c.get_parent()
			var sc := ""
			for n in [c, par, par.get_parent() if par else null]:
				if n != null and n.get_script() != null:
					sc = n.get_script().resource_path.get_file()
					break
			var groups: Array = c.get_groups() + (par.get_groups() if par else [])
			var shp := ""
			for ch in c.get_children():
				if ch is CollisionShape3D and ch.shape is BoxShape3D:
					shp = str((ch.shape as BoxShape3D).size)
			return "%s %s [%s %s %s]" % [c.name, par.name if par else "", sc, groups, shp]
		return "?"
	return ""

func _check(mid: String, step: Array, kind: String, p) -> void:
	if p == null:
		bad.append("%s %s: no place" % [mid, step[0]])
		return
	var S = main.story
	var spot: Vector3
	var yaw := 0.0
	if "--raw" in OS.get_cmdline_user_args():
		spot = p
		if not S._in_city(p):
			spot.y = main.terrain.ground_height(p.x, p.z)
	elif kind == "car":
		var vs: Array = S.vehicle_spot(p)
		spot = vs[0]
		yaw = vs[1]
	elif kind == "swim":
		spot = p
	elif step.size() > 1 and step[1] is String and not S._needs_snap(step[1]) and step[0] in ["goto", "escort"]:
		spot = p
	else:
		spot = S.foot_spot(p)
	n += 1
	main.terrain.ensure_loaded(spot)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var T = main.terrain
	if kind != "swim" and not S._in_city(spot) and T.is_water(spot.x, spot.z):
		bad.append("%s %s: in water %s" % [mid, step[0], spot])
		return
	var hit := ""
	if kind == "car":
		var b := BoxShape3D.new()
		b.size = Vector3(2.0, 1.1, 4.6)
		hit = _clear(spot, b, Transform3D(Basis(Vector3.UP, yaw), spot + Vector3.UP * 1.05))
		var nr: Array = S.nearest_road(spot, 40.0)
		if nr.is_empty() or float(nr[2]) > 6.0:
			bad.append("%s %s: vehicle spot off-road %s" % [mid, step[0], spot])
	else:
		var c := CapsuleShape3D.new()
		c.radius = 0.35
		c.height = 1.7
		hit = _clear(spot, c, Transform3D(Basis.IDENTITY, spot + Vector3.UP * 1.0))
	# A stash crate sits right on its own spot: that's the thing you walk up to.
	if hit != "" and step.size() > 1 and step[1] is String and String(step[1]).ends_with(":stash"):
		hit = ""
	if hit != "" and "terrain.gd" in hit:
		# A road's solid surface: fine if the spot is on top of it, a real fault
		# if the spot is under it (the item or person would be buried).
		var rq := PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 4.0, spot + Vector3.DOWN * 2.0)
		rq.exclude = [main.player.get_rid()]
		var rh := get_viewport().get_world_3d().direct_space_state.intersect_ray(rq)
		var top: float = (rh.position as Vector3).y if not rh.is_empty() else spot.y
		if top - spot.y > 0.12:
			hit += " (spot %.2f m under the road surface)" % (top - spot.y)
		else:
			hit = ""
	if hit != "":
		bad.append("%s %s: blocked by %s at %s" % [mid, step[0], hit, spot])

func _steps_of(mid: String, steps: Array) -> void:
	var S = main.story
	for st in steps:
		if not (st is Array) or st.is_empty():
			continue
		match String(st[0]):
			"goto", "photo":
				await _check(mid, st, "foot", S.anchor(st[1]))
			"swim":
				await _check(mid, st, "swim", S.anchor(st[1]))
			"drive", "deliver":
				await _check(mid, st, "car", S.anchor(st[1]))
			"car":
				if st[1] != "heli":
					await _check(mid, st, "car", S.anchor(st[2]))
			"escort":
				await _check(mid, st, "foot", S.anchor(st[2]))
			"collect":
				await _check(mid, st, "foot" if not String(st[1]).begins_with("sea:") else "swim", S.anchor(st[1]))
			"fight":
				await _check(mid, st, "foot", S.anchor(st[4]))
			"race":
				for an in st[2]:
					await _check(mid, st, "car" if not (st[1] in ["run", "swim"]) else ("swim" if st[1] == "swim" else "foot"), S.anchor(an))
			"chase", "follow":
				await _check(mid, st, "car", S.anchor(st[2]))
				await _check(mid, st, "car", S.anchor(st[3]))

func _process(_d: float) -> void:
	f += 1
	if f != 5:
		return
	main.story._t = 99999.0
	var S = main.story
	for mid in S.order:
		await _steps_of(mid, S.missions[mid].steps)
	var D = load("res://scripts/story_data.gd")
	var rng := RandomNumberGenerator.new()
	for mp in D.MINI:
		for v in main.terrain.villages:
			var m = D.mini_story(rng, S, mp[0], v)
			if m != null:
				await _steps_of("mini:%s@%s" % [mp[0], v.name], m.steps)
	for b in bad:
		print("MISSION SPOT ", b)
	print("MISSION CHECK spots=%d bad=%d" % [n, bad.size()])
	for sf in ["user://save_main.json", "user://save_backup.json"]:
		DirAccess.remove_absolute(sf)
	get_tree().quit()
