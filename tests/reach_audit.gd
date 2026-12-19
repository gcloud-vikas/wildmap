extends Node
# Whole-island check that every door and entrance can actually be used:
#  - BLOCKED: something solid (lamp post, tree, rock, kiosk, wall...) stands in
#    the 3 m in front of the door
#  - STEP: the door is well above or below the ground in front of it (a house
#    on a slope with no steps)
#  - CLIMB: the way from the door to the nearest road is too steep to walk,
#    or crosses water
# Prints REACH lines; pictures of problems with --pics.
var main
var f := 0
var targets: Array = []
var ti := 0
var bad := 0
var state := 0
var wait := 0
var pics := false
var bad_list: Array = []


func _process(_d):
	f += 1
	if main == null:
		main = get_tree().current_scene
		return
	if f == 5:
		pics = "--pics" in OS.get_cmdline_user_args()
		main.menu.home_active = false
		main.exit_menu()
		main.papps.set_airplane(true)
		main.story._t = 9999.0
		_collect()
		print("REACH checking %d entrances" % targets.size())
		return
	if f < 6:
		return
	if ti >= targets.size():
		print("REACH %d problems" % bad)
		for b in bad_list:
			print("REACH LIST ", b)
		print("REACH: " + ("PASS" if bad == 0 else "FAIL"))
		get_tree().quit()
		return
	var t: Array = targets[ti]
	if state == 0:
		main.terrain.ensure_loaded(t[1])
		main.player.global_position = t[1] + Vector3(0, 40, 0)
		state = 1
		wait = 3
		return
	if state == 1:
		wait -= 1
		if wait > 0:
			return
		_check(t)
		ti += 1
		state = 0


func _collect() -> void:
	var L = main.life
	for h in L.homes:
		targets.append(["home " + String(h.name), h.door, h.front, false])
	for s in L.shops:
		targets.append(["shop " + String(s.name) + " (" + String(s.type) + ")", s.door, s.front, absf(s.door.x) < main.world.city_half() and absf(s.door.z) < main.world.city_half()])
	for d in L.toilets:
		targets.append(["WC", d, Vector3.ZERO, false])
	for pl in main.terrain.places:
		if pl.get("front") != null:
			var fr: Vector3 = pl.front
			targets.append(["place " + String(pl.name), pl.pos + fr * (pl.r * 0.75 + 1.0), fr, false])


func _ground(x: float, z: float) -> float:
	return main.terrain.ground_height(x, z)


func _check(t: Array) -> void:
	var name: String = t[0]
	var door: Vector3 = t[1]
	var fr: Vector3 = t[2]
	var in_city: bool = t[3]
	var issues := []
	var space := get_viewport().get_world_3d().direct_space_state
	if fr.length() < 0.1:
		# No facing known (WC): test all four sides, need one clear.
		var clear := false
		for dv in [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT]:
			if _blocker(space, door, dv) == "":
				clear = true
				fr = dv
				break
		if not clear:
			issues.append("BLOCKED on all sides")
	else:
		var blk := _blocker(space, door, fr)
		if blk != "":
			issues.append("BLOCKED by " + blk)
	# Door height against the ground in front.
	var front_pt := door + fr * 1.6
	var gy := _ground(front_pt.x, front_pt.z)
	if not in_city and absf(door.y - gy) > 0.9:
		issues.append("STEP %.1f m between door and ground" % (door.y - gy))
	# Walk to the nearest road.
	if not in_city:
		# the nearest road on land, or (an island, a pond) a bridge: either way is fine
		var best_iss: Array = []
		for allow_bridge in [false, true]:
			var rp := _nearest_road(front_pt, allow_bridge)
			var iss := _walk_issues(front_pt, gy, rp)
			if iss.is_empty():
				best_iss = []
				break
			if not allow_bridge:
				best_iss = iss
		issues.append_array(best_iss)
	if not issues.is_empty():
		bad += 1
		var line := "%s at (%.0f, %.0f, %.0f) facing (%.2f, %.2f): %s" % [name, door.x, door.y, door.z, fr.x, fr.z, "; ".join(issues)]
		print("REACH ", line)
		bad_list.append(line)
		if pics:
			_pic(door, fr, bad)


func _blocker(space, door: Vector3, fr: Vector3) -> String:
	var cap := CapsuleShape3D.new()
	cap.radius = 0.32
	cap.height = 1.5
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.exclude = [main.player.get_rid()]
	q.collide_with_areas = false
	var d := 1.0
	while d <= 3.01:
		var p := door + fr * d
		var gy := _ground(p.x, p.z)
		q.transform = Transform3D(Basis.IDENTITY, Vector3(p.x, maxf(gy, door.y) + 1.05, p.z))
		var hits: Array = space.intersect_shape(q, 4)
		for h in hits:
			var c = h.collider
			if c == null:
				continue
			# Moving things (people, cars) come and go: not a fixed blocker.
			if c is CharacterBody3D or c is VehicleBody3D or c is RigidBody3D:
				continue
			# The ground itself (a rise in front) is the slope check's job.
			if c is CollisionObject3D and c.shape_owner_get_shape(c.shape_find_owner(h.shape), 0) is HeightMapShape3D:
				continue
			return "%s/%s at %.1f m (hit near %s)" % [String(c.get_parent().name) if c.get_parent() else "", String(c.name), d, _shape_desc(c, h.shape)]
		d += 0.5
	return ""


func _walk_issues(front_pt: Vector3, gy: float, rp: Vector3) -> Array:
	var issues := []
	var dist := Vector2(rp.x - front_pt.x, rp.z - front_pt.z).length()
	if dist > 2.0:
		var steps := int(dist)
		var prev := gy
		var worst := 0.0
		var wet := false
		for k in range(1, steps + 1):
			var q := front_pt.lerp(rp, float(k) / steps)
			var h := _ground(q.x, q.z)
			worst = maxf(worst, absf(h - prev) / (dist / steps))
			if h < main.terrain.SEA + 0.1 and not main.terrain.on_road(q.x, q.z):
				wet = true
			prev = h
		if worst > 1.5:
			issues.append("CLIMB: slope %.0f%% on the way to the road (%.0f m)" % [worst * 100.0, dist])
		if wet:
			issues.append("WATER between door and road (%.0f m)" % dist)
	return issues


func _nearest_road(p: Vector3, allow_bridge := false) -> Vector3:
	var best := p
	var bd := 1e18
	for ri in main.terrain.roads.size():
		if main.terrain.road_bridge[ri] and not allow_bridge:
			continue
		var r: Array = main.terrain.roads[ri]
		var a: Vector3 = r[0]
		var b: Vector3 = r[1]
		var ab := Vector2(b.x - a.x, b.z - a.z)
		var t := clampf(Vector2(p.x - a.x, p.z - a.z).dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
		var c := a.lerp(b, t)
		var d := Vector2(c.x - p.x, c.z - p.z).length_squared()
		if d < bd:
			bd = d
			best = c
	return best


func _pic(door: Vector3, fr: Vector3, n: int) -> void:
	var cam: Camera3D = main.cam_rig.cam
	main.cam_rig.set_target(null)
	main.cam_rig.global_position = door + fr * 7.0 + Vector3(0, 3.5, 0) + fr.cross(Vector3.UP) * 2.0
	main.cam_rig.look_at(door + Vector3(0, 1.0, 0))
	await get_tree().process_frame
	await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/tmp/fshots/reach_%02d.png" % n)


func _shape_desc(c, si: int) -> String:
	var ow: int = c.shape_find_owner(si)
	var tr: Transform3D = c.global_transform * c.shape_owner_get_transform(ow)
	var sh = c.shape_owner_get_shape(ow, 0)
	var sz = sh.size if sh is BoxShape3D else (Vector3(sh.radius, sh.height, 0) if sh is CylinderShape3D or sh is CapsuleShape3D else Vector3.ZERO)
	return "%s %s size %s" % [sh.get_class(), str(tr.origin.snapped(Vector3.ONE * 0.1)), str(sz)]
