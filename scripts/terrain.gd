# The island outside the city: 9 km x 9 km, generated from noise and streamed
# in 128 m chunks around the camera, so it costs almost no storage.
#
# Layout follows a climate gradient, cold north to hot south (north = -Z):
#   far north: snow mountains -> forest belt -> city with meadows in the middle
#   east: farmland           west: dry grassland (savanna)
#   south-west: desert with mesas, running down to a desert coast
#   south / south-east: beaches; sea all around
# Neighbouring regions always make sense: snow only touches forest, desert only
# touches dry grassland and the coast.
# Highways leave the city in four directions and a ring road links the regions.
extends Node3D

const MB = preload("res://scripts/mesh_builder.gd")

const HALF := 4500.0             # island half size (map is 9 km across)
const SEA := -3.0                # water level
const CHUNK := 128.0
var city_half := 318.0          # set from the city before setup()
var CITY_FLAT := 400.0          # fully flat out to this distance (square)
var CITY_BLEND := 570.0
const ROAD_W := 11.0
const TRACK_W := 6.0             # dirt / mud tracks
var VIEW := 6                    # chunk rings kept around the player (quality setting)
var threaded := true             # build chunks on background threads (setting)
const COLLIDE := 1               # chunk rings with collision

const BIOMES := ["snow", "forest", "meadow", "farm", "dry", "desert", "coast"]
# Several centres per region; weights fall off with distance.
const BIOME_CENTERS := [
	["snow", Vector2(-1700, -3400)], ["snow", Vector2(1300, -3500)],
	["forest", Vector2(-2300, -1900)], ["forest", Vector2(300, -2100)], ["forest", Vector2(2500, -2300)],
	["farm", Vector2(2900, 500)], ["farm", Vector2(2000, 1600)],
	["meadow", Vector2(200, 200)], ["meadow", Vector2(900, -900)], ["meadow", Vector2(-700, -600)],
	["dry", Vector2(-3000, 300)], ["dry", Vector2(-1200, 1500)],
	["desert", Vector2(-2200, 3000)], ["desert", Vector2(-3300, 2100)],
	["coast", Vector2(2400, 3400)], ["coast", Vector2(600, 3750)],
]
const BIOME_SIGMA := 1400.0

var seed_value := 7
var main
var focus: Node3D

var n_warp := FastNoiseLite.new()
var n_hills := FastNoiseLite.new()
var n_detail := FastNoiseLite.new()
var n_ridge := FastNoiseLite.new()
var n_mesa := FastNoiseLite.new()
var n_river := FastNoiseLite.new()
var n_field := FastNoiseLite.new()

var roads: Array = []            # [a: Vector3, b: Vector3] with heights
var _road_grid := {}             # Vector2i chunk -> [segment indices]
var villages: Array = []         # {name, pos, biome}
var road_dirt: Array = []        # per road segment: true for dirt/mud tracks
var road_bridge: Array = []      # per road segment: true where it crosses a river on a bridge
var places: Array = []           # special places: {id, name, kind, pos: Vector3, yaw, r, front: Vector3}
var _pads: Array = []            # flattened ground: [center: Vector2, radius, height, blend]
var lamps: Array = []            # street lamp head positions outside the city
var fuel_stations: Array = []    # Vector3 under each fuel station canopy
var _pad_grid := {}              # chunk -> [pad indices]
var _chunks := {}                # Vector2i -> {node, res, collide}
var _queue: Array = []
var _mat: Material
var _road_mat: Material
var _last_center := Vector2i(99999, 99999)
var map_image: Image
var _map_row := 0
const MAP_RES := 192


func setup() -> void:
	CITY_FLAT = city_half + 85.0
	CITY_BLEND = city_half + 255.0
	var s := seed_value
	for n in [n_warp, n_hills, n_detail, n_ridge, n_mesa, n_river, n_field]:
		n.seed = s
		s += 101
	n_warp.frequency = 1.0 / 1400.0
	n_hills.frequency = 1.0 / 700.0
	n_hills.fractal_octaves = 4
	n_detail.frequency = 1.0 / 110.0
	n_ridge.frequency = 1.0 / 900.0
	n_ridge.fractal_octaves = 4
	n_ridge.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	n_mesa.frequency = 1.0 / 500.0
	n_river.frequency = 1.0 / 1500.0
	n_river.fractal_octaves = 2
	n_field.noise_type = FastNoiseLite.TYPE_CELLULAR
	n_field.frequency = 1.0 / 70.0
	n_field.cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE
	_mat = MB.vc_material()
	var rm := StandardMaterial3D.new()
	rm.vertex_color_use_as_albedo = true
	rm.roughness = 0.9
	_road_mat = rm
	_build_roads()
	_build_houses()
	_build_fuel()
	_build_lamps()
	map_image = Image.create(MAP_RES, MAP_RES, false, Image.FORMAT_RGB8)


# ---------------------------------------------------------------- shape

func _city_k(x: float, z: float) -> float:
	var m := maxf(absf(x), absf(z))
	return 1.0 - smoothstep(CITY_FLAT, CITY_BLEND, m)


func land_mask(x: float, z: float) -> float:
	var w := n_warp.get_noise_2d(x, z) * 700.0
	var e := maxf(absf(x), absf(z)) * 0.65 + Vector2(x, z).length() * 0.35 + w
	return clampf((HALF - 350.0 - e) / 500.0, 0.0, 1.0)


func biome_weights(x: float, z: float) -> Dictionary:
	var wx := x + n_warp.get_noise_2d(z, x) * 900.0
	var wz := z + n_warp.get_noise_2d(x + 500.0, z) * 900.0
	var p := Vector2(wx, wz)
	var w := {"snow": 0.0, "forest": 0.0, "meadow": 0.15, "farm": 0.0, "dry": 0.0, "desert": 0.0, "coast": 0.0}
	var total := 0.15
	for bc in BIOME_CENTERS:
		var d: float = p.distance_to(bc[1]) / BIOME_SIGMA
		var v := exp(-d * d)
		w[bc[0]] += v
		total += v
	for b in w:
		w[b] /= total
	return w


func biome_at(x: float, z: float) -> String:
	if _city_k(x, z) > 0.5:
		return "city"
	if land_mask(x, z) < 0.35:
		return "ocean"
	var w := biome_weights(x, z)
	var best := "meadow"
	var bv := -1.0
	for b in w:
		if w[b] > bv:
			bv = w[b]
			best = b
	return best


# Terrain height without roads.
func base_height(x: float, z: float) -> float:
	var w := biome_weights(x, z)
	var hills := n_hills.get_noise_2d(x, z)
	var det := n_detail.get_noise_2d(x, z)
	var h := 0.0
	h += w.meadow * (6.0 + hills * 18.0 + det * 2.0)
	h += w.forest * (14.0 + hills * 45.0 + det * 4.0)
	var ridge := n_ridge.get_noise_2d(x, z) * 0.5 + 0.5
	h += w.snow * (70.0 + ridge * ridge * 420.0 + hills * 60.0 + det * 6.0)
	var dune := (sin(x * 0.012 + n_detail.get_noise_2d(z, x) * 2.0) * 0.5 + 0.5) * 7.0
	var mesa := smoothstep(0.35, 0.42, n_mesa.get_noise_2d(x, z)) * 42.0
	h += w.desert * (8.0 + dune + mesa + hills * 10.0)
	h += w.farm * (4.0 + hills * 5.0)
	h += w.dry * (6.0 + hills * 12.0 + det * 1.5)
	h += w.coast * (3.0 + hills * 14.0 + det * 2.0)
	# Rivers in the lowlands.
	var r := absf(n_river.get_noise_2d(x, z))
	if r < 0.03 and h < 45.0:
		h = lerpf(SEA - 3.5, h, smoothstep(0.012, 0.03, r))
	# City is flat at 0.
	var ck := _city_k(x, z)
	h = lerpf(h, 0.0, ck)
	# Coastline down to the sea floor.
	var land := land_mask(x, z)
	h = lerpf(-28.0, h, smoothstep(0.0, 0.6, land))
	return h


func height(x: float, z: float) -> float:
	if absf(x) < city_half and absf(z) < city_half:
		return -0.1      # under the city's own ground
	var h := base_height(x, z)
	var rd = _road_info(x, z)
	if rd != null and rd[3] and h > rd[1] - 0.1:
		# Where a bridge starts in a hillside, cut the bank back beside and
		# under the deck (only ever lowers ground, so the river stays).
		var bw2: float = rd[2] * 0.5
		h = lerpf(h, rd[1] - 0.1, 1.0 - smoothstep(bw2 + 4.0, bw2 + 14.0, rd[0]))
	if rd != null and not rd[3]:      # bridges leave the river under them alone
		# Flat to 2.5 m past the edge, then a wide bank: the ground sits a
		# touch under the solid road surface.
		var hw: float = rd[2] * 0.5
		var k := 1.0 - smoothstep(hw + 2.5, hw + (16.0 if rd[2] > 8.0 else 11.0), rd[0])
		h = lerpf(h, rd[1] - 0.05, k)
	var key := Vector2i(floori(x / CHUNK), floori(z / CHUNK))
	if _pad_grid.has(key):
		for pi in _pad_grid[key]:
			var pd: Array = _pads[pi]
			var d := Vector2(x, z).distance_to(pd[0])
			if d < pd[1] + pd[3]:
				h = lerpf(h, pd[2], 1.0 - smoothstep(pd[1], pd[1] + pd[3], d))
		# The road surface itself always wins over a flattened site next to
		# it (villages, landmarks): no bumps or steps on the asphalt.
		if rd != null and not rd[3]:
			var hw2: float = rd[2] * 0.5
			h = lerpf(h, rd[1] - 0.05, 1.0 - smoothstep(hw2 + 2.5, hw2 + 5.0, rd[0]))
	return h


# Ground height including the city slabs (used for spawning and teleports).
# On a road it is the top of the road's solid surface (0.17 m above the ground
# under it), so mission items, people and markers stand on the road, not in it.
func ground_height(x: float, z: float) -> float:
	if absf(x) < city_half and absf(z) < city_half:
		return 0.2
	var h := height(x, z)
	var rt := road_top(x, z)
	return maxf(h, rt) if rt > -INF else h


# Top of a road's solid surface at x, z, or -INF where there is none (off the
# road, on a bridge, at a junction, on a road squeezed beside another, in town).
# Same rules as the surfaces built in _add_roads.
func road_top(x: float, z: float) -> float:
	var key := Vector2i(floori(x / CHUNK), floori(z / CHUNK))
	if not _road_grid.has(key) or _city_k(x, z) > 0.9:
		return -INF
	var p := Vector2(x, z)
	var best := -INF
	for i in _road_grid[key]:
		if (i < road_bridge.size() and road_bridge[i]) or _crowded.has(i):
			continue
		var a: Vector3 = roads[i][0]
		var b: Vector3 = roads[i][1]
		var a2 := Vector2(a.x, a.z)
		var ab := Vector2(b.x, b.z) - a2
		var l0 := ab.length()
		if l0 < 1.0:
			continue
		var t := clampf((p - a2).dot(ab) / (l0 * l0), 0.0, 1.0)
		var rw: float = (TRACK_W if road_dirt[i] else ROAD_W) + 1.0
		if p.distance_to(a2 + ab * t) > rw * 0.5:
			continue
		var along := t * l0
		var cut := minf(12.0, l0 * 0.5)
		if _junctions.has(_gkey(a2)) and along < cut:
			continue
		if _junctions.has(_gkey(Vector2(b.x, b.z))) and l0 - along < cut:
			continue
		best = maxf(best, lerpf(a.y, b.y, t) + (0.08 if road_dirt[i] else 0.12))
	return best


func is_water(x: float, z: float) -> bool:
	return height(x, z) < SEA - 0.3


# ---------------------------------------------------------------- roads

# Where two roads meet end to end at an angle (ring corners, bends in tracks),
# replace the sharp corner with a smooth curve you can take at speed.
func _fillet_corners(lines: Array) -> void:
	var ends := {}
	for li in lines.size():
		for e in 2:
			var p: Vector2 = lines[li][e]
			var key := Vector2i(roundi(p.x), roundi(p.y))
			if not ends.has(key):
				ends[key] = []
			ends[key].append([li, e])
	var arcs: Array = []
	for key in ends:
		var lst: Array = ends[key]
		if lst.size() != 2:
			continue
		var i1: int = lst[0][0]
		var e1: int = lst[0][1]
		var i2: int = lst[1][0]
		var e2: int = lst[1][1]
		if i1 == i2:
			continue
		var corner: Vector2 = lines[i1][e1]
		# Leave town centres and special places alone (roads end there on purpose).
		var near_town := false
		for v in villages:
			if corner.distance_to(v.pos) < 90.0:
				near_town = true
		for pl in places:
			if corner.distance_to(Vector2(pl.pos.x, pl.pos.z)) < float(pl.r) + 40.0:
				near_town = true
		# Another road starts, ends or passes near this corner (a junction):
		# a smaller curve that stays clear of it (none if it is right there).
		var dj := INF
		for lj in lines.size():
			if lj != i1 and lj != i2:
				dj = minf(dj, minf((lines[lj][0] as Vector2).distance_to(corner), (lines[lj][1] as Vector2).distance_to(corner)))
				dj = minf(dj, Geometry2D.get_closest_point_to_segment(corner, lines[lj][0], lines[lj][1]).distance_to(corner))
		if near_town or dj < 55.0:
			continue
		var o1: Vector2 = lines[i1][1 - e1]
		var o2: Vector2 = lines[i2][1 - e2]
		var l1 := corner.distance_to(o1)
		var l2 := corner.distance_to(o2)
		if l1 < 1.0 or l2 < 1.0:
			continue
		var d1 := (o1 - corner) / l1
		var d2 := (o2 - corner) / l2
		var turn := PI - acos(clampf(d1.dot(d2), -1.0, 1.0))
		if turn < deg_to_rad(8.0):
			continue
		var dirt: bool = lines[i1].size() > 2 or lines[i2].size() > 2
		var trim: float = minf(40.0 if dirt else 130.0, minf(l1, l2) * 0.42)
		trim = minf(trim, dj - 65.0)
		if trim < 12.0:
			continue
		var p1 := corner + d1 * trim
		var p2 := corner + d2 * trim
		lines[i1][e1] = p1
		lines[i2][e2] = p2
		var n := clampi(int(turn / deg_to_rad(10.0)) + 2, 3, 10)
		var prev := p1
		for k in range(1, n + 1):
			var s := float(k) / n
			var q := p1 * (1.0 - s) * (1.0 - s) + corner * 2.0 * (1.0 - s) * s + p2 * s * s
			var arc: Array = [prev, q]
			if dirt:
				arc.append(lines[i1][2] if lines[i1].size() > 2 else lines[i2][2])
			arcs.append(arc)
			prev = q
	lines.append_array(arcs)


func _build_roads() -> void:
	var lines: Array = []
	var ends := [Vector2(0, -3900), Vector2(0, 3800), Vector2(3900, 0), Vector2(-3900, 0)]
	for e in ends:
		lines.append([e.normalized() * city_half, e])
	# Ring road linking all regions.
	var ring: Array = []
	for i in 12:
		var a := i * TAU / 12.0 + 0.13
		var r := 2350.0 + sin(a * 3.0) * 250.0
		ring.append(Vector2(cos(a), sin(a)) * r)
	for i in 12:
		lines.append([ring[i], ring[(i + 1) % 12]])
	# Every settlement off the main roads gets a branch road from the nearest road.
	# The branch starts a little past the road so the crossing becomes a junction.
	_build_villages()
	for v in villages:
		var vp: Vector2 = v.pos
		var best := Vector2.ZERO
		var bd := INF
		for ln in lines:
			var q := Geometry2D.get_closest_point_to_segment(vp, ln[0], ln[1])
			if q.distance_to(vp) < bd:
				bd = q.distance_to(vp)
				best = q
		if bd < 40.0:
			continue
		var dir := (vp - best).normalized()
		var start := best - dir * 15.0
		for ln in lines:
			if best.distance_to(ln[0]) < 1.0 or best.distance_to(ln[1]) < 1.0:
				start = best      # continuing from a road's end: join exactly there
		lines.append([start, vp])
		# Settlements inside the ring also get a direct road to the nearest highway.
		if vp.length() < 2000.0:
			var hb := Vector2.ZERO
			var hd := INF
			for hi in 4:
				var q := Geometry2D.get_closest_point_to_segment(vp, lines[hi][0], lines[hi][1])
				if q.distance_to(vp) < hd:
					hd = q.distance_to(vp)
					hb = q
			if hd > 40.0:
				lines.append([hb - (vp - hb).normalized() * 15.0, vp])
	# Special places and the dirt tracks that lead to them, plus cross-country trails.
	_build_places(lines)
	_build_trails(lines)
	_fillet_corners(lines)
	# Where lines cross (highway x ring) both get a shared junction point,
	# so the roads really connect and the GPS can turn there.
	var cuts: Array = []
	for i in lines.size():
		cuts.append([])
	for i in lines.size():
		for j in range(i + 1, lines.size()):
			if lines[i].size() > 2 and lines[j].size() > 2 and lines[i][2] == lines[j][2]:
				continue      # pieces of the same track only touch at their ends
			var x = Geometry2D.segment_intersects_segment(lines[i][0], lines[i][1], lines[j][0], lines[j][1])
			if x != null:
				cuts[i].append(x)
				cuts[j].append(x)
	for li in lines.size():
		var a: Vector2 = lines[li][0]
		var b: Vector2 = lines[li][1]
		var dirt: bool = lines[li].size() > 2
		var length := a.distance_to(b)
		var n := maxi(1, int(length / (40.0 if dirt else 80.0)))
		var ts: Array = []
		for i in n + 1:
			ts.append(float(i) / n)
		var fixed := {}
		for c in cuts[li]:
			var tc: float = a.distance_to(c) / length
			# Move the nearest split point onto the junction (or add one).
			var bk := -1
			var bdist := 25.0
			for k in ts.size():
				var dd := absf(ts[k] - tc) * length
				if dd < bdist:
					bdist = dd
					bk = k
			if bk >= 0:
				ts[bk] = tc
				fixed[bk] = true
			else:
				ts.append(tc)
		# Rivers: find where the line crosses water and put a bridge there.
		var spans: Array = []
		var steps := int(length / 6.0)
		var inw := false
		var t_in := 0.0
		for si in steps + 1:
			var tt := float(si) / maxf(steps, 1)
			var pp := a.lerp(b, tt)
			var wet: bool = base_height(pp.x, pp.y) < SEA + 0.2 and land_mask(pp.x, pp.y) > 0.6 and _city_k(pp.x, pp.y) < 0.1
			if wet and not inw:
				inw = true
				t_in = tt
			elif not wet and inw:
				inw = false
				spans.append([maxf(0.0, t_in - 12.0 / length), minf(1.0, tt + 12.0 / length)])
		if inw:
			spans.append([maxf(0.0, t_in - 12.0 / length), 1.0])
		# No bridge where another road joins (keep the junction on solid ground).
		var ok_spans: Array = []
		for sp in spans:
			var has_cut := false
			for c in cuts[li]:
				var tc2: float = a.distance_to(c) / length
				if tc2 > sp[0] - 0.002 and tc2 < sp[1] + 0.002:
					has_cut = true
			if not has_cut and sp[0] > 0.0001 and sp[1] < 0.9999:
				ok_spans.append(sp)
		spans = ok_spans
		for sp in spans:
			for e in sp:
				var dup := false
				for t0 in ts:
					if absf(t0 - e) * length < 2.0:
						dup = true
				if not dup:
					ts.append(e)
			# no points inside a bridge
			var keep: Array = []
			for t0 in ts:
				if t0 <= sp[0] + 0.0001 or t0 >= sp[1] - 0.0001:
					keep.append(t0)
			ts = keep
		ts.sort()
		var pts: Array = []
		for t in ts:
			pts.append(a.lerp(b, t))
		# Smoothed heights so roads are drivable; never below the sea.
		var raw: Array = []
		for p in pts:
			raw.append(_avg_h(p, 8.0 if dirt else 30.0))
		if dirt and lines[li].size() > 3 and lines[li][3] != null:
			raw[raw.size() - 1] = lines[li][3]
			_grade_fixed[_gkey(pts[pts.size() - 1])] = true
		var hs: Array = raw.duplicate()
		for k in (1 if dirt else 2):
			for i in range(1, hs.size() - 1):
				hs[i] = (hs[i - 1] + hs[i] * 2.0 + hs[i + 1]) / 4.0
		# Junctions and ring corners use the same unsmoothed height on every road.
		var pinned: Array = []
		for i in pts.size():
			var shared := false
			for c in cuts[li]:
				if (pts[i] as Vector2).distance_to(c) < 1.0:
					shared = true
			pinned.append(shared or i == 0 or i == pts.size() - 1)
			if pinned[i]:
				hs[i] = raw[i]
		# Never steeper than a car can climb: the road cuts through ridges and
		# runs on a bank over dips (max 16% roads, 24% dirt tracks).
		var g: float = 0.24 if dirt else 0.16
		for rep_i in 3:
			for i in range(1, hs.size()):
				if not pinned[i]:
					var dd: float = (pts[i] as Vector2).distance_to(pts[i - 1])
					hs[i] = clampf(hs[i], hs[i - 1] - g * dd, hs[i - 1] + g * dd)
			for i in range(hs.size() - 2, -1, -1):
				if not pinned[i]:
					var dd2: float = (pts[i] as Vector2).distance_to(pts[i + 1])
					hs[i] = clampf(hs[i], hs[i + 1] - g * dd2, hs[i + 1] + g * dd2)
		if _city_k(pts[0].x, pts[0].y) > 0.5:
			hs[0] = 0.02
		# Bridge decks: level, above the water, meeting the road on each bank.
		var is_bridge: Array = []
		for i in pts.size():
			is_bridge.append(false)
		for sp in spans:
			var i0 := -1
			var i1 := -1
			for i in pts.size():
				var tt: float = ts[i]
				if absf(tt - sp[0]) < 0.0001:
					i0 = i
				if absf(tt - sp[1]) < 0.0001:
					i1 = i
			if i0 >= 0 and i1 > i0:
				var deck: float = maxf(SEA + 2.6, maxf(hs[i0], hs[i1]))
				for i in range(i0, i1 + 1):
					hs[i] = deck
				for i in range(i0, i1):
					is_bridge[i] = true
		for i in pts.size() - 1:
			var seg := [Vector3(pts[i].x, hs[i], pts[i].y), Vector3(pts[i + 1].x, hs[i + 1], pts[i + 1].y)]
			if seg[0].distance_to(seg[1]) < 0.5:
				continue
			var idx := roads.size()
			roads.append(seg)
			road_dirt.append(dirt)
			road_bridge.append(is_bridge[i])
			var mn := Vector2(minf(seg[0].x, seg[1].x), minf(seg[0].z, seg[1].z)) - Vector2.ONE * 30.0
			var mx := Vector2(maxf(seg[0].x, seg[1].x), maxf(seg[0].z, seg[1].z)) + Vector2.ONE * 30.0
			for cx in range(floori(mn.x / CHUNK), floori(mx.x / CHUNK) + 1):
				for cz in range(floori(mn.y / CHUNK), floori(mx.y / CHUNK) + 1):
					var key := Vector2i(cx, cz)
					if not _road_grid.has(key):
						_road_grid[key] = []
					_road_grid[key].append(idx)
	_ring_pts = ring
	_bridge_wet_runs()
	_limit_grades()
	_build_corner_arcs()


# Roads that ended up running over a river or the sea on a bank of earth
# (where a water crossing touched the end of a road piece, the bridge finder
# above skipped it) become bridges: the water flows under them. Long straight
# ones over the sea get the big bridge look (see big_bridge_indices).
func _bridge_wet_runs() -> void:
	var at := {}
	for i in roads.size():
		for e in 2:
			var k := _gkey(Vector2(roads[i][e].x, roads[i][e].z))
			at[k] = at.get(k, []) + [i]
	var wet: Array = []
	for i in roads.size():
		var w := false
		if not road_bridge[i]:
			var a: Vector3 = roads[i][0]
			var b: Vector3 = roads[i][1]
			for k in 5:
				var q := a.lerp(b, k / 4.0)
				if base_height(q.x, q.z) < SEA - 0.6 and _city_k(q.x, q.z) < 0.3:
					w = true
		wet.append(w)
	var used := {}
	var drop := {}
	var add: Array = []        # [a, b, dirt]
	for i in roads.size():
		if not wet[i] or used.has(i):
			continue
		# the chain of wet pieces through plain (2-piece) road points
		var chain: Array = [roads[i][0], roads[i][1]]
		used[i] = true
		for dir in 2:
			for guard in 400:
				var endp: Vector3 = chain[chain.size() - 1] if dir == 0 else chain[0]
				var k := _gkey(Vector2(endp.x, endp.z))
				var lst: Array = at.get(k, [])
				if lst.size() != 2:
					break
				var nxt := -1
				for c in lst:
					if not used.has(c) and wet[c] and road_dirt[c] == road_dirt[i]:
						nxt = c
				if nxt < 0:
					break
				used[nxt] = true
				var o: Vector3 = roads[nxt][1] if _gkey(Vector2(roads[nxt][0].x, roads[nxt][0].z)) == k else roads[nxt][0]
				if dir == 0:
					chain.append(o)
				else:
					chain.push_front(o)
		var total := 0.0
		for c in range(1, chain.size()):
			total += Vector2(chain[c].x - chain[c - 1].x, chain[c].z - chain[c - 1].z).length()
		if total < 8.0:
			continue
		for c in used:
			if wet[c] and not drop.has(c):
				var a2: Vector3 = roads[c][0]
				for q in chain:
					if (q as Vector3).distance_to(a2) < 0.5:
						drop[c] = true
						break
		# straight pieces (chords) along the chain, deck at least 2.6 m up
		var s0 := 0
		while s0 < chain.size() - 1:
			var e0 := s0 + 1
			while e0 + 1 < chain.size():
				var A: Vector3 = chain[s0]
				var B: Vector3 = chain[e0 + 1]
				var ok := Vector2(B.x - A.x, B.z - A.z).length() < 900.0
				for m in range(s0 + 1, e0 + 1):
					var P: Vector3 = chain[m]
					if Geometry2D.get_closest_point_to_segment(Vector2(P.x, P.z), Vector2(A.x, A.z), Vector2(B.x, B.z)).distance_to(Vector2(P.x, P.z)) > 4.0:
						ok = false
				if not ok:
					break
				e0 += 1
			var pa: Vector3 = chain[s0]
			var pb: Vector3 = chain[e0]
			if s0 > 0:
				pa.y = maxf(pa.y, SEA + 2.6)
			if e0 < chain.size() - 1:
				pb.y = maxf(pb.y, SEA + 2.6)
			chain[e0] = pb
			add.append([pa, pb, road_dirt[i]])
			s0 = e0
	if add.is_empty():
		return
	var nr: Array = []
	var nd: Array = []
	var nb: Array = []
	for i in roads.size():
		if drop.has(i):
			continue
		nr.append(roads[i])
		nd.append(road_dirt[i])
		nb.append(road_bridge[i])
	for ad in add:
		nr.append([ad[0], ad[1]])
		nd.append(ad[2])
		nb.append(true)
	roads = nr
	road_dirt = nd
	road_bridge = nb
	wet_bridges = add.size()
	_road_grid.clear()
	for i in roads.size():
		var seg: Array = roads[i]
		var mn := Vector2(minf(seg[0].x, seg[1].x), minf(seg[0].z, seg[1].z)) - Vector2.ONE * 30.0
		var mx := Vector2(maxf(seg[0].x, seg[1].x), maxf(seg[0].z, seg[1].z)) + Vector2.ONE * 30.0
		for cx in range(floori(mn.x / CHUNK), floori(mx.x / CHUNK) + 1):
			for cz in range(floori(mn.y / CHUNK), floori(mx.y / CHUNK) + 1):
				var key := Vector2i(cx, cz)
				if not _road_grid.has(key):
					_road_grid[key] = []
				_road_grid[key].append(i)


var wet_bridges := 0


# ---- rounded corners at junctions (T, + and sharp bends)
# Each pair of neighbouring roads at a junction gets a curved strip of road
# across the inside corner, so you can turn at speed instead of a sharp cut.
# Shapes the ground and is drawn like road (no centre line); not part of the
# traffic / route network.
var corner_arcs: Array = []      # [a: Vector3, b: Vector3, dirt: bool]
var _arc_grid := {}


func _build_corner_arcs() -> void:
	var at := {}       # vertex key -> [road idx]
	for i in roads.size():
		for e in 2:
			var v: Vector3 = roads[i][e]
			var k := _gkey(Vector2(v.x, v.z))
			if not at.has(k):
				at[k] = []
			at[k].append(i)
	var new_arcs: Array = []
	for k in _junctions:
		var lst0: Array = at.get(k, [])
		if lst0.size() < 2:
			continue
		var j: Vector3 = roads[lst0[0]][0] if _gkey(Vector2(roads[lst0[0]][0].x, roads[lst0[0]][0].z)) == k else roads[lst0[0]][1]
		if _city_k(j.x, j.z) > 0.3:
			continue
		var lst: Array = []     # [road idx, first step direction (2D), dirt, bridge]
		for i in lst0:
			var o: Vector3 = roads[i][1] if _gkey(Vector2(roads[i][0].x, roads[i][0].z)) == k else roads[i][0]
			var dv := Vector2(o.x - j.x, o.z - j.z)
			if dv.length() < 0.3:
				continue
			lst.append([i, dv.normalized(), road_dirt[i], road_bridge[i]])
		if lst.size() < 2:
			continue
		lst.sort_custom(func(p, q): return (p[1] as Vector2).angle() < (q[1] as Vector2).angle())
		var n := lst.size()
		for m in n:
			if n == 2 and m == 1:
				break
			var A: Array = lst[m]
			var B: Array = lst[(m + 1) % n]
			if A[3] or B[3]:
				continue
			var ang := acos(clampf((A[1] as Vector2).dot(B[1]), -1.0, 1.0))
			if ang < deg_to_rad(25.0) or ang > deg_to_rad(155.0):
				continue
			var dirt: bool = A[2] or B[2]
			var r: float = 16.0 if dirt else 34.0
			var p1 = _walk_arm(at, k, A[0], r)
			var p2 = _walk_arm(at, k, B[0], r)
			if p1 == null or p2 == null:
				continue
			# On a steep hillside junction the curve would cut across the
			# slope and leave a bump: keep those as they are.
			if maxf(absf((p1 as Vector3).y - j.y), absf((p2 as Vector3).y - j.y)) > r * 0.07:
				continue
			var segs := 8
			var pts: Array = []
			for s in range(0, segs + 1):
				var t := float(s) / segs
				var q: Vector3 = p1 * (1.0 - t) * (1.0 - t) + j * 2.0 * (1.0 - t) * t + p2 * t * t
				# Height from the roads it joins (nearest ones weigh most), so
				# the curve meets them level: no step at the road's edge.
				q.y = _blend_road_height(q)
				pts.append(q)
			new_arcs.append([pts, dirt])
	for na in new_arcs:
		var pts2: Array = na[0]
		for s in range(1, pts2.size()):
			_add_arc(pts2[s - 1], pts2[s], na[1])


func _blend_road_height(q: Vector3) -> float:
	var key := Vector2i(floori(q.x / CHUNK), floori(q.z / CHUNK))
	var p := Vector2(q.x, q.z)
	var ws := 0.0
	var hs := 0.0
	for i in _road_grid.get(key, []):
		var a: Vector3 = roads[i][0]
		var b: Vector3 = roads[i][1]
		var a2 := Vector2(a.x, a.z)
		var ab := Vector2(b.x, b.z) - a2
		var t := clampf((p - a2).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		var d := p.distance_to(a2 + ab * t)
		if d > 20.0:
			continue
		var w := 1.0 / ((d + 0.5) * (d + 0.5))
		ws += w
		hs += w * lerpf(a.y, b.y, t)
	return hs / ws if ws > 0.0 else q.y


# The point r metres along a road from a junction (following its pieces
# through plain bends; stopping at the next junction or a bridge).
func _walk_arm(at: Dictionary, from_k: Vector2i, i: int, r: float):
	var k := from_k
	var left := r
	var seen := {}
	for guard in 200:
		seen[i] = true
		var a: Vector3 = roads[i][0]
		var b: Vector3 = roads[i][1]
		var start: Vector3 = a if _gkey(Vector2(a.x, a.z)) == k else b
		var end: Vector3 = b if start == a else a
		var l := Vector2(end.x - start.x, end.z - start.z).length()
		if l >= left:
			return start.lerp(end, left / l)
		left -= l
		k = _gkey(Vector2(end.x, end.z))
		if _junctions.has(k):
			return null if left > r * 0.5 else end
		var nxt := -1
		for c in at.get(k, []):
			if not seen.has(c) and not road_bridge[c]:
				nxt = c
		if nxt < 0:
			return null
		i = nxt
	return null


func _add_arc(a: Vector3, b: Vector3, dirt: bool) -> void:
	var idx := corner_arcs.size()
	corner_arcs.append([a, b, dirt])
	var mn := Vector2(minf(a.x, b.x), minf(a.z, b.z)) - Vector2.ONE * 30.0
	var mx := Vector2(maxf(a.x, b.x), maxf(a.z, b.z)) + Vector2.ONE * 30.0
	for cx in range(floori(mn.x / CHUNK), floori(mx.x / CHUNK) + 1):
		for cz in range(floori(mn.y / CHUNK), floori(mx.y / CHUNK) + 1):
			var key := Vector2i(cx, cz)
			if not _arc_grid.has(key):
				_arc_grid[key] = []
			_arc_grid[key].append(idx)


# ---- road grades across the whole network
# Tracks are built from many short pieces whose ends are shared, so a per-piece
# limit can't fix a steep hillside. This evens heights over every connected
# piece (max 16% roads, 24% dirt), keeping bridge decks, the city edge and
# track destinations (summits, sites) where they are.
var _grade_fixed := {}


func _gkey(p: Vector2) -> Vector2i:
	return Vector2i(roundi(p.x * 2.0), roundi(p.y * 2.0))


# Pieces that run within reach of another piece (beyond the junction they may
# share): a solid surface would overlap the other road's lanes, so those use
# the ground. A dirt track beside a main road is held at the road's level
# there (then climbs once it has turned away), so no cliff edges the road.
func _find_crowded() -> Dictionary:
	var pins := {}
	for i in roads.size():
		var a: Vector3 = roads[i][0]
		var b: Vector3 = roads[i][1]
		var wi: float = TRACK_W if road_dirt[i] else ROAD_W
		for t in [0.0, 0.25, 0.5, 0.75, 1.0]:
			var p3: Vector3 = a.lerp(b, t)
			var pp := Vector2(p3.x, p3.z)
			var key := Vector2i(floori(p3.x / CHUNK), floori(p3.z / CHUNK))
			if not _road_grid.has(key):
				continue
			for j in _road_grid[key]:
				if j == i:
					continue
				var c: Vector3 = roads[j][0]
				var e: Vector3 = roads[j][1]
				var wj: float = TRACK_W if road_dirt[j] else ROAD_W
				var near_shared := false
				for sv in [a, b]:
					for ov in [c, e]:
						if Vector2(sv.x, sv.z).distance_to(Vector2(ov.x, ov.z)) < 1.0 and pp.distance_to(Vector2(sv.x, sv.z)) < (wi + wj) * 0.5 + 4.0:
							near_shared = true
				if near_shared:
					continue
				var c2 := Vector2(c.x, c.z)
				var ce := Vector2(e.x, e.z) - c2
				var tt := clampf((pp - c2).dot(ce) / maxf(ce.length_squared(), 0.001), 0.0, 1.0)
				if pp.distance_to(c2 + ce * tt) < (wi + wj) * 0.5 + 1.5:
					_crowded[i] = true
					if road_dirt[i] and not road_dirt[j] and (t == 0.0 or t == 1.0):
						pins[_gkey(pp)] = lerpf(c.y, e.y, tt)
	return pins


var _junctions := {}       # road vertex keys where 3+ road pieces meet
var _crowded := {}         # road pieces running right beside another one (no solid surface)


func _limit_grades() -> void:
	var h := {}
	var deg := {}
	var dirs := {}
	var fixed := _grade_fixed.duplicate()
	var edges: Array = []
	for i in roads.size():
		var a: Vector3 = roads[i][0]
		var b: Vector3 = roads[i][1]
		var ka := _gkey(Vector2(a.x, a.z))
		var kb := _gkey(Vector2(b.x, b.z))
		h[ka] = a.y
		h[kb] = b.y
		deg[ka] = int(deg.get(ka, 0)) + 1
		deg[kb] = int(deg.get(kb, 0)) + 1
		var dir2 := Vector2(b.x - a.x, b.z - a.z).normalized()
		dirs[ka] = dirs.get(ka, []) + [dir2]
		dirs[kb] = dirs.get(kb, []) + [-dir2]
		if road_bridge[i]:
			fixed[ka] = true
			fixed[kb] = true
		for k in [[ka, a], [kb, b]]:
			if _city_k((k[1] as Vector3).x, (k[1] as Vector3).z) > 0.5:
				fixed[k[0]] = true
		var d := Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z))
		edges.append([ka, kb, (0.24 if road_dirt[i] else 0.16) * d])
	for kk in deg:
		if int(deg[kk]) >= 3:
			_junctions[kk] = true
		elif int(deg[kk]) == 2:
			# a sharp bend (the two pieces leave at less than ~145 degrees apart)
			var dd: Array = dirs[kk]
			if (dd[0] as Vector2).dot(dd[1]) > -0.82:
				_junctions[kk] = true
	_relax(h, fixed, edges)
	_write_heights(h)
	# Tracks right beside a main road: held at the road's (now final) level,
	# then everything is evened out once more around those points.
	var pins := _find_crowded()
	for pk in pins:
		if h.has(pk):
			h[pk] = pins[pk]
			fixed[pk] = true
	if not pins.is_empty():
		_relax(h, fixed, edges)
		_write_heights(h)


func _relax(h: Dictionary, fixed: Dictionary, edges: Array) -> void:
	for it in 60:
		var moved := false
		for e in edges:
			var dh: float = h[e[1]] - h[e[0]]
			var ex: float = absf(dh) - float(e[2])
			if ex <= 0.01:
				continue
			var fa: bool = fixed.has(e[0])
			var fb: bool = fixed.has(e[1])
			if fa and fb:
				continue
			var sg := signf(dh)
			if fa:
				h[e[1]] -= sg * ex
			elif fb:
				h[e[0]] += sg * ex
			else:
				h[e[0]] += sg * ex * 0.5
				h[e[1]] -= sg * ex * 0.5
			moved = true
		if not moved:
			break


func _write_heights(h: Dictionary) -> void:
	for i in roads.size():
		var a: Vector3 = roads[i][0]
		var b: Vector3 = roads[i][1]
		if not road_bridge[i]:
			a.y = maxf(float(h[_gkey(Vector2(a.x, a.z))]), SEA + 0.3)
			b.y = maxf(float(h[_gkey(Vector2(b.x, b.z))]), SEA + 0.3)
		roads[i] = [a, b]


var _ring_pts: Array = []
var houses: Array = []          # [pos, yaw, colour, size]
var map_tiles := {}             # chunk -> [n, rgb bytes, texture]: the minimap's ground picture
var map_marks := {}             # chunk -> [Vector3(x, kind, z)]: trees (0), rocks (1), small (2)
var _house_grid := {}           # chunk -> [house indices]


# Suburbs along the highways near the city, and hamlets on the ring road.
func _build_houses() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 31 + 5
	var spots: Array = []
	for dir in [Vector2(0, -1), Vector2(0, 1), Vector2(1, 0), Vector2(-1, 0)]:
		var perp := Vector2(-dir.y, dir.x)
		var d := city_half + 90.0
		while d < city_half + 950.0:
			for side in [-1.0, 1.0]:
				spots.append([dir * d + perp * side * 24.0, perp * -side])
			d += rng.randf_range(28.0, 40.0)
	for i in _ring_pts.size():
		var rp: Vector2 = _ring_pts[i]
		var nxt: Vector2 = _ring_pts[(i + 1) % _ring_pts.size()]
		var tan := (nxt - rp).normalized()
		var nrm := Vector2(-tan.y, tan.x)
		for k in 6:
			var along := 90.0 + k * 32.0
			var side := 1.0 if k % 2 == 0 else -1.0
			spots.append([rp + tan * along + nrm * side * 24.0, nrm * -side])
	var cols := [Color("e8d8c0"), Color("c9a27e"), Color("a9c4d8"), Color("e6b8a2"), Color("d8e0c8"), Color("f0e6d2"), Color("b9a0c8")]
	for sp in spots:
		var p: Vector2 = sp[0]
		var face: Vector2 = sp[1]
		var h := height(p.x, p.y)
		if h < SEA + 1.5 or _city_k(p.x, p.y) > 0.9:
			continue
		var rd = _road_info(p.x, p.y)
		if rd != null and rd[0] < ROAD_W * 0.5 + 6.0:
			continue
		var steep := false
		for o in [Vector2(5, 0), Vector2(-5, 0), Vector2(0, 5), Vector2(0, -5)]:
			if absf(height(p.x + o.x, p.y + o.y) - h) > 2.5:
				steep = true
		if steep:
			continue
		var idx := houses.size()
		var hsz := Vector3(rng.randf_range(8, 11), rng.randf_range(3.5, 6.5), rng.randf_range(7, 9))
		houses.append([Vector3(p.x, h, p.y), atan2(-face.x, -face.y), cols[rng.randi() % cols.size()], hsz, "house"])
		_house_pad(p, atan2(-face.x, -face.y), hsz, "house", h)
		var key := Vector2i(floori(p.x / CHUNK), floori(p.y / CHUNK))
		if not _house_grid.has(key):
			_house_grid[key] = []
		_house_grid[key].append(idx)
	_build_settlements()


func _add_houses(mb, shapes: Array, k: Vector2i) -> void:
	if not _house_grid.has(k):
		return
	for i in _house_grid[k]:
		var hd: Array = houses[i]
		var base: Vector3 = hd[0]
		var home := Vector2i(floori(base.x / CHUNK), floori(base.z / CHUNK)) == k
		_structure(mb if home else null, shapes, hd)


# Draws one building or object. mb == null means collision only.
func _structure(mb, shapes: Array, hd: Array) -> void:
	var base: Vector3 = hd[0]
	var bas := Basis(Vector3.UP, hd[1])
	var col: Color = hd[2]
	var sz: Vector3 = hd[3]
	var kind: String = hd[4]
	var front := bas * Vector3(0, 0, -1)
	var vis := [true]        # false: a ready-made model is drawn instead (solid boxes still go in)
	var B := func(center: Vector3, size: Vector3, c: Color, solid := true) -> void:
		if mb != null and vis[0]:
			mb.add_box(base + bas * center, size, c, bas)
		if solid:
			_box_col(shapes, base + bas * center, size, bas)
	var dark := Color("3a2a1a")
	var glass := Color("2b3f55")
	var snow := Color("eef2f6")
	match kind:
		"house", "farmhouse", "adobe", "cabin", "shack":
			var roof := Color("7a3b2e")
			if kind == "cabin":
				roof = snow
			elif kind == "shack":
				roof = Color("4e342e")
			elif kind == "adobe":
				roof = col.darkened(0.15)
			# Graphics Medium and up: a ready-made house (Kenney, CC0), fitted to
			# the plot, roof in this house's roof colour, walls in its colour.
			# The solid box stays the same.
			if MB.shape > 0 and mb != null and kind in ["house", "farmhouse", "cabin"] and _house_model(mb, base, bas, sz, col, roof, kind):
				vis[0] = false
			B.call(Vector3(0, sz.y / 2.0 - 1.0, 0), Vector3(sz.x, sz.y + 2.0, sz.z), col)
			if kind == "adobe":
				B.call(Vector3(0, sz.y + 0.2, 0), Vector3(sz.x + 0.3, 0.4, sz.z + 0.3), roof, false)
			elif not vis[0]:
				pass
			elif MB.shape == 0 or mb == null:
				B.call(Vector3(0, sz.y + 0.5, 0), Vector3(sz.x + 0.8, 1.0, sz.z + 0.8), roof, false)
				B.call(Vector3(0, sz.y + 1.2, 0), Vector3(sz.x - 1.5, 0.6, sz.z * 0.5), roof.darkened(0.1), false)
			else:
				# A pitched roof with the gable over the front, wooden planks on
				# cabins, a chimney.
				var rh: float = sz.x * 0.34
				mb.add_roof(base + bas * Vector3(0, sz.y, 0), Vector3(sz.x, rh, sz.z), roof, bas, 0.45)
				for gz in [-1.0, 1.0]:
					var zf: float = gz * (sz.z / 2.0 + 0.01)
					var c0: Vector3 = base + bas * Vector3(-sz.x / 2.0, sz.y, zf)
					var c1: Vector3 = base + bas * Vector3(sz.x / 2.0, sz.y, zf)
					var c2: Vector3 = base + bas * Vector3(0, sz.y + rh * 0.97, zf)
					mb.add_tri(c0, c1, c2, col.lightened(0.03), base + bas * Vector3(0, sz.y + rh * 0.3, 0))
				if kind == "cabin" or kind == "farmhouse":
					for k in int(sz.y / 0.45):
						for fz in [-1.0, 1.0]:
							B.call(Vector3(0, 0.3 + k * 0.45, fz * (sz.z / 2.0 + 0.015)), Vector3(sz.x, 0.05, 0.03), col.darkened(0.18), false)
				B.call(Vector3(sz.x * 0.25, sz.y + rh * 0.75, sz.z * 0.2), Vector3(0.7, rh * 1.2, 0.7), Color("8d6e63").darkened(0.1), false)
			B.call(Vector3(0, 1.0, -(sz.z / 2.0 + 0.02)), Vector3(1.2, 2.2, 0.06), dark, false)
			for wx in [-sz.x * 0.3, sz.x * 0.3]:
				B.call(Vector3(wx, 2.0, -(sz.z / 2.0 + 0.02)), Vector3(1.4, 1.1, 0.06), glass, false)
				if MB.shape > 0 and mb != null and vis[0]:
					# white frame and a sill
					B.call(Vector3(wx, 2.0, -(sz.z / 2.0 + 0.03)), Vector3(1.6, 0.1, 0.05), Color("f2efe8"), false)
					B.call(Vector3(wx, 2.6, -(sz.z / 2.0 + 0.03)), Vector3(1.6, 0.1, 0.05), Color("f2efe8"), false)
					B.call(Vector3(wx, 1.42, -(sz.z / 2.0 + 0.08)), Vector3(1.7, 0.08, 0.16), Color("f2efe8"), false)
			if MB.shape > 0 and mb != null and vis[0] and kind in ["house", "farmhouse", "cabin"]:
				# door frame and a little porch roof on two posts
				B.call(Vector3(0, 2.18, -(sz.z / 2.0 + 0.03)), Vector3(1.45, 0.12, 0.05), Color("f2efe8"), false)
				B.call(Vector3(0, 2.55, -(sz.z / 2.0 + 0.7)), Vector3(2.6, 0.1, 1.5), roof.darkened(0.05), false)
				for px in [-1.15, 1.15]:
					B.call(Vector3(px, 1.25, -(sz.z / 2.0 + 1.35)), Vector3(0.12, 2.5, 0.12), Color("f2efe8"), false)
			vis[0] = true
			if kind == "house":
				# Front path, 1 m slabs that follow the ground: flat where the
				# ground is flat, stairs where it slopes. Never floating.
				var prev_top := 0.0
				for k in 6:
					var lz := -(sz.z / 2.0 + 0.5 + k)
					var wp := base + bas * Vector3(0, 0, lz)
					var top := snappedf(height(wp.x, wp.z) - base.y, 0.18) + 0.06
					if k == 0:
						top = maxf(top, 0.06)
					var depth := maxf(0.35, absf(prev_top - top) + 0.35)
					B.call(Vector3(0, top - depth / 2.0, lz), Vector3(1.4, depth, 1.0), Color("b8b2a6"), false)
					prev_top = top
			if kind == "cabin" and (MB.shape == 0 or mb == null):
				B.call(Vector3(sz.x * 0.3, sz.y + 1.6, 0), Vector3(0.6, 1.6, 0.6), Color("5d4037"), false)
		"shop", "warehouse", "sawmill", "lodge":
			B.call(Vector3(0, sz.y / 2.0 - 1.0, 0), Vector3(sz.x, sz.y + 2.0, sz.z), col)
			var roof2 := snow if kind == "lodge" else col.darkened(0.3)
			B.call(Vector3(0, sz.y + 0.3, 0), Vector3(sz.x + 0.6, 0.6, sz.z + 0.6), roof2, false)
			if kind == "lodge":
				B.call(Vector3(0, sz.y + 1.4, 0), Vector3(sz.x - 2.0, 1.6, sz.z * 0.6), snow, false)
			var door_w := 6.0 if kind in ["warehouse", "sawmill"] else 2.2
			B.call(Vector3(0, minf(2.8, sz.y * 0.4), -(sz.z / 2.0 + 0.02)), Vector3(door_w, minf(5.0, sz.y * 0.7), 0.06), dark, false)
			if kind in ["shop", "lodge"]:
				B.call(Vector3(0, 2.0, -(sz.z / 2.0 + 0.03)), Vector3(sz.x * 0.7, 1.6, 0.06), glass, false)
				B.call(Vector3(0, sz.y - 0.8, -(sz.z / 2.0 + 0.04)), Vector3(sz.x * 0.6, 0.8, 0.06), Color("f5f5f5"), false)
		"kiosk", "stall":
			B.call(Vector3(0, 0.5, 0), Vector3(sz.x * 0.75, 1.0, sz.z * 0.4), Color("d9c7a0"))
			B.call(Vector3(0, sz.y, 0), Vector3(sz.x, 0.12, sz.z), col, false)
			B.call(Vector3(0, sz.y + 0.3, -sz.z * 0.5 + 0.05), Vector3(sz.x * 0.85, 0.5, 0.08), col.darkened(0.35), false)
			for sx in [-sz.x * 0.4, sz.x * 0.4]:
				B.call(Vector3(sx, sz.y * 0.5, -sz.z * 0.3), Vector3(0.08, sz.y, 0.08), Color("555555"), false)
		"containers":
			for k in 3:
				var off := Vector3((k - 1) * 2.7, 0, 0)
				var levels := 1 + (k + int(base.x)) % 3
				for l in levels:
					var cc: Color = [col, col.darkened(0.25), col.lightened(0.15)][(k + l) % 3]
					B.call(off + Vector3(0, 1.3 + l * 2.6, 0), Vector3(2.5, 2.6, 6.0), cc)
		"crane":
			for sx in [-1.2, 1.2]:
				for sz2 in [-1.2, 1.2]:
					B.call(Vector3(sx, 8.0, sz2), Vector3(0.5, 16.0, 0.5), col)
			B.call(Vector3(0, 17.0, 0), Vector3(3.2, 2.0, 3.2), col.darkened(0.2))
			B.call(Vector3(0, 18.5, -9.0), Vector3(1.0, 1.0, 24.0), col, false)
			B.call(Vector3(0, 12.0, -18.0), Vector3(0.1, 13.0, 0.1), Color("333333"), false)
		"pier":
			var deck := SEA + 1.4 - base.y
			B.call(Vector3(0, deck, -sz.z / 2.0 + 4.0), Vector3(sz.x, 0.4, sz.z), col)
			var zz := 0.0
			while zz < sz.z:
				for sx in [-sz.x / 2.0 + 0.3, sz.x / 2.0 - 0.3]:
					B.call(Vector3(sx, deck - 3.0, -zz + 4.0), Vector3(0.4, 6.0, 0.4), col.darkened(0.3), false)
				zz += 8.0
		"boat":
			var wl := SEA + 0.2 - base.y
			B.call(Vector3(0, wl + 0.6, 0), Vector3(sz.x, 1.2, sz.z), col)
			B.call(Vector3(0, wl + 0.6, -sz.z / 2.0 - 0.8), Vector3(sz.x * 0.6, 1.0, 1.6), col)
			B.call(Vector3(0, wl + 1.8, 1.0), Vector3(sz.x * 0.7, 1.4, 3.0), Color("ecf0f1"))
			B.call(Vector3(0, wl + 1.9, -0.55), Vector3(sz.x * 0.6, 0.6, 0.06), glass, false)
			B.call(Vector3(0, wl + 0.15, 0), Vector3(sz.x + 0.05, 0.3, sz.z + 0.05), Color("8e2b2b"), false)
		"lift":
			B.call(Vector3(0, sz.y / 2.0, 0), Vector3(0.6, sz.y, 0.6), col)
			B.call(Vector3(0, sz.y, 0), Vector3(3.0, 0.3, 0.3), col, false)
		"igloo":
			for l in 4:
				var w := sz.x * (1.0 - l * 0.22)
				B.call(Vector3(0, 0.4 + l * 0.75, 0), Vector3(w, 0.8, w), col.darkened(l * 0.02))
			B.call(Vector3(0, 0.7, -sz.z / 2.0 - 0.6), Vector3(1.4, 1.4, 1.6), col.darkened(0.05))
			B.call(Vector3(0, 0.6, -sz.z / 2.0 - 1.41), Vector3(0.9, 1.1, 0.02), Color("223344"), false)
		"campfire":
			B.call(Vector3(0, 0.15, 0), Vector3(1.6, 0.3, 1.6), Color("555555"), false)
			B.call(Vector3(0, 0.5, 0), Vector3(0.6, 0.6, 0.6), Color("ff8c1a"), false)
		"logs":
			for l in 3:
				B.call(Vector3(0, 0.4 + l * 0.7, (l % 2) * 0.3), Vector3(sz.x, 0.7, sz.z * (1.0 - l * 0.25)), col.darkened(l * 0.05))
		"pool":
			if mb != null:
				mb.add_box(base + Vector3(0, 0.08, 0), Vector3(sz.x, 0.12, sz.z), col, bas)
				mb.add_box(base + Vector3(0, 0.05, 0), Vector3(sz.x + 2.0, 0.08, sz.z + 2.0), Color("d9c48f"), bas)
		"palm":
			var t := Basis(Vector3.RIGHT, 0.15)
			B.call(Vector3(0, 2.6, 0), Vector3(0.35, 5.2, 0.35), Color("8a6a45"))
			for q in 4:
				var bq := Basis(Vector3.UP, q * PI / 2.0 + 0.4)
				if mb != null:
					mb.add_box(base + Vector3(0, 5.2, 0) + bq * Vector3(0, 0, 1.2), Vector3(0.6, 0.12, 2.6), col, bq)
		"barn":
			B.call(Vector3(0, sz.y / 2.0 - 1.0, 0), Vector3(sz.x, sz.y + 2.0, sz.z), col)
			B.call(Vector3(0, sz.y + 0.9, 0), Vector3(sz.x + 0.6, 1.8, sz.z * 0.7), Color("5d4037"), false)
			B.call(Vector3(0, sz.y * 0.35, -(sz.z / 2.0 + 0.03)), Vector3(4.0, sz.y * 0.7, 0.06), Color("f5f5f5"), false)
			B.call(Vector3(0, sz.y * 0.35, -(sz.z / 2.0 + 0.05)), Vector3(3.6, sz.y * 0.65, 0.06), col.darkened(0.25), false)
		"silo":
			B.call(Vector3(0, sz.y / 2.0, 0), Vector3(sz.x, sz.y, sz.z), col)
			B.call(Vector3(0, sz.y + 0.6, 0), Vector3(sz.x * 0.8, 1.2, sz.z * 0.8), col.darkened(0.15), false)
		"lighthouse":
			for l in 6:
				var c2 := Color("d0202a") if l % 2 == 1 else col
				B.call(Vector3(0, 2.2 + l * 4.0, 0), Vector3(sz.x - l * 0.35, 4.0, sz.z - l * 0.35), c2)
			B.call(Vector3(0, 25.5, 0), Vector3(2.6, 2.2, 2.6), Color("fff3b0"), false)
			B.call(Vector3(0, 27.0, 0), Vector3(3.2, 0.8, 3.2), Color("333333"), false)
		"deco":
			B.call(Vector3(0, sz.y / 2.0, 0), sz, col, false)
		"fuel":
			# Canopy on four posts, two pumps, and the little shop behind.
			for sx in [-sz.x * 0.4, sz.x * 0.4]:
				for sz2 in [-sz.z * 0.3, sz.z * 0.3]:
					B.call(Vector3(sx, 2.4, sz2), Vector3(0.3, 4.8, 0.3), Color("eceff1"))
			B.call(Vector3(0, 4.9, 0), Vector3(sz.x, 0.5, sz.z * 0.8), col, false)
			B.call(Vector3(0, 4.55, 0), Vector3(sz.x - 0.2, 0.2, sz.z * 0.8 - 0.2), Color("fff8e1"), false)
			for px in [-2.5, 2.5]:
				B.call(Vector3(px, 0.15, 0), Vector3(1.6, 0.3, 0.9), Color("9e9e9e"))
				B.call(Vector3(px, 0.95, 0), Vector3(0.7, 1.3, 0.5), Color("e53935"))
				B.call(Vector3(px, 1.35, -0.26), Vector3(0.45, 0.3, 0.02), Color("263238"), false)
			B.call(Vector3(0, 0.02, 0), Vector3(sz.x + 2.0, 0.04, sz.z), Color("616161"), false)
			B.call(Vector3(0, 1.6, sz.z * 0.5 + 3.0), Vector3(8.0, 3.2, 5.0), Color("f5f5f5"))
			B.call(Vector3(0, 2.8, sz.z * 0.5 + 0.48), Vector3(7.0, 0.6, 0.05), col, false)
		"lamp":
			B.call(Vector3(0, 3.0, 0), Vector3(0.16, 6.0, 0.16), Color("3d4249"))
			B.call(Vector3(0, 5.95, -0.8), Vector3(0.1, 0.1, 1.6), Color("3d4249"), false)
		"board":
			# Sign board on two posts; the text is added by boards.gd.
			for sx in [-sz.x * 0.4, sz.x * 0.4]:
				B.call(Vector3(sx, (sz.y + 0.2) / 2.0, 0.05), Vector3(0.14, sz.y + 0.2, 0.14), Color("5d4037"))
			B.call(Vector3(0, sz.y - sz.z / 2.0, 0), Vector3(sz.x, sz.z, 0.1), col)
		"hedge":
			B.call(Vector3(0, sz.y / 2.0, 0), sz, col)
		"dome":
			for l in 5:
				var f := 1.0 - l * 0.19
				B.call(Vector3(0, sz.y * (l * 0.2 + 0.1), 0), Vector3(sz.x * f, sz.y * 0.2, sz.z * f), col.darkened(l * 0.03), l < 2)
		"fountain":
			B.call(Vector3(0, 0.4, 0), Vector3(sz.x, 0.8, sz.z), Color("d8d2c4"))
			B.call(Vector3(0, 0.75, 0), Vector3(sz.x - 1.0, 0.1, sz.z - 1.0), col, false)
			B.call(Vector3(0, 1.6, 0), Vector3(1.0, 2.4, 1.0), Color("d8d2c4"), false)
			B.call(Vector3(0, 2.9, 0), Vector3(2.6, 0.3, 2.6), Color("d8d2c4"), false)
		"flag":
			B.call(Vector3(0, sz.y / 2.0, 0), Vector3(0.2, sz.y, 0.2), Color("bdbdbd"))
			B.call(Vector3(1.3, sz.y - 1.0, 0), Vector3(2.4, 1.5, 0.06), col, false)
			B.call(Vector3(1.3, sz.y - 1.25, 0), Vector3(2.4, 0.5, 0.07), Color("f2f2f2"), false)
		"fence":
			B.call(Vector3(0, sz.y / 2.0, 0), Vector3(sz.x, sz.y, 0.2), col.lightened(0.25), false)
			_box_col(shapes, base + bas * Vector3(0, sz.y / 2.0, 0), Vector3(sz.x, sz.y, 0.3), bas)
			var px := -sz.x / 2.0
			while px <= sz.x / 2.0 + 0.1:
				B.call(Vector3(px, sz.y / 2.0 + 0.1, 0), Vector3(0.18, sz.y + 0.2, 0.3), col, false)
				px += 4.0
			B.call(Vector3(0, sz.y + 0.15, 0), Vector3(sz.x, 0.12, 0.3), col, false)
		"dish":
			B.call(Vector3(0, sz.y * 0.35, 0), Vector3(0.5, sz.y * 0.7, 0.5), Color("9e9e9e"))
			var tilt := Basis(Vector3.UP, hd[1]) * Basis(Vector3.RIGHT, -0.7)
			if mb != null:
				mb.add_box(base + Vector3(0, sz.y * 0.75, 0), Vector3(sz.x, sz.x, 0.35), col, tilt)
				mb.add_box(base + Vector3(0, sz.y * 0.75, 0) + tilt * Vector3(0, 0, -1.4), Vector3(0.3, 0.3, 2.6), Color("757575"), tilt)
		"watchtower":
			for sx in [-1.6, 1.6]:
				for sz2 in [-1.6, 1.6]:
					B.call(Vector3(sx, sz.y / 2.0, sz2), Vector3(0.3, sz.y, 0.3), col)
			B.call(Vector3(0, sz.y, 0), Vector3(sz.x + 0.6, 0.3, sz.z + 0.6), col)
			B.call(Vector3(0, sz.y + 1.6, 0), Vector3(sz.x, 0.2, sz.z), col.darkened(0.2), false)
			B.call(Vector3(0, sz.y + 0.7, -sz.z / 2.0), Vector3(sz.x, 1.1, 0.15), col, false)
			for lx in [-0.25, 0.25]:
				B.call(Vector3(lx, sz.y / 2.0, sz.z / 2.0 + 0.35), Vector3(0.06, sz.y, 0.06), col.lightened(0.2), false)
			for k in int(sz.y / 0.4):
				B.call(Vector3(0, 0.3 + k * 0.4, sz.z / 2.0 + 0.35), Vector3(0.5, 0.05, 0.05), col.lightened(0.2), false)
		"hull":
			var roll := bas * Basis(Vector3.BACK, 0.35)
			if mb != null:
				mb.add_box(base + Vector3(0, sz.y * 0.4, 0), Vector3(sz.x, sz.y, sz.z), col, roll)
				mb.add_box(base + Vector3(0, sz.y * 0.4, 0) + roll * Vector3(0, 0, -sz.z / 2.0 - 1.5), Vector3(sz.x * 0.5, sz.y * 0.8, 3.0), col.darkened(0.1), roll)
				mb.add_box(base + roll * Vector3(0, sz.y + 4.0, 2.0), Vector3(0.4, 9.0, 0.4), Color("4e342e"), roll * Basis(Vector3.RIGHT, 0.4))
				mb.add_box(base + Vector3(0, sz.y * 0.4, 0) + roll * Vector3(sz.x * 0.51, 0, 3.0), Vector3(0.05, 1.6, 2.4), Color("1a1a1a"), roll)
			_box_col(shapes, base + Vector3(0, sz.y * 0.4, 0), Vector3(sz.x, sz.y, sz.z), roll)
		"cave":
			# A hollow rock hill: the room is sz (w, h, depth), entrance faces -z.
			var w := sz.x
			var h := sz.y
			var d := sz.z
			B.call(Vector3(-(w / 2.0 + 2.0), h / 2.0, 0), Vector3(4.0, h, d + 4.0), col)
			B.call(Vector3(w / 2.0 + 2.0, h / 2.0, 0), Vector3(4.0, h, d + 4.0), col.darkened(0.05))
			B.call(Vector3(0, h / 2.0, d / 2.0 + 2.0), Vector3(w + 8.0, h, 4.0), col)
			B.call(Vector3(0, h + 1.5, 0), Vector3(w + 8.0, 3.0, d + 4.0), col.darkened(0.08))
			B.call(Vector3(0, h + 4.0, 2.0), Vector3(w + 4.0, 2.5, d - 2.0), col.lightened(0.05))
			B.call(Vector3(-(w / 2.0 + 5.5), h * 0.45, 1.0), Vector3(4.0, h * 0.9, d), col.darkened(0.1))
			B.call(Vector3(w / 2.0 + 5.5, h * 0.4, 2.0), Vector3(4.0, h * 0.8, d - 2.0), col.darkened(0.1))
			B.call(Vector3(0, 0.05, 0), Vector3(w, 0.1, d), Color("2a2520"), false)
			B.call(Vector3(0, h - 0.05, 0), Vector3(w, 0.1, d), Color("1e1a17"), false)
		"plane":
			var pb := bas * Basis(Vector3.BACK, 0.25) * Basis(Vector3.RIGHT, 0.12)
			if mb != null:
				mb.add_box(base + Vector3(0, 1.6, 0), Vector3(sz.x, sz.y, sz.z), col, pb)
				mb.add_box(base + Vector3(0, 1.6, 0) + pb * Vector3(0, 0.2, 1.0), Vector3(9.0, 0.3, 3.0), col.darkened(0.05), pb)
				mb.add_box(base + Vector3(0, 1.6, 0) + pb * Vector3(0, 1.8, -9.0), Vector3(0.3, 3.0, 2.0), Color("d32f2f"), pb)
				mb.add_box(base + Vector3(0, 1.6, 0) + pb * Vector3(0, 0.6, 9.5), Vector3(2.4, 1.0, 1.2), Color("263238"), pb)
				mb.add_box(base + Vector3(0, 1.6, 0) + pb * Vector3(0, 0, 3.0), Vector3(sz.x + 0.05, 0.8, 0.3), Color("d32f2f"), pb)
			_box_col(shapes, base + Vector3(0, 1.6, 0), Vector3(sz.x, sz.y, sz.z), pb)
		"radiotower":
			var hh := sz.y
			var lvl := 0.0
			while lvl < hh:
				var f := 1.0 - lvl / hh * 0.6
				for sx in [-1.0, 1.0]:
					for sz2 in [-1.0, 1.0]:
						B.call(Vector3(sx * sz.x * 0.5 * f, lvl + 3.0, sz2 * sz.z * 0.5 * f), Vector3(0.22, 6.0, 0.22), col if int(lvl / 6.0) % 2 == 0 else Color("f2f2f2"), lvl < 6.0)
				B.call(Vector3(0, lvl + 6.0, 0), Vector3(sz.x * f, 0.15, sz.z * f), Color("9e9e9e"), false)
				lvl += 6.0
			# A standing platform at the top and a ladder up the front.
			B.call(Vector3(0, hh - 0.1, 0), Vector3(2.6, 0.2, 2.6), Color("9e9e9e"))
			B.call(Vector3(0, hh + 0.6, -1.3), Vector3(2.6, 0.08, 0.06), Color("9e9e9e"), false)
			B.call(Vector3(0, hh + 0.6, 1.3), Vector3(2.6, 0.08, 0.06), Color("9e9e9e"), false)
			for lx in [-0.25, 0.25]:
				B.call(Vector3(lx, hh / 2.0, -sz.z * 0.5 - 0.15), Vector3(0.06, hh, 0.06), Color("bdbdbd"), false)
			B.call(Vector3(0, hh + 2.0, 0), Vector3(0.3, 4.0, 0.3), Color("9e9e9e"), false)
			B.call(Vector3(0, hh + 4.2, 0), Vector3(0.6, 0.6, 0.6), Color("ff1744"), false)
		"mudtrack":
			# An oval of mud: straight sides plus corner pieces.
			var hx := sz.x / 2.0
			var hz := sz.z / 2.0
			B.call(Vector3(0, 0.06, -hz + 4.0), Vector3(sz.x - 16.0, 0.12, 9.0), col, false)
			B.call(Vector3(0, 0.06, hz - 4.0), Vector3(sz.x - 16.0, 0.12, 9.0), col, false)
			B.call(Vector3(-hx + 4.5, 0.06, 0), Vector3(9.0, 0.12, sz.z), col, false)
			B.call(Vector3(hx - 4.5, 0.06, 0), Vector3(9.0, 0.12, sz.z), col, false)
			B.call(Vector3(0, 0.07, 0), Vector3(sz.x - 20.0, 0.12, 8.0), col.darkened(0.15), false)
			for k in 10:
				B.call(Vector3(-hx + 10.0 + k * (sz.x - 20.0) / 9.0, 0.4, -hz + 9.0), Vector3(0.8, 0.8, 0.8), Color("e65100") if k % 2 == 0 else Color("f2f2f2"), false)
		"ramp":
			var rb := bas * Basis(Vector3.RIGHT, -atan2(sz.y, sz.z))
			var rlen := sqrt(sz.y * sz.y + sz.z * sz.z)
			if mb != null:
				mb.add_box(base + bas * Vector3(0, sz.y / 2.0 - 0.15, 0), Vector3(sz.x, 0.3, rlen), col, rb)
			_box_col(shapes, base + bas * Vector3(0, sz.y / 2.0 - 0.15, 0), Vector3(sz.x, 0.3, rlen), rb)
			B.call(Vector3(0, sz.y / 2.0 - 0.5, sz.z / 2.0 - 0.3), Vector3(sz.x, sz.y - 1.0, 0.6), col.darkened(0.2))
		"bleachers":
			for l in 4:
				B.call(Vector3(0, 0.5 + l * 0.9, l * 1.2 - 1.8), Vector3(sz.x, 1.0, 1.2), col.darkened(l * 0.05))
		"umbrella":
			B.call(Vector3(0, sz.y / 2.0, 0), Vector3(0.08, sz.y, 0.08), Color("eceff1"), false)
			if mb != null:
				for q in 4:
					var bq := bas * Basis(Vector3.UP, q * PI / 4.0)
					mb.add_box(base + Vector3(0, sz.y, 0), Vector3(sz.x, 0.1, sz.x * 0.42), col if q % 2 == 0 else col.lightened(0.5), bq)
		"towel":
			B.call(Vector3(0, 0.02, 0), sz, col, false)
		"runway":
			B.call(Vector3(0, 0.04, 0), sz, col, false)
			var nn := int(sz.x / 24.0)
			for k in nn:
				B.call(Vector3(-sz.x / 2.0 + 12.0 + k * 24.0, 0.1, 0), Vector3(10.0, 0.02, 0.6), Color("fafafa"), false)
			for e in [-1.0, 1.0]:
				for k in 6:
					B.call(Vector3(e * (sz.x / 2.0 - 8.0), 0.1, -sz.z * 0.4 + k * sz.z * 0.16), Vector3(12.0, 0.02, 1.2), Color("fafafa"), false)
		"jet":
			B.call(Vector3(0, 2.4, 0), Vector3(sz.x, sz.y, sz.z), col)
			B.call(Vector3(0, 2.2, -sz.z * 0.5 - 0.6), Vector3(sz.x * 0.8, sz.y * 0.8, 1.4), col.darkened(0.05), false)
			B.call(Vector3(0, 1.8, 0.5), Vector3(sz.z * 1.05, 0.3, 4.0), col.darkened(0.08))
			B.call(Vector3(0, 6.0, sz.z * 0.44), Vector3(0.3, 4.0, 3.0), Color("1565c0"), false)
			B.call(Vector3(0, 3.6, sz.z * 0.45), Vector3(sz.z * 0.34, 0.25, 2.0), col.darkened(0.08), false)
			B.call(Vector3(0, 2.8, 0), Vector3(sz.x + 0.04, 0.3, sz.z), Color("1565c0"), false)
			for x in [-sz.z * 0.24, sz.z * 0.24]:
				B.call(Vector3(x, 1.1, -0.6), Vector3(1.4, 1.4, 3.0), Color("90a4ae"))
			for z in [-sz.z * 0.36, sz.z * 0.2]:
				B.call(Vector3(0, 0.45, z), Vector3(0.6, 0.9, 0.6), Color("212121"), false)
		"tent":
			var lb := bas * Basis(Vector3.BACK, 0.75)
			var rb2 := bas * Basis(Vector3.BACK, -0.75)
			if mb != null:
				mb.add_box(base + bas * Vector3(-0.8, sz.y * 0.48, 0), Vector3(0.08, sz.y * 1.4, sz.z), col, lb)
				mb.add_box(base + bas * Vector3(0.8, sz.y * 0.48, 0), Vector3(0.08, sz.y * 1.4, sz.z), col.darkened(0.15), rb2)
				mb.add_box(base + bas * Vector3(0, 0.03, 0), Vector3(sz.x, 0.06, sz.z), Color("4e342e"), bas)
			_box_col(shapes, base + bas * Vector3(0, sz.y * 0.4, sz.z * 0.25), Vector3(sz.x * 0.8, sz.y * 0.8, sz.z * 0.5), bas)
		_:
			B.call(Vector3(0, sz.y / 2.0, 0), sz, col)


# Returns [distance, road height] to the nearest road, or null if none near.
func _road_info(x: float, z: float):
	var key := Vector2i(floori(x / CHUNK), floori(z / CHUNK))
	if not _road_grid.has(key) and not _arc_grid.has(key):
		return null
	var best := INF
	var bh := 0.0
	var bw := ROAD_W
	var bb := false
	var p := Vector2(x, z)
	var on_real := false
	var paved_in := -1.0
	var paved_h := 0.0
	var paved_b := false
	for i in _road_grid.get(key, []):
		var a: Vector3 = roads[i][0]
		var b: Vector3 = roads[i][1]
		var a2 := Vector2(a.x, a.z)
		var b2 := Vector2(b.x, b.z)
		var ab := b2 - a2
		var t := clampf((p - a2).dot(ab) / ab.length_squared(), 0.0, 1.0)
		var d := p.distance_to(a2 + ab * t)
		var w: float = TRACK_W if road_dirt[i] else ROAD_W
		if d < w * 0.5 + 0.5:
			on_real = true
		# On the asphalt of a main road, that road's level wins over a steep
		# track joining it (else the track's slope made a bump in the road).
		if not road_dirt[i] and d < ROAD_W * 0.5 and (paved_in < 0.0 or d < paved_in):
			paved_in = d
			paved_h = lerpf(a.y, b.y, t)
			paved_b = road_bridge[i] if i < road_bridge.size() else false
		# Compare by distance to the road's edge so a wide road beats a track beside it.
		if d - w * 0.5 < best - bw * 0.5:
			best = d
			bh = lerpf(a.y, b.y, t)
			bw = w
			bb = road_bridge[i] if i < road_bridge.size() else false
	if paved_in >= 0.0:
		return [paved_in, paved_h, ROAD_W, paved_b]
	# A rounded corner never overrides a road itself (inside its width).
	for i in _arc_grid.get(key, []):
		if on_real:
			break
		var a: Vector3 = corner_arcs[i][0]
		var b: Vector3 = corner_arcs[i][1]
		var a2 := Vector2(a.x, a.z)
		var ab := Vector2(b.x, b.z) - a2
		var t := clampf((p - a2).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		var d := p.distance_to(a2 + ab * t)
		var w: float = TRACK_W if corner_arcs[i][2] else ROAD_W
		if d - w * 0.5 < best - bw * 0.5:
			best = d
			bh = lerpf(a.y, b.y, t)
			bw = w
			bb = false
	if best > ROAD_W * 0.5 + 14.0:
		return null
	return [best, bh, bw, bb]


func on_road(x: float, z: float) -> bool:
	var r = _road_info(x, z)
	return r != null and r[0] < r[2] * 0.5 + 1.5


func on_dirt(x: float, z: float) -> bool:
	var r = _road_info(x, z)
	return r != null and r[2] < ROAD_W and r[0] < r[2] * 0.5 + 1.0


# ---------------------------------------------------------------- villages

# Settlements across the island, each suited to its region.
# kind: village, town, port, ski_lodge, snow_camp, lumber, oasis, farm, lighthouse
func _build_villages() -> void:
	var spots := [
		["Pinewood", Vector2(0, -2380), "forest", "village"],
		["Timber Camp", Vector2(-2700, -1500), "forest", "lumber"],
		["Elk Ridge", Vector2(2400, -1800), "forest", "village"],
		["Frostpeak Lodge", Vector2(-1550, -3200), "snow", "ski_lodge"],
		["Igloo Camp", Vector2(1100, -3350), "snow", "snow_camp"],
		["Glacier Bay", Vector2(-300, -3300), "snow", "port", Vector2(0, -1)],
		["Prairie Rest", Vector2(-2380, 0), "dry", "village"],
		["Coyote Flats", Vector2(-1300, 1400), "dry", "village"],
		["Dune Rock", Vector2(-2350, 2750), "desert", "town"],
		["Oasis Springs", Vector2(-3200, 1800), "desert", "oasis"],
		["Saltwater Cove", Vector2(-1500, 3400), "desert", "port", Vector2(0, 1)],
		["Greenfield", Vector2(2380, 0), "farm", "town"],
		["Millbrook", Vector2(2000, 1500), "farm", "farm"],
		["Oakfield", Vector2(3300, -600), "farm", "farm"],
		["Sunny Bay", Vector2(2050, 3250), "coast", "village"],
		["Harbor Point", Vector2(0, 3300), "coast", "port", Vector2(0, 1)],
		["Port Marlin", Vector2(3500, 800), "farm", "port", Vector2(1, 0)],
		["Lighthouse Point", Vector2(3200, 2500), "coast", "lighthouse", Vector2(0.7, 0.7)],
	]
	for sp in spots:
		var pos: Vector2 = sp[1]
		var sea := Vector2.ZERO
		if sp.size() > 4:
			# Walk towards the sea and settle right at the shore.
			sea = (sp[4] as Vector2).normalized()
			var p := pos
			for i in 120:
				var nxt := p + sea * 20.0
				if base_height(nxt.x, nxt.y) < SEA + 1.0:
					break
				p = nxt
			pos = p - sea * 30.0
		villages.append({"name": sp[0], "pos": pos, "biome": sp[2], "kind": sp[3], "sea": sea})


func near_settlement(x: float, z: float, r := 80.0) -> bool:
	for v in villages:
		if (v.pos as Vector2).distance_to(Vector2(x, z)) < r:
			return true
	return false


# Building plans for every settlement (filled into the same list as suburb houses).
func _build_settlements() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 77 + 3
	for v in villages:
		var c: Vector2 = v.pos
		match v.kind:
			"village":
				_ring_of(c, "house", 8, 26.0, 46.0, rng, v.biome)
				_place(c + Vector2(8, 8), "kiosk", 0.0, Color("e67e22"), Vector3(3, 2.5, 2), rng)
			"town":
				_ring_of(c, "house", 10, 28.0, 42.0, rng, v.biome)
				_ring_of(c, "house", 14, 58.0, 74.0, rng, v.biome)
				_place(c + Vector2(14, -10), "shop", 0.3, Color("d35400"), Vector3(16, 6, 10), rng)
				_place(c + Vector2(-16, 12), "shop", 2.1, Color("2980b9"), Vector3(14, 7, 10), rng)
				_place(c + Vector2(6, 14), "kiosk", 0.0, Color("e74c3c"), Vector3(3, 2.5, 2), rng)
			"port":
				var sea: Vector2 = v.sea
				var yaw := atan2(-sea.x, -sea.y)
				var side := Vector2(-sea.y, sea.x)
				_place(c + sea * 6.0 + side * -30.0, "warehouse", yaw, Color("7f8c8d"), Vector3(26, 9, 16), rng)
				_place(c + sea * 6.0 + side * 34.0, "warehouse", yaw, Color("a04030"), Vector3(22, 8, 14), rng)
				for k in 4:
					_place(c + side * (-6.0 + k * 9.0) + sea * -8.0, "containers", yaw, [Color("c0392b"), Color("2471a3"), Color("1e8449"), Color("d4ac0d")][k], Vector3(6, 2.6, 2.5), rng)
				_place(c + sea * 14.0 + side * 12.0, "crane", yaw, Color("f1c40f"), Vector3(3, 22, 3), rng)
				for k in 2:
					var pier_base := c + sea * 22.0 + side * (k * 34.0 - 17.0)
					_place(pier_base, "pier", yaw, Color("8a6a45"), Vector3(5, 1, 70), rng)
					_place(pier_base + sea * 40.0 + side * 6.5, "boat", yaw, [Color("f2f2f2"), Color("2e86c1")][k], Vector3(3, 2, 9), rng)
				_ring_of(c - sea * 60.0, "house", 8, 18.0, 36.0, rng, v.biome)
			"ski_lodge":
				_place(c, "lodge", 0.4, Color("7a4a2a"), Vector3(24, 9, 14), rng)
				_ring_of(c, "cabin", 8, 30.0, 52.0, rng, v.biome)
				for k in 8:
					_place(c + Vector2(40 + k * 45.0, -60 - k * 40.0), "lift", 0.6, Color("555555"), Vector3(0.6, 10, 0.6), rng)
			"snow_camp":
				for k in 7:
					var a := k * TAU / 7.0
					_place(c + Vector2(cos(a), sin(a)) * rng.randf_range(14, 26), "igloo", a, Color("f4f8fb"), Vector3(5, 3, 5), rng)
				_place(c + Vector2(30, 6), "cabin", 1.2, Color("6d4c41"), Vector3(8, 4, 7), rng)
				_place(c, "campfire", 0.0, Color("e67e22"), Vector3(1.6, 0.6, 1.6), rng)
			"lumber":
				_place(c, "sawmill", 0.3, Color("8d6e63"), Vector3(22, 7, 12), rng)
				for k in 5:
					_place(c + Vector2(26, -18 + k * 9.0), "logs", 0.3, Color("8b5a2b"), Vector3(6, 2, 3), rng)
				_ring_of(c, "cabin", 5, 34.0, 50.0, rng, v.biome)
			"oasis":
				_place(c, "pool", 0.0, Color("2f9ec4"), Vector3(26, 0.3, 18), rng)
				for k in 10:
					var a := k * TAU / 10.0
					_place(c + Vector2(cos(a) * 18.0, sin(a) * 14.0), "palm", 0.0, Color("3f8f3a"), Vector3.ONE, rng)
				_ring_of(c, "adobe", 7, 30.0, 46.0, rng, v.biome)
				for k in 3:
					_place(c + Vector2(-8 + k * 8.0, 24), "stall", 0.0, [Color("e74c3c"), Color("f1c40f"), Color("8e44ad")][k], Vector3(3, 2.4, 2.2), rng)
			"farm":
				_place(c, "farmhouse", 0.2, Color("f0e6d2"), Vector3(11, 6, 9), rng)
				_place(c + Vector2(28, 6), "barn", 0.2, Color("a93226"), Vector3(16, 9, 12), rng)
				_place(c + Vector2(-22, 14), "barn", 1.7, Color("a93226"), Vector3(14, 8, 11), rng)
				_place(c + Vector2(30, 26), "silo", 0.0, Color("bdc3c7"), Vector3(5, 14, 5), rng)
				_place(c + Vector2(38, 26), "silo", 0.0, Color("bdc3c7"), Vector3(5, 12, 5), rng)
				_ring_of(c, "house", 3, 50.0, 70.0, rng, v.biome)
			"lighthouse":
				var sea2: Vector2 = v.sea
				_place(c + sea2 * 18.0, "lighthouse", 0.0, Color("f2f2f2"), Vector3(5, 26, 5), rng)
				_place(c - sea2 * 6.0, "house", 0.0, Color("e8d8c0"), Vector3(9, 4.5, 8), rng)


func _ring_of(c: Vector2, kind: String, n: int, r0: float, r1: float, rng: RandomNumberGenerator, biome: String) -> void:
	var palette := {
		"forest": [Color("8b5a2b"), Color("a0522d"), Color("b5835a")],
		"snow": [Color("7a4a2a"), Color("5d4037"), Color("8d6e63")],
		"dry": [Color("b98b5e"), Color("d8c9a3"), Color("c49a6c")],
		"desert": [Color("d9b98c"), Color("c8a272"), Color("e0c9a0")],
		"farm": [Color("e8dcc0"), Color("d8e0c8"), Color("f0e6d2")],
		"coast": [Color("f2f2f2"), Color("8fd3e8"), Color("f7dc9f")],
	}
	var cols: Array = palette.get(biome, [Color("e8d8c0"), Color("c9a27e"), Color("a9c4d8")])
	var a0 := rng.randf() * TAU
	for k in n:
		var a := a0 + k * TAU / n + rng.randf_range(-0.15, 0.15)
		var r := rng.randf_range(r0, r1)
		var p := c + Vector2(cos(a), sin(a)) * r
		# Face the centre of the settlement.
		var yaw := atan2(cos(a), sin(a))
		var sz := Vector3(rng.randf_range(7, 10), rng.randf_range(3.5, 5.5), rng.randf_range(6.5, 8.5))
		if kind == "cabin":
			sz = Vector3(rng.randf_range(6, 8), rng.randf_range(3.2, 4.2), rng.randf_range(5.5, 7))
		_place(p, kind, yaw, cols[rng.randi() % cols.size()], sz, rng)


func _place(p: Vector2, kind: String, yaw: float, col: Color, size: Vector3, _rng: RandomNumberGenerator) -> void:
	var h := height(p.x, p.y)
	var on_water := h < SEA + 0.8
	if on_water and not (kind in ["pier", "boat"]):
		return
	if not (kind in ["pier", "boat", "lift"]):
		var rd = _road_info(p.x, p.y)
		if rd != null and rd[0] < ROAD_W * 0.5 + maxf(size.x, size.z) * 0.5:
			return
	var idx := houses.size()
	houses.append([Vector3(p.x, h, p.y), yaw, col, size, kind])
	_house_pad(p, yaw, size, kind, h)
	# Long piers span several chunks: register them everywhere they reach.
	var reach := maxf(size.x, size.z) * 0.5
	var keys := {}
	for o in [Vector2.ZERO, Vector2(reach, reach), Vector2(-reach, reach), Vector2(reach, -reach), Vector2(-reach, -reach)]:
		keys[Vector2i(floori((p.x + o.x) / CHUNK), floori((p.y + o.y) / CHUNK))] = true
	for key in keys:
		if not _house_grid.has(key):
			_house_grid[key] = []
		_house_grid[key].append(idx)


# ---------------------------------------------------------------- colours

func _color(x: float, z: float, h: float, slope: float, biome: String) -> Color:
	if h < SEA + 0.8:
		return Color("b8a67e")       # sand under / at the water
	if biome == "city":
		return Color("6c9e48")
	var c := Color("7aa846")
	match biome:
		"forest":
			c = Color("447f38")
		"meadow":
			c = Color("78a845")
		"snow":
			c = Color("6c9a58") if h < 60.0 else Color("cdd5de")
		"desert":
			c = Color("d4b072")
			if h > 30.0:
				c = Color("b8743f")
		"dry":
			c = Color("b0a35c") if (n_detail.get_noise_2d(x * 2.0, z * 2.0) > -0.2) else Color("98944f")
		"farm":
			var f := n_field.get_noise_2d(x, z)
			c = [Color("7ea64a"), Color("c2a84a"), Color("66973f"), Color("9a7448"), Color("a0b85e")][int((f * 0.5 + 0.5) * 4.99)]
		"coast":
			c = Color("74a648")
			# Wide sandy beaches along the south coast, blending into grass.
			var sand_top := 6.5 + n_detail.get_noise_2d(x * 0.5, z * 0.5) * 2.5
			if h < sand_top:
				c = Color("e0cc95")
			elif h < sand_top + 2.0:
				c = Color("e0cc95").lerp(c, (h - sand_top) / 2.0)
	# Soft patches of lighter / yellower grass (the low-poly meadow look).
	if biome in ["meadow", "forest", "coast", "snow"] and c.g > c.r:
		var pn := n_detail.get_noise_2d(x * 0.35 + 91.0, z * 0.35 - 47.0)
		c = c.lerp(Color("8fb954"), clampf(pn * 0.9, 0.0, 0.3))
	if slope < 0.72:
		c = c.lerp(Color("7d7a74"), 0.85)
	var snowline := 150.0 if biome != "snow" else 120.0
	if h > snowline + n_detail.get_noise_2d(x, z) * 20.0:
		c = Color("dde3ea") if slope > 0.6 else Color("c0c4ca")
	return c


# ---------------------------------------------------------------- streaming

func _ring_res(ring: int) -> int:
	if ring <= 1:
		return 32
	if ring <= 3:
		return 16
	return 8


func _process(_delta: float) -> void:
	if focus == null:
		return
	var fp := focus.global_position
	# Inside a building or a cutscene (staged far off the map): keep the land
	# around you as it is. Unloading it all and rebuilding it on the way back
	# was a big burst of work right when the world fills up again.
	if absf(fp.x) > HALF + 1500.0 or absf(fp.z) > HALF + 1500.0:
		return
	var c := Vector2i(floori(fp.x / CHUNK), floori(fp.z / CHUNK))
	_ahead_t -= _delta
	if _ahead_t <= 0.0:
		_ahead_t = 0.5
		var ex := _ahead_keys()
		if ex != _extra:
			_extra = ex
			_last_center = Vector2i(99999, 99999)
	if c != _last_center:
		_last_center = c
		_plan(c)
	# Without background threads: build one chunk per frame right here.
	if not threaded and _inflight.is_empty():
		if _queue.size() > 0:
			var job: Array = _queue.pop_front()
			_instantiate(_compute_chunk(job[0], job[1], job[2]))
		_build_map_rows(2)
		return
	# Start background jobs (two at a time), then add finished chunks.
	while threaded and _inflight.size() < 2 and _queue.size() > 0:
		var job: Array = _queue.pop_front()
		var key: Vector2i = job[0]
		if _inflight.has(key):
			continue
		_inflight[key] = job
		_tasks[key] = WorkerThreadPool.add_task(_job.bind(job[0], job[1], job[2], _bake_bytes(job[0])))
	# Add at most one finished chunk per frame: building its mesh and collision
	# on the main thread is the expensive part, so spreading it out stops the
	# stutter when you drive fast.
	_mutex.lock()
	var done: Array = []
	if not _done.is_empty():
		done.append(_done.pop_front())
	_mutex.unlock()
	for d in done:
		_inflight.erase(d.key)
		if _tasks.has(d.key):
			WorkerThreadPool.wait_for_task_completion(_tasks[d.key])
			_tasks.erase(d.key)
		if _wanted.has(d.key) and _wanted[d.key] == [d.res, d.col]:
			_instantiate(d)
	_build_map_rows(2)


var _inflight := {}
var _tasks := {}              # chunk -> WorkerThreadPool task id


# Never free the terrain while a background job is still using it.
func _exit_tree() -> void:
	for k in _tasks:
		WorkerThreadPool.wait_for_task_completion(_tasks[k])
	_tasks.clear()
var _done: Array = []
var _mutex := Mutex.new()
var _wanted := {}


func _job(k: Vector2i, res: int, col: bool, bk: Array = []) -> void:
	var d := _compute_chunk(k, res, col, bk)
	_mutex.lock()
	_done.append(d)
	_mutex.unlock()


# ---- Getting ready for where you're going (like big open-world games do):
# the land around the map marker (missions, jobs, rides, places you pick) and
# a look-ahead when you drive fast is built ahead of time, at full detail with
# collision, so arriving or teleporting there is instant. It's only built when
# everything around you is done (those jobs go last), and capped at 2 places
# x 9 pieces so it can never pile up.
const AHEAD_MAX := 18
var _extra: Dictionary = {}       # chunk -> true
var _ahead_t := 0.0


func _ahead_keys() -> Dictionary:
	var pts: Array = []
	if main != null:
		var nav = main.get("nav")
		if nav != null and nav.destination != null:
			pts.append(nav.destination)
		var pl = main.get("player")
		if pl != null and pl.is_driving() and is_instance_valid(pl.vehicle):
			var v: Vector3 = pl.vehicle.linear_velocity
			if v.length() > 18.0:
				pts.append(pl.vehicle.global_position + Vector3(v.x, 0, v.z) * 5.0)
	var out := {}
	for p in pts:
		var pc := Vector2i(floori(p.x / CHUNK), floori(p.z / CHUNK))
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				if out.size() < AHEAD_MAX:
					out[pc + Vector2i(dx, dz)] = true
	return out


func _plan(c: Vector2i) -> void:
	_queue.clear()
	_wanted.clear()
	for k in _extra:
		if absf((k.x + 0.5) * CHUNK) > HALF + 600 or absf((k.y + 0.5) * CHUNK) > HALF + 600:
			continue
		if maxi(absi(k.x - c.x), absi(k.y - c.y)) <= VIEW:
			continue      # already in the normal ring around you
		var res0 := _ring_res(0)
		_wanted[k] = [res0, true]
		var have0 = _chunks.get(k, null)
		if have0 == null or have0.res != res0 or not have0.collide:
			_queue.append([k, res0, true, 99])
	for dx in range(-VIEW, VIEW + 1):
		for dz in range(-VIEW, VIEW + 1):
			var k := c + Vector2i(dx, dz)
			var ring := maxi(absi(dx), absi(dz))
			if absf((k.x + 0.5) * CHUNK) > HALF + 600 or absf((k.y + 0.5) * CHUNK) > HALF + 600:
				continue
			var res := _ring_res(ring)
			var col := ring <= COLLIDE
			_wanted[k] = [res, col]
			var have = _chunks.get(k, null)
			if have == null or have.res != res or have.collide != col:
				_queue.append([k, res, col, ring])
	_queue.sort_custom(func(a, b): return a[3] < b[3])
	for k in _chunks.keys():
		if not _wanted.has(k):
			_chunks[k].node.queue_free()
			_chunks.erase(k)
			map_tiles.erase(k)
			map_marks.erase(k)


# Graphics level changed: every chunk is built again (props change shape).
func rebuild_all() -> void:
	for k in _chunks.keys():
		_chunks[k].node.queue_free()
	_chunks.clear()
	map_tiles.clear()
	map_marks.clear()
	_last_center = Vector2i(99999, 99999)


# Builds the chunks right around a point immediately (after teleports/loading).
func ensure_loaded(p: Vector3) -> void:
	var c := Vector2i(floori(p.x / CHUNK), floori(p.z / CHUNK))
	_last_center = c
	_plan(c)
	var keep: Array = []
	for job in _queue:
		var k: Vector2i = job[0]
		if maxi(absi(k.x - c.x), absi(k.y - c.y)) <= 1:
			_instantiate(_compute_chunk(job[0], job[1], job[2]))
		else:
			keep.append(job)
	_queue = keep


func has_collision_at(p: Vector3) -> bool:
	var k := Vector2i(floori(p.x / CHUNK), floori(p.z / CHUNK))
	return _chunks.has(k) and _chunks[k].collide


func loaded_chunks() -> int:
	return _chunks.size()


func pending_jobs() -> int:
	return _queue.size() + _inflight.size()


# Runs on a worker thread: pure data, no scene nodes.
func _compute_chunk(k: Vector2i, res: int, col: bool, bk_in = null) -> Dictionary:
	var out := {"key": k, "res": res, "col": col}
	var ox := k.x * CHUNK
	var oz := k.y * CHUNK
	var step := CHUNK / res
	var n := res + 1
	out.step = step
	out.n = n
	var all_city := true
	for cz in 3:
		for cx in 3:
			var x0 := ox + cx * CHUNK * 0.5
			var z0 := oz + cz * CHUNK * 0.5
			if maxf(absf(x0), absf(z0)) > city_half:
				all_city = false
	out.all_city = all_city
	if all_city:
		return out
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var hv := PackedFloat32Array()      # vertex heights (for collision)
	hv.resize(n * n)
	# The baked bytes are looked up on the main thread and handed over, so the
	# worker threads never touch shared data.
	var bk: Array = _baked_unpack(bk_in if bk_in != null else _bake_bytes(k))
	if not bk.is_empty() and BAKE_RES % res == 0:
		# Pre-built at export time: no noise maths here, just look it up.
		var H: PackedFloat32Array = bk[0]
		var C: PackedByteArray = bk[1]
		var stride: int = BAKE_RES / res
		var W := BAKE_RES + 3
		var CW := BAKE_RES + 1
		for j in n:
			for i in n:
				var fi := i * stride + 1
				var fj := j * stride + 1
				var h := H[fj * W + fi]
				var nrm := Vector3(H[fj * W + fi - 1] - H[fj * W + fi + 1], 2.0 * BAKE_STEP, H[(fj - 1) * W + fi] - H[(fj + 1) * W + fi]).normalized()
				verts.append(Vector3(ox + i * step, h, oz + j * step))
				norms.append(nrm)
				var ci := ((j * stride) * CW + i * stride) * 3
				cols.append(Color8(C[ci], C[ci + 1], C[ci + 2]).srgb_to_linear())
				hv[j * n + i] = h
	else:
		var hs := PackedFloat32Array()
		hs.resize((n + 2) * (n + 2))
		for j in n + 2:
			for i in n + 2:
				hs[j * (n + 2) + i] = height(ox + (i - 1) * step, oz + (j - 1) * step)
		for j in n:
			for i in n:
				var x := ox + i * step
				var z := oz + j * step
				var h := hs[(j + 1) * (n + 2) + i + 1]
				var hl := hs[(j + 1) * (n + 2) + i]
				var hr := hs[(j + 1) * (n + 2) + i + 2]
				var hd := hs[j * (n + 2) + i + 1]
				var hu := hs[(j + 2) * (n + 2) + i + 1]
				var nrm := Vector3(hl - hr, 2.0 * step, hd - hu).normalized()
				verts.append(Vector3(x, h, z))
				norms.append(nrm)
				cols.append(_vertex_color(x, z, h, nrm).srgb_to_linear())
				hv[j * n + i] = h
	# Minimap picture of this chunk: the ground's own colours, hill-shaded,
	# water in blue (deeper = darker). One RGB pixel per vertex.
	var mt := PackedByteArray()
	mt.resize(n * n * 3)
	var Lsun := Vector3(-0.5, 0.8, -0.35).normalized()
	for q in n * n:
		var hq := hv[q]
		var mc: Color
		if hq < SEA - 0.05:
			mc = Color("5aa6de").lerp(Color("1d5689"), clampf((SEA - hq) / 6.0, 0.0, 1.0))
		else:
			mc = cols[q].linear_to_srgb()
			var shd := clampf(0.5 + 0.65 * norms[q].dot(Lsun), 0.5, 1.15)
			mc = Color(mc.r * shd, mc.g * shd, mc.b * shd)
		mt[q * 3] = int(clampf(mc.r, 0.0, 1.0) * 255.0)
		mt[q * 3 + 1] = int(clampf(mc.g, 0.0, 1.0) * 255.0)
		mt[q * 3 + 2] = int(clampf(mc.b, 0.0, 1.0) * 255.0)
	out.map_tile = mt
	var idx := PackedInt32Array()
	for j in res:
		for i in res:
			var a := j * n + i
			idx.append_array([a, a + 1, a + n, a + 1, a + n + 1, a + n])
	var edges := [[0, 1], [n * (n - 1), 1], [0, n], [n - 1, n]]
	for e in edges:
		for s in n - 1:
			var v0: int = e[0] + s * e[1]
			var v1: int = v0 + e[1]
			var b0 := verts.size()
			verts.append(verts[v0] - Vector3.UP * 4.0)
			verts.append(verts[v1] - Vector3.UP * 4.0)
			norms.append(norms[v0])
			norms.append(norms[v1])
			cols.append(cols[v0])
			cols.append(cols[v1])
			idx.append_array([v0, v1, b0, v1, b0 + 1, b0])
			idx.append_array([v0, b0, v1, v1, b0, b0 + 1])
	out.verts = verts
	out.norms = norms
	out.cols = cols
	out.idx = idx
	if col:
		var data := PackedFloat32Array()
		data.resize(n * n)
		for j in n:
			for i in n:
				data[j * n + i] = hv[j * n + i] / step
		out.hdata = data
	var props := MB.new()
	props.far = res < 32
	var shapes: Array = []
	var marks: Array = []
	if res >= 16:
		_add_props(props, shapes, k, marks)
	if res >= 32 and MB.shape > 0:
		_add_clutter(props, k)
	out.marks = marks
	_add_houses(props, shapes, k)
	out.props = props
	out.shapes = shapes
	var roads_mb := MB.new()
	_add_roads(roads_mb, k, shapes if col else [])
	out.roads = roads_mb
	return out


func _vertex_color(x: float, z: float, h: float, nrm: Vector3) -> Color:
	var c := _color(x, z, h, nrm.y, biome_at(x, z))
	if h > SEA and on_road(x, z):
		c = Color("6b5038") if on_dirt(x, z) else Color("4a4c50")
	return c


# ---------------------------------------------------------------- pre-built (baked) terrain
# tools/bake_world (run before every export) saves every chunk's heights and colours
# at full detail into res://world/terrain.bin, so phones skip the noise maths.
# A fingerprint of the generator is stored with it: if the terrain code or seed
# changed and nobody re-baked, the file is ignored and chunks are computed as before.
const BAKE_PATH := "res://world/terrain.bin"
const BAKE_RES := 32
const BAKE_STEP := CHUNK / BAKE_RES
const BAKE_MAGIC := "WMT1"
const BAKE_H0 := -400.0        # lowest height that can be stored
const BAKE_HQ := 0.02          # 2 cm steps: -400 m .. +910 m
var _bake_data := PackedByteArray()
var _bake_index := {}          # Vector2i -> [offset, compressed length, raw length]
var baked := false


func bake_fingerprint() -> PackedFloat32Array:
	var f := PackedFloat32Array()
	var pts := [Vector2(0, 0), Vector2(1234, -987), Vector2(-3100, 2200), Vector2(2600, 2900), Vector2(-2000, -3500),
		Vector2(400, 1800), Vector2(-4100, 300), Vector2(3900, -1500), Vector2(-800, -1200), Vector2(1700, 600)]
	for p in pts:
		var h := height(p.x, p.y)
		f.append(h)
		var c := _vertex_color(p.x, p.y, h, Vector3.UP)
		f.append(c.r + c.g * 3.0 + c.b * 7.0)
	f.append(float(seed_value))
	f.append(city_half)
	f.append(float(_pads.size()))
	f.append(float(houses.size()))
	f.append(float(corner_arcs.size()))
	var ah := 0.0
	for ca in corner_arcs:
		ah += (ca[0] as Vector3).y
	f.append(fmod(ah, 1000.0))
	return f


func bake_chunk_bytes(k: Vector2i) -> PackedByteArray:
	var W := BAKE_RES + 3
	var CW := BAKE_RES + 1
	var ox := k.x * CHUNK
	var oz := k.y * CHUNK
	var H := PackedFloat32Array()
	H.resize(W * W)
	for j in W:
		for i in W:
			H[j * W + i] = height(ox + (i - 1) * BAKE_STEP, oz + (j - 1) * BAKE_STEP)
	var raw := PackedByteArray()
	raw.resize(W * W * 2 + CW * CW * 3)
	for q in W * W:
		raw.encode_u16(q * 2, clampi(roundi((H[q] - BAKE_H0) / BAKE_HQ), 0, 65535))
	var base := W * W * 2
	for j in CW:
		for i in CW:
			var fi := i + 1
			var fj := j + 1
			var nrm := Vector3(H[fj * W + fi - 1] - H[fj * W + fi + 1], 2.0 * BAKE_STEP, H[(fj - 1) * W + fi] - H[(fj + 1) * W + fi]).normalized()
			var c := _vertex_color(ox + i * BAKE_STEP, oz + j * BAKE_STEP, H[fj * W + fi], nrm)
			var o := base + (j * CW + i) * 3
			raw[o] = clampi(roundi(c.r * 255.0), 0, 255)
			raw[o + 1] = clampi(roundi(c.g * 255.0), 0, 255)
			raw[o + 2] = clampi(roundi(c.b * 255.0), 0, 255)
	return raw


func load_baked() -> void:
	baked = false
	_bake_index.clear()
	if not FileAccess.file_exists(BAKE_PATH):
		return
	var data := FileAccess.get_file_as_bytes(BAKE_PATH)
	if data.size() < 16 or data.slice(0, 4).get_string_from_ascii() != BAKE_MAGIC:
		return
	var nf := data.decode_u32(4)
	var count := data.decode_u32(8)
	var fp := bake_fingerprint()
	if nf != fp.size():
		push_warning("baked terrain ignored: generator changed (re-run tools/bake_world)")
		return
	var o := 12
	for q in nf:
		if absf(data.decode_float(o) - fp[q]) > 0.01:
			push_warning("baked terrain ignored: generator changed (re-run tools/bake_world)")
			return
		o += 4
	for q in count:
		var kx := data.decode_s16(o)
		var kz := data.decode_s16(o + 2)
		_bake_index[Vector2i(kx, kz)] = [data.decode_u32(o + 4), data.decode_u32(o + 8), data.decode_u32(o + 12)]
		o += 16
	_bake_data = data
	baked = true


# Main thread: this chunk's compressed bytes and size ([] if not baked).
func _bake_bytes(k: Vector2i) -> Array:
	if not baked:
		return []
	var e = _bake_index.get(k, null)
	if e == null:
		return []
	return [_bake_data.slice(e[0], e[0] + e[1]), int(e[2])]


# Any thread: decompress what _bake_bytes gave.
func _baked_unpack(bb: Array) -> Array:
	if bb.size() < 2:
		return []
	var raw: PackedByteArray = (bb[0] as PackedByteArray).decompress(int(bb[1]), FileAccess.COMPRESSION_ZSTD)
	if raw.size() != int(bb[1]):
		return []
	var W := BAKE_RES + 3
	var H := PackedFloat32Array()
	H.resize(W * W)
	for q in W * W:
		H[q] = raw.decode_u16(q * 2) * BAKE_HQ + BAKE_H0
	return [H, raw.slice(W * W * 2)]


# Main thread: turn computed data into nodes.
func _instantiate(d: Dictionary) -> void:
	var k: Vector2i = d.key
	if _chunks.has(k):
		_chunks[k].node.queue_free()
	var node := Node3D.new()
	add_child(node)
	_chunks[k] = {"node": node, "res": d.res, "collide": d.col}
	if d.has("map_tile"):
		map_tiles[k] = [int(d.n), d.map_tile, null]
	if d.has("marks") and not (d.marks as Array).is_empty():
		map_marks[k] = d.marks
	if d.all_city:
		return
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = d.verts
	arr[Mesh.ARRAY_NORMAL] = d.norms
	arr[Mesh.ARRAY_COLOR] = d.cols
	arr[Mesh.ARRAY_INDEX] = d.idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.surface_set_material(0, _mat)
	var mi := MeshInstance3D.new()
	mi.mesh = m
	node.add_child(mi)
	for extra in [d.props, d.roads]:
		if not extra.is_empty():
			var pm := MeshInstance3D.new()
			pm.mesh = extra.build(_mat)
			node.add_child(pm)
	if d.col:
		var body := StaticBody3D.new()
		body.add_to_group("terrain")
		body.add_to_group("climbable")
		node.add_child(body)
		var hm := HeightMapShape3D.new()
		hm.map_width = d.n
		hm.map_depth = d.n
		hm.map_data = d.hdata
		var cs := CollisionShape3D.new()
		cs.shape = hm
		cs.scale = Vector3.ONE * d.step
		cs.position = Vector3(k.x * CHUNK + CHUNK * 0.5, 0, k.y * CHUNK + CHUNK * 0.5)
		body.add_child(cs)
		if d.shapes.size() > 0:
			var pb := StaticBody3D.new()
			node.add_child(pb)
			for sh in d.shapes:
				var bcs := CollisionShape3D.new()
				var bx := BoxShape3D.new()
				bx.size = sh[1]
				bcs.shape = bx
				bcs.transform = Transform3D(sh[2], sh[0])
				pb.add_child(bcs)
	if main and main.has_method("on_chunk_built"):
		main.on_chunk_built(k, node, d.col)


func _add_roads(mb, k: Vector2i, shapes: Array = []) -> void:
	for ci in _arc_grid.get(k, []):
		var a: Vector3 = corner_arcs[ci][0]
		var b: Vector3 = corner_arcs[ci][1]
		var mid := (a + b) * 0.5
		if Vector2i(floori(mid.x / CHUNK), floori(mid.z / CHUNK)) != k:
			continue
		var d := b - a
		if d.length() < 0.2:
			continue
		var dirt: bool = corner_arcs[ci][2]
		var side := Vector3(-d.z, 0, d.x).normalized()
		var hw: float = (TRACK_W if dirt else ROAD_W) * 0.5
		var col := Color("3b3d40")
		if dirt:
			var bm := biome_at(mid.x, mid.z)
			col = Color("5a4430") if bm in ["farm", "forest", "meadow"] else (Color("c7ad7e") if bm == "desert" else (Color("e9eef2") if bm == "snow" and mid.y > 120.0 else Color("85694a")))
		# a touch longer than the piece so the curve has no gaps, a touch
		# under the main road so the main road (and its line) shows on top
		var ext := d.normalized() * 0.6
		var up := Vector3.UP * (0.07 if dirt else 0.105)
		mb.add_quad(a - ext - side * hw + up, b + ext - side * hw + up, b + ext + side * hw + up, a - ext + side * hw + up, Vector3.UP, col)
		# (no solid box: the ground under the curve is shaped to it, like at junctions)
	if not _road_grid.has(k):
		return
	for i in _road_grid[k]:
		var a: Vector3 = roads[i][0]
		var b: Vector3 = roads[i][1]
		var mid := (a + b) * 0.5
		# A bridge's solid deck and railings are built piece by piece in every
		# chunk it crosses (a long bridge must be solid where you drive onto
		# it, even before the chunk holding its middle is loaded).
		if i < road_bridge.size() and road_bridge[i] and _city_k(mid.x, mid.z) <= 0.9:
			_bridge_cols(shapes, a, b, road_dirt[i], k)
		if Vector2i(floori(mid.x / CHUNK), floori(mid.z / CHUNK)) != k:
			continue
		if _city_k(mid.x, mid.z) > 0.9:
			continue
		var d := b - a
		var side := Vector3(-d.z, 0, d.x).normalized()
		if i < road_bridge.size() and road_bridge[i]:
			_add_bridge(mb, shapes, a, b, side, road_dirt[i], big_bridge_style(i))
			continue
		# A solid road surface (like a bridge deck): the car drives on this,
		# never on the coarse ground grid under it, which could poke up at the
		# edges of cuts and at bridge ends.
		var top: float = 0.08 if road_dirt[i] else 0.12
		var rw: float = (TRACK_W if road_dirt[i] else ROAD_W) + 1.0
		# Not across junctions: there the flattened ground joins the roads.
		var a_c: Vector3 = a
		var b_c: Vector3 = b
		var l0 := d.length()
		if l0 > 0.3:
			if _junctions.has(_gkey(Vector2(a.x, a.z))):
				a_c = a + d / l0 * minf(12.0, l0 * 0.5)
			if _junctions.has(_gkey(Vector2(b.x, b.z))):
				b_c = b - d / l0 * minf(12.0, l0 * 0.5)
		var dc := b_c - a_c
		var l3 := dc.length()
		if l3 > 1.0 and not _crowded.has(i):
			_box_col(shapes, (a_c + b_c) * 0.5 + Vector3.UP * (top - 0.2), Vector3(rw, 0.4, l3 + 0.3), Basis.looking_at(dc / l3, Vector3.UP))
		var up := Vector3.UP * 0.12
		var hw := ROAD_W * 0.5
		var col := Color("3b3d40")
		if road_dirt[i]:
			hw = TRACK_W * 0.5
			var bm := biome_at(mid.x, mid.z)
			col = Color("5a4430") if bm in ["farm", "forest", "meadow"] else (Color("c7ad7e") if bm == "desert" else (Color("e9eef2") if bm == "snow" and mid.y > 120.0 else Color("85694a")))
			up = Vector3.UP * 0.08
			mb.add_quad(a - side * hw + up, b - side * hw + up, b + side * hw + up, a + side * hw + up, Vector3.UP, col)
			continue
		mb.add_quad(a - side * hw + up, b - side * hw + up, b + side * hw + up, a + side * hw + up, Vector3.UP, col)
		mb.add_quad(a - side * 0.12 + up * 1.1, b - side * 0.12 + up * 1.1, b + side * 0.12 + up * 1.1, a + side * 0.12 + up * 1.1, Vector3.UP, Color("c9a92e"))


# The island's big suspension bridges: the longest paved bridge (the western
# main road over the wide river, red) and the longest one along the sea (the
# coast road into Port Marlin, white, with the beach view). Found once.
var _big_bridges := {}
var _big_done := false


func big_bridge_style(i: int) -> int:
	if not _big_done:
		_big_done = true
		var best_r := 150.0
		var best_s := 150.0
		var ir := -1
		var is_ := -1
		for j in roads.size():
			if j < road_bridge.size() and road_bridge[j] and not road_dirt[j]:
				var a: Vector3 = roads[j][0]
				var b: Vector3 = roads[j][1]
				var l: float = a.distance_to(b)
				var m := (a + b) * 0.5
				var sea := maxf(absf(m.x), absf(m.z)) > HALF - 1000.0     # along the coast
				if sea and l > best_s:
					best_s = l
					is_ = j
				elif not sea and l > best_r:
					best_r = l
					ir = j
		if ir >= 0:
			_big_bridges[ir] = 1
		if is_ >= 0:
			_big_bridges[is_] = 2
	return int(_big_bridges.get(i, 0))


func big_bridge_index() -> int:
	big_bridge_style(-1)
	for k in _big_bridges:
		if _big_bridges[k] == 1:
			return k
	return -1


# A bridge over a river: deck with the road on top, railings, pillars.
func _add_bridge(mb, shapes: Array, a: Vector3, b: Vector3, side: Vector3, dirt: bool, big := 0) -> void:
	var hw: float = (TRACK_W if dirt else ROAD_W) * 0.5 + 0.8
	var d := b - a
	var len := d.length()
	var fwd := d / len
	var basis := Basis.looking_at(fwd, Vector3.UP)
	var mid := (a + b) * 0.5
	var deck_col := Color("8d6e63") if dirt else Color("9e9e9e")
	var top_col := Color("6d4c41") if dirt else Color("3b3d40")
	# Deck (a slab under the road surface).
	mb.add_box(mid + Vector3.UP * -0.15, Vector3(hw * 2.0, 0.5, len + 0.4), deck_col, basis)
	mb.add_quad(a - side * (hw - 0.8) + Vector3.UP * 0.11, b - side * (hw - 0.8) + Vector3.UP * 0.11, b + side * (hw - 0.8) + Vector3.UP * 0.11, a + side * (hw - 0.8) + Vector3.UP * 0.11, Vector3.UP, top_col)
	if not dirt:
		mb.add_quad(a - side * 0.12 + Vector3.UP * 0.13, b - side * 0.12 + Vector3.UP * 0.13, b + side * 0.12 + Vector3.UP * 0.13, a + side * 0.12 + Vector3.UP * 0.13, Vector3.UP, Color("c9a92e"))
	# Railings. Where another road joins at a bridge end (a junction over the
	# water), the railings stop short of it so you can turn off.
	var ra := 0.0
	var rb := len
	if _junctions.has(_gkey(Vector2(a.x, a.z))):
		ra = minf(16.0, len * 0.4)
	if _junctions.has(_gkey(Vector2(b.x, b.z))):
		rb = maxf(len - 16.0, len * 0.6)
	var rlen := rb - ra
	var rmid := a + fwd * ((ra + rb) * 0.5)
	# Two tracks sharing one crossing (bridges side by side or overlapping):
	# no railings between them, or each would block the other.
	var twin := false
	for j in _road_grid.get(Vector2i(floori(mid.x / CHUNK), floori(mid.z / CHUNK)), []):
		if road_bridge[j]:
			var c: Vector3 = roads[j][0]
			var e: Vector3 = roads[j][1]
			if c.is_equal_approx(a) and e.is_equal_approx(b):
				continue
			var q := Geometry2D.get_closest_point_to_segment(Vector2(mid.x, mid.z), Vector2(c.x, c.z), Vector2(e.x, e.z))
			if q.distance_to(Vector2(mid.x, mid.z)) < hw * 2.0 + 1.0:
				twin = true
	if twin:
		rlen = 0.0
	for sgn in ([] if twin else [-1.0, 1.0]):
		var rc: Vector3 = rmid + side * sgn * (hw - 0.15) + Vector3.UP * 0.55
		var open_end := ra > 0.0 or rb < len
		mb.add_box(rc, Vector3(0.15, 0.12, rlen + (0.0 if open_end else 0.4)), Color("eeeeee") if not dirt else Color("5d4037"), basis)
		mb.add_box(rc + Vector3.UP * -0.3, Vector3(0.12, 0.08, rlen + (0.0 if open_end else 0.4)), Color("bdbdbd") if not dirt else Color("5d4037"), basis)
		var posts := maxi(2, int(rlen / 3.0))
		for pi in posts + 1:
			var pp: Vector3 = a + fwd * lerpf(ra, rb, float(pi) / posts) + side * sgn * (hw - 0.15) + Vector3.UP * 0.3
			mb.add_box(pp, Vector3(0.12, 0.6, 0.12), Color("e0e0e0") if not dirt else Color("4e342e"), basis)
	if big > 0:
		_suspension(mb, shapes, a, b, side, hw, basis, Color("c62828") if big == 1 else Color("f5f5f5"))
		return
	# Pillars down into the river.
	var np := maxi(1, int(len / 14.0))
	for pi in range(1, np + 1):
		var pc: Vector3 = a.lerp(b, (float(pi) - 0.5) / np)
		var bottom: float = base_height(pc.x, pc.z) - 1.0
		var hgt: float = pc.y - 0.4 - bottom
		if hgt > 0.5:
			for sgn in [-1.0, 1.0]:
				var q: Vector3 = pc + side * sgn * (hw - 1.5)
				mb.add_box(Vector3(q.x, bottom + hgt * 0.5, q.z), Vector3(0.9, hgt, 0.9), Color("8d8d8d") if not dirt else Color("4e342e"), basis)


# The solid parts of a bridge inside chunk k: the deck, and the railings
# (not near an end where another road joins; none between twin bridges).
func _bridge_cols(shapes: Array, a: Vector3, b: Vector3, dirt: bool, k: Vector2i) -> void:
	var d := b - a
	var len := d.length()
	if len < 0.5:
		return
	# the part of a..b inside the chunk's square (Liang-Barsky clip)
	var t0 := 0.0
	var t1 := 1.0
	var lo := Vector2(k.x * CHUNK, k.y * CHUNK)
	var hi := lo + Vector2(CHUNK, CHUNK)
	var p0 := Vector2(a.x, a.z)
	var dv := Vector2(d.x, d.z)
	for ax in 2:
		if absf(dv[ax]) < 1e-6:
			if p0[ax] < lo[ax] or p0[ax] >= hi[ax]:
				return
			continue
		var ta: float = (lo[ax] - p0[ax]) / dv[ax]
		var tb: float = (hi[ax] - p0[ax]) / dv[ax]
		t0 = maxf(t0, minf(ta, tb))
		t1 = minf(t1, maxf(ta, tb))
	if t1 - t0 < 0.0005:
		return
	var fwd := d / len
	var basis := Basis.looking_at(fwd, Vector3.UP)
	var side := Vector3(-d.z, 0, d.x).normalized()
	var hw: float = (TRACK_W if dirt else ROAD_W) * 0.5 + 0.8
	var e0: float = t0 * len - (0.2 if t0 < 0.001 else 0.3)       # pieces overlap a little at chunk edges
	var e1: float = t1 * len + (0.2 if t1 > 0.999 else 0.3)
	var c := a + fwd * ((e0 + e1) * 0.5)
	_box_col(shapes, c + Vector3.UP * -0.15, Vector3(hw * 2.0, 0.5, e1 - e0), basis)
	var ra := 0.0
	var rb := len
	if _junctions.has(_gkey(Vector2(a.x, a.z))):
		ra = minf(16.0, len * 0.4)
	if _junctions.has(_gkey(Vector2(b.x, b.z))):
		rb = maxf(len - 16.0, len * 0.6)
	var mid := (a + b) * 0.5
	for j in _road_grid.get(Vector2i(floori(mid.x / CHUNK), floori(mid.z / CHUNK)), []):
		if road_bridge[j]:
			var cc: Vector3 = roads[j][0]
			var ee: Vector3 = roads[j][1]
			if cc.is_equal_approx(a) and ee.is_equal_approx(b):
				continue
			if Geometry2D.get_closest_point_to_segment(Vector2(mid.x, mid.z), Vector2(cc.x, cc.z), Vector2(ee.x, ee.z)).distance_to(Vector2(mid.x, mid.z)) < hw * 2.0 + 1.0:
				return
	var r0 := maxf(e0, ra)
	var r1 := minf(e1, rb)
	if r1 - r0 < 0.3:
		return
	var rc := a + fwd * ((r0 + r1) * 0.5)
	for sgn in [-1.0, 1.0]:
		_box_col(shapes, rc + side * sgn * (hw - 0.15) + Vector3.UP * 0.35, Vector3(0.2, 1.0, r1 - r0), basis)


# Two tall towers standing in the river, a main cable over them on each side
# (anchored at the banks, sagging between the towers) and thin hangers down to
# the deck every few metres. Towers stand outside the railings, with
# crossbeams high above the traffic, so nothing blocks the road.
func _suspension(mb, shapes: Array, a: Vector3, b: Vector3, side: Vector3, hw: float, basis: Basis, steel := Color("c62828")) -> void:
	var deck: float = a.y
	var tw := [0.25, 0.75]
	var top := 28.0                  # tower height above the deck
	var leg_off: float = hw + 0.9
	var stone := Color("9e9e9e")
	for t in tw:
		var c: Vector3 = a.lerp(b, t)
		var bottom: float = minf(base_height(c.x, c.z) - 1.0, deck - 1.0)
		# Wide stone footing in the water.
		mb.add_box(Vector3(c.x, (bottom + deck - 0.4) * 0.5, c.z), Vector3((leg_off + 1.4) * 2.0, deck - 0.4 - bottom, 4.0), stone, basis)
		for sgn in [-1.0, 1.0]:
			var q: Vector3 = c + side * sgn * leg_off
			var h: float = deck + top - (deck - 0.4)
			mb.add_box(Vector3(q.x, deck - 0.4 + h * 0.5, q.z), Vector3(1.6, h, 1.6), steel, basis)
			_box_col(shapes, Vector3(q.x, deck - 0.4 + h * 0.5, q.z), Vector3(1.6, h, 1.6), basis)
		# Crossbeams: well above traffic, and at the top.
		for y in [9.0, 18.0, top - 0.8]:
			mb.add_box(Vector3(c.x, deck + y, c.z), Vector3(leg_off * 2.0, 1.2, 1.2), steel, basis)
	# Main cables: height above the deck along the bridge (0..1).
	var cable := func(t: float) -> float:
		var t1: float = tw[0]
		var t2: float = tw[1]
		if t <= t1:
			var u: float = t / t1
			return lerpf(1.2, top - 0.3, u) - 3.0 * u * (1.0 - u)
		if t >= t2:
			var u2: float = (1.0 - t) / (1.0 - t2)
			return lerpf(1.2, top - 0.3, u2) - 3.0 * u2 * (1.0 - u2)
		var m: float = (t - (t1 + t2) * 0.5) / ((t2 - t1) * 0.5)
		return 2.6 + (top - 0.3 - 2.6) * m * m
	var len: float = a.distance_to(b)
	var n := 64
	for sgn in [-1.0, 1.0]:
		var off: Vector3 = side * sgn * leg_off
		for k in n:
			var t0: float = float(k) / n
			var t1b: float = float(k + 1) / n
			var p0: Vector3 = a.lerp(b, t0) + off
			var p1: Vector3 = a.lerp(b, t1b) + off
			p0.y = deck + cable.call(t0)
			p1.y = deck + cable.call(t1b)
			var dir := p1 - p0
			mb.add_box((p0 + p1) * 0.5, Vector3(0.35, 0.35, dir.length() + 0.05), Color("b71c1c"), Basis.looking_at(dir.normalized(), Vector3.UP))
		# Hangers every 4 m (skipping the towers).
		var hn := int(len / 4.0)
		for k in range(1, hn):
			var t: float = float(k) / hn
			if absf(t - tw[0]) < 0.01 or absf(t - tw[1]) < 0.01:
				continue
			var hy: float = cable.call(t)
			if hy < 1.3:
				continue
			var p: Vector3 = a.lerp(b, t) + off
			mb.add_box(Vector3(p.x, deck + 0.6 + (hy - 0.6) * 0.5, p.z), Vector3(0.08, hy - 0.6, 0.08), Color("e0e0e0"), basis)
	# Anchor blocks at both banks.
	for e in [a, b]:
		for sgn in [-1.0, 1.0]:
			var q: Vector3 = e + side * sgn * leg_off
			mb.add_box(q + Vector3(0, 0.8, 0), Vector3(2.0, 2.0, 3.0), stone, basis)
			_box_col(shapes, q + Vector3(0, 0.8, 0), Vector3(2.0, 2.0, 3.0), basis)


# Close to you (nearest chunks), Medium graphics and up: grass tufts,
# flowers, little bushes and stones on the ground, like the low-poly look.
# No collisions; never on roads, in water, on house plots or places.
func _add_clutter(mb, k: Vector2i) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(k.x * 31, k.y * 17, seed_value + 5))
	var n: int = [0, 18, 60, 120][clampi(MB.detail, 0, 3)]     # Medium: a light sprinkle
	for t in n:
		var x := k.x * CHUNK + rng.randf() * CHUNK
		var z := k.y * CHUNK + rng.randf() * CHUNK
		var r := rng.randf()
		var biome := biome_at(x, z)
		if biome in ["city", "ocean", "desert", "snow"] and not (biome == "snow" and height(x, z) < 60.0):
			continue
		var h := height(x, z)
		if h < SEA + 0.6 or is_water(x, z):
			continue
		var ri = _road_info(x, z)
		if ri != null and ri[0] < ri[2] * 0.5 + 3.0:
			continue
		if _city_k(x, z) > 0.2 or place_at(Vector3(x, h, z), 2.0) != null:
			continue
		var near_house := false
		for hi in _house_grid.get(k, []):
			if Vector2(houses[hi][0].x - x, houses[hi][0].z - z).length() < maxf(houses[hi][3].x, houses[hi][3].z) * 0.6 + 2.0:
				near_house = true
				break
		if near_house:
			continue
		var p := Vector3(x, h - 0.03, z)
		if biome == "dry":
			_model(mb, ["grass_leafs", "rock_smallA", "rock_smallC"], p, rng.randf_range(0.3, 0.6), Color("c9b870"))
		elif r < 0.62:
			_model(mb, ["grass_leafs", "grass_leafs", "grass_leafs", "grass"], p, rng.randf_range(0.4, 0.75))
		elif r < 0.75:
			_model(mb, ["flower_redA", "flower_yellowA", "flower_purpleA"], p, rng.randf_range(0.35, 0.55))
		elif r < 0.9:
			_model(mb, ["plant_bushSmall", "plant_bush"], p, rng.randf_range(0.5, 0.9))
		else:
			_model(mb, ["rock_smallA", "rock_smallC", "stump_round", "mushroom_redGroup"], p, rng.randf_range(0.25, 0.5))


func _add_props(mb, body: Array, k: Vector2i, marks: Array = []) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(k.x, k.y, seed_value))
	var count := 46
	for t in count:
		var x := k.x * CHUNK + rng.randf() * CHUNK
		var z := k.y * CHUNK + rng.randf() * CHUNK
		var r := rng.randf()
		var biome := biome_at(x, z)
		if biome == "city" or biome == "ocean":
			continue
		var h := height(x, z)
		if h < SEA + 0.6 or on_road(x, z) or _road_info(x, z) != null and _road_info(x, z)[0] < ROAD_W:
			continue
		if near_settlement(x, z, 75.0):
			continue
		if place_at(Vector3(x, 0, z), 12.0) != null:
			continue
		var p := Vector3(x, h, z)
		# For the minimap: 0 tree, 1 rock, 2 small (cactus, bush).
		var mk := -1
		match biome:
			"forest", "snow":
				mk = 0 if (r < 0.75 if biome == "forest" else (h < 260.0 and r < 0.45)) else (1 if r < (0.85 if biome == "forest" else 0.55) else -1)
			"meadow":
				mk = 0 if r < 0.22 else (1 if r < 0.27 else -1)
			"desert":
				mk = 2 if r < 0.12 else (1 if r < 0.2 else -1)
			"farm":
				mk = 0 if r < 0.06 else -1
			"dry":
				mk = 0 if r < 0.05 else (2 if r < 0.12 else (1 if r < 0.15 else -1))
			"coast":
				mk = 0 if (h < 6.0 and r < 0.12) or r < 0.15 else -1
		if mk >= 0:
			marks.append(Vector3(x, float(mk), z))
		match biome:
			"forest":
				if r < 0.75:
					_pine(mb, body, p, rng, h > 140.0)
				elif r < 0.85:
					_rock(mb, body, p, rng)
			"snow":
				if h < 260.0 and r < 0.45:
					_pine(mb, body, p, rng, h > 110.0)
				elif r < 0.55:
					_rock(mb, body, p, rng)
			"meadow":
				if r < 0.22:
					_round_tree(mb, body, p, rng)
				elif r < 0.27:
					_rock(mb, body, p, rng)
			"desert":
				if r < 0.12:
					_cactus(mb, body, p, rng)
				elif r < 0.2:
					_rock(mb, body, p, rng)
			"farm":
				if r < 0.06:
					_round_tree(mb, body, p, rng)
			"dry":
				if r < 0.05:
					_acacia(mb, body, p, rng)
				elif r < 0.12:
					_bush(mb, p, rng)
				elif r < 0.15:
					_rock(mb, body, p, rng)
			"coast":
				if h < 6.0 and r < 0.12:
					_palm(mb, body, p, rng)
				elif r < 0.15:
					_round_tree(mb, body, p, rng)


func _box_col(shapes: Array, center: Vector3, size: Vector3, basis := Basis.IDENTITY) -> void:
	shapes.append([center, size, basis])


func _house_model(mb, base: Vector3, bas: Basis, sz: Vector3, col: Color, roof: Color, kind: String) -> bool:
	var ML = preload("res://scripts/model_lib.gd")
	var pool := ["building-type-a", "building-type-c", "building-type-e", "building-type-g", "building-type-h", "building-type-i", "building-type-k", "building-type-l", "building-type-o", "building-type-p", "building-type-q", "building-type-r", "building-type-s", "building-type-u"]
	if sz.x > sz.z * 1.35:
		pool = ["building-type-b", "building-type-d", "building-type-n", "building-type-g", "building-type-m"]
	var hs := absi(hash(Vector2i(int(base.x * 3.0), int(base.z * 3.0))))
	var nm: String = pool[hs % pool.size()]
	if not ML.models.has(nm):
		return false
	var ab: AABB = ML.models[nm].aabb
	var kx := sz.x / maxf(ab.size.x, 0.01)
	var kz := sz.z / maxf(ab.size.z, 0.01)
	var ky := (kx + kz) * 0.5
	var sb := bas * Basis.from_scale(Vector3(kx, ky, kz))
	var c := Vector3(-(ab.position.x + ab.size.x * 0.5) * kx, -ab.position.y * ky - 0.05, -(ab.position.z + ab.size.z * 0.5) * kz)
	var wall := col.lightened(0.35) if kind != "cabin" else col
	return mb.add_model(nm, Transform3D(sb, base + bas * c), Color(1, 1, 1), roof, wall)


# Place a ready-made model (ModelLib) standing at p, scaled so it is `h`
# metres tall, turned by a stable angle. Picks one of `names` by position.
# false: not loaded (Low graphics, or missing) -> the caller draws its own.
func _model(mb, names: Array, p: Vector3, h: float, tint := Color(1, 1, 1)) -> bool:
	if MB.shape == 0:
		return false
	if MB.detail <= 1 and mb.get("far") == true:
		return false      # Medium: the detailed models only near you, simple shapes further out
	var ML = preload("res://scripts/model_lib.gd")
	var hs := absi(hash(Vector2i(int(p.x * 7.0), int(p.z * 7.0))))
	var nm: String = names[hs % names.size()]
	if not ML.models.has(nm):
		return false
	var ab: AABB = ML.models[nm].aabb
	var k := h / maxf(ab.size.y, 0.01)
	var b := Basis(Vector3.UP, float(hs % 628) / 100.0).scaled(Vector3.ONE * k)
	return mb.add_model(nm, Transform3D(b, p - b * Vector3(0, ab.position.y, 0)), tint)


func _pine(mb, body, p: Vector3, rng: RandomNumberGenerator, snowy: bool) -> void:
	var s := rng.randf_range(0.8, 1.4)
	var g := Color("2f6b3a") if not snowy else Color("3d5c45")
	if _model(mb, ["tree_pineTallA", "tree_pineTallB", "tree_pineRoundA", "tree_pineRoundC", "tree_pineDefaultA"], p, 7.0 * s, Color("e6eef2") if snowy else Color(1, 1, 1)):
		pass
	elif MB.shape == 0:
		mb.add_box(p + Vector3(0, 1.2 * s, 0), Vector3(0.4, 2.4, 0.4) * s, Color("5a3a22"))
		for i in 3:
			var w := (2.8 - i * 0.8) * s
			mb.add_box(p + Vector3(0, (2.4 + i * 1.5) * s, 0), Vector3(w, 1.5 * s, w), g.lightened(i * 0.05))
			if snowy:
				mb.add_box(p + Vector3(0, (3.2 + i * 1.5) * s, 0), Vector3(w * 0.8, 0.12, w * 0.8), Color("f2f4f7"))
	else:
		mb.add_cyl(p, 0.22 * s, 2.2 * s, Color("5a3a22"), 5)
		for i in 3:
			var r := (1.75 - i * 0.45) * s
			var y := (1.5 + i * 1.35) * s
			mb.add_cone(p + Vector3(0, y, 0), r, 2.3 * s, g.lightened(i * 0.06), 7)
			if snowy:
				mb.add_cone(p + Vector3(0, y + 1.25 * s, 0), r * 0.48, 1.05 * s, Color("f2f4f7"), 7)
	_box_col(body, p + Vector3(0, 1.5 * s, 0), Vector3(0.5, 3.0, 0.5) * s)


func _round_tree(mb, body, p: Vector3, rng: RandomNumberGenerator) -> void:
	var s := rng.randf_range(0.8, 1.3)
	if _model(mb, ["tree_oak", "tree_default", "tree_detailed", "tree_fat", "tree_tall", "tree_oak_dark", "tree_default_dark"], p, 6.0 * s):
		pass
	elif MB.shape == 0:
		mb.add_box(p + Vector3(0, 1.3 * s, 0), Vector3(0.45, 2.6, 0.45) * s, Color("6b4423"))
		mb.add_box(p + Vector3(0, 3.4 * s, 0), Vector3(3.0, 2.2, 3.0) * s, Color("4e8a3a"))
	else:
		# trunk and a crown of a few faceted balls, like the low-poly look
		var g := Color("5a9e3c").lerp(Color("7cb342"), fposmod(p.x * 0.37 + p.z * 0.11, 1.0))
		mb.add_cyl(p, 0.24 * s, 2.9 * s, Color("6b4423"), 6)
		var sd := absi(hash(Vector2i(int(p.x * 10.0), int(p.z * 10.0)))) % 997
		mb.add_blob(p + Vector3(0, 3.7 * s, 0), Vector3(1.55, 1.35, 1.55) * s, g, Basis.IDENTITY, 0.1, sd)
		mb.add_blob(p + Vector3(0.8 * s, 3.2 * s, 0.35 * s), Vector3(1.0, 0.9, 1.0) * s, g.darkened(0.06), Basis.IDENTITY, 0.1, sd + 1)
		mb.add_blob(p + Vector3(-0.6 * s, 4.4 * s, -0.4 * s), Vector3(0.95, 0.85, 0.95) * s, g.lightened(0.06), Basis.IDENTITY, 0.1, sd + 2)
	_box_col(body, p + Vector3(0, 1.3 * s, 0), Vector3(0.5, 2.6, 0.5) * s)


func _acacia(mb, body, p: Vector3, rng: RandomNumberGenerator) -> void:
	var s := rng.randf_range(0.9, 1.3)
	if _model(mb, ["tree_plateau"], p, 4.4 * s, Color("d8d0a0")):
		pass
	elif MB.shape == 0:
		mb.add_box(p + Vector3(0, 1.6 * s, 0), Vector3(0.35, 3.2, 0.35) * s, Color("6b4a2b"))
		mb.add_box(p + Vector3(0, 3.4 * s, 0), Vector3(4.2, 0.6, 3.6) * s, Color("6f7f3a"))
	else:
		mb.add_cyl(p, 0.18 * s, 3.3 * s, Color("6b4a2b"), 5)
		mb.add_blob(p + Vector3(0, 3.6 * s, 0), Vector3(2.2, 0.45, 1.9) * s, Color("6f7f3a"), Basis.IDENTITY, 0.12, absi(hash(Vector2i(int(p.x * 10.0), int(p.z * 10.0)))) % 997)
	_box_col(body, p + Vector3(0, 1.6 * s, 0), Vector3(0.4, 3.2, 0.4) * s)


func _bush(mb, p: Vector3, rng: RandomNumberGenerator) -> void:
	var s := rng.randf_range(0.6, 1.2)
	if _model(mb, ["plant_bushDetailed", "plant_bushLarge", "plant_bush"], p, 1.0 * s):
		pass
	elif MB.shape == 0:
		mb.add_box(p + Vector3(0, 0.35 * s, 0), Vector3(1.2, 0.7, 1.1) * s, Color("7a7d3e"))
	else:
		mb.add_blob(p + Vector3(0, 0.35 * s, 0), Vector3(0.7, 0.5, 0.65) * s, Color("6f8f3a"), Basis.IDENTITY, 0.15, absi(hash(Vector2i(int(p.x * 10.0), int(p.z * 10.0)))) % 997)


func _palm(mb, body, p: Vector3, rng: RandomNumberGenerator) -> void:
	var lean := Basis(Vector3.RIGHT, rng.randf_range(-0.2, 0.2))
	var top := p + lean * Vector3(0, 5.0, 0)
	if _model(mb, ["tree_palmTall", "tree_palmBend", "tree_palmDetailedTall"], p, 6.5):
		pass
	elif MB.shape == 0:
		mb.add_box(p + Vector3(0, 2.5, 0), Vector3(0.35, 5.0, 0.35), Color("8a6a45"), lean)
		for i in 4:
			var b := Basis(Vector3.UP, i * PI / 2.0 + 0.4)
			mb.add_box(top + b * Vector3(0, 0, 1.2), Vector3(0.6, 0.12, 2.6), Color("3f8f3a"), b)
	else:
		mb.add_cyl(p, 0.19, 5.0, Color("8a6a45"), 6, lean)
		# drooping fronds: two slanted leaves each
		for i in 6:
			var b := Basis(Vector3.UP, i * TAU / 6.0 + 0.3)
			var c1: Vector3 = top + b * Vector3(0, 0.15, 1.3)
			var tip: Vector3 = top + b * Vector3(0, -0.9, 2.7)
			var w: Vector3 = b * Vector3(0.45, 0, 0)
			var gc := Color("3f8f3a").lightened(0.04 * (i % 3))
			mb.add_tri(top, c1 - w, c1 + w, gc, top + Vector3.DOWN)
			mb.add_tri(c1 - w, tip, c1 + w, gc, top + Vector3.DOWN)
		mb.add_blob(top + Vector3(0, -0.15, 0), Vector3(0.35, 0.3, 0.35), Color("6d4c2b"))
	_box_col(body, p + Vector3(0, 2.5, 0), Vector3(0.4, 5.0, 0.4))


func _cactus(mb, body, p: Vector3, rng: RandomNumberGenerator) -> void:
	var g := Color("4f7f3a")
	var h := rng.randf_range(1.6, 3.2)
	if _model(mb, ["cactus_tall", "cactus_short"], p, h):
		pass
	elif MB.shape == 0:
		mb.add_box(p + Vector3(0, h / 2.0, 0), Vector3(0.45, h, 0.45), g)
		mb.add_box(p + Vector3(0.45, h * 0.55, 0), Vector3(0.5, 0.3, 0.3), g)
		mb.add_box(p + Vector3(0.6, h * 0.7, 0), Vector3(0.3, 0.7, 0.3), g)
	else:
		mb.add_cyl(p, 0.24, h, g, 7)
		mb.add_blob(p + Vector3(0, h, 0), Vector3(0.24, 0.16, 0.24), g)
		mb.add_cyl(p + Vector3(0.2, h * 0.55, 0), 0.13, 0.45, g, 6, Basis(Vector3(0, 0, 1), -PI * 0.5))
		mb.add_cyl(p + Vector3(0.6, h * 0.53, 0), 0.14, 0.75, g, 6)
		mb.add_blob(p + Vector3(0.6, h * 0.53 + 0.75, 0), Vector3(0.14, 0.1, 0.14), g)
	_box_col(body, p + Vector3(0, h / 2.0, 0), Vector3(0.5, h, 0.5))


func _rock(mb, body, p: Vector3, rng: RandomNumberGenerator) -> void:
	var s := Vector3(rng.randf_range(1.0, 3.0), rng.randf_range(0.6, 1.8), rng.randf_range(1.0, 3.0))
	var b := Basis(Vector3.UP, rng.randf() * TAU)
	if _model(mb, ["rock_largeA", "rock_largeC", "rock_largeE", "rock_tallA", "rock_tallC", "stone_largeA", "stone_tallB"], p + Vector3(0, -0.15, 0), s.y * 1.1, Color("d8d2c8")):
		pass
	elif MB.shape == 0:
		mb.add_box(p + Vector3(0, s.y * 0.35, 0), s, Color("85817a"), b)
	else:
		mb.add_blob(p + Vector3(0, s.y * 0.3, 0), s * 0.55, Color("8a867e"), b, 0.28, absi(hash(Vector2i(int(p.x * 10.0), int(p.z * 10.0)))) % 997)
	_box_col(body, p + Vector3(0, s.y * 0.35, 0), s, b)


# ---------------------------------------------------------------- map image

func _build_map_rows(rows: int) -> void:
	if _map_row >= MAP_RES:
		return
	for r in rows:
		if _map_row >= MAP_RES:
			return
		if _map_row == MAP_RES - 1:
			_draw_map_roads()
		var z := -HALF + (_map_row + 0.5) / MAP_RES * 2.0 * HALF
		for i in MAP_RES:
			var x := -HALF + (i + 0.5) / MAP_RES * 2.0 * HALF
			map_image.set_pixel(i, _map_row, _map_color(x, z))
		_map_row += 1


func _draw_map_roads() -> void:
	for hd in houses:
		var hp: Vector3 = hd[0]
		var px := int((hp.x + HALF) / (2.0 * HALF) * MAP_RES)
		var pz := int((hp.z + HALF) / (2.0 * HALF) * MAP_RES)
		if px >= 0 and pz >= 0 and px < MAP_RES and pz < MAP_RES:
			map_image.set_pixel(px, pz, Color("b0503c"))
	for si in roads.size():
		var seg: Array = roads[si]
		var a: Vector3 = seg[0]
		var b: Vector3 = seg[1]
		var steps := int(a.distance_to(b) / 10.0) + 1
		for i in steps + 1:
			var p := a.lerp(b, float(i) / steps)
			var px := int((p.x + HALF) / (2.0 * HALF) * MAP_RES)
			var pz := int((p.z + HALF) / (2.0 * HALF) * MAP_RES)
			if px >= 0 and pz >= 0 and px < MAP_RES and pz < MAP_RES:
				if road_dirt[si]:
					map_image.set_pixel(px, pz, map_image.get_pixel(px, pz).lerp(Color("7a5634"), 0.75))
				else:
					map_image.set_pixel(px, pz, Color("2b2d31"))


func map_ready() -> bool:
	return _map_row >= MAP_RES


func _map_color(x: float, z: float) -> Color:
	var h := height(x, z)
	if h < SEA:
		return Color("2b6cb0").lerp(Color("1a3f73"), clampf((SEA - h) / 20.0, 0.0, 1.0))
	if _city_k(x, z) > 0.6:
		return Color("8d8d8d")
	if on_road(x, z) and not on_dirt(x, z):
		return Color("3b3d40")
	var c := _color(x, z, h, 1.0, biome_at(x, z))
	var shade := clampf(1.0 - h / 900.0, 0.75, 1.0)
	return c * shade


# ---------------------------------------------------------------- special places

func _avg_h(p: Vector2, r: float) -> float:
	var sm := 0.0
	for o in [Vector2.ZERO, Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r)]:
		sm += base_height(p.x + o.x, p.y + o.y)
	return maxf(sm / 5.0, SEA + 1.5)


# [id, name, kind, target, radius, sea direction or null, prefer high ground]
const PLACE_SPOTS := [
	["palace", "Government Palace", "palace", Vector2(-950, -950), 55.0, null, false],
	["lab", "Nova Research Lab", "lab", Vector2(-1000, 2650), 42.0, null, false],
	["base", "Fort Granite Military Base", "military", Vector2(-3300, -900), 62.0, null, false],
	["observatory", "Starview Observatory", "observatory", Vector2(2200, -3000), 18.0, null, true],
	["ruins", "Temple Ruins", "ruins", Vector2(1300, -1900), 30.0, null, false],
	["wreck", "Shipwreck Beach", "wreck", Vector2(2750, 3150), 28.0, Vector2(0.4, 1.0), false],
	["cove", "Smugglers' Cove", "hideout", Vector2(1000, 3300), 30.0, Vector2(0, 1), false],
	["mine", "Old Silver Mine", "mine", Vector2(-2000, -2300), 18.0, null, false],
	["icecave", "Frozen Cave", "cave", Vector2(500, -2900), 16.0, null, false],
	["echocave", "Echo Cave", "cave", Vector2(-2950, 2450), 16.0, null, false],
	["crash", "Plane Crash Site", "crash", Vector2(-2200, -800), 26.0, null, false],
	["radio", "Radio Tower Hill", "radio", Vector2(1250, 950), 14.0, null, true],
	["mudpit", "Mudpit Offroad Park", "mudpit", Vector2(3000, 1750), 58.0, null, false],
	["hermit", "Hermit's Hideout", "hermit", Vector2(-1250, -1750), 14.0, null, false],
	["camp1", "Pine Hollow Campsite", "camp", Vector2(-650, -1950), 12.0, null, false],
	["camp2", "Snowline Campsite", "camp", Vector2(1750, -2550), 12.0, null, false],
	["camp3", "Dry Creek Campsite", "camp", Vector2(-3000, 650), 12.0, null, false],
	["camp4", "Desert Star Campsite", "camp", Vector2(-2000, 3150), 12.0, null, false],
	["camp5", "Riverside Campsite", "camp", Vector2(3350, -1500), 12.0, null, false],
	["camp6", "Meadow View Campsite", "camp", Vector2(1150, 2250), 12.0, null, false],
	["camp7", "Wolf Ridge Campsite", "camp", Vector2(-3500, -2350), 12.0, null, false],
	["camp8", "Harvest Campsite", "camp", Vector2(2750, -350), 12.0, null, false],
	["paradise", "Paradise Beach", "tourist", Vector2(1500, 3550), 44.0, Vector2(0, 1), false],
	["marina", "Island Marina", "marina", Vector2(560, 3650), 22.0, Vector2(0, 1), false],
	["airport", "Wildmap Airport", "airport", Vector2(2350, 650), 95.0, null, false],
]


func _dist_to_lines(p: Vector2, lines: Array) -> Array:
	var bd := INF
	var bq := p
	for ln in lines:
		var q := Geometry2D.get_closest_point_to_segment(p, ln[0], ln[1])
		var d := q.distance_to(p)
		if d < bd:
			bd = d
			bq = q
	return [bd, bq]


func _build_places(lines: Array) -> void:
	var roads_only := lines.duplicate()
	var track_id := 0
	for sp in PLACE_SPOTS:
		var r: float = sp[4]
		var c: Vector2 = sp[3]
		if sp[5] != null:
			# Shore places: walk to the beach.
			var sea: Vector2 = (sp[5] as Vector2).normalized()
			var p := c
			for i in 150:
				var nxt := p + sea * 20.0
				if base_height(nxt.x, nxt.y) < SEA + 1.0:
					break
				p = nxt
			c = p - sea * (r * 0.6 + 8.0)
		else:
			var best := c
			var bs := INF
			var step := 40.0
			for ix in range(-10, 11):
				for iz in range(-10, 11):
					var q := c + Vector2(ix, iz) * step
					var h0 := base_height(q.x, q.y)
					if h0 < SEA + 3.0 or near_settlement(q.x, q.y, 260.0) or _city_k(q.x, q.y) > 0.01:
						continue
					if _dist_to_lines(q, roads_only)[0] < r + 35.0:
						continue
					var rough := 0.0
					for k in 8:
						var a := k * TAU / 8.0
						rough = maxf(rough, absf(base_height(q.x + cos(a) * r * 0.7, q.y + sin(a) * r * 0.7) - h0))
					var score := rough + q.distance_to(c) * 0.01
					if sp[6]:
						score -= h0 * 0.05
					if score < bs:
						bs = score
						best = q
			c = best
		var ph := _avg_h(c, 8.0)
		var dl: Array = _dist_to_lines(c, roads_only)
		var to_road: Vector2 = ((dl[1] as Vector2) - c).normalized()
		if to_road.length() < 0.5:
			to_road = Vector2(0, -1)
		var yaw := atan2(-to_road.x, -to_road.y)
		if sp[2] in ["tourist", "marina"] and sp[5] != null:
			# Beach landmarks: local +z always points out to sea.
			var sd: Vector2 = (sp[5] as Vector2).normalized()
			yaw = atan2(sd.x, sd.y)
		var pad_r := r if not (sp[2] in ["cave", "mine", "observatory", "radio"]) else r * 0.8
		_add_pad(c, pad_r, ph)
		if sp[2] == "airport":
			# The runway runs alongside the road, across the front of the terminal.
			var side := Vector2(-to_road.y, to_road.x)
			for k in [-1.0, 1.0]:
				for dd in [110.0, 170.0, 230.0]:
					_add_pad(c + to_road * 40.0 + side * dd * k, 42.0, ph)
		var pl := {"id": sp[0], "name": sp[1], "kind": sp[2], "pos": Vector3(c.x, ph, c.y), "yaw": yaw, "r": r,
			"front": Vector3(to_road.x, 0, to_road.y)}
		places.append(pl)
		# A dirt track from the nearest road to the place's front.
		var end: Vector2 = c + to_road * r * 0.75
		var start: Vector2 = dl[1] - to_road * 12.0
		_add_track(lines, start, end, track_id, ph)
		track_id += 1
		_place_parts(pl)


func _add_pad(c: Vector2, r: float, h: float, blend := 14.0) -> void:
	var idx := _pads.size()
	_pads.append([c, r, h, blend])
	var reach := r + blend
	for cx in range(floori((c.x - reach) / CHUNK), floori((c.x + reach) / CHUNK) + 1):
		for cz in range(floori((c.y - reach) / CHUNK), floori((c.y + reach) / CHUNK) + 1):
			var key := Vector2i(cx, cz)
			if not _pad_grid.has(key):
				_pad_grid[key] = []
			_pad_grid[key].append(idx)


# Splits a straight line into wiggly pieces so tracks look hand-made.
func _add_track(lines: Array, a: Vector2, b: Vector2, id: int, end_h) -> void:
	var length := a.distance_to(b)
	var n := maxi(1, int(length / 70.0))
	var side := (b - a).normalized()
	side = Vector2(-side.y, side.x)
	var amp := minf(30.0, length * 0.08)
	var prev := a
	for i in range(1, n + 1):
		var t := float(i) / n
		var p := a.lerp(b, t)
		if i < n:
			p += side * sin(t * PI * 2.3 + id * 1.7) * amp * sin(t * PI)
		lines.append([prev, p, 1000 + id, end_h if i == n else null])
		prev = p


# Cross-country dirt and mud trails between settlements.
func _build_trails(lines: Array) -> void:
	var pairs := [["Pinewood", "Elk Ridge"], ["Timber Camp", "Frostpeak Lodge"], ["Dune Rock", "Oasis Springs"],
		["Millbrook", "Oakfield"], ["Coyote Flats", "Prairie Rest"], ["Sunny Bay", "Lighthouse Point"],
		["Igloo Camp", "Frostpeak Lodge"], ["Greenfield", "Millbrook"]]
	var id := 500
	for pr in pairs:
		var a = null
		var b = null
		for v in villages:
			if v.name == pr[0]:
				a = v.pos
			if v.name == pr[1]:
				b = v.pos
		if a == null or b == null:
			continue
		var dir: Vector2 = ((b as Vector2) - a).normalized()
		_add_track(lines, a + dir * 55.0, b - dir * 55.0, id, null)
		id += 1


func place_at(p: Vector3, extra := 0.0):
	for pl in places:
		if Vector2(p.x - pl.pos.x, p.z - pl.pos.z).length() < pl.r + extra:
			return pl
	return null


# Local (x, y, z) relative to the place, rotated by its yaw.
func _pp(pl: Dictionary, local: Vector3) -> Vector3:
	return pl.pos + Basis(Vector3.UP, pl.yaw) * local


func _part(pl: Dictionary, local: Vector3, yaw: float, kind: String, col: Color, size: Vector3) -> void:
	var p := _pp(pl, local)
	var idx := houses.size()
	houses.append([p, pl.yaw + yaw, col, size, kind])
	var reach := maxf(size.x, size.z) * 0.6
	var keys := {}
	for o in [Vector2.ZERO, Vector2(reach, reach), Vector2(-reach, reach), Vector2(reach, -reach), Vector2(-reach, -reach)]:
		keys[Vector2i(floori((p.x + o.x) / CHUNK), floori((p.z + o.y) / CHUNK))] = true
	for key in keys:
		if not _house_grid.has(key):
			_house_grid[key] = []
		_house_grid[key].append(idx)


func _fence_square(pl: Dictionary, half: float, gap: float, col: Color) -> void:
	# Four sides; the front side (-z) has a gate gap in the middle.
	var seg := (half * 2.0 - gap) / 2.0
	_part(pl, Vector3(-(gap / 2.0 + seg / 2.0), 0, -half), 0.0, "fence", col, Vector3(seg, 2.6, 0.2))
	_part(pl, Vector3(gap / 2.0 + seg / 2.0, 0, -half), 0.0, "fence", col, Vector3(seg, 2.6, 0.2))
	_part(pl, Vector3(0, 0, half), 0.0, "fence", col, Vector3(half * 2.0, 2.6, 0.2))
	_part(pl, Vector3(-half, 0, 0), PI / 2.0, "fence", col, Vector3(half * 2.0, 2.6, 0.2))
	_part(pl, Vector3(half, 0, 0), PI / 2.0, "fence", col, Vector3(half * 2.0, 2.6, 0.2))


# Every place: its buildings and props, plus where its stash is hidden.
func _place_parts(pl: Dictionary) -> void:
	var rock := Color("7d746a")
	var stash := Vector3.ZERO
	match pl.kind:
		"palace":
			var white := Color("f3efe6")
			_part(pl, Vector3(0, 0, 14), 0.0, "box", white, Vector3(42, 14, 24))
			_part(pl, Vector3(0, 14, 14), 0.0, "dome", Color("c9a227"), Vector3(14, 8, 14))
			_part(pl, Vector3(0, 14, 14), 0.0, "deco", white, Vector3(16, 1.2, 16))
			for k in 8:
				_part(pl, Vector3(-16.0 + k * 4.57, 0, 0.6), 0.0, "box", Color("ffffff"), Vector3(1.3, 12, 1.3))
			_part(pl, Vector3(0, 12, 0.6), 0.0, "deco", white, Vector3(38, 2.0, 2.6))
			_part(pl, Vector3(0, 0, -1.4), 0.0, "deco", Color("d8d2c4"), Vector3(30, 0.4, 3.0))
			_part(pl, Vector3(0, 0, 1.9), 0.0, "deco", Color("3a2a1a"), Vector3(4, 5, 0.1))
			_part(pl, Vector3(0, 0, -24), 0.0, "fountain", Color("2f9ec4"), Vector3(10, 1, 10))
			for sx in [-18.0, 18.0]:
				_part(pl, Vector3(sx, 0, -24), 0.0, "flag", Color("e53935"), Vector3(0.2, 12, 0.2))
				_part(pl, Vector3(sx, 0, -16), 0.0, "hedge", Color("2e7d32"), Vector3(10, 1.2, 1.2))
			_fence_square(pl, 50.0, 12.0, Color("2b2b2b"))
			stash = Vector3(14, 0, 34)
		"lab":
			_part(pl, Vector3(0, 0, 8), 0.0, "box", Color("dfe6ee"), Vector3(22, 6, 12))
			_part(pl, Vector3(0, 4.2, 1.9), 0.0, "deco", Color("1e88e5"), Vector3(22, 0.8, 0.1))
			_part(pl, Vector3(0, 0, 1.95), 0.0, "deco", Color("2b3f55"), Vector3(3, 2.6, 0.1))
			_part(pl, Vector3(-16, 0, 10), 0.0, "dome", Color("f5f7fa"), Vector3(10, 6, 10))
			_part(pl, Vector3(16, 0, 14), 0.0, "dome", Color("f5f7fa"), Vector3(8, 5, 8))
			_part(pl, Vector3(-14, 0, -12), 0.7, "dish", Color("eceff1"), Vector3(6, 8, 6))
			_part(pl, Vector3(15, 0, -8), -0.5, "dish", Color("eceff1"), Vector3(5, 7, 5))
			_part(pl, Vector3(8, 0, 24), 0.0, "box", Color("90a4ae"), Vector3(6, 2.6, 2.6))
			_fence_square(pl, 36.0, 10.0, Color("9e9e9e"))
			stash = Vector3(-6, 0, 24)
		"military":
			var olive := Color("5b6b3a")
			_part(pl, Vector3(-20, 0, 22), 0.0, "warehouse", olive, Vector3(28, 10, 18))
			_part(pl, Vector3(22, 0, 24), 0.0, "box", Color("6d7b4a"), Vector3(16, 4, 8))
			_part(pl, Vector3(22, 0, 8), 0.0, "box", Color("6d7b4a"), Vector3(16, 4, 8))
			for t in [Vector3(-52, 0, -52), Vector3(52, 0, 52)]:
				_part(pl, t, 0.0, "watchtower", Color("4e5b31"), Vector3(4, 9, 4))
			for k in 4:
				_part(pl, Vector3(-12.0 + k * 8.0, 0, -36), 0.0, "box", Color("b8a476"), Vector3(5, 1.2, 1.2))
			_part(pl, Vector3(18, 0, -14), 0.0, "deco", Color("444444"), Vector3(14, 0.1, 14))
			_part(pl, Vector3(18, 0.1, -14), 0.0, "deco", Color("f2f2f2"), Vector3(8, 0.05, 1.0))
			_fence_square(pl, 56.0, 12.0, Color("3d3d3d"))
			stash = Vector3(-30, 0, 34)
		"observatory":
			_part(pl, Vector3(0, 0, 0), 0.0, "box", Color("e8edf2"), Vector3(14, 8, 14))
			_part(pl, Vector3(0, 8, 0), 0.0, "dome", Color("cfd8dc"), Vector3(13, 7, 13))
			_part(pl, Vector3(0, 11, -2), 0.6, "deco", Color("37474f"), Vector3(1.4, 1.4, 6))
			_part(pl, Vector3(0, 0, -7.05), 0.0, "deco", Color("3a2a1a"), Vector3(1.4, 2.4, 0.1))
			stash = Vector3(5, 0, -9)
		"ruins":
			var stone := Color("b7a98f")
			_part(pl, Vector3(0, 0, 4), 0.0, "box", stone.darkened(0.1), Vector3(24, 1.2, 18))
			var hs := [9.0, 4.0, 7.5, 2.5, 9.0, 6.0]
			for k in 6:
				_part(pl, Vector3(-10.0 + k * 4.0, 1.2, -4), 0.0, "box", stone, Vector3(1.6, hs[k], 1.6))
				_part(pl, Vector3(-10.0 + k * 4.0, 1.2, 12), 0.0, "box", stone, Vector3(1.6, hs[(k + 3) % 6], 1.6))
			_part(pl, Vector3(-11, 1.2, 4), 0.0, "box", stone.darkened(0.05), Vector3(1.2, 3.5, 14))
			_part(pl, Vector3(0, 10.2, -4), 0.0, "deco", stone, Vector3(10, 1.2, 2))
			_part(pl, Vector3(0, 1.2, 8), 0.0, "box", Color("8d7d63"), Vector3(3, 1.4, 2))
			_part(pl, Vector3(14, 0, -14), 0.4, "box", stone, Vector3(3, 2, 2))
			_part(pl, Vector3(-15, 0, 18), 1.0, "box", stone, Vector3(2.4, 1.2, 4))
			stash = Vector3(0, 2.6, 8)
		"wreck":
			_part(pl, Vector3(0, 0, 4), 0.5, "hull", Color("5d4037"), Vector3(7, 4, 26))
			_part(pl, Vector3(-9, 0, -6), 0.3, "box", Color("8a6a45"), Vector3(1.4, 1.4, 1.4))
			_part(pl, Vector3(-7, 0, -9), 0.9, "box", Color("8a6a45"), Vector3(1.2, 1.2, 1.2))
			_part(pl, Vector3(8, 0, -10), 0.0, "deco", Color("6d4c41"), Vector3(0.5, 0.5, 9))
			stash = Vector3(-6, 0, -12)
		"hideout":
			_part(pl, Vector3(-8, 0, 8), 0.0, "shack", Color("6d4c41"), Vector3(9, 4, 7))
			_part(pl, Vector3(8, 0, 6), 0.3, "containers", Color("1e8449"), Vector3(6, 2.6, 2.5))
			for k in 5:
				_part(pl, Vector3(-2.0 + k * 1.6, 0, -6.0 + (k % 2) * 1.6), 0.2 * k, "box", Color("8a6a45"), Vector3(1.3, 1.3, 1.3))
			_part(pl, Vector3(0, 0, -5), 0.0, "campfire", Color("e67e22"), Vector3(1.6, 0.6, 1.6))
			stash = Vector3(-8, 0, 3.6)
		"mine", "cave":
			var col := rock if pl.kind == "mine" else (Color("dfe7ee") if base_height(pl.pos.x, pl.pos.z) > 80.0 and biome_at(pl.pos.x, pl.pos.z) == "snow" else Color("a86f45"))
			_part(pl, Vector3(0, 0, 8), 0.0, "cave", col, Vector3(7, 4.5, 14))
			if pl.kind == "mine":
				for sx in [-3.2, 3.2]:
					_part(pl, Vector3(sx, 0, 0.8), 0.0, "box", Color("6d4c41"), Vector3(0.5, 4.5, 0.5))
				_part(pl, Vector3(0, 4.3, 0.8), 0.0, "deco", Color("6d4c41"), Vector3(7, 0.6, 0.6))
				_part(pl, Vector3(0, 0.05, 2), 0.0, "deco", Color("555555"), Vector3(1.6, 0.1, 22))
				_part(pl, Vector3(0, 0, -6), 0.0, "box", Color("6d6d6d"), Vector3(1.4, 1.2, 2.2))
			stash = Vector3(0, 0, 13)
		"crash":
			_part(pl, Vector3(0, 0, 0), 0.6, "plane", Color("eceff1"), Vector3(3, 3, 20))
			_part(pl, Vector3(12, 0, 6), 1.2, "deco", Color("b0bec5"), Vector3(10, 0.4, 2.6))
			for k in 6:
				_part(pl, Vector3(-10.0 + k * 3.7, 0, -8.0 + (k % 3) * 4.0), k * 0.9, "deco", Color("616161"), Vector3(1.0, 0.4, 1.4))
			stash = Vector3(-8, 0, 7)
		"radio":
			_part(pl, Vector3(0, 0, 4), 0.0, "radiotower", Color("d32f2f"), Vector3(4, 42, 4))
			_part(pl, Vector3(-7, 0, -2), 0.0, "box", Color("b0bec5"), Vector3(4, 3, 4))
			stash = Vector3(-7, 0, -4.6)
		"mudpit":
			_part(pl, Vector3(0, 0, 0), 0.0, "mudtrack", Color("5e4632"), Vector3(80, 0.1, 50))
			_part(pl, Vector3(0, 0, -16), 0.0, "ramp", Color("6d4c41"), Vector3(6, 2.2, 10))
			_part(pl, Vector3(0, 0, 16), PI, "ramp", Color("6d4c41"), Vector3(6, 2.2, 10))
			_part(pl, Vector3(-40, 0, 26), 0.0, "bleachers", Color("90a4ae"), Vector3(18, 4, 5))
			stash = Vector3(-40, 0, 22)
		"hermit":
			_part(pl, Vector3(0, 0, 4), 0.0, "shack", Color("5d4037"), Vector3(6, 3.4, 5))
			_part(pl, Vector3(4, 0, -4), 0.0, "campfire", Color("e67e22"), Vector3(1.6, 0.6, 1.6))
			_part(pl, Vector3(6, 0, -6), 0.5, "logs", Color("8b5a2b"), Vector3(3, 1.4, 1.6))
			stash = Vector3(-3.6, 0, 7.2)
		"camp":
			_part(pl, Vector3(-3, 0, 3), 0.3, "tent", Color("e65100"), Vector3(3, 2.2, 3.6))
			_part(pl, Vector3(3, 0, 0), 0.0, "campfire", Color("e67e22"), Vector3(1.6, 0.6, 1.6))
			_part(pl, Vector3(5.5, 0, 2), 1.2, "logs", Color("8b5a2b"), Vector3(2.6, 1.0, 1.2))
			_part(pl, Vector3(0, 0, -5), 0.0, "box", Color("1e88e5"), Vector3(0.9, 0.6, 0.6))
		"tourist":
			# Paradise Beach: umbrellas and towels in rows down to the sea, palms,
			# a snack bar, restrooms, lifeguard towers and a car park.
			var ucols := [Color("e53935"), Color("fdd835"), Color("1e88e5"), Color("43a047"), Color("ff7043"), Color("ab47bc")]
			for ix in range(-4, 5):
				for iz in 3:
					var ux := ix * 8.0 + (iz % 2) * 4.0
					var uz := 8.0 + iz * 9.0
					_part(pl, Vector3(ux, 0, uz), 0.0, "umbrella", ucols[(ix + 4 + iz) % ucols.size()], Vector3(3.0, 2.6, 3.0))
					_part(pl, Vector3(ux + 1.6, 0, uz + 1.0), 0.2, "towel", ucols[(ix + 6 + iz * 2) % ucols.size()].lightened(0.35), Vector3(1.0, 0.03, 2.0))
			for k in 10:
				_part(pl, Vector3(-40.0 + k * 9.0, 0, -8.0 + (k % 2) * 3.0), 0.0, "palm", Color("2e7d32"), Vector3(1, 6, 1))
			_part(pl, Vector3(-22, 0, -14), 0.0, "kiosk", Color("ff7043"), Vector3(6, 3, 4))
			_part(pl, Vector3(-22, 2.9, -14), 0.0, "deco", Color("fff59d"), Vector3(7, 0.3, 5))
			_part(pl, Vector3(22, 0, -14), 0.0, "box", Color("4fc3f7"), Vector3(7, 3, 4))
			_part(pl, Vector3(22, 0, -11.95), 0.0, "deco", Color("1565c0"), Vector3(1.2, 2.2, 0.1))
			for tx in [-30.0, 30.0]:
				_part(pl, Vector3(tx, 0, 30), 0.0, "watchtower", Color("e53935"), Vector3(3, 5, 3))
			_part(pl, Vector3(0, 0, -30), 0.0, "deco", Color("616161"), Vector3(40, 0.06, 12))
			for k in 6:
				_part(pl, Vector3(-17.5 + k * 7.0, 0.06, -30), 0.0, "deco", Color("f5f5f5"), Vector3(0.2, 0.02, 10))
			for x in [-4.0, 4.0]:
				_part(pl, Vector3(x, 0, 2), 0.0, "deco", Color("eceff1"), Vector3(0.12, 2.4, 0.12))
			_part(pl, Vector3(0, 2.0, 2), 0.0, "deco", Color("fafafa"), Vector3(8.0, 0.7, 0.05))
			pl["snack"] = _pp(pl, Vector3(-22, 0, -11.2))
			pl["restroom"] = _pp(pl, Vector3(22, 0, -11.2))
			stash = Vector3(0, 0, -24)
		"marina":
			_part(pl, Vector3(0, 0, 6), PI, "pier", Color("8d6e63"), Vector3(4, 1, 46))
			_part(pl, Vector3(9, 0, 18), PI, "pier", Color("8d6e63"), Vector3(3, 1, 30))
			_part(pl, Vector3(-8, 0, -8), 0.0, "shack", Color("4fc3f7"), Vector3(7, 3.4, 5))
			_part(pl, Vector3(-8, 0, -5.4), 0.0, "deco", Color("01579b"), Vector3(6, 0.6, 0.1))
			for k in 3:
				_part(pl, Vector3(-9.0 - k * 5.0, 0, 26.0 + k * 4.0), 0.3, "boat", [Color("eceff1"), Color("ffca28"), Color("ef5350")][k], Vector3(2.6, 2, 7))
			pl["desk"] = _pp(pl, Vector3(-8, 0, -4.4))
			pl["launch"] = _pp(pl, Vector3(4.5, 0, 46))
			stash = Vector3(-12, 0, -10)
		"airport":
			# Terminal, control tower, hangar, a parked jet and the runway.
			_part(pl, Vector3(0, 0, -22), 0.0, "box", Color("cfd8dc"), Vector3(60, 9, 18))
			_part(pl, Vector3(0, 3.2, -12.95), 0.0, "deco", Color("4fc3f7"), Vector3(56, 3.6, 0.1))
			_part(pl, Vector3(0, 0, -12.9), 0.0, "deco", Color("37474f"), Vector3(4, 3, 0.1))
			_part(pl, Vector3(0, 7.6, -12.9), 0.0, "deco", Color("1565c0"), Vector3(26, 1.4, 0.12))
			_part(pl, Vector3(40, 0, -26), 0.0, "box", Color("eceff1"), Vector3(5, 26, 5))
			_part(pl, Vector3(40, 26, -26), 0.0, "deco", Color("4fc3f7"), Vector3(8, 3.4, 8))
			_part(pl, Vector3(-48, 0, -14), 0.0, "warehouse", Color("90a4ae"), Vector3(26, 11, 22))
			_part(pl, Vector3(0, 0, -45), 0.0, "deco", Color("616161"), Vector3(60, 0.06, 14))
			_part(pl, Vector3(0, 0, 12), 0.0, "deco", Color("546e7a"), Vector3(70, 0.08, 28))
			_part(pl, Vector3(32, 0, 10), PI / 2.0, "jet", Color("fafafa"), Vector3(3, 3, 26))      # clear of the road in
			_part(pl, Vector3(-22, 0, 1), PI / 2.0, "jet", Color("fafafa"), Vector3(3, 3, 22))     # clear of the track across the apron
			_part(pl, Vector3(0, 0, 40), 0.0, "runway", Color("37474f"), Vector3(520, 0.1, 30))
			pl["checkin"] = _pp(pl, Vector3(0, 0, -11.5))
			stash = Vector3(-30, 0, -40)
	pl["stash"] = _pp(pl, stash) if pl.kind != "camp" else null
	pl["fire"] = _pp(pl, Vector3(3, 0, 0)) if pl.kind == "camp" else null
	pl["tent"] = _pp(pl, Vector3(-3, 0, 1.0)) if pl.kind == "camp" else null


const NO_PAD := ["pier", "boat", "lift", "palm", "pool"]


# Flattens the ground under a building (and the path in front of a house),
# so nothing floats above or sinks into a slope.
func _house_pad(p: Vector2, yaw: float, sz: Vector3, kind: String, h: float) -> void:
	if kind in NO_PAD:
		return
	var front := Vector2(-sin(yaw), -cos(yaw))
	var c := p
	var r := maxf(sz.x, sz.z) * 0.5 + 2.0
	if kind == "house":
		c = p + front * 2.5
		r += 2.0
	var blend := 6.0
	var rd = _road_info(c.x, c.y)
	if rd != null:
		r = minf(r, rd[0] - rd[2] * 0.5 - 1.0 - blend)
	r = maxf(r, 2.5)
	_add_pad(c, r, h, blend)


func _register(hd: Array) -> void:
	var p: Vector3 = hd[0]
	var size: Vector3 = hd[3]
	var idx := houses.size()
	houses.append(hd)
	var reach := maxf(size.x, size.z) * 0.6
	var keys := {}
	for o in [Vector2.ZERO, Vector2(reach, reach), Vector2(-reach, reach), Vector2(reach, -reach), Vector2(-reach, -reach)]:
		keys[Vector2i(floori((p.x + o.x) / CHUNK), floori((p.z + o.y) / CHUNK))] = true
	for key in keys:
		if not _house_grid.has(key):
			_house_grid[key] = []
		_house_grid[key].append(idx)


func _add_lamp(p: Vector2, toward: Vector2) -> void:
	var h := height(p.x, p.y)
	if h < SEA + 0.8 or on_road(p.x, p.y):
		return
	var yaw := atan2(-toward.x, -toward.y)
	_register([Vector3(p.x, h, p.y), yaw, Color("3d4249"), Vector3(0.4, 6.0, 1.6), "lamp"])
	lamps.append(Vector3(p.x, h, p.y) + Basis(Vector3.UP, yaw) * Vector3(0, 5.85, -1.5))


func _house_near(p: Vector2, r: float) -> bool:
	var key := Vector2i(floori(p.x / CHUNK), floori(p.y / CHUNK))
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			var k2 := key + Vector2i(dx, dz)
			if not _house_grid.has(k2):
				continue
			for i in _house_grid[k2]:
				var hd: Array = houses[i]
				if hd[4] in ["house", "cabin", "farmhouse", "adobe", "shop", "kiosk", "stall", "lodge"] and Vector2(hd[0].x, hd[0].z).distance_to(p) < r:
					return true
	return false


# Street lamps along roads wherever people live, and around each settlement.
func _build_lamps() -> void:
	var side := 1.0
	for si in roads.size():
		if road_dirt[si]:
			continue
		var a: Vector3 = roads[si][0]
		var b: Vector3 = roads[si][1]
		var a2 := Vector2(a.x, a.z)
		var b2 := Vector2(b.x, b.z)
		var L := a2.distance_to(b2)
		var dir := (b2 - a2) / maxf(L, 0.01)
		var nrm := Vector2(-dir.y, dir.x)
		var s := 20.0
		while s < L:
			var q := a2 + dir * s
			if _city_k(q.x, q.y) < 0.5 and (near_settlement(q.x, q.y, 140.0) or _house_near(q, 45.0)):
				_add_lamp(q + nrm * side * (ROAD_W * 0.5 + 1.2), -nrm * side)
				side = -side
			s += 42.0
	for v in villages:
		var c: Vector2 = v.pos
		for k in 5:
			var ang := k * TAU / 5.0 + 0.3
			var q := c + Vector2(cos(ang), sin(ang)) * 17.0
			if not on_road(q.x, q.y):
				_add_lamp(q, (c - q).normalized())



# Fuel stations: beside each highway just outside the city, round the ring
# road, and in the towns. The canopy faces the road.
func _build_fuel() -> void:
	var spots: Array = []
	for d in [Vector2(0, -1), Vector2(0, 1), Vector2(1, 0), Vector2(-1, 0)]:
		spots.append([d * (city_half + 320.0), Vector2(-d.y, d.x)])
	for i in range(0, _ring_pts.size(), 2):
		var a: Vector2 = _ring_pts[i]
		var b: Vector2 = _ring_pts[(i + 1) % _ring_pts.size()]
		var m := a.lerp(b, 0.5)
		var t := (b - a).normalized()
		spots.append([m, Vector2(-t.y, t.x)])
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 13 + 1
	for sp in spots:
		var c: Vector2 = sp[0]
		var side: Vector2 = sp[1]
		for s in [1.0, -1.0]:
			var p: Vector2 = c + side * s * (ROAD_W * 0.5 + 8.5)
			if base_height(p.x, p.y) < SEA + 2.0 or on_road(p.x, p.y):
				continue
			var face: Vector2 = -side * s          # canopy front towards the road
			var yaw := atan2(-face.x, -face.y)
			var n := houses.size()
			_place(p, "fuel", yaw, Color("e53935"), Vector3(10, 5, 8), rng)
			if houses.size() > n:
				var hd: Array = houses[houses.size() - 1]
				fuel_stations.append(hd[0])
			break
