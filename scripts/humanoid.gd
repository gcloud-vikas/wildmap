# A low-poly human body on a skeleton, animated entirely in code.
# One skinned mesh = one draw call per character, so crowds stay cheap.
#
# Owner sets:  mode  ("idle", "walk", "run", "jump", "fall", "climb", "mantle",
#                     "sit_bench", "sit_ground", "dead")
#              speed (m/s, drives the step rate)
# Upper-body / full-body actions:  play(name, seconds)  or  hold(name) / clear()
#   punch_r, punch_l, kick, block, aim_pistol, aim_rifle, wave, raise_hand,
#   point, hands_up, eat, phone, hit, dance1, dance2, dance3
extends Node3D
const Tattoo = preload("res://scripts/tattoo.gd")

const MB = preload("res://scripts/mesh_builder.gd")
const Garment = preload("res://scripts/garment.gd")

const BONES := [
	["hips", "", Vector3(0, 0.95, 0)],
	["spine", "hips", Vector3(0, 0.08, 0)],
	["chest", "spine", Vector3(0, 0.26, 0)],
	["head", "chest", Vector3(0, 0.32, 0)],
	["ua_l", "chest", Vector3(-0.3, 0.26, 0)],
	["la_l", "ua_l", Vector3(0, -0.31, 0)],
	["ua_r", "chest", Vector3(0.3, 0.26, 0)],
	["la_r", "ua_r", Vector3(0, -0.31, 0)],
	["th_l", "hips", Vector3(-0.12, 0, 0)],
	["sh_l", "th_l", Vector3(0, -0.46, 0)],
	["ft_l", "sh_l", Vector3(0, -0.44, 0)],
	["th_r", "hips", Vector3(0.12, 0, 0)],
	["sh_r", "th_r", Vector3(0, -0.46, 0)],
	["ft_r", "sh_r", Vector3(0, -0.44, 0)],
]

var mode := "idle"
var speed := 0.0
var overlay := ""
var overlay_t := 0.0
var overlay_len := 0.0      # 0 = hold until clear()
var t := 0.0
var phase := 0.0

var skel: Skeleton3D
var _idx := {}
var _rest := {}
var _cur := {}
var _hips_off := Vector3.ZERO
var _held_item: MeshInstance3D
var _last_skin := {}
var cur_skin := {}          # boxes of this body (tattoo placement picks on them)
static var _skin_cache := {}
var _seed := 0.0


# Which real body a look uses (Medium+): the man's, the woman's, or the child's.
static func body_key(look: Dictionary) -> String:
	if look.get("kid", false):
		return "k"
	return "f" if look.get("female", false) else "m"


# Bone offsets for a look: Medium+ uses the joints of its real body (each body has
# its own skeleton in body.json), Low the box people's.
static func rest_for(look: Dictionary) -> Dictionary:
	var out := {}
	var tab: Dictionary = {}
	if MB.shape > 0:
		var bd := body_data()
		tab = bd.get(body_key(look), {}).get("rest", {})
	for b in BONES:
		out[b[0]] = tab[b[0]] if tab.has(b[0]) else b[2]
	return out


# Low quality: Needleworks accessories shown as the box people's own.
const LOW_ACC := {"f_glasses": "glasses", "m_glasses": "glasses", "f_earrings": "earrings", "m_earrings": "earrings",
	"f_pendant": "necklace", "m_chunky_chain": "necklace", "f_backpack": "backpack", "m_backpack": "backpack"}


func build(look: Dictionary) -> void:
	_seed = randf() * 100.0
	if look.get("kid", false):
		# children: never pregnant, never in grown-ups' Needleworks pieces
		look = look.duplicate()
		look["pregnant"] = false
		look.erase("garments")
	skel = Skeleton3D.new()
	add_child(skel)
	var global_rest := {}
	var rt := rest_for(look)
	for b in BONES:
		var i := skel.add_bone(b[0])
		_idx[b[0]] = i
		if b[1] != "":
			skel.set_bone_parent(i, _idx[b[1]])
		skel.set_bone_rest(i, Transform3D(Basis.IDENTITY, rt[b[0]]))
		skel.set_bone_pose_position(i, rt[b[0]])
		_rest[b[0]] = rt[b[0]]
		_cur[b[0]] = Vector3.ZERO
		global_rest[b[0]] = (global_rest[b[1]] if b[1] != "" else Vector3.ZERO) + rt[b[0]]

	var garments: Array = look.get("garments", [])
	if not garments.is_empty():
		look = Garment.base_look(look)
		# The Needleworks string bikini is cut on the real body itself (thin strings
		# and trims are cleaner painted than as a cloth layer).
		if MB.shape > 0 and body_data().get(body_key(look), {}).has("rest"):
			var keep: Array = []
			for gp in garments:
				if String(gp[0]) == "f_string_bikini":
					var col := int(gp[1]) if gp.size() > 1 else 0
					look["_swim_un"] = ["string", Garment.tint(Color(0.23, 0.72, 0.72), "f_string_bikini", col),
						Garment.tint(Color(0.91, 0.47, 0.40), "f_string_bikini", col)]
				elif String(gp[0]) == "f_stick_set":
					# stick-on cups (no straps, no back band: made for backless and
					# deep-neck tops) and the charcoal briefs, thong back
					var col := int(gp[1]) if gp.size() > 1 else 0
					var main := Garment.tint(Color(0.20, 0.22, 0.28), "f_stick_set", col)
					look["_swim_un"] = ["stick", main, main.darkened(0.18)]
				else:
					keep.append(gp)
			if keep.size() != garments.size():
				garments = keep
				look["_cull"] = Garment.cull_for(garments) if not garments.is_empty() else PackedInt32Array()
		else:
			# Low (box bodies): the stick-on set is the plain two-piece in charcoal,
			# cleaner there than its cloth hull.
			var keep: Array = []
			for gp in garments:
				if String(gp[0]) == "f_stick_set":
					var col := int(gp[1]) if gp.size() > 1 else 0
					var main := Garment.tint(Color(0.20, 0.22, 0.28), "f_stick_set", col)
					look["top"] = 9
					look["bottom"] = 5
					look["shirt"] = main
					look["pants"] = main
				elif String(gp[0]) in LOW_ACC:
					# Needleworks accessories as the box people's own (their cloth hulls
					# are too small to show)
					var what: String = LOW_ACC[String(gp[0])]
					if what == "glasses":
						look["glasses"] = 2
					else:
						var acc2: Dictionary = look.get("acc", {}).duplicate()
						acc2[what] = true
						look["acc"] = acc2
				else:
					keep.append(gp)
			garments = keep
	# The body mesh depends only on the look, so each look is built once and
	# shared: spawning a person who looks like someone seen before costs almost
	# nothing (building it was a 2-5 ms hitch on phones' CPUs x6-10).
	var key := var_to_str(look) + str(MB.shape)
	_await(key)
	var mesh: ArrayMesh = _mesh_cache.get(key, null)
	if mesh == null or not _skin_cache.has(key):
		mesh = _build_mesh(look, global_rest)
		_cache_room()
		_mesh_cache[key] = mesh
		_skin_cache[key] = _last_skin
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	skel.add_child(mi)
	mi.skeleton = NodePath("..")

	if look.get("brand", "") == "un":
		_un_patches(look)
	for gp in garments:
		_wear(String(gp[0]), int(gp[1]) if gp.size() > 1 else 0, float(look.get("width", 1.0)), global_rest, Garment.clip_for(String(gp[0]), garments))
	cur_skin = _skin_cache.get(key, {})
	_tattoos(look, cur_skin, garments)

	var ba := BoneAttachment3D.new()
	ba.bone_name = "la_r"
	skel.add_child(ba)
	_held_item = MeshInstance3D.new()
	ba.add_child(_held_item)


static var _mesh_cache := {}

# Medium graphics and up: one joined body (a free CC0 mannequin, see tools/body_mesh.py)
# instead of the body's boxes. The boxes still decide everything: their sizes stretch
# the body (width, toned, puffy jackets...) and their colours paint it (shirt, sleeves,
# shorts, belts, shoes...), so every outfit works as before. Small details stay boxes.
static var _body_data := {}
# Her box body had the bust high, near the collarbone; the real body has it where
# it belongs (bust point at the chest bone, 1.29). Heights on her box torso are
# matched to the real one by these points (box y -> real y), so bikini tops, crop
# tops, necklines and hems land on the right part of her.
const F_TORSO_Y := [[0.0, 0.0], [1.10, 1.10], [1.345, 1.22], [1.41, 1.30], [1.475, 1.38], [1.60, 1.54], [3.0, 2.94]]


const CLOTH_LIFT := 0.006      # how far painted clothes stand off the skin (m)


# Where each bone sat on the box people (the looks' boxes are placed for these).
static func old_rest() -> Dictionary:
	var g := {}
	for b in BONES:
		g[b[0]] = (g[b[1]] if b[1] != "" else Vector3.ZERO) + b[2]
	return g


# A torso height on the box people -> the same place on this real body: her bust
# table first, then hips (0.95) to head bone scaled to this body's own neck.
static func torso_y(y: float, sex: String, head_y: float) -> float:
	var yy := f_torso_y(y) if sex == "f" else y
	if yy <= 0.95:
		return yy
	return 0.95 + (yy - 0.95) * (head_y - 0.95) / 0.66


static func f_torso_y(yb: float) -> float:
	for k in range(1, F_TORSO_Y.size()):
		var a: Array = F_TORSO_Y[k - 1]
		var b: Array = F_TORSO_Y[k]
		if yb <= b[0] or k == F_TORSO_Y.size() - 1:
			return lerpf(a[1], b[1], (yb - a[0]) / (b[0] - a[0]))
	return yb
# Our hairstyles on the real head: a fitted hair mesh (tools/hair_mesh.py), "" = the
# body's own hair, "buzz" = hair-coloured scalp only.
const HAIR_MESH := ["", "F2", "buzz", "F4", "F4", "M3", "buzz", "F1", "F1", "M1",
	"M3", "F2", "F2", "F2", "F3", "M2", "M4", "F2", "M1"]
const LIP_LO := 0.010      # lower lip, below the line where the lips meet
const LIP_HI := 0.009      # upper lip, above it
const LIP_W := 0.025       # half the mouth's width
# Where the lips meet, below the eyes, measured on each body's own face
# (MakeHuman man, woman, child): the old fixed 0.093 put the lips on the chin.
const MOUTH_BELOW := {"m": 0.076, "f": 0.069, "k": 0.083}
const UP_OF := {"th": "torso", "sh": "th", "ft": "sh", "la": "ua"}
const DOWN_OF := {"th": "sh", "sh": "ft"}
const DEF_BOX := {
	"m": {"hips": Vector2(0.42, 0.24), "spine": Vector2(0.44, 0.25), "chest": Vector2(0.52, 0.28), "head": Vector2(0.28, 0.28),
		"ua": Vector2(0.15, 0.15), "la": Vector2(0.12, 0.12), "th": Vector2(0.19, 0.21), "sh": Vector2(0.17, 0.19), "ft": Vector2(0.18, 0.3)},
	"f": {"hips": Vector2(0.46, 0.24), "spine": Vector2(0.36, 0.25), "chest": Vector2(0.46, 0.28), "head": Vector2(0.28, 0.28),
		"ua": Vector2(0.15, 0.15), "la": Vector2(0.12, 0.12), "th": Vector2(0.19, 0.21), "sh": Vector2(0.17, 0.19), "ft": Vector2(0.18, 0.3)},
}


static func _bkind(bname: String) -> String:
	return bname.left(2) if bname.contains("_") else bname


# 0 = draw the box, 1 = paint it on the body, 2 = draw it as a flared skirt, 3 = skip.
static func _wrap_kind(bname: String, c: Vector3, s: Vector3, sex: String) -> int:
	var k := _bkind(bname)
	match k:
		"head":
			if s.y >= 0.25 and s.z >= 0.25 and s.x <= 0.3 and absf(c.z) < 0.03:
				return 1
			if s.y < 0.1 and c.y < 0.06 and absf(s.x - 0.12) < 0.02 and absf(c.z) < 0.02:
				return 1
			return 0
		"ft":
			return 1 if s.z >= 0.2 and s.y <= 0.1 else 0
		"la":
			if c.y < -0.28:
				return 1 if s.y <= 0.12 and s.z >= 0.1 else 0     # the hand: skin or glove colour
		"chest":
			if sex == "f" and c.z < -0.1 and s.z <= 0.07 and absf(s.y - 0.13) < 0.01:
				return 3      # the bust is part of her body shape
			if absf(c.x) > 0.12 and s.y <= 0.12 and s.z > 0.2:
				return 3      # shoulder caps: the arms' own bands colour the shoulders
		"hips":
			if absf(c.x) < 0.03 and c.y - s.y * 0.5 < -0.12 and s.x > 0.3:
				return 2      # skirts, dresses, towels
			if absf(c.x) > 0.08 and absf(c.z) < 0.03 and s.z > 0.2:
				return 1      # high-cut swimsuit legs: skin at the sides
	if not k in ["hips", "spine", "chest", "ua", "la", "th", "sh"]:
		return 0
	var torso := k in ["hips", "spine", "chest"]
	if absf(c.x) > 0.03 or absf(c.z) > 0.03 or s.x < (0.25 if torso else 0.1) or s.z < (0.18 if torso else 0.1):
		return 0
	return 1


# A skirt as an eight-sided flared tube (top a little narrower than the hem).
func _skirt(mb, at: Vector3, s: Vector3, col: Color) -> void:
	# A flared tube in rings from the waist to the hem. The lower rings follow the
	# thighs (skin weights shared between hips and each leg), so it moves with walking.
	var top := at.y + s.y * 0.5
	var bot := at.y - s.y * 0.5
	var n := 14
	var rings := 4
	# Sized to the real body's hips, not the old box: the hem stays clear of the hands.
	var rx := clampf(s.x * 0.5 * 0.72, 0.15, 0.19)
	var rz := clampf(s.z * 0.5 * 0.82, 0.12, 0.155)
	var hb: int = _idx["hips"]
	var leg_l: int = _idx["th_l"]
	var leg_r: int = _idx["th_r"]
	var lin := col.srgb_to_linear()
	var P: Array = []
	var Wt: Array = []
	for r in rings + 1:
		var t := float(r) / rings
		var y := lerpf(top, bot, t)
		# snug at the waist, out over the hips, flaring a little to the hem
		var k: float = [1.0, 1.07, 1.12, 1.18, 1.25][r]
		var row: Array = []
		var wrow: Array = []
		for i in n:
			var a := TAU * float(i) / n
			var x := cos(a)
			# a gentle fold every other column near the hem
			var fold := 1.0 + (0.035 * t if i % 2 == 0 else 0.0)
			row.append(Vector3(at.x + x * rx * k * fold, y, at.z + sin(a) * rz * k * fold))
			var leg := clampf((t - 0.15) * 0.9, 0.0, 0.7)
			var side := -x
			wrow.append([1.0 - leg, leg * (0.5 + 0.5 * side), leg * (0.5 - 0.5 * side)])
		P.append(row)
		Wt.append(wrow)
	var emit := func(r0: int, i0: int, r1: int, i1: int, r2: int, i2: int) -> void:
		var a: Vector3 = P[r0][i0]
		var b: Vector3 = P[r1][i1]
		var c: Vector3 = P[r2][i2]
		var nrm := (c - a).cross(b - a)
		var mid := (a + b + c) / 3.0
		var out := Vector3(mid.x - at.x, 0, mid.z - at.z)
		if nrm.dot(out) < 0.0:
			var tmp := b
			b = c
			c = tmp
			var ti := i1
			i1 = i2
			i2 = ti
			var tr2 := r1
			r1 = r2
			r2 = tr2
			nrm = -nrm
		nrm = nrm.normalized()
		for q in [[a, r0, i0], [b, r1, i1], [c, r2, i2]]:
			mb.verts.append(q[0])
			# soft cloth: smooth normals pointing out from the middle
			var o2: Vector3 = Vector3(q[0].x - at.x, 0.0, (q[0].z - at.z) * 1.6)
			mb.norms.append((o2.normalized() * 0.92 + Vector3(0, 0.25, 0)).normalized() if o2.length() > 0.001 else nrm)
			mb.cols.append(lin)
			var w: Array = Wt[q[1]][q[2]]
			mb.bones.append_array([hb, leg_l, leg_r, 0])
			mb.weights.append_array([w[0], w[1], w[2], 0.0])
	for r in rings:
		for i in n:
			var j := (i + 1) % n
			emit.call(r, i, r + 1, i, r + 1, j)
			emit.call(r, i, r + 1, j, r, j)


static func body_data() -> Dictionary:
	if _body_data.is_empty():
		# Medium: the lighter bodies (half the faces); High and Ultra: the full ones.
		var lo := MB.detail <= 1 and FileAccess.file_exists("res://assets/body/body_lo.json")
		var f := FileAccess.open("res://assets/body/body_lo.json" if lo else "res://assets/body/body.json", FileAccess.READ)
		if f == null:
			return {}
		var d = JSON.parse_string(f.get_as_text())
		if not d is Dictionary:
			return {}
		for sex in ["m", "f", "k"]:
			if not d.has(sex):
				continue
			var src: Dictionary = d[sex]
			var raw: Array = src.v
			var vv := PackedVector3Array()
			for k in range(0, raw.size(), 3):
				vv.append(Vector3(raw[k], raw[k + 1], raw[k + 2]))
			_body_data[sex] = {"v": vv, "i": PackedInt32Array(src.i), "j": PackedInt32Array(src.j), "w": PackedFloat32Array(src.w), "r": PackedInt32Array(src.get("r", []))}
			if src.has("rest"):
				var rest := {}
				for bn in src.rest:
					var a: Array = src.rest[bn]
					rest[bn] = Vector3(a[0], a[1], a[2])
				_body_data[sex]["rest"] = rest
		_body_data["bones"] = d.bones
		_body_data["lo"] = lo
		var hf := FileAccess.open("res://assets/body/hair.json", FileAccess.READ)
		if hf != null:
			var hd = JSON.parse_string(hf.get_as_text())
			if hd is Dictionary:
				for sx in hd:
					for nm in hd[sx]:
						var raw2: Array = hd[sx][nm].v
						var hv := PackedVector3Array()
						for k in range(0, raw2.size(), 3):
							hv.append(Vector3(raw2[k], raw2[k + 1], raw2[k + 2]))
						hd[sx][nm] = {"v": hv, "i": PackedInt32Array(hd[sx][nm].i)}
				_body_data["hair"] = hd
		# Where the real head's eyes, top and face are (relative to the head bone),
		# so hats, glasses and beards made for the box head land on it.
		for sex in ["m", "f", "k"]:
			if not _body_data.has(sex):
				continue
			var bd: Dictionary = _body_data[sex]
			var vv: PackedVector3Array = bd.v
			var ii: PackedInt32Array = bd.i
			var rg: PackedInt32Array = bd.r
			var hb: Vector3 = Vector3(0, 1.61, 0)
			if bd.has("rest"):
				hb = bd.rest.hips + bd.rest.spine + bd.rest.chest + bd.rest.head
			var eye := Vector3.ZERO
			var ne := 0
			var top := -INF
			var el := Vector3.ZERO
			var er := Vector3.ZERO
			var nl := 0
			var nr := 0
			for t in range(0, ii.size(), 3):
				if rg.size() > t / 3 and rg[t / 3] == 1:
					var tc: Vector3 = (vv[ii[t]] + vv[ii[t + 1]] + vv[ii[t + 2]]) / 3.0
					eye += tc
					ne += 1
					if tc.x < 0.0:
						el += tc
						nl += 1
					else:
						er += tc
						nr += 1
			# centre of each eye's box (triangle centroids lean to the denser side)
			var bl := AABB()
			var br := AABB()
			var fl0 := true
			var fr0 := true
			for t in range(0, ii.size(), 3):
				if rg.size() > t / 3 and rg[t / 3] == 1:
					for q in 3:
						var pv: Vector3 = vv[ii[t + q]]
						if pv.x < 0.0:
							bl = AABB(pv, Vector3.ZERO) if fl0 else bl.expand(pv)
							fl0 = false
						else:
							br = AABB(pv, Vector3.ZERO) if fr0 else br.expand(pv)
							fr0 = false
			el = bl.get_center()
			er = br.get_center()
			# front of each eye (where the iris goes)
			var fl := el.z
			var fr := er.z
			for t in range(0, ii.size(), 3):
				if rg.size() > t / 3 and rg[t / 3] == 1:
					for q in 3:
						var p: Vector3 = vv[ii[t + q]]
						if p.x < 0.0 and Vector2(p.x - el.x, p.y - el.y).length() < 0.012:
							fl = minf(fl, p.z)
						elif p.x >= 0.0 and Vector2(p.x - er.x, p.y - er.y).length() < 0.012:
							fr = minf(fr, p.z)
			bd["eye_l"] = Vector3(el.x, el.y, fl)
			bd["eye_r"] = Vector3(er.x, er.y, fr)
			for k in vv.size():
				if bd.j[k * 4] == 3:
					top = maxf(top, vv[k].y)
			eye = eye / maxf(ne, 1) - hb
			var front := 0.0
			for k in vv.size():
				var q: Vector3 = vv[k] - hb
				if bd.j[k * 4] == 3 and absf(q.x) < 0.04 and absf(q.y - (eye.y - 0.08)) < 0.05:
					front = minf(front, q.z)
			bd["eye_y"] = eye.y
			bd["top_y"] = top - hb.y
			bd["front_z"] = front
			# The ears (for earrings): the widest skin of the head a little below the
			# eyes, at the sides (hair pieces left out).
			var hairv := {}
			for t in range(0, ii.size(), 3):
				if rg.size() > t / 3 and rg[t / 3] == 2:
					for q2 in 3:
						hairv[ii[t + q2]] = true
			var ear := 0.0
			var ear_z := 0.0
			for k in vv.size():
				if bd.j[k * 4] != 3 or hairv.has(k):
					continue
				var q3: Vector3 = vv[k] - hb
				if absf(q3.y - (eye.y - 0.045)) < 0.03 and absf(q3.x) > ear:
					ear = absf(q3.x)
					ear_z = q3.z
			bd["ear_x"] = ear if ear > 0.04 else 0.075
			bd["ear_z"] = ear_z
			_tri_owners(bd)
	return _body_data


# The bone that owns each face most (fixed per body; worked out once).
static func _tri_owners(bd: Dictionary) -> PackedInt32Array:
	if bd.has("own"):
		return bd.own
	var ii: PackedInt32Array = bd.i
	var jj: PackedInt32Array = bd.j
	var ww: PackedFloat32Array = bd.w
	var out := PackedInt32Array()
	out.resize(ii.size() / 3)
	for t in range(0, ii.size(), 3):
		var acc := {}
		for vi in [ii[t], ii[t + 1], ii[t + 2]]:
			for q in 4:
				var bi: int = jj[vi * 4 + q]
				acc[bi] = float(acc.get(bi, 0.0)) + ww[vi * 4 + q]
		var own := 0
		var bw := -1.0
		for bi in acc:
			if acc[bi] > bw:
				bw = acc[bi]
				own = bi
		out[t / 3] = own
	bd["own"] = out
	return out


# ---- Real hats (Medium+) -------------------------------------------------
# A hat is made from the head it sits on: the head (and its haircut) measured in
# every direction from the middle of the head, and the hat drawn as a shell a
# little outside that, cut at a band line (low at the back, at the brow in
# front), with its own peak or brim. No boxes.
const HAT_NA := 32                      # directions round the head
const HAT_EL0 := -60.0                  # lowest elevation measured (degrees)
const HAT_EL_STEP := 10.0
const HAT_NE := 16                      # -60 .. 90 degrees
static var _hat_shells := {}


# Centre of the head (relative to the head bone) and its radius by direction.
static func _hat_shell(sex: String, hmesh: String) -> Dictionary:
	var key := sex + "/" + hmesh
	if _hat_shells.has(key):
		return _hat_shells[key]
	var D := body_data()
	var bd: Dictionary = D[sex]
	var hb: Vector3 = bd.rest.hips + bd.rest.spine + bd.rest.chest + bd.rest.head
	var vv: PackedVector3Array = bd.v
	var jj: PackedInt32Array = bd.j
	var pts := PackedVector3Array()
	var zmin := INF
	var zmax := -INF
	for k in vv.size():
		if jj[k * 4] == 3:
			var q: Vector3 = vv[k] - hb
			pts.append(q)
			if q.y > float(bd.eye_y) - 0.02:
				zmin = minf(zmin, q.z)
				zmax = maxf(zmax, q.z)
	var nh := pts.size()
	if hmesh != "" and hmesh != "buzz" and D.has("hair") and D.hair[sex].has(hmesh):
		for v in D.hair[sex][hmesh].v:
			pts.append(v - hb)
	var c := Vector3(0, float(bd.eye_y) + 0.02, (zmin + zmax) * 0.5)
	var rh := PackedFloat32Array()       # head skin only
	var ra := PackedFloat32Array()       # head + hair
	rh.resize(HAT_NA * HAT_NE)
	ra.resize(HAT_NA * HAT_NE)
	for i in pts.size():
		var q: Vector3 = pts[i] - c
		var r := q.length()
		if r < 0.02 or r > 0.3:
			continue
		var el := rad_to_deg(asin(clampf(q.y / r, -1.0, 1.0)))
		if el < HAT_EL0:
			continue
		var az := atan2(q.x, -q.z)
		var ia := int(round(az / TAU * HAT_NA)) % HAT_NA
		if ia < 0:
			ia += HAT_NA
		var ie := clampi(int(round((el - HAT_EL0) / HAT_EL_STEP)), 0, HAT_NE - 1)
		var b := ie * HAT_NA + ia
		if i < nh:
			rh[b] = maxf(rh[b], r)
		ra[b] = maxf(ra[b], r)
	rh = _hat_fill(rh)
	ra = _hat_fill(ra)
	# Hair can puff a hat out, but only so far (a big bun stays under a big hat).
	for k in ra.size():
		ra[k] = clampf(ra[k], rh[k], rh[k] + 0.04)
	var out := {"c": c, "r": ra, "rh": rh}
	_hat_shells[key] = out
	return out


static func _hat_fill(arr: PackedFloat32Array) -> PackedFloat32Array:
	# fill gaps from the neighbours, then smooth (never pulling inside the head)
	for _pass in 6:
		var nw: PackedFloat32Array = arr.duplicate()
		for ie in HAT_NE:
			for ia in HAT_NA:
				if arr[ie * HAT_NA + ia] > 0.0:
					continue
				var sm := 0.0
				var n := 0
				for d in [[0, 1], [0, -1], [1, 0], [-1, 0]]:
					var je: int = ie + d[0]
					if je < 0 or je >= HAT_NE:
						continue
					var v: float = arr[je * HAT_NA + (ia + d[1] + HAT_NA) % HAT_NA]
					if v > 0.0:
						sm += v
						n += 1
				if n > 0:
					nw[ie * HAT_NA + ia] = sm / n
		for k in arr.size():
			arr[k] = nw[k]
	var sm2: PackedFloat32Array = arr.duplicate()
	for ie in HAT_NE:
		for ia in HAT_NA:
			var t := 0.0
			var n2 := 0
			for de in [-1, 0, 1]:
				var je: int = clampi(ie + de, 0, HAT_NE - 1)
				for da in [-1, 0, 1]:
					t += arr[je * HAT_NA + (ia + da + HAT_NA) % HAT_NA]
					n2 += 1
			sm2[ie * HAT_NA + ia] = maxf(t / n2, arr[ie * HAT_NA + ia] * 0.97)
	for k in arr.size():
		arr[k] = sm2[k]
	return arr


static func _hat_r(sh: Dictionary, az: float, el: float) -> float:
	var r: PackedFloat32Array = sh.r
	var fa := fposmod(az / TAU * HAT_NA, HAT_NA)
	var fe := clampf((el - HAT_EL0) / HAT_EL_STEP, 0.0, HAT_NE - 1.001)
	var a0 := int(fa) % HAT_NA
	var a1 := (a0 + 1) % HAT_NA
	var e0 := int(fe)
	var e1 := mini(e0 + 1, HAT_NE - 1)
	var ta := fa - floorf(fa)
	var te := fe - float(e0)
	var top := lerpf(r[e1 * HAT_NA + a0], r[e1 * HAT_NA + a1], ta)
	var bot := lerpf(r[e0 * HAT_NA + a0], r[e0 * HAT_NA + a1], ta)
	return lerpf(bot, top, te)


static func _hat_dir(az: float, el_deg: float) -> Vector3:
	var e := deg_to_rad(el_deg)
	return Vector3(sin(az) * cos(e), sin(e), -cos(az) * cos(e))


# Elevation of the band at this direction: h_front above the head's middle in
# front, h_back at the back (heights in metres).
static func _hat_band(sh: Dictionary, az: float, h_front: float, h_back: float) -> float:
	var h := lerpf(h_front, h_back, (1.0 - cos(az)) * 0.5)
	var el := 0.0
	for _i in 3:
		var r := _hat_r(sh, az, el)
		el = rad_to_deg(asin(clampf(h / maxf(r, 0.03), -0.95, 0.95)))
	return el


# A crown: the shell from the band up to the top. extra(az, el) adds to the
# offset (a taller cowboy crown). Returns the band ring.
static func _hat_crown(mb, base: Vector3, sh: Dictionary, h_front: float, h_back: float, off: float, col: Color, tall := 0.0, rows := 9) -> Array:
	var c: Vector3 = base + sh.c
	var grid: Array = []
	for ia in HAT_NA + 1:
		var az := TAU * float(ia % HAT_NA) / HAT_NA
		var e0 := _hat_band(sh, az, h_front, h_back)
		var col_pts: Array = []
		for k in rows + 1:
			var t := float(k) / rows
			var el := lerpf(e0, 88.0, t)
			var o := off + tall * pow(maxf(sin(deg_to_rad(el)), 0.0), 3.0)
			col_pts.append(c + _hat_dir(az, el) * (_hat_r(sh, az, el) + o))
		grid.append(col_pts)
	var top := c + Vector3.UP * (_hat_r(sh, 0.0, 90.0) + off + tall)
	for ia in HAT_NA:
		for k in rows:
			var a: Vector3 = grid[ia][k]
			var b: Vector3 = grid[ia + 1][k]
			var d: Vector3 = grid[ia][k + 1]
			var e: Vector3 = grid[ia + 1][k + 1]
			mb.add_tri(a, b, e, col, c)
			mb.add_tri(a, e, d, col, c)
		mb.add_tri(grid[ia][rows], grid[ia + 1][rows], top, col, c)
	var ring: Array = []
	for ia in HAT_NA + 1:
		ring.append(grid[ia][0])
	return ring


# A two-sided flat piece between an inner and an outer ring (brims, peaks).
static func _hat_sheet(mb, inner: Array, outer: Array, col: Color, under: Color, th := 0.006) -> void:
	for i in inner.size() - 1:
		var a: Vector3 = inner[i]
		var b: Vector3 = inner[i + 1]
		var d: Vector3 = outer[i]
		var e: Vector3 = outer[i + 1]
		var up := Vector3.UP * th * 0.5
		mb.add_tri(a + up, b + up, e + up, col, (a + e) * 0.5 - Vector3.UP)
		mb.add_tri(a + up, e + up, d + up, col, (a + e) * 0.5 - Vector3.UP)
		mb.add_tri(a - up, b - up, e - up, under, (a + e) * 0.5 + Vector3.UP)
		mb.add_tri(a - up, e - up, d - up, under, (a + e) * 0.5 + Vector3.UP)
	# the rim of the outer edge
	for i in outer.size() - 1:
		var p: Vector3 = outer[i]
		var q: Vector3 = outer[i + 1]
		var up2 := Vector3.UP * th * 0.5
		var mid: Vector3 = (inner[i] + inner[i + 1]) * 0.5
		mb.add_tri(p + up2, q + up2, q - up2, under, mid)
		mb.add_tri(p + up2, q - up2, p - up2, under, mid)


# Draws hat kind (1 cap, 2 beanie, 3 sun hat, 4 cowboy, 5 helmet) on the real
# head. base = the head bone's rest position. mb.bone must be the head bone.
static func _real_hat(mb, sex: String, hmesh: String, base: Vector3, kind: int, col: Color) -> void:
	var sh := _hat_shell(sex, hmesh)
	var c: Vector3 = base + sh.c
	match kind:
		1:      # baseball cap: a snug crown with a seam button and a curved peak
			var ring := _hat_crown(mb, base, sh, 0.03, -0.012, 0.01, col)
			var inner: Array = []
			var outer: Array = []
			var n := 13
			for k in n:
				var az := deg_to_rad(lerpf(-62.0, 62.0, float(k) / (n - 1)))
				var p: Vector3 = c + _hat_dir(az, _hat_band(sh, az, 0.03, -0.012)) * (_hat_r(sh, az, _hat_band(sh, az, 0.03, -0.012)) + 0.01)
				var u := az / deg_to_rad(62.0)
				var ln := 0.078 * sqrt(maxf(1.0 - u * u, 0.0)) + 0.004
				var out_dir := Vector3(sin(az), 0, -cos(az))
				inner.append(p)
				outer.append(p + out_dir * ln + Vector3.DOWN * (0.012 + 0.01 * (1.0 - u * u)))
			_hat_sheet(mb, inner, outer, col, col.darkened(0.25), 0.007)
			var tp: Vector3 = c + Vector3.UP * (_hat_r(sh, 0.0, 90.0) + 0.012)
			mb.add_blob(tp, Vector3(0.009, 0.005, 0.009), col.darkened(0.1))
		2:      # beanie: a knit dome with a folded cuff
			_hat_crown(mb, base, sh, 0.035, -0.035, 0.012, col, 0.012)
			_hat_crown_band(mb, base, sh, 0.035, -0.035, 0.034, 0.02, col.darkened(0.15))
		3:      # sun hat: a low round crown, a wide soft brim
			var ring3 := _hat_crown(mb, base, sh, 0.04, 0.0, 0.012, col, 0.006)
			var outer3: Array = []
			for i in ring3.size():
				var az3 := TAU * float(i % HAT_NA) / HAT_NA
				var p3: Vector3 = ring3[i]
				var flat := Vector3(p3.x - c.x, 0, p3.z - c.z)
				outer3.append(c + flat.normalized() * 0.24 + Vector3(0, p3.y - c.y - 0.035, 0))
			_hat_sheet(mb, ring3, outer3, col, col.darkened(0.12), 0.006)
			_hat_crown_band(mb, base, sh, 0.04, 0.0, 0.016, 0.016, col.darkened(0.3))
		4:      # cowboy hat: a tall crown, an oval brim curled up at the sides
			var ring4 := _hat_crown(mb, base, sh, 0.045, 0.01, 0.014, col.darkened(0.1), 0.05)
			var outer4: Array = []
			for i in ring4.size():
				var az4 := TAU * float(i % HAT_NA) / HAT_NA
				var p4: Vector3 = ring4[i]
				var dd := Vector3(sin(az4), 0, -cos(az4))
				var rr := Vector2(0.24 * dd.x, 0.2 * dd.z).length()
				var curl := 0.055 * pow(absf(sin(az4)), 3.0)
				outer4.append(Vector3(c.x, p4.y, c.z) + dd * rr + Vector3(0, curl - 0.01, 0))
			_hat_sheet(mb, ring4, outer4, col, col.darkened(0.2), 0.007)
			_hat_crown_band(mb, base, sh, 0.045, 0.01, 0.014, 0.022, col.darkened(0.45))
		5:      # helmet: a thick round shell down to the ears and nape, open face
			_hat_crown(mb, base, sh, 0.035, -0.085, 0.028, col, 0.0, 10)
			_hat_crown_band(mb, base, sh, 0.035, -0.085, 0.012, 0.03, col.darkened(0.3))


# A band round the crown just above its bottom edge (hat band, beanie cuff,
# helmet rim): height up the shell, sitting `off` out from the head.
static func _hat_crown_band(mb, base: Vector3, sh: Dictionary, h_front: float, h_back: float, height: float, off: float, col: Color) -> void:
	var c: Vector3 = base + sh.c
	for ia in HAT_NA:
		var az0 := TAU * float(ia) / HAT_NA
		var az1 := TAU * float(ia + 1) / HAT_NA
		var e0 := _hat_band(sh, az0, h_front, h_back)
		var e1 := _hat_band(sh, az1, h_front, h_back)
		var f0 := _hat_band(sh, az0, h_front + height, h_back + height)
		var f1 := _hat_band(sh, az1, h_front + height, h_back + height)
		var a: Vector3 = c + _hat_dir(az0, e0) * (_hat_r(sh, az0, e0) + off)
		var b: Vector3 = c + _hat_dir(az1, e1) * (_hat_r(sh, az1, e1) + off)
		var d: Vector3 = c + _hat_dir(az0, f0) * (_hat_r(sh, az0, f0) + off)
		var e: Vector3 = c + _hat_dir(az1, f1) * (_hat_r(sh, az1, f1) + off)
		mb.add_tri(a, b, e, col, c)
		mb.add_tri(a, e, d, col, c)
		# its lower edge, so the band has thickness from below
		var a2: Vector3 = c + _hat_dir(az0, e0) * (_hat_r(sh, az0, e0) + 0.004)
		var b2: Vector3 = c + _hat_dir(az1, e1) * (_hat_r(sh, az1, e1) + 0.004)
		mb.add_tri(a2, b2, b, col.darkened(0.2), c + Vector3.UP * 0.2)
		mb.add_tri(a2, b, a, col.darkened(0.2), c + Vector3.UP * 0.2)


# Medium+: moves a detail made for the box head onto the real head.
static func _on_head(sex: String, c: Vector3, s: Vector3) -> Vector3:
	var D := body_data()
	if D.is_empty():
		return c
	var bd: Dictionary = D[sex]
	if c.y - s.y * 0.5 > 0.28 or s.x > 0.33:
		c.y += float(bd.top_y) - 0.33          # hats: on top of the real head (and hair)
	else:
		c.y += float(bd.eye_y) - 0.22           # face things: eyes line up
	if c.z < -0.1:
		c.z += float(bd.front_z) + 0.13      # front of the face
	elif absf(c.x) > 0.12 and maxf(s.x, maxf(s.y, s.z)) < 0.06:
		# earrings: hang from the real ear lobes, not out in the air
		c.x = signf(c.x) * (float(bd.get("ear_x", 0.075)) + s.x * 0.25)
		c.z = float(bd.get("ear_z", 0.0))
		c.y -= 0.025
	return c


# The joined body, stretched to this look's boxes and painted with their colours.
func _body(mb, sex: String, wraps: Array, skin: Color, gr: Dictionary, eye_col: Color, hair_col: Color, bald: bool, prints: Array = [], bare_shoulders := false, beard := 0, lips := Color("b0414a"), hstyle := 0, swim: Dictionary = {}) -> Array:
	var D := body_data()
	if D.is_empty():
		return []
	var bd: Dictionary = D[sex]
	var names: Array = D.bones
	# Colours by id: 0 skin, 1 eye white, 2 hair, 3 iris, 4 stubble, then the bands,
	# then the printed details. The shape and which id each face takes depend only on
	# the sizes, so they are cached: a new person with known proportions is a recolour.
	var pal: Array = [skin, Color("f4f1ec"), hair_col, eye_col, skin.lerp(hair_col, 0.35), lips]
	var hmesh: String = HAIR_MESH[hstyle] if hstyle >= 0 and hstyle < HAIR_MESH.size() else ""
	var own_hair := false
	if not bd.has("rest"):
		# older body with its own hair: it stays under a styled cut
		own_hair = hmesh != "buzz" and not bald
	elif hmesh == "":
		# the MakeHuman heads are bald: the plain style is a real haircut too
		hmesh = "F2" if sex == "f" else "M1"
	# Under every haircut the scalp is hair-coloured (the hair pieces leave the back
	# of the head open); a buzz cut is only that.
	var buzz := (hmesh == "buzz" or not own_hair) and not bald
	var skey_parts: Array = [sex, bald, bare_shoulders, beard, hmesh, _cull, snappedf(_bump, 0.01)]
	for i in wraps.size():
		var w: Array = wraps[i]
		# A skin-coloured box (the box head, hands, bare arms) is skin, not cloth:
		# as cloth it got the raised cloth copy, a "mask" floating in front of
		# the face that looked torn and hid the eyes and lips under it.
		var is_skin: bool = (w[3] as Color).is_equal_approx(skin)
		if is_skin:
			w.append(0)
		else:
			pal.append(w[3])
			w.append(pal.size() - 1)
		skey_parts.append([w[0], w[1].snapped(Vector3.ONE * 0.001), w[2].snapped(Vector3.ONE * 0.001), is_skin])
	var print_ids: Array = []
	for pr in prints:
		pal.append(pr[3])
		print_ids.append(pal.size() - 1)
		skey_parts.append([pr[0], pr[1].snapped(Vector3.ONE * 0.001), pr[2].snapped(Vector3.ONE * 0.001)])
	# Inners (swimwear) on the real bodies are cut by the body's own shape, not boxes.
	var sw_top := -1
	var sw_bot := -1
	var sw_trim := -1
	if not swim.is_empty() and bd.has("rest"):
		if swim.has("top"):
			pal.append(swim.top)
			sw_top = pal.size() - 1
		if swim.has("bottom"):
			pal.append(swim.bottom)
			sw_bot = pal.size() - 1
		if swim.has("trim"):
			pal.append(swim.trim)
			sw_trim = pal.size() - 1
		skey_parts.append(["swim", String(swim.get("kind", "")), sw_top >= 0, sw_bot >= 0, sw_trim >= 0])
	var skey := var_to_str(skey_parts).sha256_text()
	_shape_lock.lock()
	var hit: Dictionary = _shape_cache.get(skey, {})
	_shape_lock.unlock()
	if not hit.is_empty():
		_emit_cached(mb, hit, pal)
		return hit.surf
	var by_bone := {}
	for w in wraps:
		if not by_bone.has(w[0]):
			by_bone[w[0]] = []
		by_bone[w[0]].append(w)
	# The torso (hips, waist, chest) is painted as one: bands by height, whichever of
	# the three bones owns a face, so where one garment meets another is a straight line.
	var torso: Array = []
	var newb := bd.has("rest")          # a body with its own skeleton (MakeHuman)
	var og := old_rest()
	var head_y: float = gr["head"].y
	for b in ["hips", "spine", "chest"]:
		for w in by_bone.get(b, []):
			var c: Vector3 = gr[b] + w[1]
			var sz: Vector3 = w[2]
			if newb:
				var yb: float = og[b].y + w[1].y
				var lo := torso_y(yb - sz.y * 0.5, sex, head_y)
				var hi := torso_y(yb + sz.y * 0.5, sex, head_y)
				c.y = (lo + hi) * 0.5
				sz = Vector3(sz.x, hi - lo, sz.z)
			elif sex == "f":
				var lo := f_torso_y(c.y - sz.y * 0.5)
				var hi := f_torso_y(c.y + sz.y * 0.5)
				c.y = (lo + hi) * 0.5
				sz = Vector3(sz.x, hi - lo, sz.z)
			torso.append(["torso", c, sz, w[3], w[4]])
	by_bone["torso"] = torso
	gr = gr.duplicate()
	gr["torso"] = Vector3.ZERO
	# Size of each bone's main box against the default body.
	var sc: Array = []
	var origin: Array = []
	for b in names:
		var k := _bkind(b)
		var best = null
		for w in by_bone.get(b, []):
			if absf(w[1].x) < 0.03 and (best == null or w[2].y > best[2].y):
				best = w
		var dv: Vector2 = DEF_BOX.get(sex, DEF_BOX["m"])[k]
		var f := Vector3.ONE
		if best != null and k != "head":
			f = Vector3(clampf(best[2].x / dv.x, 0.6, 1.8), 1.0, clampf(best[2].z / dv.y, 0.6, 1.8))
		sc.append(f)
		origin.append(gr[b])
	var vv: PackedVector3Array = bd.v
	var jj: PackedInt32Array = bd.j
	var ww: PackedFloat32Array = bd.w
	var pts := PackedVector3Array()
	pts.resize(vv.size())
	for i in vv.size():
		var p := Vector3.ZERO
		for q in 4:
			var bi: int = jj[i * 4 + q]
			var wt: float = ww[i * 4 + q]
			if wt <= 0.0:
				continue
			var o: Vector3 = origin[bi]
			p += wt * (o + (vv[i] - o) * sc[bi])
		pts[i] = p
	if _bump > 0.0:
		# Pregnancy: the belly rounds out in front, low on the tummy, bigger by stage.
		var cy: float = gr["hips"].y + 0.11 - 0.015 * _bump
		var fz := 0.0
		for i in pts.size():
			if absf(pts[i].x) < 0.05 and absf(pts[i].y - cy) < 0.035:
				fz = minf(fz, pts[i].z)
		var dep := 0.06 + 0.10 * _bump
		var ry := 0.12 + 0.05 * _bump
		var rx := 0.11 + 0.04 * _bump
		var hb_i: int = names.find("hips")
		var sp_i: int = names.find("spine")
		var ch_i: int = names.find("chest")
		for i in pts.size():
			var tw := 0.0
			for q in 4:
				var bi: int = jj[i * 4 + q]
				if bi == hb_i or bi == sp_i or bi == ch_i:
					tw += ww[i * 4 + q]
			if tw <= 0.0:
				continue
			var p: Vector3 = pts[i]
			var g := exp(-pow((p.y - cy) / ry, 2.0) - pow(p.x / rx, 2.0))
			var fr := clampf((fz + 0.11 - p.z) / 0.08, 0.0, 1.0)
			pts[i] = p + Vector3(0, 0, -dep * g * fr * tw)
	# Where colours change on each bone (tops and bottoms of its bands).
	var cuts := {}
	for bn in by_bone:
		var ys: Array = []
		for w in by_bone[bn]:
			if absf(w[1].x) < 0.03:
				ys.append(w[1].y - w[2].y * 0.5)
				ys.append(w[1].y + w[2].y * 0.5)
		cuts[bn] = ys
	var neck_y: float = gr["chest"].y + 0.29
	for w in by_bone.get("chest", []):
		if absf(w[1].x) < 0.03 and w[2].y > 0.2:
			neck_y = gr["chest"].y + w[1].y + w[2].y * 0.5 - 0.07
	if bd.has("rest"):
		neck_y = 1.58
		for w in by_bone.get("chest", []):
			if absf(w[1].x) < 0.03 and w[2].y > 0.2:
				neck_y = 1.29 + w[1].y + w[2].y * 0.5 - 0.07
		neck_y = minf(torso_y(neck_y, "m", gr["head"].y), gr["head"].y - 0.05)
	cuts["torso"].append(neck_y)
	# Shoe tops and the like cut the shin's faces too (straight edges).
	for o in ["_l", "_r"]:
		for pair in [["sh", "ft"], ["th", "sh"]]:
			var up_b: String = pair[0] + o
			var dn_b: String = pair[1] + o
			if not cuts.has(up_b):
				cuts[up_b] = []
			for w in by_bone.get(dn_b, []):
				if absf(w[1].x) < 0.03:
					cuts[up_b].append(gr[dn_b].y + w[1].y + w[2].y * 0.5 - gr[up_b].y)
	cuts["head"] = [neck_y - gr["head"].y]
	# Facial hair, painted on the real face (heights from its eyes).
	var ey: float = bd.get("eye_y", 0.1)
	var mouth: float = ey - float(MOUTH_BELOW.get(sex, 0.076))
	if beard > 0:
		cuts["head"].append_array([ey - 0.062, ey - 0.075, mouth + 0.008, mouth + 0.03, mouth - 0.005])
	cuts["head"].append_array([mouth - LIP_LO, mouth + LIP_HI])
	if buzz:
		cuts["head"].append_array([ey + 0.05, ey - 0.01, ey - 0.065])
	# Printed details (shirt fronts, ties, zips, strings, pockets) as rectangles on the
	# front or back of the torso. Chest details are fitted between the waist and the
	# real neckline (the box chest was taller).
	var kch: float = (neck_y - gr["chest"].y + 0.01) / 0.32
	var rects: Array = []      # [x0, x1, y0, y1, front, colour]
	for pi in prints.size():
		var pr: Array = prints[pi]
		var bn: String = pr[0]
		var c: Vector3 = pr[1]
		var sz: Vector3 = pr[2]
		var y0: float = c.y - sz.y * 0.5
		var y1: float = c.y + sz.y * 0.5
		var base: Vector3 = gr[bn]
		if bd.has("rest") and bn in ["chest", "spine", "hips"]:
			var ob: float = old_rest()[bn].y
			y0 = torso_y(ob + y0, sex, gr["head"].y) - base.y
			y1 = torso_y(ob + y1, sex, gr["head"].y) - base.y
		elif sex == "f" and bn in ["chest", "spine", "hips"]:
			y0 = f_torso_y(base.y + y0) - base.y
			y1 = f_torso_y(base.y + y1) - base.y
		elif bn == "chest":
			y0 = -0.01 + (y0 + 0.01) * kch
			y1 = -0.01 + (y1 + 0.01) * kch
		rects.append([base.x + c.x - sz.x * 0.5, base.x + c.x + sz.x * 0.5, base.y + y0, base.y + y1, 0 if c.z < 0.0 else 1, print_ids[pi]])
	# Sleeveless tops, swimwear: bare shoulders outside the straps, above the armpits.
	if bare_shoulders:
		var strap: float = 0.085 if sex == "f" else 0.12
		var pit: float = neck_y - (0.165 if sex == "f" else 0.11)
		var sk := 0       # skin
		rects.append([-1.0, -strap, pit, neck_y + 0.2, 2, sk])
		rects.append([strap, 1.0, pit, neck_y + 0.2, 2, sk])
		if sex == "f":
			rects.append([-strap, strap, neck_y - 0.045, neck_y + 0.2, 2, sk])     # scoop neck
	var ii: PackedInt32Array = bd.i
	var rg: PackedInt32Array = bd.r
	var eye_l: Vector3 = bd.get("eye_l", Vector3(-0.057, 1.7, -0.07))
	var eye_r: Vector3 = bd.get("eye_r", Vector3(0.057, 1.7, -0.07))
	var OV := PackedVector3Array()
	var ON := PackedVector3Array()
	var OB := PackedInt32Array()
	var OW := PackedFloat32Array()
	var OS_ := PackedInt32Array()       # colour id per vertex
	var own_of: PackedInt32Array = _tri_owners(bd)
	var hb_i: int = names.find("head")
	var ch_i: int = names.find("chest")
	var hp_i: int = names.find("hips")
	var sp_i: int = names.find("spine")
	var no_cuts: Array = []
	var sw := {}
	if sw_top >= 0 or sw_bot >= 0:
		sw = _swim_fields(pts, String(swim.get("kind", "")), sex, gr, neck_y)
	var cull := {}
	for ct in _cull:
		cull[ct] = true
	# Smooth shading for the face: its many small, steep triangles each caught
	# the light their own way when flat-shaded (dark spikes round the eyes,
	# nose and mouth: a torn look). Vertex normals, welded by position.
	var head_i: int = names.find("head")
	var VN := PackedVector3Array()
	VN.resize(pts.size())
	var acc := {}
	for t in range(0, ii.size(), 3):
		var fa := pts[ii[t]]
		var fb := pts[ii[t + 2]]
		var fc := pts[ii[t + 1]]
		var fn := (fb - fa).cross(fc - fa) * -1.0
		for q in 3:
			var kq := Vector3i((pts[ii[t + q]] * 4000.0).round())
			acc[kq] = (acc.get(kq, Vector3.ZERO) as Vector3) + fn
	for i in pts.size():
		var sn: Vector3 = acc.get(Vector3i((pts[i] * 4000.0).round()), Vector3.ZERO)
		VN[i] = sn.normalized() if sn.length_squared() > 1e-16 else Vector3.UP
	for t in range(0, ii.size(), 3):
		var region: int = rg[t / 3] if rg.size() > t / 3 else 0
		if region == 2 and not own_hair:
			continue
		if cull.has(t / 3):
			continue      # under opaque Needleworks cloth
		var i0 := ii[t]
		var i1 := ii[t + 2]       # glTF counter-clockwise -> Godot clockwise
		var i2 := ii[t + 1]
		var a := pts[i0]
		var b2 := pts[i1]
		var c2 := pts[i2]
		var nrm := (b2 - a).cross(c2 - a) * -1.0
		if nrm.length_squared() < 1e-14:
			continue
		nrm = nrm.normalized()
		var own: int = own_of[t / 3]
		# Neck: above the top of the clothes it's the head's (skin), below it the chest's,
		# whichever bone owns the face, so the neckline is straight.
		var cy3 := (a.y + b2.y + c2.y) / 3.0
		if own == hb_i and cy3 < neck_y:
			own = ch_i
		elif own == ch_i and cy3 > neck_y:
			own = hb_i
		var bname: String = "torso" if (own == hp_i or own == sp_i or own == ch_i) else names[own]
		# Faces the thigh owns above its own joint are the hips: painted with the
		# torso's bands (and cut along them), so a top's hem is one straight line,
		# with no trouser-coloured spikes up into it at the sides.
		if region == 0 and bname.begins_with("th") and cy3 > gr[bname].y:
			bname = "torso"
		var oy: float = gr[bname].y
		var lo := minf(a.y, minf(b2.y, c2.y)) - oy
		var hi := maxf(a.y, maxf(b2.y, c2.y)) - oy
		# Which cuts cross this face (most faces: none, the fast path).
		var my_cuts: Array = []
		if region == 0:
			for cy in cuts.get(bname, no_cuts):
				if cy > lo + 0.002 and cy < hi - 0.002:
					my_cuts.append(cy)
		var mine: Array = []
		if region == 0 and bname == "torso":
			var x0 := minf(a.x, minf(b2.x, c2.x))
			var x1 := maxf(a.x, maxf(b2.x, c2.x))
			for rc in rects:
				if int(rc[4]) == 0 and nrm.z > -0.3 or int(rc[4]) == 1 and nrm.z < 0.3:
					continue
				if rc[1] <= x0 or rc[0] >= x1 or rc[3] <= lo + oy or rc[2] >= hi + oy:
					continue
				mine.append(rc)
		# Swimwear zone: the torso and thighs take their colour from the inners' cut.
		var swz := 0      # 0 boxes, 1 top zone, 2 bottom zone
		if not sw.is_empty() and region == 0 and (bname == "torso" or bname.begins_with("th")):
			var cyz := (a.y + b2.y + c2.y) / 3.0
			var below: bool = bname.begins_with("th") or cyz < float(sw.yw)
			if sw.kind == "one" and sw_top >= 0:
				swz = 1
			elif below and sw_bot >= 0:
				swz = 2
			elif not below and sw_top >= 0:
				swz = 1
			elif sw_bot >= 0 and bool(swim.get("bare_top", false)) and cyz < float(sw.yw) + 0.06:
				swz = 2      # just above the waistband: the bottoms' own edge decides
			if swz > 0:
				my_cuts = []
				mine = []
		var pieces: Array
		var plain := my_cuts.is_empty() and mine.is_empty()
		if swz > 0:
			# test corners, edge middles and the centre: thin straps and bands can
			# cross a face without touching a corner
			var probe: Array = []
			var nq := 5 if sw_trim >= 0 else 2
			for i_ in nq + 1:
				for j_ in nq + 1 - i_:
					var k_ := nq - i_ - j_
					probe.append((a * i_ + b2 * j_ + c2 * k_) / float(nq))
			var n_in := 0
			var n_tr := 0
			for q in probe:
				if _swim_f(sw, q, swz) > 0.0:
					n_in += 1
				if sw_trim >= 0 and _swim_f(sw, q, swz, true) > 0.0:
					n_tr += 1
			if (n_in > 0 and n_in < probe.size()) or (n_tr > 0 and n_tr < probe.size()):
				plain = false
		var near_lips: bool = bname == "head" and region == 0 and absf((a.x + b2.x + c2.x) / 3.0) < LIP_W + 0.02 and absf(cy3 - gr["head"].y - mouth) < LIP_LO + 0.02
		if near_lips:
			plain = false
		if plain:
			pieces = [[[a, i0], [b2, i1], [c2, i2]]]
		else:
			# Corners: [position, {bone: weight}]
			var poly: Array = []
			for vi in [i0, i1, i2]:
				var wd := {}
				for q in 4:
					var wt: float = ww[vi * 4 + q]
					if wt > 0.0:
						wd[jj[vi * 4 + q]] = wt
				poly.append([pts[vi], wd])
			pieces = [poly]
			if swz > 0:
				# finer faces where the cut runs, then cut along it
				var fine2: Array = [poly]
				for _lv in (3 if sw_trim >= 0 else 2):
					var nx: Array = []
					for pc in fine2:
						nx.append_array(_subdiv(pc))
					fine2 = nx
				pieces = []
				for pc in fine2:
					pieces.append_array(_split_fn(pc, func(q: Vector3) -> float: return _swim_f(sw, q, swz)))
				if sw_trim >= 0:
					var tp: Array = []
					for pc in pieces:
						tp.append_array(_split_fn(pc, func(q: Vector3) -> float: return _swim_f(sw, q, swz, true)))
					pieces = tp
			for cy in my_cuts:
				var nxt: Array = []
				for pc in pieces:
					nxt.append_array(_split_y(pc, cy + oy))
				pieces = nxt
			for rc in mine:
				for e in [[0, rc[0]], [0, rc[1]], [1, rc[2]], [1, rc[3]]]:
					var nxt: Array = []
					for pc in pieces:
						nxt.append_array(_split_y(pc, e[1]) if e[0] == 1 else _split_x(pc, e[1]))
					pieces = nxt
			# Lips: cut exactly round their outline (an oval, flatter above), so
			# the lip colour has a smooth edge instead of whole triangles' teeth.
			if near_lips:
				var my_: float = gr["head"].y + mouth
				var lipf := func(q: Vector3) -> float:
					var lh: float = LIP_HI if q.y > my_ else LIP_LO
					return 1.0 - pow(q.x / LIP_W, 2.0) - pow((q.y - my_) / lh, 2.0)
				var fine3: Array = []
				for pc in pieces:
					for sp in _subdiv(pc):
						fine3.append_array(_split_fn(sp, lipf))
				pieces = fine3
		for pc in pieces:
			if pc.size() < 3:
				continue
			var ctr := Vector3.ZERO
			for v in pc:
				ctr += v[0]
			ctr /= float(pc.size())
			var lin: int
			if swz > 0:
				var inside := _swim_f(sw, ctr, swz) > 0.0
				lin = (sw_top if swz == 1 or sw.kind == "one" else sw_bot) if inside else 0
				if inside and sw_trim >= 0 and _swim_f(sw, ctr, swz, true) > 0.0:
					lin = sw_trim
			elif region == 1:
				lin = 1      # the eyeball (white); the iris is drawn on its front, below
			elif region == 2:
				lin = 2
			else:
				var pb := bname
				if pb == "torso" or pb == "head":
					pb = "head" if ctr.y > neck_y else "torso"
				lin = _paint_at(by_bone, pb, ctr, skin, gr, sex)
				var hy: float = ctr.y - gr["head"].y
				if buzz and pb == "head" and ((hy > ey + 0.05 and nrm.y > -0.3) or (hy > ey - 0.065 and ctr.z - gr["head"].z > 0.015 and nrm.z > 0.05) or (hy > ey - 0.01 and absf(nrm.x) > 0.55 and nrm.z > -0.35)):
					lin = 2      # buzz cut: hair-coloured scalp
				if beard > 0 and pb == "head" and nrm.z < 0.25:
					var fy: float = ctr.y - gr["head"].y
					var fx := absf(ctr.x)
					var tache := fy > mouth + 0.008 and fy < mouth + 0.03 and fx < 0.04
					match beard:
						1:
							if fy < ey - 0.062:
								lin = 4
						2:
							if tache:
								lin = 2
						3:
							if tache or (fy < mouth - 0.005 and fx < 0.032):
								lin = 2
						4:
							if tache or fy < ey - 0.075:
								lin = 2
						5:
							if fy < ey - 0.062:
								lin = 2
				if pb == "head" and nrm.z < -0.3:
					var ly: float = ctr.y - gr["head"].y
					# lips: an oval round the line where they meet, not a bar
					var lh: float = LIP_HI if ly > mouth else LIP_LO
					if pow(ctr.x / LIP_W, 2.0) + pow((ly - mouth) / lh, 2.0) < 1.0:
						lin = 5      # lips
				for rc in mine:
					if ctr.x > rc[0] and ctr.x < rc[1] and ctr.y > rc[2] and ctr.y < rc[3]:
						lin = rc[5]
			var smooth: bool = region == 0 and own == head_i and lin != 2
			if plain:
				for v in pc:
					var vi: int = v[1]
					OV.append(v[0])
					ON.append(VN[vi] if smooth else nrm)
					OS_.append(lin)
					for q in 4:
						OB.append(jj[vi * 4 + q])
						OW.append(ww[vi * 4 + q])
				continue
			for k in range(1, pc.size() - 1):
				for v in [pc[0], pc[k], pc[k + 1]]:
					OV.append(v[0])
					if smooth:
						var bw := _bary(v[0], a, b2, c2)
						ON.append((VN[i0] * bw.x + VN[i1] * bw.y + VN[i2] * bw.z).normalized())
					else:
						ON.append(nrm)
					OS_.append(lin)
					var wd: Dictionary = v[1]
					var keys := wd.keys()
					keys.sort_custom(func(x, y): return wd[x] > wd[y])
					var tot := 0.0
					for q in mini(4, keys.size()):
						tot += float(wd[keys[q]])
					for q in 4:
						if q < keys.size():
							OB.append(int(keys[q]))
							OW.append(float(wd[keys[q]]) / maxf(tot, 1e-6))
						else:
							OB.append(0)
							OW.append(0.0)
	# Eyes, drawn on the face: the simplified body's eyelids close over its
	# eyeballs, so the eye is a white almond on the skin with a coloured iris, a
	# small shine and a dark lash line along the top, each following the face's
	# own curve (a hair's breadth out from the skin).
	var hi: int = names.find("head")
	# Skin triangles round the eyes, to find the face's real surface there (the
	# mesh's points are too far apart to just take the nearest one).
	var eye_skin: Array = []
	for t in range(0, ii.size(), 3):
		if rg.size() > t / 3 and rg[t / 3] != 0:
			continue
		var ta := pts[ii[t]]
		var tb := pts[ii[t + 1]]
		var tc := pts[ii[t + 2]]
		var cc := (ta + tb + tc) / 3.0
		if cc.z < 0.0 and (Vector2(cc.x - eye_l.x, cc.y - eye_l.y).length() < 0.035 or Vector2(cc.x - eye_r.x, cc.y - eye_r.y).length() < 0.035):
			eye_skin.append([ta, tb, tc])
	var skin_z := func(x: float, y: float, fallback: float) -> float:
		var zb := INF
		var from := Vector3(x, y, -1.0)
		for tr in eye_skin:
			var rh = Geometry3D.ray_intersects_triangle(from, Vector3(0, 0, 1), tr[0], tr[1], tr[2])
			if rh == null:      # (it only counts a triangle seen from its front)
				rh = Geometry3D.ray_intersects_triangle(from, Vector3(0, 0, 1), tr[0], tr[2], tr[1])
			if rh != null:
				zb = minf(zb, (rh as Vector3).z)
		return zb if zb < INF else fallback
	# (collected in a plain Array: a lambda gets its own copy of packed arrays)
	var eye_tris: Array = []
	var emit := func(p0: Vector3, p1: Vector3, p2: Vector3, col: int) -> void:
		eye_tris.append([p0, p1, p2, col])
	var ew := 0.0135 if sex != "k" else 0.0125
	var eh := 0.0052 if sex != "k" else 0.0058
	# The iris and pupil on the front of each eyeball (the eyeball itself is the
	# white): flat discs a hair in front of the ball, so they turn with the head
	# and sit inside the lids, seen from any side.
	var eye_front := {}
	for t in range(0, ii.size(), 3):
		if rg.size() > t / 3 and rg[t / 3] == 1:
			for q in 3:
				var pe: Vector3 = pts[ii[t + q]]
				var kk := 0 if pe.x < 0.0 else 1
				eye_front[kk] = minf(float(eye_front.get(kk, INF)), pe.z)
	for ec in [eye_l, eye_r]:
		var kk2 := 0 if ec.x < 0.0 else 1
		var fz: float = float(eye_front.get(kk2, ec.z))
		var ir := 0.0058 if sex != "k" else 0.0062
		var ic := Vector3(ec.x, ec.y, fz - 0.0004)
		for k in 16:
			var a0 := TAU * k / 16.0
			var a1 := TAU * (k + 1) / 16.0
			emit.call(ic, ic + Vector3(cos(a0), sin(a0), 0.0012) * ir, ic + Vector3(cos(a1), sin(a1), 0.0012) * ir, 3)   # iris
		var pc := ic + Vector3(0, 0, -0.0003)
		var sh := pc + Vector3(0.0018, 0.0018, -0.0003)
		for k in 6:
			var a0 := TAU * k / 6.0
			var a1 := TAU * (k + 1) / 6.0
			emit.call(sh, sh + Vector3(cos(a0), sin(a0), 0) * 0.0011, sh + Vector3(cos(a1), sin(a1), 0) * 0.0011, 1)   # shine
	# Eyebrows (hair colour) above each eye, following the brow's own curve:
	# fuller and straighter for men, finer and more arched for women.
	var bt := 0.0046 if sex == "m" else (0.0030 if sex == "f" else 0.0034)
	var arch := 0.0020 if sex == "m" else 0.0036
	for ec in [eye_l, eye_r]:
		var side: float = signf(ec.x)
		var pts_b: Array = []
		for k in 9:
			var u := k / 8.0                           # 0 inner end .. 1 outer end
			var x: float = ec.x + side * (-ew * 0.95 + u * ew * 2.05)
			var y: float = ec.y + eh + 0.0062 + sin(u * PI * 0.85) * arch - u * 0.0008
			var th: float = bt * (1.0 - 0.45 * u)       # thinning towards the tail
			var zb: float = skin_z.call(x, y + th * 0.5, ec.z) - 0.0009
			pts_b.append([Vector3(x, y, zb), Vector3(x, y + th, zb)])
		for k in 8:
			var a0: Array = pts_b[k]
			var a1: Array = pts_b[k + 1]
			# (two-sided: the strip runs the other way on the other eye)
			emit.call(a0[0], a0[1], a1[1], 2)
			emit.call(a0[0], a1[1], a1[0], 2)
			emit.call(a0[0], a1[1], a0[1], 2)
			emit.call(a0[0], a1[0], a1[1], 2)
	for et in eye_tris:
		for v in [et[0], et[1], et[2]]:      # (wound to face forward, out of the face)
			OV.append(v)
			ON.append(Vector3(0, 0.15, -1).normalized())
			OS_.append(int(et[3]))
			OB.append_array([hi, 0, 0, 0])
			OW.append_array([1.0, 0.0, 0.0, 0.0])
	# A styled haircut: its own mesh on the head (the body's hair is left out).
	if not bald and hmesh != "" and hmesh != "buzz" and D.has("hair") and D.hair[sex].has(hmesh):
		var hm: Dictionary = D.hair[sex][hmesh]
		var hv: PackedVector3Array = hm.v
		var hi2: PackedInt32Array = hm.i
		var off_h: Vector3 = Vector3.ZERO
		var big := 1.22 if hstyle == 10 else 1.0      # big afro
		var hc: Vector3 = Vector3(0, gr["head"].y + float(bd.get("top_y", 0.3)) - 0.12, 0)
		for t2 in range(0, hi2.size(), 3):
			var pa: Vector3 = hc + (hv[hi2[t2]] - hc) * big + off_h
			# (these hair files wind their faces the other way round from the bodies)
			var pb2: Vector3 = hc + (hv[hi2[t2 + 1]] - hc) * big + off_h
			var pc: Vector3 = hc + (hv[hi2[t2 + 2]] - hc) * big + off_h
			var hn := (pb2 - pa).cross(pc - pa) * -1.0
			if hn.length_squared() < 1e-14:
				continue
			hn = hn.normalized()
			for v in [pa, pb2, pc]:
				OV.append(v)
				ON.append(hn)
				OS_.append(2)
				OB.append_array([hi, 0, 0, 0])
				OW.append_array([1.0, 0.0, 0.0, 0.0])
	# Clothes are a layer of their own: every clothing-coloured face gets a copy a
	# few millimetres out along the body, so clothes sit on the skin with a little
	# thickness at the hems instead of looking painted into it.
	if bd.has("rest"):
		var nv0 := OV.size()
		for t in range(0, nv0 - 2, 3):
			if OS_[t] < 6 or OS_[t + 1] < 6 or OS_[t + 2] < 6:
				continue
			for q in 3:
				OV.append(OV[t + q] + ON[t + q] * CLOTH_LIFT)
				ON.append(ON[t + q])
				OS_.append(OS_[t + q])
				for k in 4:
					OB.append(OB[(t + q) * 4 + k])
					OW.append(OW[(t + q) * 4 + k])
	# Points of the body by their main bone, for putting details on its surface.
	var surf: Array = []
	for i in pts.size():
		var bmax := 0
		var wm := -1.0
		for q in 4:
			if ww[i * 4 + q] > wm:
				wm = ww[i * 4 + q]
				bmax = jj[i * 4 + q]
		surf.append([bmax, pts[i]])
	var entry := {"v": OV, "n": ON, "b": OB, "w": OW, "s": OS_, "surf": surf}
	_shape_lock.lock()
	if _shape_cache.size() > SHAPE_CACHE_MAX:
		_shape_cache.clear()
	_shape_cache[skey] = entry
	_shape_lock.unlock()
	_emit_cached(mb, entry, pal)
	return surf


static var _shape_cache := {}
# How many built people are kept ready. A real body is about 3-5 MB built, so
# the old limit (400 meshes, and no limit at all on the skin data) could grow
# past a phone's memory over a long session; people already on screen keep
# their own mesh when the cache is emptied.
const MESH_CACHE_MAX := 90
const SHAPE_CACHE_MAX := 48


static func _cache_room() -> void:
	if _mesh_cache.size() >= MESH_CACHE_MAX or _skin_cache.size() >= MESH_CACHE_MAX + 20:
		_mesh_cache.clear()
		_skin_cache.clear()


static func _emit_cached(mb, e: Dictionary, pal: Array) -> void:
	var lin: Array = []
	for c in pal:
		lin.append((c as Color).srgb_to_linear())
	var S: PackedInt32Array = e.s
	mb.verts.append_array(e.v)
	mb.norms.append_array(e.n)
	mb.bones.append_array(e.b)
	mb.weights.append_array(e.w)
	for k in S.size():
		mb.cols.append(lin[S[k]])


# Front (or back) of the body at x, y near a bone; null if nothing is there.
static func _surface_z(surf: Array, bi: int, at: Vector3, front: bool):
	for r in [0.035, 0.07]:
		var best = null
		for e in surf:
			if e[0] != bi:
				continue
			var p: Vector3 = e[1]
			if absf(p.x - at.x) < r and absf(p.y - at.y) < r:
				if best == null or (p.z < best if front else p.z > best):
					best = p.z
		if best != null:
			return best
	return null


# Details made for the box people, put on the real body's surface: a backpack
# against the back ("z+": one shift for all its parts), side stripes and earrings
# against the side ("x": stripes in short pieces, so they follow the leg's taper).
func _snap_details(mb, surf: Array, snaps: Array, gr: Dictionary) -> void:
	var zshift = null
	for sn in snaps:
		var b: String = sn[1]
		var c: Vector3 = sn[2]
		var sz: Vector3 = sn[3]
		var at: Vector3 = gr[b] + c
		mb.bone = _idx[b]
		if sn[0] == "z+":
			if zshift == null:
				var back := -INF
				for e in surf:
					var p: Vector3 = e[1]
					if absf(p.x - at.x) < sz.x * 0.4 and absf(p.y - at.y) < sz.y * 0.45:
						back = maxf(back, p.z)
				zshift = 0.0 if back == -INF else (back + sz.z * 0.5 - 0.006) - at.z
			at.z += float(zshift)
			mb.add_rbox(at, sz, sn[4], Basis.IDENTITY, minf(sz.x, minf(sz.y, sz.z)) * 0.3)
			continue
		var bi: int = _idx[b]
		var sg := signf(at.x)
		var n := maxi(1, int(ceil(sz.y / 0.04)))
		var h := sz.y / n
		var sides: Array = []
		if b == "head":
			# an earring: hang it from the lobe (the outermost skin point near it)
			var best := Vector3.ZERO
			var bx := -1.0
			for e in surf:
				if e[0] != bi:
					continue
				var p: Vector3 = e[1]
				if signf(p.x) == sg and absf(p.y - at.y) < 0.035 and absf(p.z - at.z) < 0.035 and absf(p.x) > bx:
					bx = absf(p.x)
					best = p
			if bx > 0.0:
				mb.add_box(Vector3(sg * (bx + sz.x * 0.5 - 0.004), best.y - sz.y * 0.5 + 0.006, best.z), sz, sn[4])
			continue
		for k in n:
			var y := at.y - sz.y * 0.5 + h * (k + 0.5)
			var side := -1.0
			for e in surf:
				if e[0] != bi and not (b.begins_with("th_") and e[0] == _idx["hips"]):
					continue
				var p: Vector3 = e[1]
				if signf(p.x) == sg and absf(p.y - y) < maxf(h, 0.03) and absf(p.z - at.z) < 0.05:
					side = maxf(side, absf(p.x))
			sides.append(side)
		# a piece that found only inner points (well inside the others) counts as missing
		var srt: Array = sides.filter(func(v): return v > 0.0)
		srt.sort()
		if not srt.is_empty():
			var med: float = srt[srt.size() / 2]
			for k in n:
				if sides[k] > 0.0 and sides[k] < med * 0.8:
					sides[k] = -1.0
		# fill pieces with no body points from their neighbours (so the stripe runs on)
		var any_found := false
		for v in sides:
			any_found = any_found or v > 0.0
		if not any_found:
			continue
		for k in n:
			if sides[k] <= 0.0:
				var lo := -1.0
				var hi := -1.0
				for d in range(1, n):
					if lo <= 0.0 and k - d >= 0 and sides[k - d] > 0.0:
						lo = sides[k - d]
					if hi <= 0.0 and k + d < n and sides[k + d] > 0.0:
						hi = sides[k + d]
				sides[k] = (lo + hi) * 0.5 if lo > 0.0 and hi > 0.0 else maxf(lo, hi)
		for k in n:
			var y2 := at.y - sz.y * 0.5 + h * (k + 0.5)
			var pc := Vector3(sg * (float(sides[k]) + sz.x * 0.5 + 0.0015), y2, at.z)
			mb.add_box(pc, Vector3(sz.x, h + 0.002, sz.z), sn[4])


# Inners on the real bodies: where the swimwear is, from the body's own shape.
# kind: "bikini" (cups, band, straps + briefs), "hw" (high-waisted briefs),
# "one" (one-piece), "" (bottoms only: briefs for her, trunks for him).
static func _swim_fields(pts: PackedVector3Array, kind: String, sex: String, gr: Dictionary, neck_y: float) -> Dictionary:
	var hy: float = gr["hips"].y
	var f := {"kind": kind, "sex": sex, "hy": hy, "neck": neck_y}
	# The middle of the body front to back at chest height.
	var zs: Array = []
	for p in pts:
		if absf(p.y - (neck_y - 0.2)) < 0.03 and absf(p.x) < 0.12:
			zs.append(p.z)
	zs.sort()
	f["zc"] = (zs[0] + zs[zs.size() - 1]) * 0.5 if zs.size() > 0 else 0.0
	if sex == "f":
		# bust points: the most forward point on each side of the chest
		var ax := 0.0
		var ay := 0.0
		for sg in [-1.0, 1.0]:
			var best := Vector3(0, 0, 1.0)
			for p in pts:
				if p.x * sg > 0.04 and absf(p.x) < 0.16 and p.y < neck_y - 0.08 and p.y > neck_y - 0.32 and p.z < best.z:
					best = p
			ax += absf(best.x) * 0.5
			ay += best.y * 0.5
		f["cx"] = ax
		f["cy"] = ay
	# the crotch: the lowest point of the body between the legs
	var crotch := hy - 0.15
	var cmin := INF
	for p in pts:
		if absf(p.x) < 0.015 and p.y > 0.5 and p.y < hy + 0.1:
			cmin = minf(cmin, p.y)
	if cmin < INF:
		crotch = cmin
	f["crotch"] = crotch
	var hw := kind == "hw"
	if kind == "string" or kind == "stick":
		f["yw"] = crotch + 0.11
		return f
	if sex == "f":
		f["yw"] = crotch + (0.215 if hw else 0.14)
	else:
		f["yw"] = crotch + 0.245
	return f


static func _swim_f(f: Dictionary, p: Vector3, zone: int, trim := false) -> float:
	var ax := absf(p.x)
	var y := p.y
	var hy: float = f.hy
	if f.kind == "string":
		return _string_f(f, p, zone, trim)
	if f.kind == "stick":
		return _stick_f(f, p, zone, trim)
	var bottom := 0.0
	var cr: float = f.crotch
	if f.sex == "f":
		# leg openings rise from the crotch to the hips
		var yb := cr - 0.008 + 0.9 * maxf(ax - 0.035, 0.0)
		bottom = minf(float(f.yw) - y, y - yb)
	else:
		bottom = minf(float(f.yw) - y, y - (cr - 0.07))      # short swim trunks
	if zone == 2:
		return bottom
	if f.sex != "f":
		return bottom
	var cx: float = f.cx
	var cy: float = f.cy
	var front: float = float(f.zc) - p.z
	var cups := minf((1.0 - pow((ax - cx) / 0.072, 2.0) - pow((y - cy) / 0.066, 2.0)) * 0.05, front - 0.004)
	var gore := minf(minf(0.026 - ax, 0.028 - absf(y - (cy - 0.018))), front)
	var band := 0.022 - absf(y - (cy - 0.06))
	var strap := minf(minf(0.012 - absf(ax - cx * 0.96), y - cy), float(f.neck) + 0.03 - y)
	var top := maxf(maxf(cups, gore), maxf(band, strap))
	if f.kind == "one":
		# one-piece: everything from the leg openings up to under the bust, plus the top
		var yb := cr - 0.008 + 0.9 * maxf(ax - 0.035, 0.0)
		top = maxf(top, minf(y - yb, cy - 0.04 - y + (0.03 if front > 0.0 else 0.0)))
	return top


# A triangle (corners [pos, {bone: weight}]) into four.
static func _subdiv(tri: Array) -> Array:
	if tri.size() != 3:
		return [tri]
	var mid := func(p, q) -> Array:
		var wd := {}
		for k in p[1]:
			wd[k] = float(p[1][k]) * 0.5
		for k in q[1]:
			wd[k] = float(wd.get(k, 0.0)) + float(q[1][k]) * 0.5
		return [(p[0] + q[0]) * 0.5, wd]
	var ab = mid.call(tri[0], tri[1])
	var bc = mid.call(tri[1], tri[2])
	var ca = mid.call(tri[2], tri[0])
	return [[tri[0], ab, ca], [ab, tri[1], bc], [ca, bc, tri[2]], [ab, bc, ca]]


# The Needleworks string bikini: triangle cups with a trim, a halter string to the
# neck, a string round the back, a small front and back panel with side strings.
# trim = true: only the strings and the trims.
static func _string_f(f: Dictionary, p: Vector3, zone: int, trim: bool) -> float:
	var ax := absf(p.x)
	var y := p.y
	var w := 0.0055           # half a string's width
	if zone == 2:
		var cr: float = f.crotch
		var panel := minf(cr + 0.085 - y, y - (cr - 0.005 + 1.1 * maxf(ax - 0.025, 0.0)))
		var side := w - absf(y - (cr + 0.08))
		if trim:
			return maxf(side, minf(panel, 0.0055 - panel))
		return maxf(panel, side)
	var cx: float = f.cx
	var cy: float = f.cy
	var front: float = float(f.zc) - p.z
	var y0 := cy - 0.048
	var y1 := cy + 0.075
	var t := clampf((y - y0) / (y1 - y0), 0.0, 1.0)
	var half := 0.058 * (1.0 - t) + 0.004
	var xc := cx + 0.004 - 0.012 * t
	var tri := minf(minf(half - absf(ax - xc), y - y0), minf(y1 - y, front - 0.004))
	var neck: float = f.neck
	var s := clampf((y - y1) / maxf(neck - 0.004 - y1, 0.01), 0.0, 1.0)
	var xs := lerpf(xc - 0.004, 0.045, s)
	var halter := minf(w - absf(ax - xs), minf(y - y1 + 0.004, neck - 0.004 - y))
	var back := w - absf(y - (y0 + 0.006))
	if trim:
		return maxf(maxf(halter, back), minf(tri, 0.0055 - tri))
	return maxf(tri, maxf(halter, back))


# The Needleworks stick-on set: two full rounded cups over the bust joined by a
# small clasp at their lower ends (no straps, no back band), and briefs: a full front, a
# thong back. trim = true: the clasp and a thin edge on the cups.
static func _stick_f(f: Dictionary, p: Vector3, zone: int, trim: bool) -> float:
	var ax := absf(p.x)
	var y := p.y
	if zone == 2:
		var cr: float = f.crotch
		var top := cr + 0.095 - y
		var leg := y - (cr - 0.006 + 0.95 * maxf(ax - 0.03, 0.0))
		var front := minf(top, leg)
		# behind: a waist band, then narrowing to a thin strip down the middle
		var behind: float = p.z - float(f.zc)
		var band := minf(top, y - (cr + 0.081))
		var t := clampf((cr + 0.081 - y) / 0.09, 0.0, 1.0)
		var strip := minf(lerpf(0.06, 0.006, t) - ax, minf(top, y - cr + 0.02))
		var back := maxf(band, strip)
		var v := front if behind < -0.02 else (back if behind > 0.02 else maxf(front, back))
		if trim:
			return minf(v, minf(0.006 - top, 1.0)) if v > 0.0 else v
		return v
	var cx: float = f.cx
	var cy: float = f.cy
	var fr: float = float(f.zc) - p.z
	var dx := (ax - cx) / 0.068
	var dy := (y - (cy - 0.004)) / (0.058 if y < cy else 0.064)
	var cup := minf((1.0 - sqrt(dx * dx + dy * dy)) * 0.06, fr + 0.015)
	var clasp := minf(0.008 - absf(y - (cy - 0.047)), minf(cx - ax, fr - 0.01))
	if trim:
		return maxf(clasp, minf(cup, 0.004 - cup))
	return maxf(cup, clasp)


# Splits a polygon (corners [pos, {bone: weight}]) where f changes sign: [inside, outside].
static func _split_fn(poly: Array, f: Callable) -> Array:
	var ins: Array = []
	var outs: Array = []
	for i in poly.size():
		var p = poly[i]
		var q = poly[(i + 1) % poly.size()]
		var fp: float = f.call(p[0])
		var fq: float = f.call(q[0])
		var pa := fp > 0.0
		(ins if pa else outs).append(p)
		if pa != (fq > 0.0):
			var u: float = fp / (fp - fq)
			var wd := {}
			for k in p[1]:
				wd[k] = float(p[1][k]) * (1.0 - u)
			for k in q[1]:
				wd[k] = float(wd.get(k, 0.0)) + float(q[1][k]) * u
			var m := [p[0].lerp(q[0], u), wd]
			ins.append(m)
			outs.append(m)
	return _parts([ins, outs])


# Same as _split_y, across x.
static func _split_x(poly: Array, x: float) -> Array:
	var sw: Array = []
	for p in poly:
		sw.append([Vector3(p[0].y, p[0].x, p[0].z), p[1]])
	var out: Array = []
	for part in _split_y(sw, x):
		var back: Array = []
		for p in part:
			back.append([Vector3(p[0].y, p[0].x, p[0].z), p[1]])
		out.append(back)
	return out


# The parts of a cut that are real polygons. An empty side must not be kept:
# every later cut would split it again, doubling the pieces each time, and a
# look with many colour areas never finished building (the game froze while
# memory ran out; seen in the story test, 2026-12-25).
static func _parts(ps: Array) -> Array:
	var out: Array = []
	for p in ps:
		if p.size() >= 3:
			out.append(p)
	return out


# Cuts a polygon (corners [pos, {bone: weight}]) at height y into the parts below and above.
static func _split_y(poly: Array, y: float) -> Array:
	var below: Array = []
	var above: Array = []
	for i in poly.size():
		var p = poly[i]
		var q = poly[(i + 1) % poly.size()]
		var pa: bool = p[0].y >= y
		(above if pa else below).append(p)
		var qa: bool = q[0].y >= y
		if pa != qa:
			var f: float = (y - p[0].y) / (q[0].y - p[0].y)
			var wd := {}
			for k in p[1]:
				wd[k] = float(p[1][k]) * (1.0 - f)
			for k in q[1]:
				wd[k] = float(wd.get(k, 0.0)) + float(q[1][k]) * f
			var m := [p[0].lerp(q[0], f), wd]
			below.append(m)
			above.append(m)
	return _parts([below, above])


# Colour of the body at a point owned by a bone. Past the top of a limb's bands the
# colour comes from the bone above (the top of the thigh wears the shorts, not bare
# skin); below the hips' bands from the thigh on that side.
# Barycentric weights of p in the triangle a, b, c.
static func _bary(p: Vector3, a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	var v0 := b - a
	var v1 := c - a
	var v2 := p - a
	var d00 := v0.dot(v0)
	var d01 := v0.dot(v1)
	var d11 := v1.dot(v1)
	var d20 := v2.dot(v0)
	var d21 := v2.dot(v1)
	var den := d00 * d11 - d01 * d01
	if absf(den) < 1e-14:
		return Vector3(1, 0, 0)
	var v := (d11 * d20 - d01 * d21) / den
	var w := (d00 * d21 - d01 * d20) / den
	return Vector3(1.0 - v - w, v, w)


static func _paint_at(by_bone: Dictionary, bname: String, at: Vector3, skin: Color, gr: Dictionary, sex := "m") -> int:
	var list: Array = by_bone.get(bname, [])
	var loc: Vector3 = at - gr[bname]
	var top := -INF
	var bot := INF
	for w in list:
		if absf(w[1].x) < 0.03:
			top = maxf(top, w[1].y + w[2].y * 0.5)
			bot = minf(bot, w[1].y - w[2].y * 0.5)
	var up: String = UP_OF.get(_bkind(bname), "")
	if up != "" and loc.y > top + 0.005 and top > -INF:
		var pb: String = up if not up.length() == 2 else up + bname.right(2)
		if by_bone.has(pb):
			return _paint(by_bone[pb], at - gr[pb])
	var down: String = DOWN_OF.get(_bkind(bname), "")
	if down != "" and loc.y < bot - 0.005 and bot < INF:
		var db: String = down + bname.right(2)
		if by_bone.has(db):
			var dl: Vector3 = at - gr[db]
			for w in by_bone[db]:
				if absf(w[1].x) < 0.03 and dl.y <= w[1].y + w[2].y * 0.5 + 0.005:
					return _paint(by_bone[db], dl)
	if bname == "torso" and loc.y < bot - 0.005 and bot < INF:
		var tb := "th_l" if loc.x < 0.0 else "th_r"
		if by_bone.has(tb):
			return _paint(by_bone[tb], at - gr[tb])
	return _paint(list, loc)


# Colour at a point on a bone: a shoulder cap that holds it, else the outermost band
# (box) at its height, else the nearest band, else skin.
static func _paint(list: Array, p: Vector3) -> int:
	var pick = null
	var near = null
	var nd := INF
	for w in list:
		var c: Vector3 = w[1]
		var s: Vector3 = w[2]
		var dy := absf(p.y - c.y) - s.y * 0.5
		if absf(c.x) > 0.03:
			if dy <= 0.005 and absf(p.x - c.x) <= s.x * 0.5:
				return w[4]
			continue
		if dy <= 0.005:
			if pick == null or s.x + s.z >= pick[2].x + pick[2].z:
				pick = w
		elif dy < nd:
			nd = dy
			near = w
	if pick != null:
		return pick[4]
	if near != null:
		return near[4]
	return 0


# One Untitled Needleworks piece (Vikas's drawing as the cloth) + its tiny patch.
func _wear(id: String, colour: int, w: float, global_rest: Dictionary, clip := 99.0) -> void:
	var m := Garment.mesh(id, w)
	if m == null:
		return
	var gi := MeshInstance3D.new()
	gi.mesh = m
	gi.material_override = Garment.material(id, colour, clip)
	skel.add_child(gi)
	gi.skeleton = NodePath("..")
	var lg := Garment.logo(id)
	if lg.size() >= 5:
		var at := BoneAttachment3D.new()
		at.bone_name = lg[4]
		skel.add_child(at)
		var q = preload("res://scripts/logo.gd").quad(preload("res://scripts/logo.gd").UN_PATCH, 0.045)
		var at_p := Vector3(float(lg[0]) * w, float(lg[1]), float(lg[2]))
		if MB.shape > 0:
			var bdx: Dictionary = body_data().get("f" if id.begins_with("f_") else "m", {})
			if bdx.has("rest") and String(lg[4]) in ["chest", "spine", "hips"]:
				# the plan was made on the box torso: onto this narrower, real one
				at_p.x *= 0.62
				at_p.y = torso_y(at_p.y, "f" if id.begins_with("f_") else "m", global_rest["head"].y)
			elif id.begins_with("f_") and String(lg[4]) in ["chest", "spine", "hips"]:
				at_p.y = f_torso_y(at_p.y)
			# (the cloth is drawn its layer bias nearer the eye, so the patch goes that much further out)
			at_p = _on_cloth(m, at_p, String(lg[3]), float(Garment.BIAS.get(Garment.slot(id), 0.01)) + 0.004)
		q.position = at_p - global_rest[lg[4]]
		q.rotation.y = {"-z": PI, "+z": 0.0, "-x": -PI * 0.5, "+x": PI * 0.5}.get(lg[3], 0.0)
		at.add_child(q)


# Medium+: the spot on the cloth's outside nearest to a patch's planned spot
# (the plan was made for the box body), a hair in front of it.
static func _on_cloth(m: Mesh, p: Vector3, facing: String, lift := 0.004) -> Vector3:
	if m == null or m.get_surface_count() == 0:
		return p
	var vs: PackedVector3Array = m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var ax := 2 if facing.ends_with("z") else 0
	var sgn := -1.0 if facing.begins_with("-") else 1.0
	var best := -INF
	var found := false
	var out := p
	for r in [0.025, 0.05]:
		for v in vs:
			var d: Vector3 = v - p
			d[ax] = 0.0
			if d.length() > r:
				continue
			var depth: float = v[ax] * sgn
			if depth > best:
				best = depth
				out = v
				found = true
		if found:
			break
	if not found:
		return p
	var res := Vector3(p)
	res[ax] = out[ax] + sgn * lift
	return res


# Untitled Needleworks: the real leather patch picture (never a coloured box)
# on the chest, the back of the collar and the jeans' back pocket.
func _un_patches(look: Dictionary) -> void:
	var L = preload("res://scripts/logo.gd")
	var female: bool = look.get("female", false)
	var bottom: int = look.get("bottom", 0)
	var w: float = look.get("width", 1.0)
	var spots := [["chest", Vector3(-0.1, 0.27 if female else 0.22, -0.187 if female else -0.147), PI, 0.07],
		["chest", Vector3(0.0, 0.31, 0.146), 0.0, 0.05]]
	if bottom in [0, 1, 3, 6] and int(look.get("top", 0)) not in [7, 8, 15, 16]:
		spots.append(["hips", Vector3(0.08 * w, 0.03, 0.129), 0.0, 0.06])
	for sp in spots:
		var at := BoneAttachment3D.new()
		at.bone_name = sp[0]
		skel.add_child(at)
		var q = L.quad(L.UN_PATCH, sp[3])
		q.position = sp[1]
		q.rotation.y = sp[2]
		at.add_child(q)


# Background building: on Medium+ a new look takes tens of ms to shape, so warm()
# builds it on a worker thread; finished meshes are picked up by flush_warm() on the
# main thread. build() waits for a look that is already on its way.
static var _pending := {}         # key -> task id
static var _done: Array = []      # [key, mesh, skin] from workers
static var _done_lock := Mutex.new()
static var _shape_lock := Mutex.new()


static func warm_async(look: Dictionary) -> void:
	if MB.shape == 0:
		warm(look)
		return
	var key := var_to_str(look) + str(MB.shape)
	if (_mesh_cache.has(key) and _skin_cache.has(key)) or _pending.has(key):
		return
	body_data()
	MB.vc_material()      # shared material made on the main thread
	var lk := look.duplicate(true)
	_pending[key] = WorkerThreadPool.add_task(func(): _warm_task(key, lk), false, "humanoid look")


static func _warm_task(key: String, look: Dictionary) -> void:
	var h = load("res://scripts/humanoid.gd").new()
	var global_rest := {}
	var i := 0
	var rt := rest_for(look)
	for b in BONES:
		h._idx[b[0]] = i
		global_rest[b[0]] = (global_rest[b[1]] if b[1] != "" else Vector3.ZERO) + rt[b[0]]
		i += 1
	h._build_mesh(look, global_rest, true)
	var shape = h._last_mb
	var sk: Dictionary = h._last_skin
	h.free()
	_done_lock.lock()
	_done.append([key, shape, sk])
	_done_lock.unlock()


# True when this look's mesh is built (spawning it costs nothing).
static func is_ready(look: Dictionary) -> bool:
	if MB.shape == 0:
		return true
	return _mesh_cache.has(var_to_str(look) + str(MB.shape))


# Main thread: take in finished background looks.
static func flush_warm() -> void:
	_done_lock.lock()
	if _done.is_empty():
		_done_lock.unlock()
		return
	var got := _done.duplicate()
	_done.clear()
	_done_lock.unlock()
	for d in got:
		_cache_room()
		_mesh_cache[d[0]] = d[1].build(MB.vc_material())
		_skin_cache[d[0]] = d[2]
		if _pending.has(d[0]):
			WorkerThreadPool.wait_for_task_completion(_pending[d[0]])
			_pending.erase(d[0])


# Before quitting: let every background look finish, so no worker is left using
# the shared caches and locks while the game shuts down.
static func wait_all() -> void:
	for k in _pending.keys():
		WorkerThreadPool.wait_for_task_completion(_pending[k])
	_pending.clear()
	flush_warm()


# A look still being built in the background: wait for it rather than build twice.
static func _await(key: String) -> void:
	if _pending.has(key):
		WorkerThreadPool.wait_for_task_completion(_pending[key])
		_pending.erase(key)
		flush_warm()


# Builds and caches the body mesh for a look ahead of time (no scene needed),
# so the first person seen with that look spawns without a hitch.
static func warm(look: Dictionary) -> void:
	var key := var_to_str(look) + str(MB.shape)
	_await(key)
	if _mesh_cache.has(key) and _skin_cache.has(key):
		return
	var h = load("res://scripts/humanoid.gd").new()
	var global_rest := {}
	var i := 0
	var rt := rest_for(look)
	for b in BONES:
		h._idx[b[0]] = i
		global_rest[b[0]] = (global_rest[b[1]] if b[1] != "" else Vector3.ZERO) + rt[b[0]]
		i += 1
	_cache_room()
	_mesh_cache[key] = h._build_mesh(look, global_rest)
	_skin_cache[key] = h._last_skin
	h.free()


var _cull := PackedInt32Array()     # body faces left out (under Needleworks cloth)
var _bump := 0.0                    # Medium+: pregnancy stage 0..1 shaping her belly


var _last_mb = null      # background build: the finished shape, made into a mesh on the main thread


# defer: background thread. Graphics resources must only be made on the main
# thread (on phones the renderer's own data was corrupted when a worker made
# meshes, and the game crashed); the shape is kept in _last_mb instead.
func _build_mesh(look: Dictionary, global_rest: Dictionary, defer := false) -> ArrayMesh:
	_cull = look.get("_cull", PackedInt32Array())
	var skin: Color = look.get("skin", Color("d9a77e"))
	var shirt: Color = look.get("shirt", Color("2f6db5"))
	var pants: Color = look.get("pants", Color("2c3240"))
	var shoes: Color = look.get("shoes", Color("1a1a1a"))
	var hair: Color = look.get("hair", Color("2a1b10"))
	var hair_style: int = look.get("hair_style", 0)
	var w: float = look.get("width", 1.0)

	var mb := MB.new()
	var sex := body_key(look)
	# Every box on a bone that can carry a tattoo, so a tattoo shows exactly
	# where the outside of the body is skin (straps, bands, sleeves cover it).
	var rec: Array = []
	var wraps: Array = []       # Medium+: boxes that become colours on the one joined body
	var decals: Array = []      # Medium+: flat details on the front/back, moved onto the body
	var prints: Array = []      # Medium+: thin front/back details painted onto the body
	var skip := [false]         # Medium+: the real body brings its own face and hair
	var snaps: Array = []       # Medium+: details moved onto the real body's surface (packs, side stripes, earrings)
	var box := func(bname: String, center: Vector3, size: Vector3, col: Color) -> void:
		if bname in TATTOO_BONES:
			rec.append([bname, center, size, col])
		mb.bone = _idx[bname]
		# Medium graphics and up: body parts have softened edges (same size,
		# so clothes and tattoos fit as before); small details stay crisp.
		var mn: float = minf(size.x, minf(size.y, size.z))
		if MB.shape > 0:
			if skip[0]:
				return
			if bname == "head" and not (size.y >= 0.25 and size.z >= 0.25 and size.x <= 0.3) and not (size.y < 0.1 and center.y < 0.06 and size.x < 0.14):
				# Hats were sized for the big box head: on the real (smaller) head they
				# are scaled to its width and pulled down over the crown, not left
				# floating above it.
				var hat_box: bool = (center.y - size.y * 0.5 > 0.28 or size.x > 0.33) and body_data().get(sex, {}).has("ear_x")
				if hat_box:
					var k: float = clampf((2.0 * float(body_data()[sex].ear_x) + 0.045) / 0.30, 0.5, 1.0)
					var kb: float = (k + 1.0) * 0.5 if size.y <= 0.035 else k      # brims a little wider
					center.x *= kb
					size.x *= kb
					if center.z > -0.1:
						center.z *= kb
						size.z *= kb * 1.08
					else:
						# a cap's peak: out from the front of the crown, touching it
						size.z *= k
						center.z = -0.155 * k * 1.08 - size.z * 0.5 + 0.015
					var z0: float = center.z
					center.z = 0.0
					center = _on_head(sex, center, size)
					center.z = z0
					if size.y >= 0.3:
						# a full helmet: round the whole head, its top just above the head's
						center.y = float(body_data()[sex].top_y) + 0.025 - size.y * 0.5
					else:
						center.y -= 0.05        # over the crown, not perched on it
					mb.bone = _idx[bname]
					mb.add_rbox(global_rest[bname] + center, size, col, Basis.IDENTITY, minf(size.x, minf(size.y, size.z)) * 0.3)
					return
				center = _on_head(sex, center, size)
				if absf(center.x) > 0.05 and maxf(size.x, maxf(size.y, size.z)) < 0.06 and center.z > -0.09:
					snaps.append(["x", bname, center, size, col])    # earrings: on the ear lobe
					return
				if center.z < -0.09 and size.z <= 0.08:
					decals.append([bname, center, size, col])     # beards, glasses: onto the face
					return
				mb.bone = _idx[bname]
				if minf(size.x, minf(size.y, size.z)) >= 0.06:
					mb.add_rbox(global_rest[bname] + center, size, col, Basis.IDENTITY, minf(size.x, minf(size.y, size.z)) * 0.15)
				else:
					mb.add_box(global_rest[bname] + center, size, col)
				return
			if bname == "chest" and center.z >= 0.18:
				snaps.append(["z+", bname, center, size, col])      # a backpack: against the back
				return
			if bname.begins_with("th_") and size.x <= 0.015 and absf(center.x) >= 0.08:
				snaps.append(["x", bname, center, size, col])       # side stripes down the leg
				return
			if bname == "chest" and absf(center.x) >= 0.15 and size.x <= 0.08 and size.z >= 0.2 and size.y >= 0.12 and global_rest.has("ua_r"):
				# a drape over the shoulder (saree): the box people's shoulders sat much
				# higher above the chest bone; put it at the real shoulder, on its side
				var ua: String = "ua_r" if center.x > 0.0 else "ua_l"
				var cy: float = global_rest[ua].y - global_rest["chest"].y - 0.02
				snaps.append(["x", bname, Vector3(center.x, cy, center.z * 0.7), Vector3(size.x * 0.6, size.y, size.z * 0.72), col])
				return
			if bname == "chest" and center.y > 0.3 and center.z >= 0.12 and size.y >= 0.14 and size.z >= 0.08 and global_rest.has("head"):
				# a hoodie's hood, made for the box neck: on the real body it lies
				# folded at the nape, touching the back of the neck
				var hood_y: float = global_rest["head"].y - global_rest["chest"].y - 0.105
				mb.bone = _idx[bname]
				mb.add_rbox(global_rest[bname] + Vector3(0, hood_y, 0.072), Vector3(0.19, 0.1, 0.075), col, Basis.IDENTITY, 0.03)
				return
			if bname == "chest" and sex == "f" and center.z < -0.1 and absf(center.x) < 0.03 and size.x >= 0.2 and size.z >= 0.04:
				return      # the bust box: her body has its own shape (bands paint it)
			if bname == "chest" and center.y > 0.26 and absf(center.z) >= 0.09 and size.z <= 0.07 and size.y <= 0.06:
				return      # collars: the real body has its own neckline
			if bname in ["chest", "spine", "hips"] and size.z <= 0.035 and absf(center.z) >= 0.09:
				prints.append([bname, center, size, col])     # painted onto the body
				return
			if bname in ["chest", "spine", "hips"] and (size.z <= 0.07 or (bname == "spine" and size.z <= 0.13)) and absf(center.z) >= 0.09 and size.x < 0.45:
				decals.append([bname, center, size, col])     # placed on the body's surface later
				return
			var how := _wrap_kind(bname, center, size, sex)
			if how == 1:
				wraps.append([bname, center, size, col])
				return
			if how == 3:
				return
			if how == 2:
				_skirt(mb, global_rest[bname] + center, size, col)
				# and the body under its top wears the same colour (nothing pokes through)
				var top_y: float = center.y + size.y * 0.5
				wraps.append([bname, Vector3(0, top_y - 0.09, 0), Vector3(size.x, 0.18, size.z), col])
				return
		if MB.shape > 0 and mn >= 0.06:
			var hb: float = mn * 0.5 * (0.42 if bname == "head" and size.y > 0.18 else 0.3)
			mb.add_rbox(global_rest[bname] + center, size, col, Basis.IDENTITY, hb)
		else:
			mb.add_box(global_rest[bname] + center, size, col)

	var female: bool = look.get("female", false)
	# A plain shop-dummy body (design templates): no face, no garment details.
	var mq: bool = look.get("mannequin", false)
	# Clothes: top 0 t-shirt, 1 shirt, 2 hoodie, 3 jacket, 4 suit, 5 kurta, 6 tank top,
	#   7 dress, 8 saree, 9 swimwear, 10 wetsuit, 11 puffer jacket
	# bottom 0 trousers/jeans, 1 shorts, 2 skirt, 3 track pants, 4 dhoti, 5 swim shorts
	var top: int = look.get("top", 3 if look.get("jacket", false) else 0)
	var bottom: int = look.get("bottom", 0)
	# 12 open shirt, 13 Hawaiian shirt, 14 crop top, 15 party dress, 16 jumpsuit,
	# 17 blazer, 18 one-piece swimsuit; bottoms 6 denim shorts, 7 sparkly skirt,
	# 8 board shorts, 9 sarong. pattern: 0 plain, 1 stripes, 2 flowers.
	var pattern: int = look.get("pattern", 0)
	if top == 13:
		pattern = 2
	if top == 18 and not female:
		top = 9
	if top in [14, 15] and not female:
		top = 6 if top == 14 else 1
	# 19 bodycon mini dress, 20 little black dress, 21 one-shoulder gown,
	# 22 backless evening dress, 23 leather jacket, 24 silk blouse, 25 satin slip
	# dress, 26 open-collar tux, 27 knit polo, 28 linen shirt, 29 gym tank,
	# 30 high-waist bikini. Bottoms 10 pencil skirt, 11 leather mini skirt.
	if top in [19, 20, 21, 22, 24, 25, 30, 32, 35, 36] and not female:
		top = {19: 6, 20: 4, 21: 4, 22: 4, 24: 1, 25: 1, 30: 9, 32: 31, 35: 37, 36: 37}[top]
	# Summer sleepwear: 35 cami + short shorts, 36 short nightie, 37 tee + sleep shorts.
	if top == 35:
		bottom = 6
		pants = shirt.darkened(0.15)
	elif top == 37:
		bottom = 1
		pants = shirt.darkened(0.3)
	# Sleepwear: 31 pyjamas, 32 nightgown, 33 sleep tank + shorts, 34 big sleep tee.
	if top == 31:
		bottom = 0
		pants = shirt
	elif top == 33:
		bottom = 1
		pants = shirt.darkened(0.25)
	elif top == 34:
		bottom = 1
		pants = shirt
	var toned: bool = look.get("toned", false)
	var hat: int = look.get("hat", 0)              # 0 none, 1 cap, 2 beanie, 3 sun hat, 4 cowboy, 5 helmet
	var hat_col: Color = look.get("hat_color", Color("c62828"))
	# Facial hair 0 none, 1 stubble, 2 moustache, 3 goatee, 4 short beard, 5 full beard
	var facial: int = look.get("facial", 5 if look.get("beard", false) else 0)
	if female:
		facial = 0
	var glasses: int = look.get("glasses", 0)      # 0 none, 1 sunglasses, 2 glasses
	var shoe: int = look.get("shoe", 0)            # 0 sneakers, 1 boots, 2 sandals, 3 heels, 4 formal
	var acc: Dictionary = look.get("acc", {})      # earrings, necklace, watch, backpack, scarf, gloves, tattoo
	# Natural lips: the skin's own colour, a little rosier and darker (a fixed
	# maroon looked like a gash on light skin and vanished on dark skin).
	var lips: Color = skin.lerp(Color("c4545c") if female else Color("a85a52"), 0.42 if female else 0.3).darkened(0.12)
	if look.get("lips") != null:
		lips = look.get("lips")
	var eyes: Color = look.get("eyes", Color("1a1a1a"))
	var puffy := top in [11]
	var hw_bikini := top == 30
	if top == 30:
		top = 9
	var open_front := top in [12, 13, 28]            # shirt open over the chest
	var j := 1.15 if puffy else (1.06 if top in [2, 3, 4] else 1.0)
	var chest_w := (0.46 if female else 0.52) * w * j * (1.08 if toned and not female else 1.0)
	var hip_w := (0.46 if female else 0.42) * w * (0.94 if toned and not female else 1.0)
	var bare_chest := top == 9 and not female
	var bikini := top == 9 and female           # two-piece swimsuit
	var long_top := top in [5, 7, 8, 15, 19, 20, 21, 22, 25, 32, 34, 36]            # covers the hips / legs
	var top_col: Color = Color("111418") if top == 10 else shirt
	var torso_col: Color = skin if bare_chest or bikini else top_col
	var sleeve_short := top in [0, 6, 7, 9, 12, 13, 14, 15, 18, 19, 20, 21, 22, 24, 25, 27, 28, 29, 32, 33, 34, 35, 36, 37]
	var sleeveless := top in [6, 9, 14, 15, 18, 19, 20, 21, 22, 25, 29, 32, 33, 35, 36] or (top == 7 and female)
	var hip_col: Color = pants
	if top in [8, 10, 16, 18]:
		hip_col = top_col       # (saree: its wrap covers the hips up to the bare midriff)
	elif bottom == 5 or (top == 9 and female):
		hip_col = pants if not (top == 9 and female) or bottom in [6, 8] else top_col
	if top in [16, 21, 22]:
		pants = top_col

	box.call("hips", Vector3(0, 0.02, 0), Vector3(hip_w, 0.2, 0.24), hip_col)
	var mid_col: Color = skin if top == 14 else torso_col
	var waist := (0.36 if female else (0.4 if toned else 0.44)) * w * j
	box.call("spine", Vector3(0, 0.13, 0), Vector3(waist, 0.28, 0.25 * j), mid_col)
	box.call("chest", Vector3(0, 0.15, 0), Vector3(chest_w, 0.32, 0.28 * j), torso_col)
	if female and not look.get("kid", false):
		box.call("chest", Vector3(0, 0.12, -0.15), Vector3(chest_w * 0.72, 0.13, 0.06), top_col)
	# "pregnant": true (= 3) or a stage 1..3 (small, showing, big).
	var pv = look.get("pregnant", false)
	var bump: float = (3.0 if pv else 0.0) if pv is bool else float(pv)
	_bump = 0.0
	if female and bump > 0.0 and MB.shape > 0 and body_data().get("f", {}).has("rest"):
		# Medium+: her own body takes the shape of the bump (see _body), clothes over it
		_bump = clampf(bump / 3.0, 0.0, 1.0)
	elif female and bump > 0.0 and not (top in [9, 18]):
		# Baby bump, under whatever she's wearing; grows with the stage.
		var s3 := clampf(bump / 3.0, 0.0, 1.0)
		var front := -0.125 - 0.085 * s3
		var dep := 0.06 + 0.06 * s3
		box.call("spine", Vector3(0, 0.1, front + dep / 2.0), Vector3(waist * (0.6 + 0.2 * s3), 0.16 + 0.08 * s3, dep), mid_col)
		if s3 > 0.5:
			box.call("spine", Vector3(0, 0.08, front - 0.025 * s3 + 0.025), Vector3(waist * 0.55 * s3, 0.16 * s3, 0.05), mid_col)
	if look.get("towel_wrap", false):
		# Spa towel: wrapped round the hips down to mid-thigh.
		var tw := Color("fafafa")
		box.call("hips", Vector3(0, -0.02, 0), Vector3(hip_w + 0.04, 0.26, 0.29), tw)
		for sx in ["l", "r"]:
			box.call("th_" + sx, Vector3(0, -0.1, 0), Vector3(0.21 * w, 0.22, 0.23), tw)
		box.call("hips", Vector3(0, 0.1, -0.146), Vector3(hip_w * 0.5, 0.03, 0.01), Color("e0e0e0"))
	if look.get("wound", false):
		# Bullet wound high on the left chest, with a little blood round it.
		box.call("chest", Vector3(-0.1, 0.27, -0.142), Vector3(0.05, 0.045, 0.012), Color("8e1b1b"))
		box.call("chest", Vector3(-0.1, 0.27, -0.146), Vector3(0.022, 0.02, 0.012), Color("3e0a0a"))
		box.call("chest", Vector3(-0.085, 0.235, -0.142), Vector3(0.018, 0.04, 0.01), Color("a32020"))
	if look.get("bandage", false):
		# Hospital dressing: a wrap round the chest and one over the left shoulder.
		var bw := Color("f5f5f5")
		box.call("chest", Vector3(0, 0.12, 0), Vector3(chest_w + 0.014, 0.09, 0.28 * j + 0.014), bw)
		box.call("chest", Vector3(-chest_w * 0.28, 0.24, 0), Vector3(0.07, 0.17, 0.28 * j + 0.016), bw)
		box.call("chest", Vector3(-0.1, 0.25, -0.149), Vector3(0.07, 0.07, 0.008), Color("eeeeee"))
		box.call("chest", Vector3(-0.1, 0.25, -0.154), Vector3(0.03, 0.03, 0.004), Color("b71c1c"))
	if (bare_chest or open_front) and MB.shape == 0:
		# A bit of definition: chest line and stomach (the real body has its own).
		var sk2 := skin.darkened(0.1)
		box.call("chest", Vector3(0, 0.1, -0.142), Vector3(0.2 if not open_front else 0.1, 0.012, 0.006), sk2)
		box.call("chest", Vector3(0, 0.2, -0.142), Vector3(0.012, 0.16, 0.006), sk2)
		box.call("spine", Vector3(0, 0.12, -0.127), Vector3(0.012, 0.18, 0.006), sk2)
		box.call("spine", Vector3(0, 0.04, -0.127), Vector3(0.025, 0.025, 0.006), sk2.darkened(0.15))
	if open_front:
		# Skin showing down the open front, the shirt's two front panels either side.
		box.call("chest", Vector3(0, 0.15, -0.141), Vector3(0.13, 0.32, 0.01), skin)
		box.call("spine", Vector3(0, 0.13, -0.126), Vector3(0.13, 0.28, 0.01), skin)
		box.call("chest", Vector3(-0.09, 0.27, -0.146), Vector3(0.07, 0.1, 0.01), shirt.lightened(0.15))
		box.call("chest", Vector3(0.09, 0.27, -0.146), Vector3(0.07, 0.1, 0.01), shirt.lightened(0.15))
	if pattern > 0 and not look.get("_under_un", false) and not bare_chest and not bikini and not (top in [10, 18]):
		var pc: Color = Color("fafafa") if pattern == 1 else (Color("fff176") if shirt.v < 0.6 else Color("1a237e"))
		if pattern == 1:
			for yy in [0.06, 0.14, 0.22]:
				box.call("chest", Vector3(0, yy, 0), Vector3(chest_w + 0.012, 0.03, 0.28 * j + 0.012), pc)
		else:
			var pc2: Color = Color("ff7043") if pc != Color("ff7043") else Color("ffffff")
			for d in [Vector3(-0.15, 0.24, -0.146), Vector3(0.14, 0.08, -0.146), Vector3(-0.08, 0.04, -0.146), Vector3(0.17, 0.25, -0.146), Vector3(0.0, 0.16, 0.146), Vector3(-0.15, 0.06, 0.146), Vector3(0.14, 0.22, 0.146)]:
				box.call("chest", d, Vector3(0.05, 0.05, 0.008), pc if int(d.x * 100) % 2 == 0 else pc2)
	# Under a Needleworks top the body only lends its colour: no hood, collar or
	# pocket boxes poking out round the drawn piece.
	var top_details := top if not look.get("_under_un", false) else -1
	match top_details:
		1:      # collared shirt with buttons
			box.call("chest", Vector3(0, 0.3, -0.13), Vector3(0.2, 0.05, 0.06), shirt.lightened(0.2))
			box.call("chest", Vector3(0, 0.1, -0.142), Vector3(0.02, 0.3, 0.01), shirt.darkened(0.25))
		2:      # hoodie: hood on the back, front pocket, strings
			box.call("chest", Vector3(0, 0.34, 0.13), Vector3(0.3, 0.16, 0.1), shirt.darkened(0.12))
			box.call("spine", Vector3(0, 0.08, -0.13), Vector3(0.26, 0.12, 0.02), shirt.darkened(0.12))
			box.call("chest", Vector3(-0.04, 0.2, -0.147), Vector3(0.015, 0.14, 0.01), Color("eeeeee"))
			box.call("chest", Vector3(0.04, 0.2, -0.147), Vector3(0.015, 0.14, 0.01), Color("eeeeee"))
		3:      # open jacket over a light t-shirt
			box.call("chest", Vector3(0, 0.15, -0.146), Vector3(0.14, 0.3, 0.01), Color("eceff1"))
			box.call("chest", Vector3(0, 0.3, 0), Vector3(chest_w * 0.7, 0.07, 0.31), shirt.darkened(0.2))
		4:      # suit: white shirt, tie, lapels
			box.call("chest", Vector3(0, 0.17, -0.146), Vector3(0.12, 0.28, 0.01), Color("fafafa"))
			box.call("chest", Vector3(0, 0.15, -0.152), Vector3(0.04, 0.26, 0.01), pants.lightened(0.15) if pants != shirt else Color("b71c1c"))
		5:      # kurta: long top down to the knees
			box.call("hips", Vector3(0, -0.12, 0), Vector3(hip_w + 0.04, 0.42, 0.28), shirt)
			box.call("chest", Vector3(0, 0.2, -0.143), Vector3(0.03, 0.22, 0.01), shirt.darkened(0.25))
		6:      # tank top
			pass
		7:      # dress
			box.call("hips", Vector3(0, -0.18, 0), Vector3(hip_w + 0.14, 0.5, 0.36), shirt)
		8:      # saree: long wrap plus the drape over one shoulder
			box.call("hips", Vector3(0, -0.36, 0), Vector3(hip_w + 0.1, 0.86, 0.32), shirt)
			box.call("chest", Vector3(0.05, 0.16, -0.152), Vector3(0.16, 0.34, 0.012), shirt.lightened(0.18))
			box.call("chest", Vector3(0.2, 0.24, 0.0), Vector3(0.06, 0.2, 0.3), shirt.lightened(0.18))
			box.call("spine", Vector3(0, 0.02, 0), Vector3(0.38 * w, 0.1, 0.24), skin)
		9:      # swimwear: two-piece for women (top band + halter), trunks for men
			if female:
				box.call("chest", Vector3(0, 0.16, 0), Vector3(chest_w + 0.01, 0.15, 0.29), top_col)
				box.call("chest", Vector3(0, 0.29, -0.11), Vector3(0.05, 0.1, 0.03), top_col)
				box.call("chest", Vector3(0, 0.16, -0.148), Vector3(0.03, 0.05, 0.01), top_col.lightened(0.35))
				if hw_bikini:
					box.call("spine", Vector3(0, 0.02, 0), Vector3(waist + 0.01, 0.1, 0.26), top_col)
				if pattern == 1:
					for yy in [0.12, 0.19]:
						box.call("chest", Vector3(0, yy, 0), Vector3(chest_w + 0.02, 0.022, 0.3), Color("fafafa"))
		10:     # wetsuit zip
			box.call("chest", Vector3(0, 0.15, 0.143), Vector3(0.02, 0.3, 0.01), Color("ffeb3b"))
		11:     # puffer bands
			for yy in [0.05, 0.18, 0.3]:
				box.call("chest", Vector3(0, yy, 0), Vector3(chest_w + 0.01, 0.025, 0.28 * j + 0.01), shirt.darkened(0.2))
		14:     # crop top: a band across the chest, bare midriff
			box.call("chest", Vector3(0, 0.03, 0), Vector3(chest_w + 0.01, 0.03, 0.29), shirt.darkened(0.15))
		15:     # off-shoulder party dress: bare shoulders, short flared skirt
			box.call("chest", Vector3(0, 0.3, 0), Vector3(chest_w - 0.02, 0.06, 0.26), skin)
			box.call("chest", Vector3(0, 0.25, 0), Vector3(chest_w + 0.1, 0.04, 0.3), shirt)
			box.call("hips", Vector3(0, -0.14, 0), Vector3(hip_w + 0.12, 0.42, 0.34), shirt)
			box.call("hips", Vector3(0, -0.34, 0), Vector3(hip_w + 0.15, 0.03, 0.37), shirt.darkened(0.12))
		16:     # jumpsuit: deep V neck and a gold belt
			box.call("chest", Vector3(0, 0.24, -0.142), Vector3(0.08, 0.16, 0.01), skin)
			box.call("chest", Vector3(0, 0.15, -0.142), Vector3(0.04, 0.06, 0.01), skin)
			box.call("spine", Vector3(0, 0.0, 0), Vector3((0.38 if female else 0.44) * w + 0.02, 0.05, 0.27), Color("ffc107"))
		17:     # blazer over a dark tee, with lapels
			box.call("chest", Vector3(0, 0.15, -0.146), Vector3(0.14, 0.3, 0.01), Color("212121"))
			box.call("chest", Vector3(-0.09, 0.22, -0.148), Vector3(0.05, 0.16, 0.01), shirt.darkened(0.25))
			box.call("chest", Vector3(0.09, 0.22, -0.148), Vector3(0.05, 0.16, 0.01), shirt.darkened(0.25))
			box.call("spine", Vector3(0, 0.08, -0.132), Vector3(0.02, 0.2, 0.01), shirt.darkened(0.25))
		19:     # bodycon mini dress: fitted, short
			box.call("hips", Vector3(0, -0.08, 0), Vector3(hip_w + 0.04, 0.3, 0.27), shirt)
			box.call("chest", Vector3(0, 0.3, 0), Vector3(chest_w - 0.08, 0.05, 0.26), skin)
		20:     # little black dress with a side slit
			box.call("hips", Vector3(0, -0.17, 0), Vector3(hip_w + 0.08, 0.48, 0.32), shirt)
			box.call("hips", Vector3(0.11, -0.3, -0.162), Vector3(0.07, 0.24, 0.01), skin)
			box.call("chest", Vector3(0, 0.3, 0), Vector3(chest_w - 0.08, 0.05, 0.26), skin)
			box.call("chest", Vector3(0, 0.24, -0.145), Vector3(0.1, 0.06, 0.01), skin)
		21:     # one-shoulder gown, floor length
			box.call("hips", Vector3(0, -0.4, 0), Vector3(hip_w + 0.12, 0.92, 0.34), shirt)
			box.call("chest", Vector3(-0.1, 0.3, 0), Vector3(chest_w * 0.5, 0.06, 0.26), skin)
			box.call("chest", Vector3(0.16, 0.3, 0), Vector3(0.1, 0.07, 0.27), shirt)
			box.call("hips", Vector3(0, -0.84, 0), Vector3(hip_w + 0.18, 0.04, 0.4), shirt.darkened(0.15))
		22:     # backless evening dress, floor length (bare back)
			box.call("hips", Vector3(0, -0.4, 0), Vector3(hip_w + 0.12, 0.92, 0.34), shirt)
			box.call("chest", Vector3(0, 0.15, 0.142), Vector3(chest_w - 0.12, 0.3, 0.01), skin)
			box.call("spine", Vector3(0, 0.18, 0.127), Vector3(waist - 0.1, 0.2, 0.01), skin)
			box.call("chest", Vector3(0, 0.3, 0), Vector3(chest_w - 0.08, 0.05, 0.26), skin)
			box.call("chest", Vector3(0, 0.25, -0.146), Vector3(0.05, 0.08, 0.01), Color("ffd54f"))
		23:     # leather biker jacket over a white tee
			box.call("chest", Vector3(0, 0.15, -0.146), Vector3(0.14, 0.3, 0.01), Color("fafafa"))
			box.call("spine", Vector3(0, 0.13, -0.131), Vector3(0.14, 0.26, 0.01), Color("fafafa"))
			box.call("chest", Vector3(-0.1, 0.25, -0.148), Vector3(0.06, 0.14, 0.01), shirt.lightened(0.15))
			box.call("chest", Vector3(0.1, 0.25, -0.148), Vector3(0.06, 0.14, 0.01), shirt.lightened(0.15))
			box.call("spine", Vector3(0.07, 0.1, -0.132), Vector3(0.01, 0.24, 0.01), Color("bdbdbd"))
		24:     # silk blouse with a neat collar, a sheen stripe
			box.call("chest", Vector3(0, 0.26, -0.144), Vector3(0.1, 0.08, 0.01), skin)
			box.call("chest", Vector3(0, 0.29, 0), Vector3(chest_w * 0.6, 0.05, 0.3), shirt.lightened(0.25))
			box.call("chest", Vector3(-0.08, 0.12, -0.146), Vector3(0.04, 0.18, 0.01), shirt.lightened(0.3))
		25:     # satin slip dress: thin straps, knee length, a soft sheen
			box.call("hips", Vector3(0, -0.2, 0), Vector3(hip_w + 0.06, 0.52, 0.3), shirt)
			box.call("chest", Vector3(0, 0.29, 0), Vector3(chest_w - 0.04, 0.08, 0.27), skin)
			for sx2 in [-0.1, 0.1]:
				box.call("chest", Vector3(sx2, 0.29, -0.137), Vector3(0.015, 0.08, 0.01), shirt)
			box.call("chest", Vector3(-0.08, 0.12, -0.146), Vector3(0.05, 0.16, 0.01), shirt.lightened(0.3))
			box.call("hips", Vector3(-0.08, -0.2, -0.152), Vector3(0.05, 0.4, 0.01), shirt.lightened(0.3))
		26:     # tux with an open collar, no tie
			box.call("chest", Vector3(0, 0.17, -0.146), Vector3(0.12, 0.28, 0.01), Color("fafafa"))
			box.call("chest", Vector3(0, 0.27, -0.149), Vector3(0.05, 0.08, 0.01), skin)
			box.call("chest", Vector3(-0.08, 0.2, -0.149), Vector3(0.04, 0.2, 0.01), Color("111111"))
			box.call("chest", Vector3(0.08, 0.2, -0.149), Vector3(0.04, 0.2, 0.01), Color("111111"))
		27:     # fitted knit polo: collar and buttons
			box.call("chest", Vector3(0, 0.3, 0), Vector3(chest_w * 0.6, 0.05, 0.3), shirt.darkened(0.15))
			box.call("chest", Vector3(0, 0.22, -0.145), Vector3(0.03, 0.12, 0.01), shirt.darkened(0.25))
			for yy2 in [0.04, 0.12]:
				box.call("chest", Vector3(0, yy2, 0), Vector3(chest_w + 0.01, 0.015, 0.29), shirt.darkened(0.1))
		29:     # gym tank: deep arm holes
			for sx3 in [-1.0, 1.0]:
				box.call("chest", Vector3(sx3 * (chest_w * 0.5 - 0.03), 0.17, 0), Vector3(0.07, 0.2, 0.29), skin)
		31:     # pyjamas: piping and buttons
			box.call("chest", Vector3(0, 0.3, 0), Vector3(chest_w * 0.6, 0.05, 0.3), shirt.lightened(0.3))
			box.call("chest", Vector3(0, 0.14, -0.145), Vector3(0.02, 0.3, 0.01), shirt.lightened(0.3))
			box.call("chest", Vector3(-0.1, 0.1, -0.146), Vector3(0.08, 0.06, 0.01), shirt.darkened(0.15))
		32:     # nightgown: loose, to the knee, thin straps
			box.call("hips", Vector3(0, -0.2, 0), Vector3(hip_w + 0.1, 0.52, 0.32), shirt)
			box.call("chest", Vector3(0, 0.29, 0), Vector3(chest_w - 0.04, 0.08, 0.27), skin)
			box.call("chest", Vector3(0, 0.25, -0.146), Vector3(0.08, 0.03, 0.01), shirt.lightened(0.4))
		33:     # sleep tank and shorts
			box.call("chest", Vector3(0, 0.3, -0.13), Vector3(0.12, 0.04, 0.03), skin)
		35:     # cami top with thin straps
			box.call("chest", Vector3(0, 0.29, 0), Vector3(chest_w - 0.04, 0.08, 0.27), skin)
			for sx5 in [-0.1, 0.1]:
				box.call("chest", Vector3(sx5, 0.29, -0.137), Vector3(0.015, 0.08, 0.01), shirt)
			box.call("chest", Vector3(0, 0.2, -0.146), Vector3(0.1, 0.02, 0.01), shirt.lightened(0.4))
		36:     # short nightie, mid-thigh, thin straps
			box.call("hips", Vector3(0, -0.1, 0), Vector3(hip_w + 0.1, 0.32, 0.32), shirt)
			box.call("chest", Vector3(0, 0.29, 0), Vector3(chest_w - 0.04, 0.08, 0.27), skin)
			box.call("hips", Vector3(0, -0.25, 0), Vector3(hip_w + 0.12, 0.03, 0.34), shirt.lightened(0.4))
		37:     # tee and sleep shorts
			box.call("chest", Vector3(0, 0.3, -0.13), Vector3(0.12, 0.04, 0.03), shirt.lightened(0.2))
		34:     # big sleep tee, down to mid-thigh
			box.call("hips", Vector3(0, -0.1, 0), Vector3(hip_w + 0.06, 0.32, 0.29), shirt)
			box.call("chest", Vector3(0, 0.14, -0.146), Vector3(0.14, 0.08, 0.01), shirt.lightened(0.4))
		18:     # one-piece swimsuit: high-cut legs
			box.call("chest", Vector3(0, 0.3, 0), Vector3(chest_w - 0.06, 0.05, 0.26), skin)
			box.call("hips", Vector3(-0.13, -0.05, -0.0), Vector3(0.08, 0.1, 0.25), skin)
			box.call("hips", Vector3(0.13, -0.05, -0.0), Vector3(0.08, 0.1, 0.25), skin)
	if bottom in [2, 7] and not long_top:
		box.call("hips", Vector3(0, -0.12, 0), Vector3(hip_w + 0.12, 0.34, 0.34), pants)
		if bottom == 7:
			# Sequins: a sparkle grid on the mini skirt.
			for k in 10:
				var sxk := -0.2 + (k % 5) * 0.1
				var syk := -0.04 - int(k / 5) * 0.14
				box.call("hips", Vector3(sxk, syk, -0.172), Vector3(0.035, 0.035, 0.006), pants.lightened(0.3))
				box.call("hips", Vector3(sxk + 0.05, syk - 0.07, 0.172), Vector3(0.035, 0.035, 0.006), pants.lightened(0.3))
	if bottom == 10 and not long_top:
		box.call("hips", Vector3(0, -0.24, 0), Vector3(hip_w + 0.04, 0.58, 0.27), pants)
		box.call("hips", Vector3(0, -0.5, 0.136), Vector3(0.05, 0.1, 0.01), skin)
	if bottom == 11 and not long_top:
		box.call("hips", Vector3(0, -0.08, 0), Vector3(hip_w + 0.05, 0.28, 0.28), pants)
		box.call("hips", Vector3(0.1, -0.02, -0.142), Vector3(0.01, 0.2, 0.01), Color("bdbdbd"))
	if bottom == 9 and not long_top:
		# Sarong wrapped over swimwear: a long, light wrap with a slit.
		box.call("hips", Vector3(0, -0.24, 0), Vector3(hip_w + 0.1, 0.56, 0.32), pants.lightened(0.55))
		box.call("hips", Vector3(0.12, -0.4, -0.165), Vector3(0.08, 0.3, 0.01), skin)
		box.call("hips", Vector3(-0.1, 0.0, -0.165), Vector3(0.08, 0.1, 0.012), pants.lightened(0.3))
	if bottom == 4 and not long_top:
		box.call("hips", Vector3(0, -0.2, 0), Vector3(hip_w + 0.12, 0.5, 0.32), pants)
	if acc.get("scarf", false):
		box.call("chest", Vector3(0, 0.33, 0), Vector3(0.32, 0.08, 0.32), acc.get("scarf_color", Color("c62828")))
		box.call("chest", Vector3(0.08, 0.18, -0.16), Vector3(0.08, 0.22, 0.03), acc.get("scarf_color", Color("c62828")))
	if acc.get("necklace", false):
		box.call("chest", Vector3(0, 0.27, -0.143), Vector3(0.12, 0.02, 0.01), Color("ffd54f"))
		box.call("chest", Vector3(0, 0.24, -0.144), Vector3(0.03, 0.03, 0.01), Color("ffd54f"))
	if acc.get("backpack", false):
		box.call("chest", Vector3(0, 0.12, 0.2), Vector3(0.34, 0.4, 0.14), acc.get("pack_color", Color("ef6c00")))
		box.call("chest", Vector3(0, 0.3, 0.27), Vector3(0.36, 0.06, 0.06), Color("424242"))
	box.call("head", Vector3(0, 0.03, 0), Vector3(0.12, 0.08, 0.12), skin)
	box.call("head", Vector3(0, 0.2, 0), Vector3(0.28, 0.3, 0.28), skin)
	var cover_top := hat == 2 or hat == 4 or hat == 5
	skip[0] = MB.shape > 0
	if not cover_top:
		box.call("head", Vector3(0, 0.36, 0.02), Vector3(0.3, 0.06, 0.3), hair)
	box.call("head", Vector3(0, 0.26, 0.135), Vector3(0.3, 0.16, 0.04), hair)
	match hair_style:
		1:      # long
			box.call("head", Vector3(0, 0.12, 0.13), Vector3(0.3, 0.34, 0.06), hair)
			box.call("head", Vector3(-0.15, 0.17, 0.03), Vector3(0.03, 0.26, 0.22), hair)
			box.call("head", Vector3(0.15, 0.17, 0.03), Vector3(0.03, 0.26, 0.22), hair)
		2:      # buzz
			if not cover_top:
				box.call("head", Vector3(0, 0.4, 0.02), Vector3(0.22, 0.06, 0.22), hair)
		3:      # ponytail
			box.call("head", Vector3(0, 0.2, 0.2), Vector3(0.09, 0.09, 0.1), hair)
			box.call("head", Vector3(0, 0.04, 0.24), Vector3(0.08, 0.26, 0.07), hair)
		4:      # bun
			box.call("head", Vector3(0, 0.36, 0.14), Vector3(0.14, 0.13, 0.12), hair)
		5:      # curly / afro
			if not cover_top:
				box.call("head", Vector3(0, 0.36, 0.02), Vector3(0.38, 0.16, 0.38), hair)
			box.call("head", Vector3(-0.17, 0.24, 0.03), Vector3(0.06, 0.18, 0.3), hair)
			box.call("head", Vector3(0.17, 0.24, 0.03), Vector3(0.06, 0.18, 0.3), hair)
		6:      # mohawk
			if not cover_top:
				box.call("head", Vector3(0, 0.44, 0.03), Vector3(0.07, 0.1, 0.28), hair)
		8:      # long wavy blowout: volume at the sides and back
			box.call("head", Vector3(0, 0.08, 0.14), Vector3(0.36, 0.44, 0.08), hair)
			for sx4 in [-1.0, 1.0]:
				box.call("head", Vector3(sx4 * 0.17, 0.14, 0.03), Vector3(0.05, 0.34, 0.24), hair)
				box.call("head", Vector3(sx4 * 0.19, -0.02, 0.06), Vector3(0.06, 0.12, 0.18), hair.lightened(0.08))
			box.call("head", Vector3(-0.06, 0.33, -0.13), Vector3(0.16, 0.06, 0.05), hair)
		9:      # slicked back
			box.call("head", Vector3(0, 0.36, 0.04), Vector3(0.3, 0.05, 0.28), hair.lightened(0.06))
			box.call("head", Vector3(0, 0.3, 0.15), Vector3(0.28, 0.12, 0.03), hair)
		7:      # bob
			box.call("head", Vector3(-0.155, 0.2, 0.02), Vector3(0.03, 0.2, 0.28), hair)
			box.call("head", Vector3(0.155, 0.2, 0.02), Vector3(0.03, 0.2, 0.28), hair)
			box.call("head", Vector3(0, 0.18, 0.15), Vector3(0.3, 0.24, 0.03), hair)
		10:     # big afro
			if not cover_top:
				box.call("head", Vector3(0, 0.38, 0.03), Vector3(0.46, 0.26, 0.44), hair)
			for sx6 in [-1.0, 1.0]:
				box.call("head", Vector3(sx6 * 0.2, 0.22, 0.04), Vector3(0.1, 0.26, 0.38), hair)
			box.call("head", Vector3(0, 0.22, 0.2), Vector3(0.42, 0.28, 0.1), hair)
		11:     # long curly: ringlets down the back and sides
			box.call("head", Vector3(0, 0.12, 0.15), Vector3(0.34, 0.36, 0.08), hair)
			for k in 4:
				for sx7 in [-1.0, 1.0]:
					box.call("head", Vector3(sx7 * (0.16 + (k % 2) * 0.02), 0.26 - k * 0.09, 0.03), Vector3(0.06, 0.08, 0.2), hair if k % 2 == 0 else hair.darkened(0.08))
				box.call("head", Vector3(-0.12 + k * 0.08, -0.08, 0.17), Vector3(0.07, 0.08, 0.07), hair.darkened(0.06))
		12:     # long wavy: zig-zag waves down the back
			for k in 5:
				var wx := 0.015 if k % 2 == 0 else -0.015
				box.call("head", Vector3(wx, 0.26 - k * 0.085, 0.145 + (k % 2) * 0.01), Vector3(0.32, 0.09, 0.06), hair if k % 2 == 0 else hair.lightened(0.05))
			for sx8 in [-1.0, 1.0]:
				box.call("head", Vector3(sx8 * 0.155, 0.17, 0.02), Vector3(0.035, 0.28, 0.24), hair)
				box.call("head", Vector3(sx8 * 0.17, 0.0, 0.04), Vector3(0.04, 0.1, 0.16), hair)
		13:     # braids: thin plaits down the back, beads at the ends
			for k in 6:
				var bx := -0.125 + k * 0.05
				for seg in 4:
					box.call("head", Vector3(bx, 0.22 - seg * 0.1, 0.155), Vector3(0.035, 0.09, 0.035), hair if seg % 2 == 0 else hair.darkened(0.15))
				box.call("head", Vector3(bx, -0.2, 0.155), Vector3(0.03, 0.03, 0.03), Color("ffca28") if k % 2 == 0 else Color("fafafa"))
		14:     # pixie: short with a side-swept fringe
			box.call("head", Vector3(-0.04, 0.32, -0.13), Vector3(0.22, 0.06, 0.04), hair)
			box.call("head", Vector3(-0.12, 0.27, -0.12), Vector3(0.06, 0.08, 0.04), hair)
			for sx9 in [-1.0, 1.0]:
				box.call("head", Vector3(sx9 * 0.145, 0.27, 0.03), Vector3(0.02, 0.1, 0.22), hair)
		15:     # side part: a parting line and more volume on one side
			box.call("head", Vector3(-0.06, 0.395, 0.02), Vector3(0.012, 0.004, 0.28), skin.darkened(0.1))
			box.call("head", Vector3(0.06, 0.39, 0.0), Vector3(0.18, 0.04, 0.3), hair.lightened(0.04))
			box.call("head", Vector3(0.08, 0.34, -0.13), Vector3(0.14, 0.05, 0.03), hair)
		16:     # man bun: short sides, bun high at the back
			if not cover_top:
				box.call("head", Vector3(0, 0.4, 0.06), Vector3(0.24, 0.05, 0.24), hair)
			box.call("head", Vector3(0, 0.42, 0.13), Vector3(0.11, 0.1, 0.1), hair.darkened(0.05))
		17:     # dreadlocks to the shoulders
			for k in 7:
				var ang := -1.4 + k * (2.8 / 6.0)
				var dx2 := sin(ang) * 0.16
				var dz2 := cos(ang) * 0.14 + 0.02
				box.call("head", Vector3(dx2, 0.12, dz2), Vector3(0.05, 0.34, 0.05), hair if k % 2 == 0 else hair.darkened(0.12))
			box.call("head", Vector3(0, 0.4, 0.03), Vector3(0.3, 0.06, 0.3), hair)
		18:     # undercut: very short sides, longer top swept back
			if not cover_top:
				box.call("head", Vector3(0, 0.41, 0.02), Vector3(0.24, 0.08, 0.3), hair)
				box.call("head", Vector3(0, 0.43, -0.1), Vector3(0.22, 0.06, 0.08), hair.lightened(0.05))
	# Hair type on top of any style: wavy ridges or little curls.
	var htype: int = int(look.get("hair_type", 0))
	if htype > 0 and not (hair_style in [2, 6]) and not cover_top:
		var hc: Color = hair.lightened(0.06)
		if htype == 1:
			for k in 3:
				box.call("head", Vector3(0.02 if k % 2 == 0 else -0.02, 0.395, -0.08 + k * 0.09), Vector3(0.26, 0.02, 0.05), hc)
			box.call("head", Vector3(0, 0.27, 0.16), Vector3(0.26, 0.03, 0.02), hc)
		else:
			for k in 9:
				box.call("head", Vector3(-0.1 + (k % 3) * 0.1, 0.4, -0.08 + int(k / 3) * 0.09), Vector3(0.06, 0.05, 0.06), hc if k % 2 == 0 else hair.darkened(0.05))
			for k2 in 3:
				box.call("head", Vector3(-0.09 + k2 * 0.09, 0.25, 0.165), Vector3(0.06, 0.06, 0.04), hc)
	skip[0] = false
	if hat > 0 and MB.shape > 0 and body_data().has(sex) and body_data()[sex].has("rest"):
		# Medium+: a real hat shaped from this head (and haircut), not boxes.
		var hm_name: String = HAIR_MESH[hair_style] if hair_style >= 0 and hair_style < HAIR_MESH.size() else ""
		if hm_name == "":
			hm_name = "F2" if sex == "f" else "M1"
		if mq:
			hm_name = ""
		mb.bone = _idx["head"]
		_real_hat(mb, sex, hm_name, global_rest["head"], hat, hat_col)
		hat = -hat
	# Low graphics (box people): hats built in steps, each a little narrower on
	# top, so they read as a cap, beanie, sun hat or cowboy hat and not one more
	# box; every crown is as wide as the hair so no hair pokes through.
	match hat:
		1:      # cap with a peak and a button
			box.call("head", Vector3(0, 0.355, 0.01), Vector3(0.325, 0.07, 0.325), hat_col)
			box.call("head", Vector3(0, 0.403, 0.015), Vector3(0.27, 0.03, 0.27), hat_col)
			box.call("head", Vector3(0, 0.423, 0.015), Vector3(0.04, 0.012, 0.04), hat_col.darkened(0.25))
			box.call("head", Vector3(0, 0.33, -0.215), Vector3(0.26, 0.025, 0.15), hat_col.darkened(0.15))
		2:      # beanie: cuff, body, rounded top
			box.call("head", Vector3(0, 0.31, 0.01), Vector3(0.335, 0.05, 0.335), hat_col.darkened(0.2))
			box.call("head", Vector3(0, 0.37, 0.01), Vector3(0.325, 0.08, 0.325), hat_col)
			box.call("head", Vector3(0, 0.425, 0.01), Vector3(0.25, 0.04, 0.25), hat_col)
		3:      # wide sun hat: brim, band, crown, top
			box.call("head", Vector3(0, 0.35, 0.01), Vector3(0.5, 0.025, 0.5), hat_col)
			box.call("head", Vector3(0, 0.375, 0.01), Vector3(0.33, 0.03, 0.33), hat_col.darkened(0.3))
			box.call("head", Vector3(0, 0.41, 0.01), Vector3(0.32, 0.05, 0.32), hat_col)
			box.call("head", Vector3(0, 0.445, 0.01), Vector3(0.25, 0.025, 0.25), hat_col)
		4:      # cowboy hat: brim curled up at the sides, dented crown
			box.call("head", Vector3(0, 0.36, 0.01), Vector3(0.42, 0.025, 0.44), hat_col)
			for sx in [-1.0, 1.0]:
				box.call("head", Vector3(sx * 0.235, 0.38, 0.01), Vector3(0.06, 0.04, 0.4), hat_col)
			box.call("head", Vector3(0, 0.385, 0.01), Vector3(0.33, 0.025, 0.33), hat_col.darkened(0.35))
			box.call("head", Vector3(0, 0.43, 0.01), Vector3(0.3, 0.07, 0.3), hat_col.darkened(0.1))
			for sx in [-1.0, 1.0]:
				box.call("head", Vector3(sx * 0.075, 0.48, 0.01), Vector3(0.12, 0.03, 0.26), hat_col.darkened(0.1))
		5:      # helmet with visor, rounded on top
			box.call("head", Vector3(0, 0.245, 0.0), Vector3(0.36, 0.35, 0.36), hat_col)
			box.call("head", Vector3(0, 0.435, 0.0), Vector3(0.29, 0.03, 0.29), hat_col)
			box.call("head", Vector3(0, 0.22, -0.18), Vector3(0.3 if MB.shape == 0 else 0.19, 0.12 if MB.shape == 0 else 0.07, 0.02), Color("263238"))
	# Eyes: whites and an iris, brows, ears.
	if not mq and MB.shape == 0:
		for ex in [-0.07, 0.07]:
			box.call("head", Vector3(ex, 0.22, -0.141), Vector3(0.06, 0.045, 0.008), Color("f5f5f0"))
			box.call("head", Vector3(ex - signf(ex) * 0.008, 0.218, -0.146), Vector3(0.03, 0.04, 0.006), eyes)
			if not female:
				box.call("head", Vector3(ex, 0.255, -0.143), Vector3(0.07, 0.016, 0.01), hair.darkened(0.1))
			box.call("head", Vector3(signf(ex) * 0.145, 0.2, 0.0), Vector3(0.02, 0.07, 0.05), skin.darkened(0.06))
		box.call("head", Vector3(0, 0.17, -0.15), Vector3(0.05, 0.06, 0.03), skin.darkened(0.08))
		box.call("head", Vector3(0, 0.1, -0.141), Vector3(0.1, 0.02, 0.01), lips)
		if female:
			box.call("head", Vector3(-0.07, 0.245, -0.142), Vector3(0.06, 0.012, 0.01), Color("1a1a1a"))
			box.call("head", Vector3(0.07, 0.245, -0.142), Vector3(0.06, 0.012, 0.01), Color("1a1a1a"))
	var beard_style := facial if MB.shape > 0 else 0
	if MB.shape > 0:
		facial = 0      # real head: facial hair is painted onto the face instead (_body)
	match facial:
		1:      # stubble
			box.call("head", Vector3(0, 0.09, -0.142), Vector3(0.26, 0.09, 0.005), skin.lerp(hair, 0.35))
		2:      # moustache
			box.call("head", Vector3(0, 0.128, -0.144), Vector3(0.13, 0.025, 0.01), hair)
		3:      # goatee
			box.call("head", Vector3(0, 0.128, -0.144), Vector3(0.12, 0.022, 0.01), hair)
			box.call("head", Vector3(0, 0.07, -0.14), Vector3(0.08, 0.07, 0.02), hair)
		4:      # short beard
			box.call("head", Vector3(0, 0.09, -0.13), Vector3(0.28, 0.08, 0.04), hair)
			box.call("head", Vector3(0, 0.128, -0.144), Vector3(0.13, 0.025, 0.01), hair)
		5:      # full beard
			box.call("head", Vector3(0, 0.08, -0.12), Vector3(0.29, 0.1, 0.07), hair)
			box.call("head", Vector3(0, 0.13, -0.142), Vector3(0.14, 0.03, 0.01), hair)
	if MB.shape > 0 and glasses > 0:
		# Real head: two lenses over the eyes and a thin bridge (one wide bar looked like a mask).
		var lens: Color = Color("151515") if glasses == 1 else Color(0.8, 0.9, 1.0)
		for gx in [-0.052, 0.052]:
			box.call("head", Vector3(gx, 0.22, -0.146), Vector3(0.062, 0.042, 0.006), lens)
		box.call("head", Vector3(0, 0.228, -0.148), Vector3(0.05, 0.008, 0.006), Color("212121"))
		glasses = 0
	match glasses:
		1:
			box.call("head", Vector3(0, 0.22, -0.146), Vector3(0.24, 0.06, 0.01), Color("111111"))
		2:
			box.call("head", Vector3(-0.07, 0.22, -0.146), Vector3(0.08, 0.06, 0.005), Color(0.8, 0.9, 1.0))
			box.call("head", Vector3(0.07, 0.22, -0.146), Vector3(0.08, 0.06, 0.005), Color(0.8, 0.9, 1.0))
			box.call("head", Vector3(0, 0.25, -0.148), Vector3(0.24, 0.012, 0.006), Color("212121"))
	if acc.get("earrings", false):
		box.call("head", Vector3(-0.145, 0.15, 0), Vector3(0.02, 0.04, 0.02), Color("ffd54f"))
		box.call("head", Vector3(0.145, 0.15, 0), Vector3(0.02, 0.04, 0.02), Color("ffd54f"))
	var legs_bare := bottom in [1, 5, 6, 8, 9, 10, 11] or (bottom in [2, 7] and not long_top) or (top in [9, 18] and female) or top in [7, 15, 19, 20, 25, 32, 34, 36]
	# Which skin is bare (for tattoos) and the sizes of those body parts.
	var arm_k0 := 1.15 if toned and not female else 1.0
	# The high-waist bikini (hw_bikini) shows arms, shoulders and back too.
	_last_skin = {
		"zones": {"ua": sleeveless or hw_bikini, "fa": sleeve_short or sleeveless or hw_bikini, "wrist": (sleeve_short or sleeveless or hw_bikini) and not acc.get("gloves", false),
			"hand": not acc.get("gloves", false), "nape": not acc.get("scarf", false) and top not in [10, 16],
			"back": bare_chest or bikini or hw_bikini, "collar": sleeveless or bare_chest or bikini or hw_bikini or open_front,
			"calf": legs_bare, "ankle": legs_bare and shoe != 1},
		"dims": {"ua": 0.15 * j * arm_k0 / 2.0, "fa": 0.12 * j / 2.0, "chest_d": 0.28 * j / 2.0, "shin_d": (0.17 if legs_bare else 0.19) / 2.0, "shin_w": (0.15 if legs_bare else 0.17) / 2.0},
	}
	if top in [21, 22]:
		legs_bare = false
	if top == 16:
		legs_bare = false
	var legs_col := skin
	if top == 10:
		legs_bare = false
	var shoe_col := shoes
	for s in ["l", "r"]:
		var sx := -1.0 if s == "l" else 1.0
		var arm_col: Color = skin if sleeveless else top_col
		var arm_k := 1.15 if toned and not female else 1.0
		box.call("ua_" + s, Vector3(0, -0.14, 0), Vector3(0.15 * j * arm_k, 0.32, 0.15 * j * arm_k), arm_col)
		box.call("la_" + s, Vector3(0, -0.13, 0), Vector3(0.12 * j, 0.28, 0.12 * j), skin if sleeve_short and top != 10 else top_col)
		var hand_col: Color = acc.get("glove_color", Color("37474f")) if acc.get("gloves", false) else skin
		box.call("la_" + s, Vector3(0, -0.31, -0.01), Vector3(0.11, 0.1, 0.13), hand_col)
		if acc.get("watch", false) and s == "l":
			box.call("la_l", Vector3(0, -0.24, 0), Vector3(0.13, 0.04, 0.13), Color("212121"))
		if acc.get("tattoo", false) and s == "r" and (sleeveless or sleeve_short):
			box.call("ua_r", Vector3(0.076, -0.14, 0), Vector3(0.01, 0.16, 0.1), Color("263238"))
		if top == 10:
			box.call("th_" + s, Vector3(0, -0.23, 0), Vector3(0.19 * w, 0.48, 0.21), top_col)
		elif top == 16:
			box.call("th_" + s, Vector3(0, -0.23, 0), Vector3(0.19 * w, 0.48, 0.21), top_col)
		elif bottom in [1, 5, 6, 8] and not (top == 18 and female):
			var sh_len: float = {1: 0.28, 5: 0.18, 6: 0.2, 8: 0.38}[bottom]
			var bare_th: bool = top == 9 and female and not (bottom in [6, 8])
			box.call("th_" + s, Vector3(0, -0.04 - sh_len / 2.0 + 0.0, 0), Vector3(0.19 * w, sh_len, 0.21), pants if not bare_th else skin)
			if bottom == 6 and not bare_th:
				box.call("th_" + s, Vector3(0, -0.04 - sh_len + 0.015, 0), Vector3(0.2 * w, 0.03, 0.22), pants.lightened(0.35))
			if bottom == 8 and not bare_th:
				box.call("th_" + s, Vector3(0.1 * sx * w, -0.04 - sh_len / 2.0, 0), Vector3(0.012, sh_len, 0.08), pants.lightened(0.5))
				if pattern == 2:
					for k in 3:
						box.call("th_" + s, Vector3(-0.04 + k * 0.04, -0.1 - k * 0.09, -0.107), Vector3(0.04, 0.04, 0.006), Color("c8e6c9"))
			if 0.48 - sh_len > 0.02:
				box.call("th_" + s, Vector3(0, -0.04 - sh_len - (0.46 - sh_len) / 2.0, 0), Vector3(0.16 * w, 0.46 - sh_len, 0.18), skin)
		elif legs_bare:
			box.call("th_" + s, Vector3(0, -0.28, 0), Vector3(0.16 * w, 0.38, 0.18), skin)
		else:
			box.call("th_" + s, Vector3(0, -0.23, 0), Vector3(0.19 * w, 0.48, 0.21), pants)
			if bottom == 3:
				box.call("th_" + s, Vector3(0.1 * sx * w, -0.23, 0), Vector3(0.01, 0.46, 0.05), Color("fafafa"))
		var shin_col: Color = (top_col if top == 10 else (legs_col if legs_bare else pants))
		if top in [8, 21, 22]:
			shin_col = shirt
		box.call("sh_" + s, Vector3(0, -0.21, 0), Vector3(0.15 if legs_bare else 0.17, 0.44, 0.17 if legs_bare else 0.19), shin_col)
		match shoe:
			1:      # boots
				box.call("sh_" + s, Vector3(0, -0.36, 0), Vector3(0.19, 0.16, 0.21), shoe_col)
				box.call("ft_" + s, Vector3(0, -0.02, -0.06), Vector3(0.19, 0.09, 0.31), shoe_col)
			2:      # sandals
				box.call("ft_" + s, Vector3(0, -0.04, -0.06), Vector3(0.17, 0.04, 0.29), shoe_col)
				box.call("ft_" + s, Vector3(0, 0.0, -0.06), Vector3(0.15, 0.04, 0.26), skin)
			3:      # heels
				box.call("ft_" + s, Vector3(0, -0.0, -0.08), Vector3(0.14, 0.06, 0.24), shoe_col)
				box.call("ft_" + s, Vector3(0, -0.05, 0.03), Vector3(0.04, 0.08, 0.04), shoe_col)
			4:      # formal
				box.call("ft_" + s, Vector3(0, -0.02, -0.07), Vector3(0.16, 0.07, 0.31), Color("141414"))
			5:      # barefoot
				box.call("ft_" + s, Vector3(0, -0.03, -0.06), Vector3(0.14, 0.06, 0.26), skin)
			_:
				box.call("ft_" + s, Vector3(0, -0.02, -0.06), Vector3(0.18, 0.08, 0.3), shoe_col)
				box.call("ft_" + s, Vector3(0, -0.055, -0.06), Vector3(0.185, 0.02, 0.305), Color("fafafa"))
		box.call("chest", Vector3(0.18 * sx * (0.9 if female else 1.0), 0.26, 0), Vector3(0.14 * j, 0.1, 0.26 * j), skin if sleeveless else top_col)

	# ---------------------------------------------------------------- details
	# Small pieces that make clothes read as real garments: collars, buttons,
	# pockets, zips, hoodie strings, a belt, a print on the tee; and texture in
	# the hair (strands, highlights or ombre). All optional extras on top of
	# the basic shapes, so every outfit has more combinations.
	var covered: bool = long_top or top in [9, 10, 18] or bool(look.get("bare", false))
	var dk := top_col.darkened(0.25)
	if top in [1, 4, 17, 26, 27, 28, 12, 13, 23]:
		var ccol: Color = Color("fafafa") if top in [4, 26] else top_col.lightened(0.12)
		for cx in [-0.065, 0.065]:
			box.call("chest", Vector3(cx, 0.295, -0.12), Vector3(0.1, 0.045, 0.03), ccol)
	if top in [1, 27, 28, 17]:
		for by in [0.24, 0.16, 0.08, 0.0]:
			box.call("chest", Vector3(0, by, -0.143), Vector3(0.018, 0.018, 0.006), dk)
	if top == 2:
		box.call("spine", Vector3(0, 0.08, -0.128), Vector3(waist * 0.55, 0.1, 0.008), dk)
		for hx in [-0.04, 0.04]:
			box.call("chest", Vector3(hx, 0.22, -0.145), Vector3(0.012, 0.12, 0.006), Color("eeeeee"))
		box.call("chest", Vector3(0, 0.32, 0.13), Vector3(chest_w * 0.7, 0.06, 0.05), top_col)
	if top in [3, 11, 23]:
		box.call("chest", Vector3(0, 0.14, -0.142 * j), Vector3(0.014, 0.3, 0.008), Color("9e9e9e"))
		box.call("spine", Vector3(0, 0.13, -0.127 * j), Vector3(0.014, 0.26, 0.008), Color("9e9e9e"))
	var pr: int = int(look.get("print", 0))
	if pr > 0 and top in [0, 2, 6, 14, 29, 34, 37]:
		var py: float = 0.12 if female else 0.16
		var pz: float = -0.183 if female else -0.143
		var pc2: Color = Color("fafafa") if top_col.v < 0.55 else Color("212121")
		match pr:
			1:   # chest stripe band
				box.call("chest", Vector3(0, py, pz), Vector3(chest_w + 0.004, 0.05, 0.006), pc2)
			2:   # heart
				for hx2 in [-0.025, 0.025]:
					box.call("chest", Vector3(hx2, py + 0.02, pz), Vector3(0.045, 0.04, 0.006), Color("e53935"))
				box.call("chest", Vector3(0, py - 0.01, pz), Vector3(0.05, 0.05, 0.006), Color("e53935"), )
			3:   # star
				box.call("chest", Vector3(0, py, pz), Vector3(0.1, 0.022, 0.006), Color("ffca28"))
				box.call("chest", Vector3(0, py, pz), Vector3(0.022, 0.1, 0.006), Color("ffca28"))
			4:   # a six-pip dice (VI6 Games)
				box.call("chest", Vector3(0, py, pz), Vector3(0.1, 0.1, 0.006), Color("fafafa"))
				for dx in [-0.024, 0.024]:
					for dy in [-0.028, 0.0, 0.028]:
						box.call("chest", Vector3(dx, py + dy, pz - 0.004), Vector3(0.016, 0.016, 0.004), Color("1a1a1a"))
			5:   # sun
				box.call("chest", Vector3(0, py, pz), Vector3(0.08, 0.08, 0.006), Color("ffb300"))
				box.call("chest", Vector3(0, py, pz), Vector3(0.12, 0.02, 0.005), Color("ffb300"))
				box.call("chest", Vector3(0, py, pz), Vector3(0.02, 0.12, 0.005), Color("ffb300"))
	if bottom in [0, 3] and not covered:
		# Jeans: back pockets and front pocket seams.
		for qx in [-0.07, 0.07]:
			box.call("hips", Vector3(qx * w, -0.01, 0.122), Vector3(0.08, 0.08, 0.006), pants.darkened(0.12))
			box.call("hips", Vector3(qx * w * 1.5, 0.05, -0.122), Vector3(0.012, 0.08, 0.006), pants.lightened(0.15))
	var belt: int = int(look.get("belt", 0))
	if belt > 0 and bottom in [0, 1, 6, 10] and not covered:
		var bcol: Color = [Color("6d4c41"), Color("1a1a1a"), Color("eeeeee")][belt - 1]
		box.call("hips", Vector3(0, 0.105, 0), Vector3(hip_w + 0.012, 0.035, 0.252), bcol)
		box.call("hips", Vector3(0, 0.105, -0.128), Vector3(0.045, 0.035, 0.006), Color("cfd8dc"))
	var ht: int = int(look.get("hair_tex", 0))
	if ht > 0 and hat == 0 and hair_style != 2 and MB.shape == 0:
		var top_y: float = {5: 0.445, 4: 0.395}.get(hair_style, 0.395)
		var back_z: float = {1: 0.172, 5: 0.215, 7: 0.175, 8: 0.18}.get(hair_style, 0.158)
		var hcol: Color = hair.darkened(0.25) if ht == 1 else hair.lightened(0.35)
		if ht == 3:
			# Ombre: lighter towards the ends (lower back of the hair).
			box.call("head", Vector3(0, 0.12, back_z + 0.002), Vector3(0.3, 0.12, 0.006), hair.lightened(0.3))
			if hair_style in [1, 3, 7, 8]:
				box.call("head", Vector3(0, 0.0, back_z + 0.002), Vector3(0.3, 0.12, 0.006), hair.lightened(0.45))
		else:
			for k in 5:
				var sx5 := -0.12 + k * 0.06
				box.call("head", Vector3(sx5, top_y, 0.02), Vector3(0.012 if ht == 1 else 0.025, 0.006, 0.26), hcol)
				box.call("head", Vector3(sx5 + 0.02, 0.24, back_z + 0.002), Vector3(0.012 if ht == 1 else 0.022, 0.18, 0.006), hcol)
	# Kept for working out tattoo masks later, only if someone has tattoos.
	_last_skin["rec"] = rec
	_last_skin["skin"] = skin
	if MB.shape > 0:
		var swim := {}
		if sex != "k" and not mq:
			if female and (bikini or top == 18):
				swim["top"] = top_col
				swim["kind"] = "one" if top == 18 else ("hw" if hw_bikini else "bikini")
			if bottom == 5:
				swim["bottom"] = pants
				swim["bare_top"] = bare_chest or bikini or top in [6, 18]
		if look.has("_swim_un") and sex == "f":
			var su: Array = look["_swim_un"]
			swim = {"kind": su[0], "top": su[1], "bottom": su[1], "trim": su[2], "bare_top": true}
		if not swim.is_empty() and body_data().get(sex, {}).has("rest"):
			# the inners' own cut replaces the box details (bands, ties) on the torso
			prints = prints.filter(func(pr): return not (pr[0] in ["chest", "spine", "hips"]))
			decals = decals.filter(func(dc): return not (dc[0] in ["chest", "spine", "hips"]))
		var surf: Array = _body(mb, sex, wraps, skin, global_rest, eyes, hair, mq, prints, sleeveless or bare_chest, beard_style, lips, hair_style, swim)
		_last_skin["surf"] = surf
		_snap_details(mb, surf, snaps, global_rest)
		for d in decals:
			var c: Vector3 = d[1]
			var sz: Vector3 = d[2]
			var at: Vector3 = global_rest[d[0]] + c
			# Keep its place relative to the box face it was made for (so eyes stay on
			# their whites), but move it by how far the real body sits from that face.
			var z = _surface_z(surf, _idx[d[0]], at, c.z < 0.0)
			var half := 0.0
			for wb in wraps:
				if wb[0] == d[0] and absf(wb[1].x) < 0.03 and wb[2].y > 0.2:
					half = maxf(half, wb[2].z * 0.5 + wb[1].z * (1.0 if c.z > 0.0 else -1.0))
			if d[0] == "head":
				if z != null:
					at.z = float(z) - sz.z * 0.25
			elif z != null and half > 0.0:
				var face: float = global_rest[d[0]].z + (half if c.z > 0.0 else -half)
				at.z += clampf(float(z) - face, -0.05, 0.05)
			mb.bone = _idx[d[0]]
			if minf(sz.x, minf(sz.y, sz.z)) >= 0.06:
				mb.add_rbox(at, sz, d[3], Basis.IDENTITY, minf(sz.x, minf(sz.y, sz.z)) * 0.4)
			else:
				mb.add_box(at, sz, d[3])
	if defer:
		_last_mb = mb
		return null
	return mb.build(MB.vc_material())


# Shows a small weapon mesh in the right hand ("" = empty hand).
var _umb_col := Color("1565c0")


func set_held(item: String) -> void:
	if _held_item == null:
		return
	if item == "" or item == "fist":
		_held_item.mesh = null
		return
	var mb := MB.new()
	var dark := Color("2b2b2b")
	match item:
		"bat":
			mb.add_box(Vector3(0, -0.3, -0.35), Vector3(0.06, 0.06, 0.8), Color("a0743c"), Basis(Vector3.RIGHT, -0.4))
		"pistol":
			mb.add_box(Vector3(0, -0.33, -0.1), Vector3(0.05, 0.08, 0.2), dark)
		"smg":
			mb.add_box(Vector3(0, -0.33, -0.15), Vector3(0.06, 0.1, 0.38), dark)
		"shotgun":
			mb.add_box(Vector3(0, -0.33, -0.25), Vector3(0.07, 0.09, 0.75), Color("4a3326"))
		"rifle":
			mb.add_box(Vector3(0, -0.33, -0.25), Vector3(0.06, 0.1, 0.8), dark)
		"food":
			mb.add_box(Vector3(0, -0.35, -0.05), Vector3(0.1, 0.1, 0.14), Color("e0a040"))
		"phone":
			mb.add_box(Vector3(0, -0.35, -0.05), Vector3(0.08, 0.02, 0.15), Color("111111"))
		"umbrella":
			# Held up over the head: handle, pole and a canopy.
			mb.add_box(Vector3(0, -0.3, 0), Vector3(0.03, 0.15, 0.03), dark)
			mb.add_box(Vector3(0, 0.2, 0.05), Vector3(0.025, 1.0, 0.025), dark)
			mb.add_box(Vector3(0, 0.72, 0.05), Vector3(1.0, 0.06, 1.0), _umb_col)
			mb.add_box(Vector3(0, 0.78, 0.05), Vector3(0.6, 0.06, 0.6), _umb_col.darkened(0.1))
		"guitar":
			mb.add_box(Vector3(0.05, -0.25, -0.12), Vector3(0.32, 0.4, 0.09), Color("a1662f"))
			mb.add_box(Vector3(0.05, -0.25, -0.17), Vector3(0.1, 0.1, 0.01), Color("2b2b2b"))
			mb.add_box(Vector3(0.05, 0.1, -0.12), Vector3(0.05, 0.5, 0.04), Color("4e342e"))
		"coffee":
			mb.add_box(Vector3(0, -0.33, -0.05), Vector3(0.07, 0.12, 0.07), Color("efebe9"))
	_held_item.mesh = mb.build(MB.vc_material())


func play(name: String, seconds: float) -> void:
	overlay = name
	overlay_t = 0.0
	overlay_len = seconds


func hold(name: String) -> void:
	if overlay != name:
		overlay = name
		overlay_t = 0.0
	overlay_len = 0.0


func clear() -> void:
	overlay = ""
	overlay_len = 0.0


func is_dancing() -> bool:
	return overlay.begins_with("dance")


func animate(delta: float) -> void:
	t += delta
	if overlay != "":
		overlay_t += delta
		if overlay_len > 0.0 and overlay_t >= overlay_len:
			overlay = ""
	match mode:
		"walk":
			phase += delta * (2.0 + speed * 1.7)
		"run":
			phase += delta * (3.0 + speed * 1.15)
		"climb":
			phase += delta * speed * 2.4
		"swim":
			phase += delta * (2.2 + speed * 0.8)

	var res := _target_pose()
	var p: Dictionary = res[0]
	var fast := overlay.begins_with("punch") or overlay == "kick" or overlay == "hit"
	var k := 1.0 - exp(-(30.0 if fast else 14.0) * delta)
	for b in _cur:
		var target: Vector3 = p.get(b, Vector3.ZERO)
		_cur[b] = (_cur[b] as Vector3).lerp(target, k)
		skel.set_bone_pose_rotation(_idx[b], Quaternion.from_euler(_cur[b]))
	_hips_off = _hips_off.lerp(res[1], k)
	skel.set_bone_pose_position(_idx["hips"], _rest["hips"] + _hips_off)


# Where a bone's joint is in the world right now ("" or unknown: the body).
func bone_world(b: String) -> Vector3:
	if skel == null or not _idx.has(b):
		return global_position + Vector3.UP
	return skel.global_transform * skel.get_bone_global_pose(_idx[b]).origin


func _target_pose() -> Array:
	var p := {}
	var off := Vector3.ZERO
	var s := sin(phase)
	var c := cos(phase)
	match mode:
		"idle":
			var br := sin(t * 1.7 + _seed)
			p["chest"] = Vector3(br * 0.025, 0, 0)
			p["spine"] = Vector3(0, 0, sin(t * 0.45 + _seed) * 0.03)
			p["head"] = Vector3(sin(t * 0.3 + _seed) * 0.08, sin(t * 0.37 + _seed * 2.0) * 0.45, 0)
			p["ua_l"] = Vector3(0.02, 0, -0.07 - br * 0.015)
			p["ua_r"] = Vector3(0.02, 0, 0.07 + br * 0.015)
			p["la_l"] = Vector3(0.15, 0, 0)
			p["la_r"] = Vector3(0.15, 0, 0)
			off.y = br * 0.004
		"walk", "run":
			var run := mode == "run"
			var a := 0.85 if run else 0.5
			var knee := 1.7 if run else 0.95
			p["th_l"] = Vector3(a * s, 0, 0)
			p["th_r"] = Vector3(-a * s, 0, 0)
			p["sh_l"] = Vector3(-knee * maxf(0.0, c) - 0.05, 0, 0)
			p["sh_r"] = Vector3(-knee * maxf(0.0, -c) - 0.05, 0, 0)
			p["ft_l"] = Vector3(-(a * s - knee * maxf(0.0, c)) * 0.5, 0, 0)
			p["ft_r"] = Vector3(-(-a * s - knee * maxf(0.0, -c)) * 0.5, 0, 0)
			var arm := a * (1.0 if run else 0.85)
			p["ua_l"] = Vector3(-arm * s, 0, -0.1)
			p["ua_r"] = Vector3(arm * s, 0, 0.1)
			p["la_l"] = Vector3(1.4 if run else 0.3 + maxf(0.0, -s) * 0.3, 0, 0)
			p["la_r"] = Vector3(1.4 if run else 0.3 + maxf(0.0, s) * 0.3, 0, 0)
			p["spine"] = Vector3(-0.2 if run else -0.04, s * 0.12, 0)
			p["chest"] = Vector3(0, -s * 0.1, 0)
			p["head"] = Vector3(0.15 if run else 0.03, -s * 0.05, 0)
			off.y = (absf(s) * 0.06 - 0.05) if run else (absf(s) * 0.03 - 0.02)
		"jump":
			p["th_l"] = Vector3(0.9, 0, 0)
			p["sh_l"] = Vector3(-1.3, 0, 0)
			p["th_r"] = Vector3(-0.15, 0, 0)
			p["sh_r"] = Vector3(-0.5, 0, 0)
			p["ua_l"] = Vector3(0.6, 0, -0.6)
			p["ua_r"] = Vector3(0.6, 0, 0.6)
			p["la_l"] = Vector3(0.7, 0, 0)
			p["la_r"] = Vector3(0.7, 0, 0)
			p["spine"] = Vector3(-0.1, 0, 0)
		"fall":
			p["th_l"] = Vector3(0.4, 0, -0.1)
			p["th_r"] = Vector3(-0.1, 0, 0.1)
			p["sh_l"] = Vector3(-0.6, 0, 0)
			p["sh_r"] = Vector3(-0.3, 0, 0)
			p["ua_l"] = Vector3(0.3, 0, -1.3 + sin(t * 9.0) * 0.2)
			p["ua_r"] = Vector3(0.3, 0, 1.3 - sin(t * 9.0) * 0.2)
			p["la_l"] = Vector3(0.4, 0, 0)
			p["la_r"] = Vector3(0.4, 0, 0)
		"climb":
			p["ua_l"] = Vector3(2.75 + s * 0.35, 0, 0.1)
			p["ua_r"] = Vector3(2.75 - s * 0.35, 0, -0.1)
			p["la_l"] = Vector3(0.5 - s * 0.3, 0, 0)
			p["la_r"] = Vector3(0.5 + s * 0.3, 0, 0)
			p["th_l"] = Vector3(0.9 - s * 0.5, 0, 0)
			p["th_r"] = Vector3(0.9 + s * 0.5, 0, 0)
			p["sh_l"] = Vector3(-1.4 + s * 0.3, 0, 0)
			p["sh_r"] = Vector3(-1.4 - s * 0.3, 0, 0)
			p["head"] = Vector3(-0.3, 0, 0)
		"mantle":
			p["ua_l"] = Vector3(2.3, 0, 0)
			p["ua_r"] = Vector3(2.3, 0, 0)
			p["la_l"] = Vector3(0.9, 0, 0)
			p["la_r"] = Vector3(0.9, 0, 0)
			p["th_l"] = Vector3(1.4, 0, 0)
			p["sh_l"] = Vector3(-1.9, 0, 0)
			p["th_r"] = Vector3(0.5, 0, 0)
			p["sh_r"] = Vector3(-0.9, 0, 0)
			p["spine"] = Vector3(-0.35, 0, 0)
		"sit_bench":
			off.y = -0.03 if MB.shape > 0 else 0.0   # on a 0.45 m seat, feet on the floor (tests/sit_probe.gd)
			p["th_l"] = Vector3(1.57, 0, -0.06)
			p["th_r"] = Vector3(1.57, 0, 0.06)
			p["sh_l"] = Vector3(-1.42, 0, 0)
			p["sh_r"] = Vector3(-1.42, 0, 0)
			p["ft_l"] = Vector3(0.12, 0, 0)        # feet resting on the floor
			p["ft_r"] = Vector3(0.12, 0, 0)
			p["ua_l"] = Vector3(0.3, 0, -0.05)
			p["ua_r"] = Vector3(0.3, 0, 0.05)
			p["la_l"] = Vector3(0.9, 0, 0)
			p["la_r"] = Vector3(0.9, 0, 0)
			p["spine"] = Vector3(0.06, 0, 0)
			p["head"] = Vector3(sin(t * 0.3) * 0.1, sin(t * 0.25 + _seed) * 0.5, 0)
		"kneel":
			# On one knee (a proposal).
			off.y = -0.42 + (0.027 if MB.shape == 0 else 0.0)
			p["th_l"] = Vector3(1.5, 0, -0.08)
			p["sh_l"] = Vector3(-1.5, 0, 0)
			p["ft_l"] = Vector3(0.0, 0, 0)
			p["th_r"] = Vector3(-0.15, 0, 0.08)
			p["sh_r"] = Vector3(-1.6, 0, 0)       # the back shin along the ground
			p["ft_r"] = Vector3(-0.6, 0, 0)        # toes tucked on the ground (measured: tests/sit_probe.gd)
			p["spine"] = Vector3(0.05, 0, 0)
			p["head"] = Vector3(-0.2, 0, 0)
		"sit_ground":
			# Sitting on the ground: seat on the ground (hip joint 12 cm up), left knee
			# raised with that foot flat on the ground, right leg out along the ground,
			# hands resting on the knee and the lap. Every part stays above the ground:
			# left knee at about 0.43 m, its ankle about 8 cm up; the right leg lies
			# at hip height. (The old pose sank the shins into the ground.)
			off.y = -0.83 + (0.02 if MB.shape == 0 else 0.0)
			p["th_l"] = Vector3(2.25, 0, -0.1)
			p["sh_l"] = Vector3(-1.6, 0, 0)
			p["ft_l"] = Vector3(-0.6, 0, 0)
			p["th_r"] = Vector3(1.6, 0, 0.12)
			p["sh_r"] = Vector3(-0.06, 0, 0)
			p["ft_r"] = Vector3(-0.15, 0, 0)
			p["ua_l"] = Vector3(0.75, 0, -0.1)
			p["la_l"] = Vector3(0.7, 0, 0)
			p["ua_r"] = Vector3(0.35, 0, 0.15)
			p["la_r"] = Vector3(0.8, 0, 0)
			p["spine"] = Vector3(0.08, 0, 0)
			p["head"] = Vector3(-0.1, sin(t * 0.25 + _seed) * 0.5, 0)
		"swim":
			# Front crawl; the owner tilts the whole body flat on the water.
			p["ua_l"] = Vector3(1.6 + sin(phase) * 1.6, 0, -0.25 - maxf(0.0, cos(phase)) * 0.5)
			p["ua_r"] = Vector3(1.6 - sin(phase) * 1.6, 0, 0.25 + maxf(0.0, -cos(phase)) * 0.5)
			p["la_l"] = Vector3(0.3, 0, 0)
			p["la_r"] = Vector3(0.3, 0, 0)
			p["th_l"] = Vector3(sin(phase * 2.0) * 0.3 - 0.1, 0, 0)
			p["th_r"] = Vector3(-sin(phase * 2.0) * 0.3 - 0.1, 0, 0)
			p["sh_l"] = Vector3(-0.2, 0, 0)
			p["sh_r"] = Vector3(-0.2, 0, 0)
			p["ft_l"] = Vector3(0.6, 0, 0)
			p["ft_r"] = Vector3(0.6, 0, 0)
			p["head"] = Vector3(-0.9, sin(phase) * 0.4, 0)
		"ride":
			# Leaning forward to the handlebars, knees bent, feet on the pegs.
			p["th_l"] = Vector3(1.25, 0, -0.22)
			p["th_r"] = Vector3(1.25, 0, 0.22)
			p["sh_l"] = Vector3(-1.75, 0, 0)
			p["sh_r"] = Vector3(-1.75, 0, 0)
			p["ft_l"] = Vector3(0.5, 0, 0)
			p["ft_r"] = Vector3(0.5, 0, 0)
			# Torso, shoulders and elbows solved so both hands sit on the grips
			# (grips are 0.92 m ahead of the hips at hip height).
			p["spine"] = Vector3(-0.9, 0, 0)
			p["chest"] = Vector3(-0.15, 0, 0)
			p["head"] = Vector3(0.95, 0, 0)
			p["ua_l"] = Vector3(1.7, 0, -0.1)
			p["ua_r"] = Vector3(1.7, 0, 0.1)
			p["la_l"] = Vector3(0.7, 0, 0)
			p["la_r"] = Vector3(0.7, 0, 0)
		"tread":
			p["ua_l"] = Vector3(0.4, 0, -1.1 + sin(t * 3.0) * 0.3)
			p["ua_r"] = Vector3(0.4, 0, 1.1 - sin(t * 3.0) * 0.3)
			p["th_l"] = Vector3(0.4 + sin(t * 3.0) * 0.3, 0, 0)
			p["th_r"] = Vector3(0.4 - sin(t * 3.0) * 0.3, 0, 0)
			p["sh_l"] = Vector3(-0.6, 0, 0)
			p["sh_r"] = Vector3(-0.6, 0, 0)
		"dead":
			p["ua_l"] = Vector3(0, 0, -1.2)
			p["ua_r"] = Vector3(0, 0, 1.4)
			p["la_l"] = Vector3(0.3, 0, 0)
			p["th_l"] = Vector3(0.1, 0, -0.15)
			p["th_r"] = Vector3(0.0, 0, 0.2)
			p["sh_l"] = Vector3(-0.4, 0, 0)
			p["head"] = Vector3(0, 0.6, 0)

	if overlay != "":
		var k := clampf(overlay_t / maxf(overlay_len, 0.01), 0.0, 1.0)
		var ext := sin(k * PI)
		match overlay:
			"punch_r":
				p["ua_r"] = Vector3(0.7 + 0.9 * ext, 0, 0.1)
				p["la_r"] = Vector3(1.8 * (1.0 - ext), 0, 0)
				p["ua_l"] = Vector3(1.0, 0, -0.2)
				p["la_l"] = Vector3(1.9, 0, 0)
				p["chest"] = Vector3(0, -0.45 * ext, 0)
				p["spine"] = Vector3(-0.1, -0.2 * ext, 0)
			"punch_l":
				p["ua_l"] = Vector3(0.7 + 0.9 * ext, 0, -0.1)
				p["la_l"] = Vector3(1.8 * (1.0 - ext), 0, 0)
				p["ua_r"] = Vector3(1.0, 0, 0.2)
				p["la_r"] = Vector3(1.9, 0, 0)
				p["chest"] = Vector3(0, 0.45 * ext, 0)
				p["spine"] = Vector3(-0.1, 0.2 * ext, 0)
			"kick":
				p["th_r"] = Vector3(1.6 * ext, 0, 0)
				p["sh_r"] = Vector3(-0.3 * (1.0 - ext), 0, 0)
				p["th_l"] = Vector3(-0.1, 0, 0)
				p["sh_l"] = Vector3(-0.2, 0, 0)
				p["ua_l"] = Vector3(1.45, 0, -0.2)
				p["la_l"] = Vector3(1.9, 0, 0)
				p["ua_r"] = Vector3(0.4, 0, 0.6)
				p["spine"] = Vector3(0.25 * ext, 0, 0)
			"block":
				p["ua_l"] = Vector3(1.4, 0, 0.35)
				p["ua_r"] = Vector3(1.4, 0, -0.35)
				p["la_l"] = Vector3(2.0, 0, 0)
				p["la_r"] = Vector3(2.0, 0, 0)
				p["spine"] = Vector3(-0.15, 0, 0)
			"aim_pistol":
				p["ua_r"] = Vector3(1.55, 0, 0)
				p["la_r"] = Vector3(0.0, 0, 0)
				p["ua_l"] = Vector3(1.45, 0, 0.45)
				p["la_l"] = Vector3(0.35, 0, 0)
				p["chest"] = Vector3(0, 0.1, 0)
				p["head"] = Vector3.ZERO
			"aim_rifle":
				p["ua_r"] = Vector3(1.25, 0, 0.1)
				p["la_r"] = Vector3(0.6, 0, 0)
				p["ua_l"] = Vector3(1.5, 0, 0.5)
				p["la_l"] = Vector3(0.15, 0, 0)
				p["chest"] = Vector3(0, 0.25, 0)
				p["head"] = Vector3(0.05, -0.2, 0)
			"wave":
				p["ua_r"] = Vector3(0.2, 0, 2.6)
				p["la_r"] = Vector3(0, 0, sin(overlay_t * 9.0) * 0.55)
				p["head"] = Vector3(0, 0, 0.1)
			"raise_hand":
				p["ua_r"] = Vector3(3.0, 0, -0.1)
				p["la_r"] = Vector3(0.1, 0, 0)
			"point":
				p["ua_r"] = Vector3(1.55, 0, -0.1)
				p["la_r"] = Vector3(0.0, 0, 0)
				p["chest"] = Vector3(0, -0.25, 0)
			"yoga_tree":
				# palms together above the head, one foot on the other knee
				p["ua_l"] = Vector3(2.95, 0, 0.12)
				p["ua_r"] = Vector3(2.95, 0, -0.12)
				p["la_l"] = Vector3(0.35, 0, 0)
				p["la_r"] = Vector3(0.35, 0, 0)
				p["th_r"] = Vector3(0.5, 0, 0.9)
				p["sh_r"] = Vector3(-1.9, 0, 0)
			"yoga_warrior":
				# arms out wide, front knee bent, back leg long
				p["ua_l"] = Vector3(0, 0, -1.5)
				p["ua_r"] = Vector3(0, 0, 1.5)
				p["th_l"] = Vector3(0.9, 0, 0)
				p["sh_l"] = Vector3(-0.9, 0, 0)
				p["th_r"] = Vector3(-0.45, 0, 0)
			"hands_up":
				p["ua_l"] = Vector3(2.9, 0, 0.25)
				p["ua_r"] = Vector3(2.9, 0, -0.25)
				p["la_l"] = Vector3(0.6, 0, 0)
				p["la_r"] = Vector3(0.6, 0, 0)
			"eat":
				p["ua_r"] = Vector3(0.95, 0, 0.1)
				p["la_r"] = Vector3(2.3 + sin(overlay_t * 7.0) * 0.15, 0, 0)
				p["head"] = Vector3(0.12, 0, 0)
			"phone":
				p["ua_r"] = Vector3(0.6, 0, 0.1)
				p["la_r"] = Vector3(1.9, 0, 0)
				p["head"] = Vector3(0.4, 0, 0)
			"give":
				# Holding something out with both hands.
				p["ua_l"] = Vector3(1.1, 0, -0.1)
				p["ua_r"] = Vector3(1.1, 0, 0.1)
				p["la_l"] = Vector3(0.35, 0, 0)
				p["la_r"] = Vector3(0.35, 0, 0)
			"carry":
				p["ua_l"] = Vector3(0.75, 0, -0.35)
				p["ua_r"] = Vector3(0.75, 0, 0.35)
				p["la_l"] = Vector3(0.9, 0, 0)
				p["la_r"] = Vector3(0.9, 0, 0)
				p["spine"] = Vector3(-0.08, 0, 0)
			"toast":
				p["ua_r"] = Vector3(2.4, 0, 0.2)
				p["la_r"] = Vector3(0.6, 0, 0)
			"cook":
				var st := sin(overlay_t * 6.0)
				p["ua_r"] = Vector3(0.9, 0, 0.15 + st * 0.15)
				p["la_r"] = Vector3(0.9 + st * 0.2, 0, 0)
				p["ua_l"] = Vector3(0.8, 0, -0.2)
				p["la_l"] = Vector3(1.0, 0, 0)
				p["spine"] = Vector3(0.12, 0, 0)
				p["head"] = Vector3(0.45, 0, 0)
			"eat":
				var bite := maxf(0.0, sin(overlay_t * 2.2))
				p["ua_r"] = Vector3(0.5 + bite * 0.6, 0, 0.2)
				p["la_r"] = Vector3(1.2 + bite * 1.0, 0, 0)
				p["ua_l"] = Vector3(0.5, 0, -0.1)
				p["la_l"] = Vector3(1.0, 0, 0)
			"clap":
				var cl := absf(sin(overlay_t * 9.0))
				p["ua_l"] = Vector3(1.1, 0, -0.3 + cl * 0.35)
				p["ua_r"] = Vector3(1.1, 0, 0.3 - cl * 0.35)
				p["la_l"] = Vector3(0.8, 0, 0)
				p["la_r"] = Vector3(0.8, 0, 0)
			"laugh":
				p["spine"] = Vector3(0.15 + absf(sin(overlay_t * 10.0)) * 0.12, 0, 0)
				p["head"] = Vector3(-0.3, 0, 0)
				p["ua_l"] = Vector3(0.4, 0, -0.1)
				p["la_l"] = Vector3(1.6, 0, 0)
			"hit":
				p["spine"] = Vector3(0.35 * (1.0 - k), 0, 0.1)
				p["head"] = Vector3(-0.3 * (1.0 - k), 0, 0)
				p["ua_l"] = Vector3(0.5, 0, -0.5)
				p["ua_r"] = Vector3(0.5, 0, 0.5)
			"dance1":
				var d := sin(overlay_t * 4.5)
				p["ua_l"] = Vector3(0, 0, -2.6 + d * 0.3)
				p["ua_r"] = Vector3(0, 0, 2.6 + d * 0.3)
				p["la_l"] = Vector3(0, 0, -0.4 * d)
				p["la_r"] = Vector3(0, 0, -0.4 * d)
				p["spine"] = Vector3(0, 0, d * 0.15)
				p["chest"] = Vector3(0, 0, -d * 0.1)
				p["th_l"] = Vector3(0.2, 0, 0)
				p["th_r"] = Vector3(0.2, 0, 0)
				p["sh_l"] = Vector3(-0.35 - absf(d) * 0.2, 0, 0)
				p["sh_r"] = Vector3(-0.35 - absf(d) * 0.2, 0, 0)
				p["head"] = Vector3(0, d * 0.3, 0)
				off += Vector3(d * 0.06, -0.06 + absf(d) * 0.04, 0)
			"dance2":
				var d := sin(overlay_t * 8.0)
				var step := sin(overlay_t * 4.0)
				p["ua_r"] = Vector3(2.0 + d * 0.8, 0, 0.2)
				p["la_r"] = Vector3(0.5, 0, 0)
				p["ua_l"] = Vector3(0.5, 0, -0.3)
				p["la_l"] = Vector3(1.6, 0, 0)
				p["th_l"] = Vector3(maxf(0.0, step) * 0.7, 0, 0)
				p["sh_l"] = Vector3(-maxf(0.0, step) * 1.2, 0, 0)
				p["th_r"] = Vector3(maxf(0.0, -step) * 0.7, 0, 0)
				p["sh_r"] = Vector3(-maxf(0.0, -step) * 1.2, 0, 0)
				p["head"] = Vector3(d * 0.15, 0, 0)
				p["spine"] = Vector3(-0.1, step * 0.2, 0)
				off.y += absf(d) * 0.05
			"hug":
				p["ua_l"] = Vector3(1.35, 0, 0.55)
				p["ua_r"] = Vector3(1.35, 0, -0.55)
				p["la_l"] = Vector3(0.0, -1.2, 0)
				p["la_r"] = Vector3(0.0, 1.2, 0)
				p["head"] = Vector3(0.1, 0.35, 0)
				p["spine"] = Vector3(-0.08, 0, 0)
			"kiss":
				p["ua_l"] = Vector3(1.1, 0, 0.5)
				p["ua_r"] = Vector3(1.1, 0, -0.5)
				p["la_l"] = Vector3(0.6, -0.8, 0)
				p["la_r"] = Vector3(0.6, 0.8, 0)
				p["spine"] = Vector3(-0.12 * ext, 0, 0)
				p["head"] = Vector3(-0.15 - 0.15 * ext, 0, 0.25)
			"cuddle_a", "cuddle_b":
				# lying half on the side, facing each other: arms close along the body
				# (under the blanket), head turned to the other (a: to their right, b: left)
				var hs := -1.0 if overlay == "cuddle_a" else 1.0
				p["ua_l"] = Vector3(0.0, 0, 0.3)
				p["ua_r"] = Vector3(0.0, 0, -0.3)
				p["la_l"] = Vector3(0.2, 0, 0)
				p["la_r"] = Vector3(0.2, 0, 0)
				p["head"] = Vector3(0.05, 0.55 * hs, 0)
				p["th_l"] = Vector3(0.25, 0, 0)
				p["th_r"] = Vector3(0.3, 0, 0)
				p["sh_l"] = Vector3(-0.35, 0, 0)
				p["sh_r"] = Vector3(-0.4, 0, 0)
			"hold_hand":
				p["ua_r"] = Vector3(0.35, 0, 0.35)
				p["la_r"] = Vector3(0.25, 0, 0)
			"hold_hand_l":
				p["ua_l"] = Vector3(0.35, 0, -0.35)
				p["la_l"] = Vector3(0.25, 0, 0)
			"heart_hands":
				p["ua_l"] = Vector3(2.4, 0, -0.35)
				p["ua_r"] = Vector3(2.4, 0, 0.35)
				p["la_l"] = Vector3(1.2, 0, 0)
				p["la_r"] = Vector3(1.2, 0, 0)
			"slow_dance":
				var sw := sin(overlay_t * 1.8)
				p["ua_l"] = Vector3(1.9, 0, 0.6)
				p["ua_r"] = Vector3(1.9, 0, -0.6)
				p["la_l"] = Vector3(1.1, 0, 0)
				p["la_r"] = Vector3(1.1, 0, 0)
				p["spine"] = Vector3(0, 0, sw * 0.08)
				p["hips"] = Vector3(0, sw * 0.25, 0)
				off.x += sw * 0.05
			"cheer":
				var c2 := absf(sin(overlay_t * 7.0))
				p["ua_l"] = Vector3(0.2, 0, -2.8)
				p["ua_r"] = Vector3(0.2, 0, 2.8)
				p["la_l"] = Vector3(0, 0, -0.3)
				p["la_r"] = Vector3(0, 0, 0.3)
				off.y += c2 * 0.12
			"high_five":
				p["ua_r"] = Vector3(2.4 + 0.3 * ext, 0, 0.1)
				p["la_r"] = Vector3(0.2, 0, 0)
			"selfie":
				p["ua_r"] = Vector3(1.9, 0, -0.5)
				p["la_r"] = Vector3(0.6, 0, 0)
				p["head"] = Vector3(-0.1, -0.3, 0.1)
				p["ua_l"] = Vector3(0.6, 0, -0.9)
			"fish":
				var bob := sin(overlay_t * 2.0) * 0.05
				p["ua_l"] = Vector3(1.1 + bob, 0, 0.3)
				p["ua_r"] = Vector3(1.1 + bob, 0, -0.3)
				p["la_l"] = Vector3(0.4, 0, 0)
				p["la_r"] = Vector3(0.4, 0, 0)
			"photo":
				p["ua_l"] = Vector3(1.2, 0, 0.6)
				p["ua_r"] = Vector3(1.2, 0, -0.6)
				p["la_l"] = Vector3(1.7, 0, 0)
				p["la_r"] = Vector3(1.7, 0, 0)
				p["head"] = Vector3(0.05, 0, 0)
			"dance3":
				var b1 := 1.0 if sin(overlay_t * 3.0) > 0.0 else 0.0
				var b2 := 1.0 - b1
				p["ua_l"] = Vector3(1.57 * b1, 0, -0.2)
				p["la_l"] = Vector3(1.57 * b2, 0, 0)
				p["ua_r"] = Vector3(1.57 * b2, 0, 0.2)
				p["la_r"] = Vector3(1.57 * b1, 0, 0)
				p["head"] = Vector3(0, 0.6 * (b1 - b2), 0)
				p["spine"] = Vector3(0, 0.3 * (b1 - b2), 0)
				p["th_l"] = Vector3(0.3 * b1, 0, 0)
				p["sh_l"] = Vector3(-0.6 * b1, 0, 0)
				p["th_r"] = Vector3(0.3 * b2, 0, 0)
				p["sh_r"] = Vector3(-0.6 * b2, 0, 0)
	return [p, off]


# ---------------------------------------------------------------- tattoos
# Each tattoo is a small picture on the skin, on its bone, shown only where
# the skin is bare (clothes and Needleworks pieces cover it).
const TATTOO_BONES := ["chest", "spine", "ua_l", "ua_r", "la_l", "la_r", "sh_l", "sh_r", "hips", "th_l", "th_r"]
const MASK_N := 16


# For every tattoo spot: which parts of the square are on bare skin. Looks
# along the spot's face at the outermost box under each cell: skin there =
# ink shows, anything else (a strap, a band, a sleeve) = covered. The ink
# sits just above the outermost skin. [mask bytes, position, rot_y, share shown]
static func _ink_masks(rec: Array, skin: Color, dims: Dictionary) -> Dictionary:
	var out := {}
	for sp in Tattoo.SPOTS:
		var sid: String = sp[0]
		var pl: Array = Tattoo.place(sid, dims)
		out[sid] = _mask_one(rec, skin, sp[2], pl[0], Basis(Vector3.UP, float(pl[1])), sp[4])
		out[sid].insert(2, float(pl[1]))        # [mask, pos, rot_y, share shown]
	return out


# One tattoo square on a bone: pos (bone space), bs (its face: x across, y up,
# z out of the skin), size. [mask bytes, position on the skin, share shown]
static func _mask_one(rec: Array, skin: Color, bone: String, pos: Vector3, bs: Basis, size: float) -> Array:
	var skins := [skin, skin.darkened(0.1), skin.darkened(0.15), skin.darkened(0.25)]
	var n := bs * Vector3(0, 0, 1)
	var u := bs * Vector3(1, 0, 0)
	var v := bs * Vector3(0, 1, 0)
	var mask := PackedByteArray()
	mask.resize(MASK_N * MASK_N)
	var shown := 0
	var outer := -9.0
	for j in MASK_N:
		for i in MASK_N:
			var c := pos + u * ((i + 0.5) / MASK_N - 0.5) * size + v * (0.5 - (j + 0.5) / MASK_N) * size
			var best := -9.0
			var best_col := Color.BLACK
			for b in rec:
				if b[0] != bone:
					continue
				var bc: Vector3 = b[1]
				var hs: Vector3 = (b[2] as Vector3) * 0.5
				var d := c - bc
				# Inside the box across the face (the two directions along the skin)?
				var t1 := absf(d.dot(u)) <= absf((hs * u.abs()).length()) + 0.0005
				var t2 := absf(d.dot(v)) <= absf((hs * v.abs()).length()) + 0.0005
				if not (t1 and t2):
					continue
				var o: float = bc.dot(n) + (hs * n.abs()).length()
				if o > best:
					best = o
					best_col = b[3]
			var ok := false
			if best > -9.0:
				for sc in skins:
					if best_col.is_equal_approx(sc):
						ok = true
						break
			if ok:
				shown += 1
				outer = maxf(outer, best)
			mask[j * MASK_N + i] = 255 if ok else 0
	var p2 := pos
	if outer > -9.0:
		# Ink right on the outermost skin, a hair above it.
		p2 += n * (outer + 0.0025 - pos.dot(n))
	return [mask, p2, float(shown) / (MASK_N * MASK_N)]


# A tattoo placed anywhere (Ink Studio pointer): [design, ink, bone, x, y, z,
# yaw, rot (deg, turned in the skin's plane), size]. Its face basis.
static func free_basis(d: Array) -> Basis:
	return Basis(Vector3.UP, float(d[6])) * Basis(Vector3(0, 0, 1), deg_to_rad(float(d[7])))


static func free_mask(info: Dictionary, d: Array) -> Array:
	if not info.has("cmask"):
		info["cmask"] = {}
	var k := var_to_str(d.slice(2))
	if not info.cmask.has(k):
		if info.cmask.size() > 60:
			info.cmask.clear()
		info.cmask[k] = _mask_one(info.get("rec", []), info.get("skin", Color.WHITE), String(d[2]), Vector3(float(d[3]), float(d[4]), float(d[5])), free_basis(d), float(d[8]))
	return info.cmask[k]


# Where a line from `from` toward `to` (world) first meets this body's skin
# boxes: {bone, pos (bone space), yaw, world, normal} or {} (missed, or a top /
# bottom face, which can't take a tattoo).
func pick_skin(from: Vector3, to: Vector3) -> Dictionary:
	var rec: Array = cur_skin.get("rec", [])
	var dirw := (to - from).normalized()
	var best_t := INF
	var out := {}
	for b in rec:
		var bi: int = _idx.get(String(b[0]), -1)
		if bi < 0:
			continue
		var bt: Transform3D = skel.global_transform * skel.get_bone_global_pose(bi)
		var inv := bt.affine_inverse()
		var o: Vector3 = inv * from
		var dl: Vector3 = (inv.basis * dirw)
		var c: Vector3 = b[1]
		var hs: Vector3 = (b[2] as Vector3) * 0.5
		var tmin := -INF
		var tmax := INF
		var axis := -1
		var sgn := 0.0
		var ok := true
		for ax in 3:
			var oo: float = o[ax] - c[ax]
			if absf(dl[ax]) < 1e-6:
				if absf(oo) > hs[ax]:
					ok = false
					break
				continue
			var t1: float = (-hs[ax] - oo) / dl[ax]
			var t2: float = (hs[ax] - oo) / dl[ax]
			var s1 := -1.0
			if t1 > t2:
				var tt := t1
				t1 = t2
				t2 = tt
				s1 = 1.0
			if t1 > tmin:
				tmin = t1
				axis = ax
				sgn = s1
			tmax = minf(tmax, t2)
		if not ok or tmin > tmax or tmin < 0.0 or axis < 0:
			continue
		if tmin < best_t:
			var nl := Vector3.ZERO
			nl[axis] = sgn
			if absf(nl.y) > 0.5:
				continue
			best_t = tmin
			var hl: Vector3 = o + dl * tmin
			out = {"bone": String(b[0]), "pos": hl, "yaw": atan2(nl.x, nl.z), "world": bt * hl, "normal": (bt.basis * nl).normalized()}
	return out


# Masks and which zones show any bare skin, worked out once per look.
static func _masks_of(info: Dictionary) -> Dictionary:
	if not info.has("masks"):
		info["masks"] = _ink_masks(info.get("rec", []), info.get("skin", Color.WHITE), info.get("dims", {}))
		var zv := {}
		for sid in info.masks:
			var zn: String = Tattoo.spot(sid)[3]
			zv[zn] = bool(zv.get(zn, false)) or float(info.masks[sid][3]) > 0.12
		info["zones"] = zv
	return info.masks


static func bare_zones(look: Dictionary) -> Dictionary:
	var l := look
	var garments: Array = look.get("garments", [])
	if not garments.is_empty():
		l = Garment.base_look(look)
	# (same key as warm(): the look plus the graphics level, or nothing is found
	# and every spot reads as covered)
	var key := var_to_str(l) + str(MB.shape)
	if not _skin_cache.has(key):
		warm(l)
	var info: Dictionary = _skin_cache.get(key, {})
	_masks_of(info)
	var z: Dictionary = (info.get("zones", {}) as Dictionary).duplicate()
	for gp in garments:
		for zone in Tattoo.GARMENT_COVERS.get(String(gp[0]), []):
			z[zone] = false
	return z


func _tattoos(look: Dictionary, skin_info: Dictionary, garments: Array) -> void:
	var tt: Dictionary = Tattoo.of(look)
	if tt.is_empty():
		return
	var masks: Dictionary = _masks_of(skin_info)
	# Untitled Needleworks pieces are worn over the skin as their own meshes,
	# so they cover the ink exactly where the cloth is (a plunge neckline or
	# an open back leaves it showing). The ink is under them, on the skin.
	var zones: Dictionary = (skin_info.get("zones", {}) as Dictionary).duplicate()
	for sid in tt:
		if String(sid).begins_with("x"):
			_free_tattoo(String(sid), tt[sid], skin_info)
			continue
		var sp: Array = Tattoo.spot(String(sid))
		if sp.is_empty() or not zones.get(sp[3], false) or not masks.has(sid):
			continue
		var mk: Array = masks[sid]
		if float(mk[3]) <= 0.0:
			continue
		var d: Array = tt[sid]
		var at := BoneAttachment3D.new()
		at.bone_name = sp[2]
		skel.add_child(at)
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(sp[4], sp[4])
		q.mesh = qm
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		q.material_override = Tattoo.material(String(d[0]), int(d[1]) if d.size() > 1 else 0, mk[0], MASK_N)
		q.position = _on_skin(skin_info, String(sp[2]), mk[1], Basis(Vector3.UP, mk[2]).z)
		q.rotation.y = mk[2]
		q.name = "tattoo_" + String(sid)
		at.add_child(q)


# Medium+: the ink sits on the real body's skin, not on the old box surface.
func _on_skin(skin_info: Dictionary, bone: String, local: Vector3, n: Vector3) -> Vector3:
	var surf: Array = skin_info.get("surf", [])
	if surf.is_empty() or not _rest.has(bone):
		return local
	var base := Vector3.ZERO
	var b := bone
	while b != "":
		base += _rest[b]
		b = _parent_of(b)
	var p: Vector3 = base + local
	n = n.normalized()
	var best := -INF
	for e in surf:
		var v: Vector3 = e[1]
		var d: Vector3 = v - p
		var t := d.dot(n)
		if t < -0.12 or t > 0.08:
			continue
		if (d - n * t).length() < 0.035 and t > best:
			best = t
	if best == -INF:
		return local
	return local + n * (best + 0.004)


func _parent_of(bone: String) -> String:
	for b in BONES:
		if b[0] == bone:
			return b[1]
	return ""


func _free_tattoo(sid: String, d: Array, skin_info: Dictionary) -> void:
	if d.size() < 9 or not _idx.has(String(d[2])):
		return
	var mk: Array = free_mask(skin_info, d)
	if float(mk[2]) <= 0.0:
		return
	var at := BoneAttachment3D.new()
	at.bone_name = String(d[2])
	skel.add_child(at)
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(float(d[8]), float(d[8]))
	q.mesh = qm
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	q.material_override = Tattoo.material(String(d[0]), int(d[1]), mk[0], MASK_N)
	q.basis = free_basis(d)
	q.position = _on_skin(skin_info, String(d[2]), mk[1], q.basis.z)
	q.name = "tattoo_" + sid
	at.add_child(q)
