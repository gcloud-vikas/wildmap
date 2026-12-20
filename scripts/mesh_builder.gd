# Builds low-poly vertex-coloured meshes from boxes.
# Many props are merged into one mesh so the game needs very few draw calls
# and no texture files at all.
extends RefCounted

var far := false          # a far ring: Medium draws simple shapes there
var verts := PackedVector3Array()
var norms := PackedVector3Array()
var cols := PackedColorArray()
var bones := PackedInt32Array()
var weights := PackedFloat32Array()
var bone := -1   # when >= 0, every new vertex is skinned to this bone

# Shape detail (Settings > Graphics): 0 = blocks (Low: the classic boxes, the
# cheapest), 1 = low-poly shapes (cones, faceted round tops, gable roofs),
# 2 = the same, a little rounder (Ultra). Every shape below falls back to a
# box at 0, so there is one code path for all levels.
# Graphics level 0 Low .. 3 Ultra (Medium keeps a phone-sized budget).
static var detail := 1
static var shape := 1


static func vc_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.9
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return m


# Baked "ambient occlusion": the lower part of every side face and the
# underside of a box are a little darker, which gives the blocky look depth
# for free (no extra vertices, no shader cost).
var ao := true
var _ao_lo := 0.0
var _ao_hi := 0.0


func add_quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, col: Color) -> void:
	# Godot front faces are clockwise when seen from outside.
	if (b - a).cross(c - a).dot(n) > 0.0:
		var t := b
		b = d
		d = t
	var lin := col.srgb_to_linear()
	var shade_on: bool = ao and _ao_hi > _ao_lo
	for p in [a, b, c, a, c, d]:
		verts.append(p)
		norms.append(n)
		if shade_on:
			var k := 1.0
			if n.y < -0.5:
				k = 0.72
			elif n.y < 0.5:
				k = lerpf(0.8, 1.0, clampf((p.y - _ao_lo) / (_ao_hi - _ao_lo), 0.0, 1.0))
			cols.append(Color(lin.r * k, lin.g * k, lin.b * k, lin.a))
		else:
			cols.append(lin)
		if bone >= 0:
			bones.append_array([bone, 0, 0, 0])
			weights.append_array([1.0, 0.0, 0.0, 0.0])


# Tools only (tests/body_boxes.gd): record every box with its bone.
static var log_boxes = null


func add_box(center: Vector3, size: Vector3, col: Color, basis := Basis.IDENTITY) -> void:
	if log_boxes != null:
		log_boxes.append([bone, center, size, basis == Basis.IDENTITY])
	var h := size * 0.5
	var axes := [basis.x.normalized(), basis.y.normalized(), basis.z.normalized()]
	# Height range of this box for the baked shading (only up to ~2.5 m of
	# gradient, so tall buildings just get darker feet).
	var ext: float = absf(basis.x.y) * h.x + absf(basis.y.y) * h.y + absf(basis.z.y) * h.z
	_ao_lo = center.y - ext
	_ao_hi = minf(center.y + ext, _ao_lo + 2.5) if ext > 0.02 else _ao_lo
	for i in 3:
		for s in [-1.0, 1.0]:
			var n: Vector3 = axes[i] * s
			var u: Vector3 = axes[(i + 1) % 3] * h[(i + 1) % 3]
			var v: Vector3 = axes[(i + 2) % 3] * h[(i + 2) % 3]
			var c: Vector3 = center + n * h[i]
			add_quad(c - u - v, c + u - v, c + u + v, c - u + v, n, col)


func is_empty() -> bool:
	return verts.is_empty()


func build(material: Material) -> ArrayMesh:
	var m := ArrayMesh.new()
	if verts.is_empty():
		return m
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	if not bones.is_empty():
		arr[Mesh.ARRAY_BONES] = bones
		arr[Mesh.ARRAY_WEIGHTS] = weights
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	if material:
		m.surface_set_material(0, material)
	return m


# ---------------------------------------------------------------- low-poly shapes

# One flat-shaded triangle facing away from `inside` (a point inside the shape).
func add_tri(a: Vector3, b: Vector3, c: Vector3, col: Color, inside: Vector3) -> void:
	var n := (b - a).cross(c - a)
	if n.length_squared() < 1e-12:
		return
	n = n.normalized()
	if n.dot((a + b + c) / 3.0 - inside) < 0.0:
		n = -n
	# Godot front faces: clockwise seen from outside.
	if (b - a).cross(c - a).dot(n) > 0.0:
		var t := b
		b = c
		c = t
	var lin := col.srgb_to_linear()
	for q in [a, b, c]:
		verts.append(q)
		norms.append(n)
		cols.append(lin)
		if bone >= 0:
			bones.append_array([bone, 0, 0, 0])
			weights.append_array([1.0, 0.0, 0.0, 0.0])


# A little light / dark variation per face, so facets read like the
# low-poly look (same colour family).
static func _vary(col: Color, k: int) -> Color:
	var f: float = [1.0, 0.94, 1.05, 0.97, 1.08, 0.91][k % 6]
	return Color(clampf(col.r * f, 0.0, 1.0), clampf(col.g * f, 0.0, 1.0), clampf(col.b * f, 0.0, 1.0), col.a)


const _ICO_V := [
	Vector3(-1, 1.618, 0), Vector3(1, 1.618, 0), Vector3(-1, -1.618, 0), Vector3(1, -1.618, 0),
	Vector3(0, -1, 1.618), Vector3(0, 1, 1.618), Vector3(0, -1, -1.618), Vector3(0, 1, -1.618),
	Vector3(1.618, 0, -1), Vector3(1.618, 0, 1), Vector3(-1.618, 0, -1), Vector3(-1.618, 0, 1)]
const _ICO_F := [
	[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2],
	[10, 7, 6], [7, 1, 8], [3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5],
	[2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]


# A faceted round shape (tree top, bush, rock, cloud): an icosahedron
# stretched to radii r (Ultra: each face split in 4, rounder). jitter
# roughens it (rocks). Blocks: a box of the same size.
func add_blob(center: Vector3, r: Vector3, col: Color, basis := Basis.IDENTITY, jitter := 0.0, seed := 0) -> void:
	if shape == 0:
		add_box(center, r * 2.0, col, basis)
		return
	var vs: Array = []
	for v in _ICO_V:
		vs.append((v as Vector3).normalized())
	var faces: Array = _ICO_F
	if shape >= 2:
		var nf: Array = []
		var mid := {}
		var midp := func(i: int, j: int) -> int:
			var key := Vector2i(mini(i, j), maxi(i, j))
			if not mid.has(key):
				mid[key] = vs.size()
				vs.append(((vs[i] as Vector3) + (vs[j] as Vector3)).normalized())
			return mid[key]
		for f in faces:
			var a: int = midp.call(f[0], f[1])
			var b: int = midp.call(f[1], f[2])
			var c: int = midp.call(f[2], f[0])
			nf.append_array([[f[0], a, c], [f[1], b, a], [f[2], c, b], [a, b, c]])
		faces = nf
	var pts: Array = []
	for i in vs.size():
		var v: Vector3 = vs[i]
		if jitter > 0.0:
			var hsh := absi(hash(Vector3i(i, seed, 7)))
			v *= 1.0 + jitter * (float(hsh % 1000) / 1000.0 - 0.5) * 2.0
		pts.append(center + basis * Vector3(v.x * r.x, v.y * r.y, v.z * r.z))
	for fi in faces.size():
		var f: Array = faces[fi]
		add_tri(pts[f[0]], pts[f[1]], pts[f[2]], _vary(col, fi + seed), center)


# A cone (pine layer) or a frustum (top radius r2): base centre, radius, height.
func add_cone(base: Vector3, r: float, h: float, col: Color, sides := 7, r2 := 0.0) -> void:
	if shape == 0:
		add_box(base + Vector3.UP * h * 0.5, Vector3(r * 1.6, h, r * 1.6), col)
		return
	if shape >= 2:
		sides += 3
	var inside := base + Vector3.UP * h * 0.35
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var p0 := base + Vector3(cos(a0), 0, sin(a0)) * r
		var p1 := base + Vector3(cos(a1), 0, sin(a1)) * r
		if r2 <= 0.001:
			add_tri(p0, p1, base + Vector3.UP * h, _vary(col, i), inside)
		else:
			var q0 := base + Vector3(cos(a0) * r2, h, sin(a0) * r2)
			var q1 := base + Vector3(cos(a1) * r2, h, sin(a1) * r2)
			add_tri(p0, p1, q1, _vary(col, i), inside)
			add_tri(p0, q1, q0, _vary(col, i), inside)
		add_tri(p0, p1, base, col.darkened(0.2), inside + Vector3.UP * h)


# A column (trunk, pole, cactus arm): base centre, radius, height, along
# basis.y. Blocks: a square post.
func add_cyl(base: Vector3, r: float, h: float, col: Color, sides := 6, basis := Basis.IDENTITY) -> void:
	if shape == 0:
		add_box(base + basis * Vector3(0, h * 0.5, 0), Vector3(r * 1.8, h, r * 1.8), col, basis)
		return
	if shape >= 2:
		sides += 2
	var top := base + basis * Vector3(0, h, 0)
	var inside := (base + top) * 0.5
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var d0 := basis * Vector3(cos(a0), 0, sin(a0)) * r
		var d1 := basis * Vector3(cos(a1), 0, sin(a1)) * r
		var c := _vary(col, i)
		add_tri(base + d0, base + d1, top + d1, c, inside)
		add_tri(base + d0, top + d1, top + d0, c, inside)
		add_tri(top + d0, top + d1, top, col.lightened(0.05), inside)


# A gable roof (two slopes and the triangular ends), size = width (x),
# height (y), depth (z, along the ridge). Blocks: a flat slab.
func add_roof(center: Vector3, size: Vector3, col: Color, basis := Basis.IDENTITY, overhang := 0.3) -> void:
	if shape == 0:
		add_box(center + basis * Vector3(0, size.y * 0.15, 0), Vector3(size.x + overhang * 2.0, size.y * 0.3, size.z + overhang * 2.0), col, basis)
		return
	var hx := size.x * 0.5 + overhang
	var hz := size.z * 0.5 + overhang
	var ridge := size.y
	var p := func(x: float, y: float, z: float) -> Vector3: return center + basis * Vector3(x, y, z)
	var inside: Vector3 = p.call(0.0, ridge * 0.3, 0.0)
	var t := 0.12
	# slopes (a thin slab each, so it reads from below too)
	for sx in [-1.0, 1.0]:
		var e0: Vector3 = p.call(sx * hx, 0.0, -hz)
		var e1: Vector3 = p.call(sx * hx, 0.0, hz)
		var r0: Vector3 = p.call(0.0, ridge, -hz)
		var r1: Vector3 = p.call(0.0, ridge, hz)
		add_tri(e0, e1, r1, col, inside)
		add_tri(e0, r1, r0, col, inside)
		var dn := Vector3.DOWN * t
		add_tri(e0 + dn, r1 + dn, e1 + dn, col.darkened(0.35), inside + Vector3.UP * 50.0)
		add_tri(e0 + dn, r0 + dn, r1 + dn, col.darkened(0.35), inside + Vector3.UP * 50.0)
	# gable ends (wall colour is the caller's: they add them as boxes / tris)


# A side profile (convex polygon of (z, y) points, in order) pushed out
# across x0..x1: car bodies and cabins. edge_cols: a colour per profile edge
# (roof, windscreen...), cap_col: both side faces.
func add_extrude(profile: Array, x0: float, x1: float, edge_cols: Array, cap_col: Color, origin := Vector3.ZERO) -> void:
	var n := profile.size()
	var cz := 0.0
	var cy := 0.0
	for p in profile:
		cz += p.x
		cy += p.y
	var inside := origin + Vector3((x0 + x1) * 0.5, cy / n, cz / n)
	for i in n:
		var a: Vector2 = profile[i]
		var b: Vector2 = profile[(i + 1) % n]
		var col: Color = edge_cols[i % edge_cols.size()]
		var p0 := origin + Vector3(x0, a.y, a.x)
		var p1 := origin + Vector3(x1, a.y, a.x)
		var p2 := origin + Vector3(x1, b.y, b.x)
		var p3 := origin + Vector3(x0, b.y, b.x)
		add_tri(p0, p1, p2, col, inside)
		add_tri(p0, p2, p3, col, inside)
	for x in [x0, x1]:
		var c0 := origin + Vector3(x, profile[0].y, profile[0].x)
		for i in range(1, n - 1):
			add_tri(c0, origin + Vector3(x, profile[i].y, profile[i].x), origin + Vector3(x, profile[i + 1].y, profile[i + 1].x), cap_col, inside)


# A box with its edges cut off (bevel b): same size and outline as the box,
# just softer, for people. Blocks: the plain box.
func add_rbox(center: Vector3, size: Vector3, col: Color, basis := Basis.IDENTITY, b := -1.0) -> void:
	var h := size * 0.5
	var mn := minf(h.x, minf(h.y, h.z))
	if b < 0.0:
		b = mn * 0.35
	b = minf(b, mn * 0.9)
	if shape == 0 or b < 0.004:
		add_box(center, size, col, basis)
		return
	var P := func(x: float, y: float, z: float) -> Vector3: return center + basis * Vector3(x, y, z)
	var hx := h.x
	var hy := h.y
	var hz := h.z
	var lin_dark := col.darkened(0.06)
	# 6 faces
	for sx in [-1.0, 1.0]:
		var a: Vector3 = P.call(sx * hx, -(hy - b), -(hz - b))
		var c: Vector3 = P.call(sx * hx, hy - b, hz - b)
		add_tri(a, P.call(sx * hx, hy - b, -(hz - b)), c, col, center)
		add_tri(a, c, P.call(sx * hx, -(hy - b), hz - b), col, center)
	for sy in [-1.0, 1.0]:
		var a2: Vector3 = P.call(-(hx - b), sy * hy, -(hz - b))
		var c2: Vector3 = P.call(hx - b, sy * hy, hz - b)
		var cc: Color = col if sy > 0.0 else col.darkened(0.25)
		add_tri(a2, P.call(hx - b, sy * hy, -(hz - b)), c2, cc, center)
		add_tri(a2, c2, P.call(-(hx - b), sy * hy, hz - b), cc, center)
	for sz in [-1.0, 1.0]:
		var a3: Vector3 = P.call(-(hx - b), -(hy - b), sz * hz)
		var c3: Vector3 = P.call(hx - b, hy - b, sz * hz)
		add_tri(a3, P.call(hx - b, -(hy - b), sz * hz), c3, col, center)
		add_tri(a3, c3, P.call(-(hx - b), hy - b, sz * hz), col, center)
	# 12 bevels
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			var e0: Vector3 = P.call(sx * hx, sy * (hy - b), -(hz - b))
			var e1: Vector3 = P.call(sx * hx, sy * (hy - b), hz - b)
			var f0: Vector3 = P.call(sx * (hx - b), sy * hy, -(hz - b))
			var f1: Vector3 = P.call(sx * (hx - b), sy * hy, hz - b)
			add_tri(e0, e1, f1, lin_dark, center)
			add_tri(e0, f1, f0, lin_dark, center)
		for sz in [-1.0, 1.0]:
			var g0: Vector3 = P.call(sx * hx, -(hy - b), sz * (hz - b))
			var g1: Vector3 = P.call(sx * hx, hy - b, sz * (hz - b))
			var k0: Vector3 = P.call(sx * (hx - b), -(hy - b), sz * hz)
			var k1: Vector3 = P.call(sx * (hx - b), hy - b, sz * hz)
			add_tri(g0, g1, k1, lin_dark, center)
			add_tri(g0, k1, k0, lin_dark, center)
	for sy in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var m0: Vector3 = P.call(-(hx - b), sy * hy, sz * (hz - b))
			var m1: Vector3 = P.call(hx - b, sy * hy, sz * (hz - b))
			var n0: Vector3 = P.call(-(hx - b), sy * (hy - b), sz * hz)
			var n1: Vector3 = P.call(hx - b, sy * (hy - b), sz * hz)
			add_tri(m0, m1, n1, lin_dark, center)
			add_tri(m0, n1, n0, lin_dark, center)
	# 8 corners
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				add_tri(P.call(sx * hx, sy * (hy - b), sz * (hz - b)), P.call(sx * (hx - b), sy * hy, sz * (hz - b)), P.call(sx * (hx - b), sy * (hy - b), sz * hz), lin_dark, center)


# Copy a ready-made model (ModelLib, loaded at start) in, placed by xf.
# tint multiplies its colours. Returns false if the model isn't loaded (the
# caller then draws its own shape).
func add_model(name: String, xf: Transform3D, tint := Color(1, 1, 1), paint = null, white = null) -> bool:
	var m = preload("res://scripts/model_lib.gd").models.get(name)
	if m == null:
		return false
	var mv: PackedVector3Array = m.v
	var mn: PackedVector3Array = m.n
	var mc: PackedColorArray = m.c
	var nb := xf.basis.inverse().transposed()
	var tl := tint.srgb_to_linear() if tint != Color(1, 1, 1) else tint
	var tinted := tint != Color(1, 1, 1)
	# paint: the model's main colour becomes this (sRGB); white: its near-white
	# parts (house walls) become this.
	var pfrom = m.get("paint")
	var pto: Color = (paint as Color).srgb_to_linear() if paint != null else Color.BLACK
	var wto: Color = (white as Color).srgb_to_linear() if white != null else Color.BLACK
	# the whole colour family of the paint (lighter / darker shades too)
	var ph := -1.0
	var pv := 1.0
	if paint != null and pfrom != null:
		var ps: Color = (pfrom as Color).linear_to_srgb()
		ph = ps.h
		pv = maxf(ps.v, 0.05)
	var tos: Color = (paint as Color) if paint != null else Color.BLACK
	var cache := {}
	for i in mv.size():
		verts.append(xf * mv[i])
		norms.append((nb * mn[i]).normalized())
		var col: Color = mc[i]
		if cache.has(col):
			col = cache[col]
		else:
			var c0 := col
			var cs := col.linear_to_srgb()
			var dh := absf(cs.h - ph)
			dh = minf(dh, 1.0 - dh)
			if ph >= 0.0 and cs.s > 0.28 and dh < 0.07:
				col = Color.from_hsv(tos.h, tos.s, clampf(tos.v * cs.v / pv, 0.0, 1.0)).srgb_to_linear()
			elif white != null and col.r > 0.75 and col.g > 0.75 and col.b > 0.75:
				col = wto
			cache[c0] = col
		cols.append(col * tl if tinted else col)
		if bone >= 0:
			bones.append_array([bone, 0, 0, 0])
			weights.append_array([1.0, 0.0, 0.0, 0.0])
	return true
