# Procedural city. Everything is generated from a seed, so the map costs
# almost no storage: the same seed always gives the same city.
extends Node3D

const MB = preload("res://scripts/mesh_builder.gd")
const Signs = preload("res://scripts/signs.gd")

const BLOCKS := 12
const BLOCK := 40.0
const ROAD := 12.0
const CURB_H := 0.2

const BUILDING_COLORS := [
	Color("c9b8a3"), Color("a7b4c2"), Color("d8d2c4"), Color("b5876b"),
	Color("8d9aa6"), Color("e0c9a6"), Color("9fae9a"), Color("c48f7a"),
	Color("b8a9c9"), Color("d6b48c"),
]

var seed_value := 1
var rng := RandomNumberGenerator.new()

# Data other systems use.
var spawn_point := Vector3.ZERO
var car_spawns: Array = []   # Array[Transform3D]
var seats: Array = []        # {pos, yaw, stand}
var ladders: Array = []      # {stand, yaw, top}  (for tests)
var kiosks: Array = []       # Vector3 stand points at food stalls
var blocks := {}             # Vector2i(i, j) -> {center, park, gang}
var hospital_point := Vector3.ZERO
const RING := 19.2           # pedestrians walk this far from a block centre
const GANGS := [
	{"name": "Red Cobras", "color": Color("b3202a"), "blocks": [Vector2i(0, BLOCKS - 3), Vector2i(1, BLOCKS - 3), Vector2i(0, BLOCKS - 2), Vector2i(1, BLOCKS - 2), Vector2i(0, BLOCKS - 1), Vector2i(1, BLOCKS - 1), Vector2i(2, BLOCKS - 1)]},
	{"name": "Blue Wolves", "color": Color("2747b8"), "blocks": [Vector2i(BLOCKS - 3, 0), Vector2i(BLOCKS - 2, 0), Vector2i(BLOCKS - 1, 0), Vector2i(BLOCKS - 2, 1), Vector2i(BLOCKS - 1, 1), Vector2i(BLOCKS - 1, 2)]},
]
const HOSPITAL_BLOCK := Vector2i(BLOCKS / 2 + 1, BLOCKS / 2)
const GARAGE_BLOCK := Vector2i(BLOCKS / 2 - 2, BLOCKS / 2 - 1)
const POLICE_BLOCK := Vector2i(BLOCKS / 2 + 1, BLOCKS / 2 - 2)
# In town, a short walk from the starting park.
const SCHOOL_BLOCK := Vector2i(BLOCKS / 2 - 2, BLOCKS / 2 + 1)
const PLAYHOUSE_BLOCK := Vector2i(BLOCKS / 2, BLOCKS / 2 - 2)
# Wildmap Life: a two-floor centre (Ink Studio, juice bar, Iron Gym, yoga)
# a couple of streets east of the park.
const LIFE_BLOCK := Vector2i(BLOCKS / 2 + 2, BLOCKS / 2 + 1)
var school_info = null       # {pos, yaw, gate}
var playhouse_info = null    # {pos, yaw, door, logo}
var police_point := Vector3.ZERO
var kiosk_centers: Array = []      # counter centre for each kiosk (vendor stands behind)
var _signs: Array = []             # [text, pos, normal, height, colour] made after generate()
var garage_slots: Array = []       # Transform3D for each car parking slot
var bike_slots: Array = []         # Transform3D for each bike slot
var lamps: Array = []              # street lamp head positions (glow at night)
var helipads: Array = []           # Vector3 helipad centres in the city
var shop_fronts: Array = []        # {type, door, normal} shops built into city buildings
var garage_zone := AABB()          # park a rare car in here to collect it
var low_walls: Array = []    # {stand, yaw, top}  (for tests)

var _pitch := BLOCK + ROAD
var _total := 0.0
var _origin := 0.0
var _vc_mat: Material
var _bld_mat: ShaderMaterial


func generate() -> void:
	rng.seed = seed_value
	_vc_mat = MB.vc_material()
	_bld_mat = _make_building_material()
	_total = BLOCKS * _pitch + ROAD
	_origin = -_total / 2.0
	_make_ground()
	_make_roads()
	var park_idx := int(BLOCKS / 2.0) - 1
	# Blocks are built in 2x2 groups that share meshes, to keep draw calls low.
	for gi in range(0, BLOCKS, 2):
		for gj in range(0, BLOCKS, 2):
			var chunk := Node3D.new()
			add_child(chunk)
			var mb := MB.new()
			var bb := MB.new()
			var body := StaticBody3D.new()
			chunk.add_child(body)
			for i in range(gi, mini(gi + 2, BLOCKS)):
				for j in range(gj, mini(gj + 2, BLOCKS)):
					var c := Vector3(_block_center(i), 0.0, _block_center(j))
					_make_block(Vector2i(i, j), c, i == park_idx and j == park_idx, chunk, mb, bb, body)
			_add_mesh(chunk, mb.build(_vc_mat))
			_add_mesh(chunk, bb.build(_bld_mat))
	_make_car_spawns(park_idx)
	_make_parking_marks()
	for sg in _signs:
		Signs.on_wall(self, sg[0], sg[1], sg[2], sg[3], sg[4])


func _block_center(i: int) -> float:
	return _origin + ROAD + i * _pitch + BLOCK / 2.0


func _road_center(k: int) -> float:
	return _origin + ROAD / 2.0 + k * _pitch


# ---------------------------------------------------------------- materials

func _make_building_material() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode specular_disabled;
uniform float night = 0.0;
varying vec3 wpos;
varying vec3 wnorm;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec3 base = COLOR.rgb;
	float side = 1.0 - step(0.5, abs(wnorm.y));
	float u = abs(wnorm.x) > 0.5 ? wpos.z : wpos.x;
	float fy = fract(wpos.y / 3.2);
	float fu = fract(u / 2.6);
	float win = side * step(0.35, fy) * step(fy, 0.8) * step(0.22, fu) * step(fu, 0.78) * step(2.6, wpos.y);
	vec3 roof = base * 0.55;
	vec3 col = mix(base, roof, step(0.5, wnorm.y));
	ALBEDO = mix(col, vec3(0.05, 0.08, 0.12), win);
	ROUGHNESS = mix(0.95, 0.25, win);
	vec2 cell = vec2(floor(wpos.y / 3.2), floor(u / 2.6) + floor(wpos.x * 0.013) * 17.0 + floor(wpos.z * 0.011) * 7.0);
	float lit = step(0.45, fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453));
	EMISSION = win * lit * night * vec3(1.0, 0.75, 0.4) * 1.4;
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	return m


func _flat(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.95
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return m


# ---------------------------------------------------------------- helpers

func _add_mesh(parent: Node3D, mesh: Mesh) -> void:
	if mesh.get_surface_count() == 0:
		return
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.visibility_range_end = 700.0
	parent.add_child(mi)


func _add_col(body: StaticBody3D, center: Vector3, size: Vector3, basis := Basis.IDENTITY) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.transform = Transform3D(basis, center)
	body.add_child(cs)


# ---------------------------------------------------------------- ground + roads

func _make_ground() -> void:
	# Solid ground under the city only; the island terrain covers the rest.
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(_total, 2.0, _total)
	cs.shape = b
	cs.position = Vector3(0, -1.0, 0)
	body.add_child(cs)
	add_child(body)


func _make_roads() -> void:
	var asphalt := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(_total, _total)
	asphalt.mesh = pm
	asphalt.position.y = 0.02
	asphalt.material_override = _flat(Color("3b3d40"))
	add_child(asphalt)

	var mb := MB.new()
	var white := Color("e8e6dc")
	for k in BLOCKS + 1:
		var rc := _road_center(k)
		for b in BLOCKS:
			var start := _origin + ROAD + b * _pitch
			var d := 2.0
			while d + 3.0 <= BLOCK - 1.0:
				var along := start + d + 1.5
				mb.add_box(Vector3(along, 0.04, rc), Vector3(3.0, 0.02, 0.18), white)
				mb.add_box(Vector3(rc, 0.04, along), Vector3(0.18, 0.02, 3.0), white)
				d += 6.0
	_add_mesh(self, mb.build(_vc_mat))


# ---------------------------------------------------------------- blocks

func gang_at(pos: Vector3) -> int:
	var b = blocks.get(block_index(pos), null)
	return -1 if b == null else int(b.gang)


func block_index(pos: Vector3) -> Vector2i:
	return Vector2i(floori((pos.x - _origin - ROAD / 2.0) / _pitch), floori((pos.z - _origin - ROAD / 2.0) / _pitch))


func block_center_of(idx: Vector2i) -> Vector3:
	return Vector3(_block_center(idx.x), CURB_H, _block_center(idx.y))


func has_block(idx: Vector2i) -> bool:
	return blocks.has(idx)


# True on a city street's asphalt (not the pavement or the blocks).
func on_street(x: float, z: float) -> bool:
	if absf(x) > _total / 2.0 or absf(z) > _total / 2.0:
		return false
	var mx := fposmod(x - _origin, _pitch)
	var mz := fposmod(z - _origin, _pitch)
	return mx < ROAD + 0.4 or mz < ROAD + 0.4


func city_half() -> float:
	return _total / 2.0


func _make_block(idx: Vector2i, c: Vector3, forced_park: bool, chunk: Node3D, mb, bb, body: StaticBody3D) -> void:
	var slab_c := c + Vector3(0, CURB_H / 2.0, 0)
	mb.add_box(slab_c, Vector3(BLOCK, CURB_H, BLOCK), Color("a19f99"))
	_add_col(body, slab_c, Vector3(BLOCK, CURB_H, BLOCK))

	var gang := -1
	for g in GANGS.size():
		if idx in GANGS[g].blocks:
			gang = g
	var is_park := forced_park or (not (idx in [HOSPITAL_BLOCK, GARAGE_BLOCK, POLICE_BLOCK, SCHOOL_BLOCK, PLAYHOUSE_BLOCK]) and rng.randf() < 0.13 and _shop_type(idx) == "")
	blocks[idx] = {"center": c, "park": is_park, "gang": gang}
	if is_park:
		_make_park(chunk, mb, body, c, forced_park)
	elif idx == HOSPITAL_BLOCK:
		_make_hospital(mb, body, c)
		_add_ladder(chunk, mb, c + Vector3(0, 0, -15.0), Vector3.BACK * -1.0, 16.0)
	elif idx == GARAGE_BLOCK:
		_make_garage(mb, body, c)
	elif idx == POLICE_BLOCK:
		_make_police(mb, body, c)
	elif idx == SCHOOL_BLOCK:
		_make_school(mb, body, c)
	elif idx == PLAYHOUSE_BLOCK:
		_make_playhouse(mb, body, c)
	elif _shop_type(idx) == "life":
		# The block's random buildings are drawn and thrown away first, so the
		# rest of the city comes out exactly as before.
		var nl := ladders.size()
		var nk := kiosks.size()
		var ns := _signs.size()
		var junk := Node3D.new()
		var jb := StaticBody3D.new()
		junk.add_child(jb)
		_make_buildings(junk, MB.new(), MB.new(), jb, c)
		if rng.randf() < 0.3:
			_add_kiosk(MB.new(), jb, c, rng.randi() % 4)
		junk.free()
		ladders.resize(nl)
		kiosks.resize(nk)
		kiosk_centers.resize(nk)
		_signs.resize(ns)        # (the thrown-away stall's STREET FOOD sign too)
		_make_shop_block(mb, bb, body, c, idx)
	elif _shop_type(idx) != "":
		_make_shop_block(mb, bb, body, c, idx)
	else:
		_make_buildings(chunk, mb, bb, body, c)
		if rng.randf() < 0.3:
			_add_kiosk(mb, body, c, rng.randi() % 4)
	# Street lamps on the corners and the middle of each side.
	for o in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		var lp := c + Vector3(o.x, 0, o.y) * (BLOCK / 2.0 - 0.7)
		# The school and playhouse gates are in the middle of the front side:
		# that side's lamp stands beside the gate, not in the way in.
		if o == Vector2(0, 1) and idx in [SCHOOL_BLOCK, PLAYHOUSE_BLOCK]:
			lp.x += 4.5
		var out := Vector3(o.x, 0, o.y).normalized()
		mb.add_box(lp + Vector3(0, CURB_H + 3.0, 0), Vector3(0.16, 6.0, 0.16), Color("3d4249"))
		mb.add_box(lp + Vector3(0, CURB_H + 5.95, 0) + out * 0.8, Vector3(0.1, 0.1, 0.1) + Vector3(absf(out.x), 0, absf(out.z)) * 1.6, Color("3d4249"))
		lamps.append(lp + Vector3(0, CURB_H + 5.85, 0) + out * 1.5)
	if gang >= 0:
		# Gang colours painted along the curb mark the turf.
		var gc: Color = GANGS[gang].color
		for k in 4:
			var bas := Basis(Vector3.UP, k * PI / 2.0)
			mb.add_box(c + bas * Vector3(0, CURB_H + 0.01, BLOCK / 2.0 - 0.3), Vector3(BLOCK - 1.0, 0.02, 0.35), gc, bas)


func _make_park(chunk: Node3D, mb, body: StaticBody3D, c: Vector3, forced: bool) -> void:
	var top := CURB_H
	var half := BLOCK / 2.0 - 2.0
	mb.add_box(c + Vector3(0, top + 0.02, 0), Vector3(half * 2, 0.04, half * 2), Color("5f9e4a"))
	var path := Color("c8b48a")
	mb.add_box(c + Vector3(0, top + 0.03, 0), Vector3(3, 0.04, half * 2), path)
	mb.add_box(c + Vector3(0, top + 0.03, 0), Vector3(half * 2, 0.04, 3), path)

	# Benches facing the paths.
	var base := c + Vector3(0, top, 0)
	_add_bench(mb, body, base + Vector3(2.8, 0, 7), PI / 2.0)
	_add_bench(mb, body, base + Vector3(-2.8, 0, -7), -PI / 2.0)
	_add_bench(mb, body, base + Vector3(7, 0, 2.8), 0.0)
	_add_bench(mb, body, base + Vector3(-7, 0, -2.8), PI)

	var features: Array = []
	if forced or rng.randf() < 0.6:
		var p := base + Vector3(-11, 0, -11)
		_add_low_wall(mb, body, p, 0.0)
		features.append(p)
	if forced or rng.randf() < 0.5:
		var p := base + Vector3(11, 0, -11)
		_add_rock(chunk, mb, p)
		features.append(p)

	var n := rng.randi_range(6, 10)
	var tries := 0
	while n > 0 and tries < 60:
		tries += 1
		var x := rng.randf_range(-half + 1.5, half - 1.5)
		var z := rng.randf_range(-half + 1.5, half - 1.5)
		if absf(x) < 4.5 or absf(z) < 4.5:
			continue
		var p := base + Vector3(x, 0, z)
		var ok := true
		for f in features:
			if p.distance_to(f) < 6.5:
				ok = false
		if forced and p.distance_to(base + Vector3(0, 0, 6)) < 4.0:
			ok = false
		if not ok:
			continue
		_add_tree(mb, body, p)
		n -= 1

	if forced:
		spawn_point = base + Vector3(0.0, 0.1, 12.0)


func _make_hospital(mb, body: StaticBody3D, c: Vector3) -> void:
	var w := 30.0
	var h := 16.0
	var bc := c + Vector3(0, CURB_H + h / 2.0, 0)
	mb.add_box(bc, Vector3(w, h, w), Color("eef0f2"))
	_add_col(body, bc, Vector3(w, h, w))
	var red := Color("d0202a")
	for k in 4:
		var bas := Basis(Vector3.UP, k * PI / 2.0)
		var f := c + bas * Vector3(0, CURB_H + h - 3.0, w / 2.0 + 0.06)
		mb.add_box(f, Vector3(3.6, 1.1, 0.1), red, bas)
		mb.add_box(f, Vector3(1.1, 3.6, 0.1), red, bas)
		mb.add_box(c + bas * Vector3(0, CURB_H + 1.5, w / 2.0 + 0.06), Vector3(4.0, 3.0, 0.1), Color("6a8fb0"), bas)
	mb.add_box(c + Vector3(0, CURB_H + h + 0.06, 0), Vector3(8, 0.1, 8), Color("2f8f3a"))
	hospital_point = c + Vector3(0, CURB_H + 0.1, w / 2.0 + 2.5)
	_signs.append(["HOSPITAL", c + Vector3(0, CURB_H + 5.0, w / 2.0 + 0.1), Vector3.BACK, 2.0, Color("d0202a")])
	helipads.append(c + Vector3(0, CURB_H + h + 0.15, 0))


func _make_police(mb, body: StaticBody3D, c: Vector3) -> void:
	var w := 28.0
	var h := 12.0
	var bc := c + Vector3(0, CURB_H + h / 2.0, -4.0)
	mb.add_box(bc, Vector3(w, h, 22.0), Color("dfe6ee"))
	_add_col(body, bc, Vector3(w, h, 22.0))
	var face := c + Vector3(0, CURB_H, 7.0)
	mb.add_box(face + Vector3(0, h - 0.6, 0.06), Vector3(w, 1.2, 0.1), Color("1f3b73"))
	mb.add_box(face + Vector3(0, 1.4, 0.06), Vector3(6.0, 2.8, 0.1), Color("2b3f55"))
	mb.add_box(face + Vector3(0, 3.2, 1.0), Vector3(8.0, 0.2, 2.2), Color("1f3b73"))
	for sx in [-4.2, 4.2]:
		mb.add_box(face + Vector3(sx, 3.6, 0.15), Vector3(0.6, 0.6, 0.3), Color("1e88e5"))
	_signs.append(["POLICE STATION", face + Vector3(0, 5.0, 0.12), Vector3.BACK, 1.6, Color("ffffff")])
	police_point = face + Vector3(0, 0.1, 3.0)
	for sx in [-8.0, 8.0]:
		car_spawns.append(Transform3D(Basis.looking_at(Vector3.LEFT, Vector3.UP), face + Vector3(sx, 0.4, 9.0)))
		police_cars.append(car_spawns.size() - 1)


var police_cars: Array = []        # indexes into car_spawns that are police cars


# Box helper for the school and playhouse blocks (block-local, on the curb).
func _pb(mb, body, c: Vector3, local: Vector3, size: Vector3, col: Color, solid := true, bas := Basis.IDENTITY) -> void:
	var p := c + Vector3(0, CURB_H, 0) + local
	mb.add_box(p, size, col, bas)
	if solid:
		_add_col(body, p, size, bas)


func _make_school(mb, body: StaticBody3D, c: Vector3) -> void:
	# Two-storey classrooms at the back, the playground and a court in front.
	var front := 0.0
	_pb(mb, body, c, Vector3(0, 4.5, -11.0), Vector3(32, 9, 12), Color("ffe0b2"))
	_pb(mb, body, c, Vector3(0, 9.25, -11.0), Vector3(33, 0.5, 13), Color("c62828"), false)
	for k in 8:
		for fl in [1.6, 5.0]:
			_pb(mb, body, c, Vector3(-14.0 + k * 4.0, fl + 0.4, -4.95), Vector3(2.2, 1.4, 0.1), Color("90caf9"), false)
	_pb(mb, body, c, Vector3(0, 1.4, -4.92), Vector3(3.0, 2.8, 0.12), Color("5d4037"), false)
	_signs.append(["WILDMAP SCHOOL", c + Vector3(0, CURB_H + 4.0, -4.85), Vector3.BACK, 1.3, Color("c62828")])
	# Yard, basketball court, slide, swings, flagpole.
	_pb(mb, body, c, Vector3(0, 0.02, 7.0), Vector3(38, 0.02, 22), Color("90a4ae"), false)
	_pb(mb, body, c, Vector3(-9, 0.04, 7.5), Vector3(13, 0.02, 15), Color("ef6c00"), false)
	for bz in [1.0, 14.0]:
		_pb(mb, body, c, Vector3(-9, 1.6, bz), Vector3(0.2, 3.2, 0.2), Color("eeeeee"))
		_pb(mb, body, c, Vector3(-9, 3.2, bz + (0.5 if bz < 5.0 else -0.5)), Vector3(1.2, 0.8, 0.08), Color("ffffff"), false)
	_slide(mb, body, c + Vector3(8, 0, 4), Color("fdd835"))
	_swings(mb, body, c + Vector3(9, 0, 13), Color("e53935"))
	_pb(mb, body, c, Vector3(15, 5.0, -3), Vector3(0.2, 10, 0.2), Color("bdbdbd"))
	_pb(mb, body, c, Vector3(16.2, 9.0, -3), Vector3(2.2, 1.4, 0.06), Color("1565c0"), false)
	_compound(mb, body, c, Color("c62828"), "WILDMAP SCHOOL")
	school_info = {"pos": c + Vector3(0, CURB_H, 0), "yaw": 0.0, "gate": c + Vector3(0, CURB_H, 19.0), "front": front}


func _make_playhouse(mb, body: StaticBody3D, c: Vector3) -> void:
	# VI6 Games Playhouse: a bright play centre with rides outside.
	_pb(mb, body, c, Vector3(0, 3.5, -12.0), Vector3(26, 7, 12), Color("7e57c2"))
	_pb(mb, body, c, Vector3(0, 7.2, -12.0), Vector3(27, 0.4, 13), Color("311b92"), false)
	var stripes := [Color("ef5350"), Color("ffca28"), Color("66bb6a"), Color("29b6f6"), Color("ec407a"), Color("ffa726")]
	for k in 6:
		_pb(mb, body, c, Vector3(-10.5 + k * 4.2, 3.5, -5.95), Vector3(3.8, 7, 0.1), stripes[k], false)
	_pb(mb, body, c, Vector3(0, 1.5, -5.88), Vector3(3.2, 3.0, 0.1), Color("fafafa"), false)
	_pb(mb, body, c, Vector3(0, 0.02, 6.0), Vector3(38, 0.02, 24), Color("a5d6a7"), false)
	_bouncy(mb, body, c + Vector3(-10, 0, 6), Color("e53935"))
	_ballpit(mb, body, c + Vector3(10, 0, 5))
	_carousel(mb, body, c + Vector3(0, 0, 7), Color("ec407a"))
	_slide(mb, body, c + Vector3(11, 0, 14), Color("66bb6a"))
	_swings(mb, body, c + Vector3(-4, 0, 15), Color("ffca28"))
	_compound(mb, body, c, Color("7e57c2"), "")
	playhouse_info = {"pos": c + Vector3(0, CURB_H, 0), "yaw": 0.0, "door": c + Vector3(0, CURB_H, -4.6),
		"logo": c + Vector3(0, CURB_H + 8.6, -5.8)}


# A compound wall all round the block (kids stay off the road), with one
# gate in the middle of the front (+z) side.
func _compound(mb, body, c: Vector3, col: Color, arch: String) -> void:
	var e := 18.9
	var hgt := 1.5
	var wall := Color("eceff1")
	var gate := 3.0
	for side in 4:
		var bas := Basis(Vector3.UP, side * PI / 2.0)
		var segs: Array = [[0.0, e * 2.0]]
		if side == 0:
			var half := (e * 2.0 - gate) / 2.0
			segs = [[-(gate / 2.0 + half / 2.0), half], [gate / 2.0 + half / 2.0, half]]
		for sg in segs:
			var x: float = sg[0]
			var w: float = sg[1]
			# Solid lower wall, railing on top, coloured coping.
			_pb(mb, body, c, bas * Vector3(x, 0.45, e), Vector3(w, 0.9, 0.25), wall, false, bas)
			_pb(mb, body, c, bas * Vector3(x, 0.94, e), Vector3(w, 0.08, 0.3), col, false, bas)
			_pb(mb, body, c, bas * Vector3(x, hgt - 0.04, e), Vector3(w, 0.06, 0.08), Color("546e7a"), false, bas)
			_add_col(body, c + Vector3(0, CURB_H, 0) + bas * Vector3(x, hgt / 2.0, e), Vector3(w, hgt, 0.25), bas)
			var n := int(w / 0.5)
			for k in n:
				_pb(mb, body, c, bas * Vector3(x - w / 2.0 + 0.25 + k * 0.5, 1.2, e), Vector3(0.05, 0.55, 0.05), Color("546e7a"), false, bas)
			for px in [x - w / 2.0, x + w / 2.0]:
				_pb(mb, body, c, bas * Vector3(px, hgt / 2.0 + 0.05, e), Vector3(0.4, hgt + 0.1, 0.4), col, false, bas)
	# Gate posts and an arch over the way in.
	for gx in [-gate / 2.0 - 0.2, gate / 2.0 + 0.2]:
		_pb(mb, body, c, Vector3(gx, 1.6, e), Vector3(0.45, 3.2, 0.45), col)
	_pb(mb, body, c, Vector3(0, 3.3, e), Vector3(gate + 0.9, 0.5, 0.45), col, false)
	if arch != "":
		_signs.append([arch, c + Vector3(0, CURB_H + 3.3, e + 0.24), Vector3.BACK, 0.45, Color("ffffff")])


func _slide(mb, body, p: Vector3, col: Color) -> void:
	var b := p + Vector3(0, CURB_H, 0)
	mb.add_box(b + Vector3(0, 1.2, -2.0), Vector3(0.9, 2.4, 0.9), col.darkened(0.2))
	_add_col(body, b + Vector3(0, 1.2, -2.0), Vector3(0.9, 2.4, 0.9))
	var ang := atan2(2.4, 4.0)
	mb.add_box(b + Vector3(0, 1.2, 0.2), Vector3(1.2, 0.12, sqrt(2.4 * 2.4 + 16.0)), col, Basis(Vector3.RIGHT, ang))
	for k in 5:
		mb.add_box(b + Vector3(0, 0.4 + k * 0.45, -2.55), Vector3(0.7, 0.06, 0.06), Color("eeeeee"))


func _swings(mb, body, p: Vector3, col: Color) -> void:
	var b := p + Vector3(0, CURB_H, 0)
	for ex in [-2.5, 2.5]:
		mb.add_box(b + Vector3(ex, 1.3, 0), Vector3(0.15, 2.6, 0.15), Color("616161"))
		_add_col(body, b + Vector3(ex, 1.3, 0), Vector3(0.15, 2.6, 0.15))
	mb.add_box(b + Vector3(0, 2.6, 0), Vector3(5.2, 0.15, 0.15), Color("616161"))
	for xx in [-1.6, 0.0, 1.6]:
		mb.add_box(b + Vector3(xx, 1.55, 0), Vector3(0.03, 2.1, 0.03), Color("bdbdbd"))
		mb.add_box(b + Vector3(xx, 0.5, 0), Vector3(0.5, 0.06, 0.25), col)


func _bouncy(mb, body, p: Vector3, col: Color) -> void:
	var b := p + Vector3(0, CURB_H, 0)
	mb.add_box(b + Vector3(0, 0.6, 0), Vector3(7, 1.2, 7), col)
	_add_col(body, b + Vector3(0, 0.6, 0), Vector3(7, 1.2, 7))
	mb.add_box(b + Vector3(0, 1.25, 0), Vector3(6, 0.1, 6), Color("ffca28"))
	for cx in [-3.5, 3.5]:
		for cz in [-3.5, 3.5]:
			mb.add_box(b + Vector3(cx, 2.0, cz), Vector3(0.9, 4.0, 0.9), Color("1e88e5"))
			mb.add_box(b + Vector3(cx, 4.4, cz), Vector3(1.1, 0.8, 1.1), Color("ffca28"))
	for wz in [-3.5, 3.5]:
		mb.add_box(b + Vector3(0, 2.2, wz), Vector3(7, 2.0, 0.3), col.lightened(0.15))


func _ballpit(mb, body, p: Vector3) -> void:
	var b := p + Vector3(0, CURB_H, 0)
	var col := Color("29b6f6")
	for e in [[Vector3(0, 0.4, -2.5), Vector3(6, 0.8, 0.3)], [Vector3(0, 0.4, 2.5), Vector3(6, 0.8, 0.3)], [Vector3(-3, 0.4, 0), Vector3(0.3, 0.8, 5)], [Vector3(3, 0.4, 0), Vector3(0.3, 0.8, 5)]]:
		mb.add_box(b + e[0], e[1], col)
		_add_col(body, b + e[0], e[1])
	var bcols := [Color("ef5350"), Color("ffca28"), Color("66bb6a"), Color("29b6f6"), Color("ec407a")]
	for k in 40:
		var bx: float = -2.6 + float(k % 8) * 5.2 / 7.0
		var bz: float = -2.1 + float(k / 8) * 4.2 / 4.0
		mb.add_box(b + Vector3(bx, 0.45 + float(k % 3) * 0.08, bz), Vector3(0.3, 0.3, 0.3), bcols[k % 5])


func _carousel(mb, body, p: Vector3, col: Color) -> void:
	var b := p + Vector3(0, CURB_H, 0)
	mb.add_box(b + Vector3(0, 0.25, 0), Vector3(5, 0.3, 5), col)
	_add_col(body, b + Vector3(0, 0.25, 0), Vector3(5, 0.3, 5))
	mb.add_box(b + Vector3(0, 1.5, 0), Vector3(0.3, 3.0, 0.3), Color("ffca28"))
	mb.add_box(b + Vector3(0, 3.0, 0), Vector3(5.4, 0.3, 5.4), Color("ffca28"))
	for k in 6:
		var aa := k * TAU / 6.0
		mb.add_box(b + Vector3(cos(aa) * 1.8, 0.9, sin(aa) * 1.8), Vector3(0.35, 0.6, 0.8), [Color("fafafa"), Color("8d6e63")][k % 2])


func _make_garage(mb, body: StaticBody3D, c: Vector3) -> void:
	var top := CURB_H
	var bc := c + Vector3(0, top + 3.5, -12.0)
	mb.add_box(bc, Vector3(32, 7, 12), Color("5d6d7e"))
	_add_col(body, bc, Vector3(32, 7, 12))
	for i in 3:
		mb.add_box(c + Vector3(-10 + i * 10, top + 2.4, -5.95), Vector3(7.5, 4.6, 0.1), Color("2c3e50"))
	mb.add_box(c + Vector3(0, top + 6.2, -5.95), Vector3(30, 0.8, 0.12), Color("f39c12"))
	mb.add_box(c + Vector3(0, top + 0.02, 6.0), Vector3(34, 0.04, 22), Color("2f3236"))
	for row in 2:
		var z := 0.5 + row * 10.0
		for i in 6:
			mb.add_box(c + Vector3(-15 + i * 6, top + 0.05, z + 3.0), Vector3(0.15, 0.02, 5.5), Color("eeeeee"))
		for i in 5:
			var p := c + Vector3(-12 + i * 6, top + 0.4, z + 3.0)
			garage_slots.append(_car_xform(p, Vector3.FORWARD if row == 0 else Vector3.BACK))
	for i in 8:
		var p := c + Vector3(-14 + i * 4, top + 0.4, -3.4)
		bike_slots.append(_car_xform(p, Vector3.FORWARD))
		mb.add_box(c + Vector3(-12 + i * 4, top + 0.05, -3.4), Vector3(0.12, 0.02, 2.2), Color("f39c12"))
	garage_zone = AABB(c + Vector3(-17, -1, -6), Vector3(34, 8, 23))
	_signs.append(["MY GARAGE", c + Vector3(0, top + 6.2, -5.88), Vector3.BACK, 1.1, Color("1b2340")])


func _add_kiosk(mb, body: StaticBody3D, c: Vector3, side: int) -> void:
	var bas := Basis(Vector3.UP, side * PI / 2.0)
	var base := c + bas * Vector3(4.0, CURB_H, 17.6)
	var awn: Color = [Color("e74c3c"), Color("f39c12"), Color("16a085"), Color("8e44ad")][side]
	mb.add_box(base + bas * Vector3(0, 0.5, 0), Vector3(2.2, 1.0, 0.8), Color("d9c7a0"), bas)
	mb.add_box(base + bas * Vector3(0, 2.3, 0.1), Vector3(2.6, 0.12, 1.6), awn, bas)
	for sx in [-1.2, 1.2]:
		mb.add_box(base + bas * Vector3(sx, 1.2, -0.25), Vector3(0.08, 2.3, 0.08), Color("555555"), bas)
	mb.add_box(base + bas * Vector3(0, 1.1, 0), Vector3(1.6, 0.2, 0.5), Color("c0392b"), bas)
	_add_col(body, base + bas * Vector3(0, 0.5, 0), Vector3(2.2, 1.0, 0.8), bas)
	kiosks.append(base + bas * Vector3(0, 0.1, 1.3))
	kiosk_centers.append(base)
	# Name board standing on the front edge of the awning.
	mb.add_box(base + bas * Vector3(0, 2.62, 0.86), Vector3(2.3, 0.52, 0.08), awn.darkened(0.35), bas)
	_signs.append(["STREET FOOD", base + bas * Vector3(0, 2.62, 0.9), bas * Vector3(0, 0, 1), 0.36, Color("ffffff")])


func _add_bench(mb, body: StaticBody3D, base: Vector3, yaw: float) -> void:
	var bas := Basis(Vector3.UP, yaw)
	var wood := Color("8b5a2b")
	var metal := Color("3a3a3a")
	mb.add_box(base + bas * Vector3(0, 0.45, 0), Vector3(1.8, 0.07, 0.5), wood, bas)
	mb.add_box(base + bas * Vector3(0, 0.78, 0.23), Vector3(1.8, 0.45, 0.06), wood, bas)
	for sx in [-0.75, 0.75]:
		mb.add_box(base + bas * Vector3(sx, 0.22, 0), Vector3(0.08, 0.44, 0.45), metal, bas)
	_add_col(body, base + bas * Vector3(0, 0.25, 0), Vector3(1.8, 0.5, 0.5), bas)
	_add_col(body, base + bas * Vector3(0, 0.78, 0.23), Vector3(1.8, 0.45, 0.06), bas)
	seats.append({
		"pos": base + bas * Vector3(0, 0.49, 0.02),
		"yaw": yaw,
		"stand": base + bas * Vector3(0, 0.05, -0.9),
	})


func _add_tree(mb, body: StaticBody3D, base: Vector3) -> void:
	var trunk := Color("6b4423")
	var g := Color.from_hsv(rng.randf_range(0.25, 0.34), rng.randf_range(0.5, 0.7), rng.randf_range(0.45, 0.6))
	var h := rng.randf_range(2.2, 3.2)
	if MB.shape == 0:
		mb.add_box(base + Vector3(0, h / 2.0, 0), Vector3(0.45, h, 0.45), trunk)
		mb.add_box(base + Vector3(0, h + 0.9, 0), Vector3(2.8, 2.0, 2.8), g)
		mb.add_box(base + Vector3(0, h + 2.4, 0), Vector3(1.8, 1.1, 1.8), g.lightened(0.08))
	elif _tree_model(mb, base, h + 3.2):
		pass
	else:
		var sd := absi(hash(Vector2i(int(base.x * 10.0), int(base.z * 10.0)))) % 997
		mb.add_cyl(base, 0.22, h + 0.6, trunk, 6)
		mb.add_blob(base + Vector3(0, h + 1.0, 0), Vector3(1.5, 1.25, 1.5), g, Basis.IDENTITY, 0.1, sd)
		mb.add_blob(base + Vector3(0.6, h + 2.0, 0.3), Vector3(1.0, 0.85, 1.0), g.lightened(0.08), Basis.IDENTITY, 0.1, sd + 1)
		mb.add_blob(base + Vector3(-0.7, h + 0.6, -0.3), Vector3(0.9, 0.75, 0.9), g.darkened(0.05), Basis.IDENTITY, 0.1, sd + 2)
	_add_col(body, base + Vector3(0, h / 2.0, 0), Vector3(0.45, h, 0.45))


func _add_low_wall(mb, body: StaticBody3D, base: Vector3, yaw: float) -> void:
	var bas := Basis(Vector3.UP, yaw)
	var h := 1.5
	mb.add_box(base + Vector3(0, h / 2.0, 0), Vector3(5.0, h, 0.6), Color("9c8f80"), bas)
	_add_col(body, base + Vector3(0, h / 2.0, 0), Vector3(5.0, h, 0.6), bas)
	# Stand on the -Z side of the wall, facing +Z.
	low_walls.append({"stand": base + bas * Vector3(0, 0.1, -1.2), "yaw": yaw + PI, "top": base.y + h})


func _add_rock(chunk: Node3D, mb, base: Vector3) -> void:
	var rock := StaticBody3D.new()
	rock.add_to_group("climbable")
	chunk.add_child(rock)
	var grey := Color("7d7a74")
	mb.add_box(base + Vector3(0, 2.5, 0), Vector3(4.0, 5.0, 3.0), grey)
	mb.add_box(base + Vector3(0.6, 5.3, 0.3), Vector3(2.6, 0.6, 2.0), grey.darkened(0.1))
	_add_col(rock, base + Vector3(0, 2.5, 0), Vector3(4.0, 5.0, 3.0))
	_add_col(rock, base + Vector3(0.6, 5.3, 0.3), Vector3(2.6, 0.6, 2.0))


# Two shops next to the starting park: gun shop (east) and clothes (south).
func _shop_type(idx: Vector2i) -> String:
	var park := Vector2i(int(BLOCKS / 2.0) - 1, int(BLOCKS / 2.0) - 1)
	if idx == park + Vector2i(1, 0):
		return "gun"
	if idx == park + Vector2i(0, 1):
		return "clothes"
	if idx == park + Vector2i(1, 1):
		return "cafe"
	if idx == park + Vector2i(0, -1):
		return "mall"
	if idx == park + Vector2i(-1, -1):
		return "boutique"
	if idx == park + Vector2i(-1, 1):
		return "pub"
	if idx == LIFE_BLOCK:
		return "life"
	return ""


func _make_shop_block(mb, bb, body: StaticBody3D, c: Vector3, idx: Vector2i) -> void:
	var typ := _shop_type(idx)
	# Each shop faces the park (or the street towards it).
	var n: Vector3 = {"gun": Vector3.LEFT, "clothes": Vector3.FORWARD, "cafe": Vector3.LEFT, "mall": Vector3.BACK, "pub": Vector3.RIGHT, "boutique": Vector3.BACK, "life": Vector3.LEFT}[typ]
	var mall := typ in ["mall", "life"]
	var size := Vector3(36, 14, 36) if mall else Vector3(30, 12.8, 30)
	var bc := c + Vector3(0, CURB_H + size.y / 2.0, 0)
	bb.add_box(bc, size, {"gun": Color("d8d2c4"), "clothes": Color("e0c9a6"), "cafe": Color("efe3d3"), "mall": Color("dfe7ec"), "pub": Color("5d4037"), "boutique": Color("f3e9dc"), "life": Color("e8f5e9")}[typ])
	_add_col(body, bc, size)
	var face := c + n * (size.x / 2.0) + Vector3(0, CURB_H, 0)
	var lat := Vector3(n.z, 0, -n.x)
	var bas := Basis(lat, Vector3.UP, n)
	var col: Color = {"gun": Color("c0392b"), "clothes": Color("8e44ad"), "cafe": Color("6d4c41"), "mall": Color("00838f"), "pub": Color("1b5e20"), "boutique": Color("c77d2e"), "life": Color("2e7d32")}[typ]
	var gw := 20.0 if mall else 8.0
	mb.add_box(face + n * 1.0 + Vector3(0, 3.2, 0), Vector3(gw + 2.0, 0.18, 2.0), col, bas)
	mb.add_box(face + n * 0.06 + Vector3(0, 1.4, 0), Vector3(gw, 2.8, 0.1), Color("2b3f55"), bas)
	mb.add_box(face + n * 0.08 + Vector3(0, 1.3, 0), Vector3(3.2 if mall else 1.6, 2.6, 0.1), Color("3a2a1a"), bas)
	mb.add_box(face + n * 0.1 + Vector3(0, 4.4, 0), Vector3(gw + 0.5, 1.4 if not mall else 2.2, 0.12), Color("f5f5f5"), bas)
	mb.add_box(face + n * 0.15 + Vector3(0, 4.4, 0), Vector3(gw - 0.5, 0.7 if not mall else 1.4, 0.1), col.darkened(0.25), bas)
	shop_fronts.append({"type": typ, "door": face + n * 1.6 + Vector3(0, 0.1, 0), "normal": n})
	var nm: String = {"gun": "BULLSEYE GUNS", "clothes": "THREADS CLOTHING", "cafe": "BEAN & BREW CAFE", "mall": "WILDMAP MALL", "pub": "THE RUSTY ANCHOR PUB", "boutique": "UNTITLED NEEDLEWORKS", "life": "WILDMAP LIFE"}[typ]
	_signs.append([nm, face + n * 0.2 + Vector3(0, 4.4, 0), n, 1.1 if mall else 0.6, col.darkened(0.3) if not mall else Color.WHITE])


func _make_buildings(chunk: Node3D, mb, bb, body: StaticBody3D, c: Vector3) -> void:
	var inner := BLOCK - 6.0
	var w := (inner - 2.0) / 2.0
	var off := w / 2.0 + 1.0
	var lots: Array = []
	match rng.randi_range(0, 2):
		0:
			lots = [[c, Vector2(inner, inner)]]
		1:
			lots = [[c + Vector3(-off, 0, 0), Vector2(w, inner)], [c + Vector3(off, 0, 0), Vector2(w, inner)]]
		_:
			for sx in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					lots.append([c + Vector3(sx * off, 0, sz * off), Vector2(w, w)])

	var dist := clampf(Vector2(c.x, c.z).length() / (_total * 0.5), 0.0, 1.0)
	var hmax := lerpf(90.0, 14.0, dist)
	for lot in lots:
		var lc: Vector3 = lot[0]
		var ls: Vector2 = lot[1]
		var fw := ls.x - rng.randf_range(0.0, 3.0)
		var fd := ls.y - rng.randf_range(0.0, 3.0)
		var floors := rng.randi_range(2, maxi(2, int(hmax / 3.2)))
		var h := floors * 3.2
		var col: Color = BUILDING_COLORS[rng.randi() % BUILDING_COLORS.size()]
		var bc := lc + Vector3(0, CURB_H + h / 2.0, 0)
		bb.add_box(bc, Vector3(fw, h, fd), col)
		_add_col(body, bc, Vector3(fw, h, fd))

		if rng.randf() < 0.7:
			var ac := lc + Vector3(rng.randf_range(-fw / 5.0, fw / 5.0), CURB_H + h + 0.6, rng.randf_range(-fd / 5.0, fd / 5.0))
			mb.add_box(ac, Vector3(2.0, 1.2, 1.5), Color("8a8f93"))
			_add_col(body, ac, Vector3(2.0, 1.2, 1.5))

		if h <= 26.0 and rng.randf() < 0.45:
			var n := Vector3.ZERO
			var d := lc - c
			if absf(d.x) > 0.5 and absf(d.x) >= absf(d.z):
				n = Vector3(signf(d.x), 0, 0)
			elif absf(d.z) > 0.5:
				n = Vector3(0, 0, signf(d.z))
			else:
				n = [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK][rng.randi() % 4]
			var half_ext := fw / 2.0 if absf(n.x) > 0.5 else fd / 2.0
			_add_ladder(chunk, mb, lc + n * half_ext, n, h)


func _add_ladder(chunk: Node3D, mb, face: Vector3, n: Vector3, h: float) -> void:
	var lat := Vector3(n.z, 0, -n.x)
	var bas := Basis(lat, Vector3.UP, n)
	var center := face + n * 0.125 + Vector3(0, CURB_H + h / 2.0, 0)
	var metal := Color("4a4f55")
	for sx in [-0.4, 0.4]:
		mb.add_box(center + lat * sx, Vector3(0.08, h, 0.08), metal, bas)
	var y := 0.3
	while y < h:
		mb.add_box(face + n * 0.125 + Vector3(0, CURB_H + y, 0), Vector3(0.8, 0.05, 0.05), metal, bas)
		y += 0.35
	var lb := StaticBody3D.new()
	lb.add_to_group("climbable")
	chunk.add_child(lb)
	_add_col(lb, center, Vector3(0.9, h, 0.25), bas)
	var stand := face + n * 0.7
	stand.y = CURB_H + 0.1
	ladders.append({"stand": stand, "yaw": atan2(n.x, n.z), "top": CURB_H + h})


# ---------------------------------------------------------------- parked cars

func _make_car_spawns(park_idx: int) -> void:
	# One car is always parked right next to the spawn park.
	var px := _block_center(park_idx)
	var pz := _road_center(park_idx + 1)
	# Cars park in marked bays tight against the kerb, clear of the driving lane.
	car_spawns.append(_car_xform(Vector3(px + 4.0, 0.4, pz - PARK_OFF), Vector3.RIGHT))
	parking_bays.append([Vector3(px + 4.0, 0, pz - PARK_OFF), Vector3.RIGHT])
	for k in BLOCKS + 1:
		var rc := _road_center(k)
		for b in BLOCKS:
			var along := _block_center(b)
			for side in [-1.0, 1.0]:
				if rng.randf() < 0.07:
					var dir: Vector3 = Vector3.RIGHT * side
					car_spawns.append(_car_xform(Vector3(along, 0.4, rc - PARK_OFF * side), dir))
					parking_bays.append([Vector3(along, 0, rc - PARK_OFF * side), dir])
				if rng.randf() < 0.07:
					var dir2: Vector3 = Vector3.BACK * side
					car_spawns.append(_car_xform(Vector3(rc + PARK_OFF * side, 0.4, along), dir2))
					parking_bays.append([Vector3(rc + PARK_OFF * side, 0, along), dir2])


const PARK_OFF := 4.85          # parked cars: distance from the road centre line
var parking_bays: Array = []    # [centre, heading]


# White bay lines painted under each parked car (and a few empty bays).
func _make_parking_marks() -> void:
	var mb := MB.new()
	var col := Color("eeeeee")
	for bay in parking_bays:
		var c: Vector3 = bay[0]
		var d: Vector3 = bay[1]
		var side := Vector3(-d.z, 0, d.x)
		var b := Basis.looking_at(d, Vector3.UP)
		# Inner long line (towards traffic) and the two end ticks.
		var toward_mid := side * signf(-side.dot(Vector3(c.x, 0, c.z) - _nearest_road_axis(c)))
		mb.add_box(c + toward_mid * 1.15 + Vector3.UP * 0.02, Vector3(0.12, 0.02, 6.4), col, b)
		for e in [-3.2, 3.2]:
			mb.add_box(c + d * e + Vector3.UP * 0.02, Vector3(2.3, 0.02, 0.12), col, b)
	if not mb.is_empty():
		var mi := MeshInstance3D.new()
		mi.mesh = mb.build(_vc_mat)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


# The centre line of the road a bay sits on (for which side is the traffic).
func _nearest_road_axis(c: Vector3) -> Vector3:
	var best := Vector3.ZERO
	var bd := INF
	for k in BLOCKS + 1:
		var rc := _road_center(k)
		if absf(c.x - rc) < bd:
			bd = absf(c.x - rc)
			best = Vector3(rc, 0, c.z)
		if absf(c.z - rc) < bd:
			bd = absf(c.z - rc)
			best = Vector3(c.x, 0, rc)
	return best


func _car_xform(pos: Vector3, heading: Vector3) -> Transform3D:
	# Cars drive along their +Z axis.
	return Transform3D(Basis.looking_at(-heading, Vector3.UP), pos)


# A ready-made tree (Graphics Medium and up), picked by position.
func _tree_model(mb, base: Vector3, h: float) -> bool:
	if preload("res://scripts/mesh_builder.gd").detail <= 1:
		return false      # Medium: the city's many trees stay simple low-poly shapes
	var ML = preload("res://scripts/model_lib.gd")
	var names := ["tree_oak", "tree_default", "tree_detailed", "tree_fat"]
	var hs := absi(hash(Vector2i(int(base.x * 7.0), int(base.z * 7.0))))
	var nm: String = names[hs % names.size()]
	if not ML.models.has(nm):
		return false
	var ab: AABB = ML.models[nm].aabb
	var k := h / maxf(ab.size.y, 0.01)
	var b := Basis(Vector3.UP, float(hs % 628) / 100.0).scaled(Vector3.ONE * k)
	return mb.add_model(nm, Transform3D(b, base - b * Vector3(0, ab.position.y, 0)))
