extends Node
# Drive every road end to end against the real collision: at car height
# (0.6 m) nothing may be in the way, and the ground must be under the wheels.
var main
var f := 0
var seg := 0
var k := 0
var cur_chunk := Vector2i(999999, 999999)
var blocks := []
var holes := []
var samples := 0
var t0 := 0
func _physics_process(_d):
	f += 1
	if main == null:
		main = get_tree().current_scene
		return
	if f < 20:
		if f == 5:
			main.menu.home_active = false
			main.exit_menu()
			main.traffic.count = 0
			main.traffic.clear_all()
			t0 = Time.get_ticks_msec()
		return
	var T = main.terrain
	var space = main.get_world_3d().direct_space_state
	var budget := 400
	while budget > 0:
		if seg >= T.roads.size():
			_report()
			return
		var a: Vector3 = T.roads[seg][0]
		var b: Vector3 = T.roads[seg][1]
		var mid := (a + b) * 0.5
		var L := Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z))
		if T._city_k(mid.x, mid.z) > 0.5 or L < 0.5:
			seg += 1
			k = 0
			continue
		var n := maxi(1, int(L / 3.0))
		if k > n:
			seg += 1
			k = 0
			continue
		var t := float(k) / n
		var p := a.lerp(b, t)
		var ck := Vector2i(floori(p.x / T.CHUNK), floori(p.z / T.CHUNK))
		if ck != cur_chunk:
			cur_chunk = ck
			T.ensure_loaded(p)
			return            # let the new chunk's bodies settle for a frame
		var w: float = T.TRACK_W if T.road_dirt[seg] else T.ROAD_W
		var d := (b - a)
		d.y = 0
		var side := Vector3(-d.z, 0, d.x).normalized()
		var need := false
		for o2 in [-0.3, 0.3]:
			var q0: Vector3 = p + side * w * o2
			if not T.has_collision_at(q0):
				T.ensure_loaded(q0)
				need = true
		if need:
			cur_chunk = Vector2i(999999, 999999)
			return
		for o in [-0.25, 0.25]:
			var q: Vector3 = p + side * w * o
			# a track's last metres run onto a main road's asphalt: there you
			# drive on the main road, at its level
			if T.road_dirt[seg]:
				var ri = T._road_info(q.x, q.z)
				if ri != null and ri[2] >= T.ROAD_W and ri[0] < T.ROAD_W * 0.5:
					q.y = ri[1]
			samples += 1
			# ground under the wheels
			var dn := PhysicsRayQueryParameters3D.create(q + Vector3.UP * 3.0, q + Vector3.DOWN * 3.0)
			var hd = space.intersect_ray(dn)
			var at_junction := false
			for jk in [T._gkey(Vector2(a.x, a.z)), T._gkey(Vector2(b.x, b.z))]:
				if T._junctions.has(jk):
					var jp: Vector2 = Vector2(jk) / 2.0
					if Vector2(q.x, q.z).distance_to(jp) < 14.0:
						at_junction = true
			# inside a junction the surface blends the roads that meet: only
			# "nothing in the way" is checked there
			var tol: float = 0.8 if T.road_dirt[seg] else 0.6
			if hd.is_empty() or (absf(hd.position.y - q.y) > tol and not at_junction):
				holes.append([seg, q.snapped(Vector3.ONE * 0.1), "none" if hd.is_empty() else snappedf(hd.position.y - q.y, 0.01)])
			# nothing in the way to the next sample
			if k < n:
				var q2: Vector3 = a.lerp(b, float(k + 1) / n) + side * w * o
				if T.road_dirt[seg]:
					var ri2 = T._road_info(q2.x, q2.z)
					if ri2 != null and ri2[2] >= T.ROAD_W and ri2[0] < T.ROAD_W * 0.5:
						q2.y = ri2[1]
				# dirt tracks may be a little rough (0.8 m over 3 m); roads 0.6
				var hgt: float = 0.8 if T.road_dirt[seg] else 0.6
				var r := PhysicsRayQueryParameters3D.create(q + Vector3.UP * hgt, q2 + Vector3.UP * hgt)
				var hit = space.intersect_ray(r)
				if not hit.is_empty():
					var c = hit.collider
					var what := "?"
					if c != null:
						what = "%s shape%d" % [c.get_parent().name if c.get_parent() else "", hit.shape]
						var own = c.shape_owner_get_owner(c.shape_find_owner(hit.shape))
						if own is CollisionShape3D and own.shape != null:
							what += " " + own.shape.get_class()
							if own.shape is BoxShape3D:
								what += " size=" + str((own.shape as BoxShape3D).size.snapped(Vector3.ONE * 0.1))
					blocks.append([seg, (hit.position as Vector3).snapped(Vector3.ONE * 0.1), what, T.road_bridge[seg]])
		k += 1
		budget -= 1


func _report() -> void:
	print("DRIVE samples=%d in %.0f s" % [samples, (Time.get_ticks_msec() - t0) / 1000.0])
	print("DRIVE blockers at car height: %d" % blocks.size())
	var by := {}
	for bl in blocks:
		by[bl[0]] = by.get(bl[0], []) + [bl]
	for s in by.keys().slice(0, 40):
		print("  seg %d (bridge=%s): %d hits, first at %s  [%s]" % [s, by[s][0][3], by[s].size(), by[s][0][1], by[s][0][2]])
	print("DRIVE no ground / step under the wheels: %d" % holes.size())
	var hb := {}
	for hl in holes:
		hb[hl[0]] = hb.get(hl[0], []) + [hl]
	for s in hb.keys().slice(0, 40):
		print("  seg %d: %d, first %s %s" % [s, hb[s].size(), hb[s][0][1], hb[s][0][2]])
	print("DRIVE: ", "PASS" if blocks.is_empty() and holes.is_empty() else "FAIL")
	get_tree().quit()
