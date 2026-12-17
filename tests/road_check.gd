extends Node
# Every road, every 2 m, across its width: no ground above the road surface
# (hills), no stretch too steep to drive, nothing built on it.
var main
var f := 0
func _process(_d):
	f += 1
	if main == null:
		main = get_tree().current_scene
		return
	if f != 10:
		return
	var T = main.terrain
	var bumps := []
	var steep := []
	var built := []
	var total := 0.0
	for i in T.roads.size():
		var a: Vector3 = T.roads[i][0]
		var b: Vector3 = T.roads[i][1]
		var w: float = T.TRACK_W if T.road_dirt[i] else T.ROAD_W
		var bridge: bool = T.road_bridge[i] if i < T.road_bridge.size() else false
		var a2 := Vector2(a.x, a.z)
		var b2 := Vector2(b.x, b.z)
		var L := a2.distance_to(b2)
		total += L
		if L < 0.5:
			continue
		var dir := (b2 - a2) / L
		var side := Vector2(-dir.y, dir.x)
		var grade := absf(b.y - a.y) / L
		if grade > 0.30:
			steep.append([i, snappedf(grade, 0.01), a.snapped(Vector3.ONE), b.snapped(Vector3.ONE)])
		var n := int(L / 2.0)
		for k in n + 1:
			var t := float(k) / maxf(1.0, float(n))
			var c := a2.lerp(b2, t)
			var ry := lerpf(a.y, b.y, t)
			if absf(c.x) < T.city_half and absf(c.y) < T.city_half:
				continue
			for o in [-0.45, -0.25, 0.0, 0.25, 0.45]:
				var p: Vector2 = c + side * w * o
				# the road you're on may be another one (junctions): use the
				# road the terrain itself follows here
				var info = T._road_info(p.x, p.y)
				var surf: float = info[1] if info != null else ry
				var gh: float = T.height(p.x, p.y)
				if not bridge and gh - surf > 0.5:
					bumps.append([i, Vector3(p.x, gh, p.y).snapped(Vector3.ONE * 0.1), snappedf(gh - surf, 0.01)])
					break
	for hd in T.houses:
		var hp: Vector3 = hd[0]
		var sz: Vector3 = hd[3]
		var info = T._road_info(hp.x, hp.z)
		if info != null and info[0] < info[2] * 0.5 + maxf(sz.x, sz.z) * 0.35 and String(hd[4]) != "bridge":
			built.append([String(hd[4]), hp.snapped(Vector3.ONE), snappedf(info[0], 0.1)])
	print("ROADS segments=%d length=%.1f km" % [T.roads.size(), total / 1000.0])
	print("ROADS hills on the road: %d points" % bumps.size())
	var segs := {}
	for bp in bumps:
		segs[bp[0]] = segs.get(bp[0], []) + [bp]
	for s in segs:
		var worst = segs[s].reduce(func(m, x): return x if x[2] > m[2] else m)
		print("  seg %d: %d points, worst +%.2f m at %s" % [s, segs[s].size(), worst[2], worst[1]])
	print("ROADS too steep: %d" % steep.size())
	for s in steep.slice(0, 15):
		print("  ", s)
	print("ROADS things built on a road: %d" % built.size())
	for s in built.slice(0, 25):
		print("  ", s)
	get_tree().quit()
