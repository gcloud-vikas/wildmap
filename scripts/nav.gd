# GPS: a road graph of the whole island (city streets, highways, ring road and
# branches) with A* routes from the player to a destination marker.
extends Node

var main
var nodes: Array = []        # Vector3 positions
var edges: Array = []        # per node: [[neighbour, cost], ...]
var _key := {}               # snapped position -> node index

var destination = null       # Vector3 or null
var route := PackedVector3Array()
var _recheck := 0.0
var _beacon: MeshInstance3D


func setup() -> void:
	var w = main.world
	var t = main.terrain
	# City street grid.
	var cs: Array = []
	for k in w.BLOCKS + 1:
		cs.append(w._road_center(k))
	for i in cs.size():
		for j in cs.size():
			var a := _node(Vector3(cs[i], 0.05, cs[j]))
			if i + 1 < cs.size():
				_link(a, _node(Vector3(cs[i + 1], 0.05, cs[j])))
			if j + 1 < cs.size():
				_link(a, _node(Vector3(cs[i], 0.05, cs[j + 1])))
	# Island roads.
	for seg in t.roads:
		_link(_node(seg[0]), _node(seg[1]))
	# Highways start at the city edge: join them to the nearest street corner.
	var ch: float = w.city_half()
	for i in nodes.size():
		var p: Vector3 = nodes[i]
		var m := maxf(absf(p.x), absf(p.z))
		if m > ch - 2.0 and m < ch + 16.0:
			_link(i, _nearest_city(p))
	_join_islands()
	_beacon = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.5
	cyl.bottom_radius = 1.5
	cyl.height = 300.0
	cyl.radial_segments = 8
	_beacon.mesh = cyl
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1.0, 0.25, 0.8, 0.35)
	_beacon.material_override = m
	_beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beacon.visible = false
	main.add_child(_beacon)


# Dirt tracks branch off a paved road in the middle of a segment, not at one of
# its ends, so they would form separate little networks and a route to anything
# on a track would end in a straight line. Join each track's loose end to the
# closest point on the main network (adding a node there).
var join_gaps: Array = []


func _components() -> Array:
	var comp := PackedInt32Array()
	comp.resize(nodes.size())
	comp.fill(-1)
	var c := 0
	for i in nodes.size():
		if comp[i] >= 0:
			continue
		var st := [i]
		comp[i] = c
		while st.size() > 0:
			var x: int = st.pop_back()
			for e in edges[x]:
				if comp[e[0]] < 0:
					comp[e[0]] = c
					st.append(e[0])
		c += 1
	return [comp, c]


func _join_islands() -> void:
	join_gaps.clear()
	for _pass in 3:
		var cc: Array = _components()
		var comp: PackedInt32Array = cc[0]
		if cc[1] <= 1:
			return
		var sizes := PackedInt32Array()
		sizes.resize(cc[1])
		for i in nodes.size():
			sizes[comp[i]] += 1
		var main_c := 0
		for k in sizes.size():
			if sizes[k] > sizes[main_c]:
				main_c = k
		# Main-network edges, once each.
		var segs: Array = []
		for i in nodes.size():
			if comp[i] != main_c:
				continue
			for e in edges[i]:
				if e[0] > i:
					segs.append([i, e[0]])
		var best_for := {}
		for i in nodes.size():
			var c: int = comp[i]
			if c == main_c or edges[i].size() > 1:
				continue
			var p: Vector3 = nodes[i]
			var p2 := Vector2(p.x, p.z)
			for sg in segs:
				var a: Vector3 = nodes[sg[0]]
				var b: Vector3 = nodes[sg[1]]
				var q := Geometry2D.get_closest_point_to_segment(p2, Vector2(a.x, a.z), Vector2(b.x, b.z))
				var d := q.distance_to(p2)
				if d < best_for.get(c, [INF])[0]:
					best_for[c] = [d, i, sg, q]
		for c in best_for:
			var bf: Array = best_for[c]
			if bf[0] > 400.0:
				continue
			join_gaps.append(bf[0])
			var sg: Array = bf[2]
			var q: Vector2 = bf[3]
			var a: Vector3 = nodes[sg[0]]
			var b: Vector3 = nodes[sg[1]]
			var tt: float = 0.0 if a.distance_to(b) < 0.01 else clampf(Vector2(a.x, a.z).distance_to(q) / Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z)), 0.0, 1.0)
			var mid := _node(a.lerp(b, tt))
			_link(mid, sg[0])
			_link(mid, sg[1])
			_link(mid, bf[1])


func _node(p: Vector3) -> int:
	var k := Vector2i(roundi(p.x), roundi(p.z))
	if _key.has(k):
		return _key[k]
	var i := nodes.size()
	nodes.append(p)
	edges.append([])
	_key[k] = i
	return i


func _link(a: int, b: int) -> void:
	if a == b:
		return
	var c: float = (nodes[a] as Vector3).distance_to(nodes[b])
	edges[a].append([b, c])
	edges[b].append([a, c])


func _nearest_city(p: Vector3) -> int:
	var best := -1
	var bd := INF
	for i in nodes.size():
		var q: Vector3 = nodes[i]
		if maxf(absf(q.x), absf(q.z)) > main.world.city_half() - 3.0:
			continue
		var d := q.distance_to(p)
		if d < bd:
			bd = d
			best = i
	return best


func nearest_node(p: Vector3) -> int:
	var best := 0
	var bd := INF
	for i in nodes.size():
		var d := Vector2(nodes[i].x - p.x, nodes[i].z - p.z).length_squared()
		if d < bd:
			bd = d
			best = i
	return best


func find_route(from: Vector3, to: Vector3) -> PackedVector3Array:
	var s := nearest_node(from)
	var g := nearest_node(to)
	var out := PackedVector3Array()
	out.append(from)
	if s != g:
		var came := {}
		var cost := {s: 0.0}
		var open := [s]
		var goal: Vector3 = nodes[g]
		while open.size() > 0:
			var bi := 0
			var bf := INF
			for i in open.size():
				var f: float = cost[open[i]] + (nodes[open[i]] as Vector3).distance_to(goal)
				if f < bf:
					bf = f
					bi = i
			var cur: int = open[bi]
			open.remove_at(bi)
			if cur == g:
				break
			for e in edges[cur]:
				var nc: float = cost[cur] + e[1]
				if nc < cost.get(e[0], INF):
					cost[e[0]] = nc
					came[e[0]] = cur
					if not (e[0] in open):
						open.append(e[0])
		if came.has(g):
			var path: Array = [g]
			while path[-1] != s:
				path.append(came[path[-1]])
			path.reverse()
			for i in path:
				out.append(nodes[i])
		else:
			out.append(nodes[s])
	out.append(to)
	return out


func set_destination(p: Vector3) -> void:
	p.y = main.terrain.ground_height(p.x, p.z)
	destination = p
	_beacon.visible = true
	_beacon.global_position = p + Vector3.UP * 150.0
	route = find_route(main.player.global_position, p)
	if main.jobs == null or main.jobs.active == "":
		main.ui.toast("Destination set  %s" % distance_text())


# Next turn along the route at a junction: ["Turn left", metres] or [] when it's straight on.
func next_turn() -> Array:
	if destination == null or route.size() < 3:
		return []
	var pp: Vector3 = main.player.global_position
	var bi := 0
	var bd := INF
	for i in route.size() - 1:
		var c := Geometry3D.get_closest_point_to_segment(pp, route[i], route[i + 1])
		var d := Vector2(c.x - pp.x, c.z - pp.z).length()
		if d < bd:
			bd = d
			bi = i
	var dist := Vector2(route[bi + 1].x - pp.x, route[bi + 1].z - pp.z).length()
	for k in range(bi + 1, route.size() - 1):
		var a := Vector2(route[k].x - route[k - 1].x, route[k].z - route[k - 1].z)
		var b := Vector2(route[k + 1].x - route[k].x, route[k + 1].z - route[k].z)
		if a.length() > 0.5 and b.length() > 0.5:
			var ang := rad_to_deg(a.angle_to(b))
			var key := Vector2i(roundi(route[k].x), roundi(route[k].z))
			var junction: bool = _key.has(key) and edges[_key[key]].size() > 2
			if junction and absf(ang) > 35.0:
				var side := "right" if ang > 0.0 else "left"
				return ["Turn %s" % side if absf(ang) > 60.0 else "Keep %s" % side, dist]
		dist += b.length()
		if dist > 1500.0:
			break
	return ["Straight on", dist]


func clear_destination() -> void:
	destination = null
	route = PackedVector3Array()
	_beacon.visible = false


func distance_left() -> float:
	if destination == null or route.size() < 2:
		return 0.0
	var pp: Vector3 = main.player.global_position
	# From the player to the closest route point, then along the rest of the route.
	var bi := 0
	var bd := INF
	for i in route.size():
		var d := pp.distance_to(route[i])
		if d < bd:
			bd = d
			bi = i
	var total := bd
	for i in range(bi, route.size() - 1):
		total += route[i].distance_to(route[i + 1])
	return total


func distance_text() -> String:
	var d := distance_left()
	return "%.1f km" % (d / 1000.0) if d >= 1000.0 else "%d m" % int(d)


func _process(delta: float) -> void:
	if destination == null:
		return
	var pp: Vector3 = main.player.global_position
	if Vector2(pp.x - destination.x, pp.z - destination.z).length() < 15.0:
		if main.jobs.active == "":
			main.ui.toast("You have arrived")
			clear_destination()
		return
	_recheck += delta
	if _recheck > 2.0:
		_recheck = 0.0
		# Re-route if the player has wandered off the planned route.
		var off := INF
		for i in route.size() - 1:
			var a := Vector2(route[i].x, route[i].z)
			var b := Vector2(route[i + 1].x, route[i + 1].z)
			var c := Geometry2D.get_closest_point_to_segment(Vector2(pp.x, pp.z), a, b)
			off = minf(off, c.distance_to(Vector2(pp.x, pp.z)))
		if off > 45.0:
			route = find_route(pp, destination)
