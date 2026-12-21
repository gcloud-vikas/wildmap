# Animals around you: deer, rabbits and boars in the forest, goats and snow
# foxes up in the snow, camels and lizards in the desert, cows and sheep on
# the farms, wild horses on the dry plains, a stray dog or cat in town, fish
# in rivers, dolphins out at sea and birds in the sky. They're spawned near
# you and removed when you're far away, so they cost almost nothing.
extends Node3D

const MB = preload("res://scripts/mesh_builder.gd")

var main
var animals: Array = []      # {node, kind, state, t, target, speed, home}
var birds: Array = []        # flocks: {node, wings, vel, t}
var _meshes := {}
var _legs := {}              # kind -> {mesh, hips: [Vector3], h}
var _t := 0.0
var _rng := RandomNumberGenerator.new()
var _model_h := {}           # model file -> its standing height in metres (measured once)

# Real animated animals (free CC0 models: Quaternius, and a cat from Vuena) on
# Medium and up; Low keeps the block animals. kind -> [file, height m, tints {material: colour}]
const MODELS := {
	"deer": ["Deer.glb", 1.55, {}],
	"cow": ["Cow.glb", 1.55, {}],
	"horse": ["Horse.glb", 1.95, {}],
	"dog": ["ShibaInu.glb", 0.62, {}],
	"snowfox": ["Fox.glb", 0.55, {"Main": Color("f4f6f8"), "Main_Light": Color("ffffff"), "Grey": Color("dfe5ea")}],
	"goat": ["Alpaca.glb", 1.05, {"Main": Color("eceff1"), "Main_Light": Color("ffffff"), "Main_Dark": Color("9e9e9e")}],
	"camel": ["Alpaca.glb", 2.1, {"Main": Color("c9a26b"), "Main_Light": Color("dcc08f"), "Main_Dark": Color("9c7646")}],
	"cat": ["Cat.glb", 0.42, {}],
	"sheep": ["Sheep.fbx", 1.8, {}],
	"boar": ["Pig.fbx", 0.8, {"Material.003": Color("5d4037"), "Material": Color("3e2723")}],
}
# Each model's clip names: idle, walk, run, graze.
const CLIPS := {
	"Cat.glb": ["idle", "walk", "run", "eat"],
	"Sheep.fbx": ["Armature|Idle", "", "", ""],
	"Pig.fbx": ["Armature|Idle", "", "", ""],
}

# kind: [body colour, size scale, walk speed, run speed, shy (flees), sound]
const KINDS := {
	"deer": [Color("8d5a3a"), 1.0, 1.4, 9.0, true],
	"rabbit": [Color("a1887f"), 0.35, 1.2, 7.0, true],
	"boar": [Color("4e3b31"), 0.75, 1.0, 6.0, true],
	"goat": [Color("eceff1"), 0.75, 1.0, 5.5, true],
	"snowfox": [Color("fafafa"), 0.5, 1.4, 8.0, true],
	"camel": [Color("c9a26b"), 1.4, 0.9, 3.5, false],
	"lizard": [Color("8d9b3a"), 0.25, 0.8, 5.0, true],
	"cow": [Color("fafafa"), 1.15, 0.5, 2.0, false],
	"sheep": [Color("f5f5f0"), 0.7, 0.6, 3.0, true],
	"horse": [Color("6d4c41"), 1.25, 1.2, 10.0, true],
	"dog": [Color("c8a165"), 0.6, 1.6, 6.0, false],
	"cat": [Color("ff9800"), 0.4, 1.0, 5.0, true],
	"fish": [Color("90a4ae"), 0.4, 1.2, 4.0, true],
	"dolphin": [Color("78909c"), 1.3, 6.0, 9.0, false],
}

const BY_BIOME := {
	"forest": ["deer", "deer", "rabbit", "boar"],
	"meadow": ["rabbit", "deer", "horse"],
	"farm": ["cow", "cow", "sheep", "sheep", "horse"],
	"dry": ["horse", "rabbit", "lizard"],
	"desert": ["camel", "camel", "lizard"],
	"snow": ["goat", "goat", "snowfox"],
	"coast": ["rabbit", "dog"],
}


func _ready() -> void:
	_rng.randomize()


func _mesh(kind: String) -> ArrayMesh:
	if _meshes.has(kind):
		return _meshes[kind]
	var mb := MB.new()
	var k: Array = KINDS[kind]
	var c: Color = k[0]
	var dark := c.darkened(0.35)
	match kind:
		"fish":
			mb.add_box(Vector3(0, 0, 0), Vector3(0.12, 0.22, 0.55), c)
			mb.add_box(Vector3(0, 0, -0.34), Vector3(0.04, 0.22, 0.16), dark)
			mb.add_box(Vector3(0, 0.05, 0.18), Vector3(0.13, 0.05, 0.05), Color("ffca28"))
		"dolphin":
			mb.add_box(Vector3(0, 0, 0), Vector3(0.6, 0.6, 2.2), c)
			mb.add_box(Vector3(0, -0.12, 0.05), Vector3(0.5, 0.3, 1.8), Color("cfd8dc"))
			mb.add_box(Vector3(0, -0.05, 1.3), Vector3(0.2, 0.18, 0.5), c)
			mb.add_box(Vector3(0, 0.45, -0.1), Vector3(0.08, 0.45, 0.4), c, Basis(Vector3.RIGHT, -0.4))
			mb.add_box(Vector3(0, 0, -1.25), Vector3(0.9, 0.08, 0.3), dark)
			for sx in [-0.4, 0.4]:
				mb.add_box(Vector3(sx, -0.15, 0.4), Vector3(0.4, 0.05, 0.25), c)
		"lizard":
			mb.add_box(Vector3(0, 0.08, 0), Vector3(0.14, 0.08, 0.4), c)
			mb.add_box(Vector3(0, 0.07, -0.35), Vector3(0.05, 0.05, 0.35), c)
			mb.add_box(Vector3(0, 0.08, 0.25), Vector3(0.1, 0.07, 0.12), dark)
			for sx in [-0.1, 0.1]:
				for sz in [-0.12, 0.12]:
					mb.add_box(Vector3(sx, 0.04, sz), Vector3(0.06, 0.04, 0.04), dark)
		_:
			# Four-legged: body, neck and head, ears, legs, tail.
			var s: float = k[1]
			var long := 1.0 if kind != "camel" else 1.15
			var leg_h := 0.75 * s * (1.35 if kind in ["horse", "deer", "camel"] else 1.0)
			if kind in ["rabbit", "cat", "snowfox", "dog"]:
				leg_h = 0.55 * s
			var body := Vector3(0.5 * s, 0.5 * s, 1.1 * s * long)
			mb.add_box(Vector3(0, leg_h + body.y / 2.0, 0), body, c)
			var head_y := leg_h + body.y * (1.1 if kind in ["horse", "deer", "camel", "goat"] else 0.8)
			var head_z := body.z / 2.0 + 0.15 * s
			if kind in ["horse", "deer", "camel"]:
				mb.add_box(Vector3(0, leg_h + body.y + 0.25 * s, body.z / 2.0), Vector3(0.22 * s, 0.6 * s, 0.25 * s), c, Basis(Vector3.RIGHT, -0.5))
				head_y = leg_h + body.y + 0.55 * s
				head_z = body.z / 2.0 + 0.25 * s
			mb.add_box(Vector3(0, head_y, head_z), Vector3(0.28 * s, 0.28 * s, 0.4 * s), c)
			mb.add_box(Vector3(0, head_y - 0.04 * s, head_z + 0.22 * s), Vector3(0.18 * s, 0.16 * s, 0.1 * s), dark)
			for ex in [-0.08, 0.08]:
				mb.add_box(Vector3(ex * s, head_y + 0.05 * s, head_z + 0.2 * s), Vector3(0.04 * s, 0.04 * s, 0.02), Color("111111"))
			if kind == "rabbit":
				for ex in [-0.06, 0.06]:
					mb.add_box(Vector3(ex, head_y + 0.28 * s, head_z - 0.05), Vector3(0.05, 0.35 * s * 2.0, 0.05), c)
			elif kind in ["cat", "snowfox", "dog", "deer", "goat", "horse"]:
				for ex in [-0.1, 0.1]:
					mb.add_box(Vector3(ex * s, head_y + 0.18 * s, head_z - 0.05 * s), Vector3(0.07 * s, 0.14 * s, 0.05 * s), c)
			if kind == "deer":
				for ex in [-0.1, 0.1]:
					mb.add_box(Vector3(ex, head_y + 0.35, head_z - 0.05), Vector3(0.04, 0.4, 0.04), Color("5d4037"))
					mb.add_box(Vector3(ex * 1.8, head_y + 0.5, head_z - 0.05), Vector3(0.2, 0.04, 0.04), Color("5d4037"))
			if kind == "goat":
				for ex in [-0.08, 0.08]:
					mb.add_box(Vector3(ex, head_y + 0.2, head_z - 0.12), Vector3(0.05, 0.25, 0.05), Color("8d8d8d"), Basis(Vector3.RIGHT, -0.6))
			if kind == "camel":
				mb.add_box(Vector3(0, leg_h + body.y + 0.2 * s, -0.1 * s), Vector3(0.4 * s, 0.4 * s, 0.45 * s), c)
			if kind == "cow":
				mb.add_box(Vector3(0.26 * s, leg_h + body.y * 0.6, 0.1), Vector3(0.02, 0.3 * s, 0.4 * s), Color("212121"))
				mb.add_box(Vector3(-0.26 * s, leg_h + body.y * 0.5, -0.2), Vector3(0.02, 0.25 * s, 0.35 * s), Color("212121"))
			if kind == "sheep":
				mb.add_box(Vector3(0, leg_h + body.y / 2.0, 0), body + Vector3(0.12, 0.12, 0.1), Color("fafafa"))
				mb.add_box(Vector3(0, head_y, head_z), Vector3(0.26 * s, 0.26 * s, 0.38 * s), Color("37474f"))
			if kind == "horse":
				mb.add_box(Vector3(0, leg_h + body.y + 0.3 * s, body.z / 2.0 - 0.05), Vector3(0.06, 0.5 * s, 0.2 * s), Color("3e2723"), Basis(Vector3.RIGHT, -0.5))
			# Legs are separate parts hinged at the hip, so they can walk.
			var lw := 0.12 * s if kind != "rabbit" else 0.08
			var hips: Array = []
			for lx in [-body.x / 2.0 + lw, body.x / 2.0 - lw]:
				for lz in [-body.z / 2.0 + lw * 1.5, body.z / 2.0 - lw * 1.5]:
					hips.append(Vector3(lx, leg_h, lz))
			var lmb := MB.new()
			lmb.add_box(Vector3(0, -leg_h / 2.0, 0), Vector3(lw, leg_h, lw), dark if kind != "cow" else c)
			lmb.add_box(Vector3(0, -leg_h + 0.03, 0.01), Vector3(lw * 1.1, 0.06, lw * 1.2), c.darkened(0.6))
			_legs[kind] = {"mesh": lmb.build(MB.vc_material()), "hips": hips, "h": leg_h}
			mb.add_box(Vector3(0, leg_h + body.y * 0.7, -body.z / 2.0 - 0.1 * s), Vector3(0.07 * s, 0.07 * s, 0.3 * s), c if kind != "horse" else Color("3e2723"), Basis(Vector3.RIGHT, 0.6))
	var m := mb.build(MB.vc_material())
	_meshes[kind] = m
	return m


func _bird_mesh(sea: bool) -> Array:
	var key := "bird_s" if sea else "bird"
	if _meshes.has(key):
		return _meshes[key]
	var col := Color("fafafa") if sea else Color("37474f")
	var bm := MB.new()
	bm.add_box(Vector3.ZERO, Vector3(0.14, 0.12, 0.45), col)
	bm.add_box(Vector3(0, 0.02, 0.28), Vector3(0.1, 0.1, 0.12), col)
	bm.add_box(Vector3(0, 0.0, 0.36), Vector3(0.04, 0.03, 0.08), Color("ffb300"))
	bm.add_box(Vector3(0, 0.0, -0.28), Vector3(0.18, 0.03, 0.12), col.darkened(0.2))
	var wm := MB.new()
	wm.add_box(Vector3(0.28, 0, 0), Vector3(0.5, 0.03, 0.2), col.darkened(0.1) if sea else col)
	var out := [bm.build(MB.vc_material()), wm.build(MB.vc_material())]
	_meshes[key] = out
	return out


func _max_land() -> int:
	return [5, 8, 11][clampi(main.settings.quality, 0, 2)]


func _process(delta: float) -> void:
	if main == null or main.in_menu or main.player == null or main.terrain == null:
		return
	var pp: Vector3 = main.player.global_position
	var inside: bool = main.interiors.inside()
	_update_animals(delta, pp)
	_update_birds(delta, pp)
	_t -= delta
	if _t > 0.0:
		return
	_t = 1.2
	if inside or main.cutscene.playing:
		return
	# Remove what's far away.
	for i in range(animals.size() - 1, -1, -1):
		var a: Dictionary = animals[i]
		if not is_instance_valid(a.node) or a.node.global_position.distance_to(pp) > 230.0:
			if is_instance_valid(a.node):
				_keep_model(a)
				a.node.queue_free()
			animals.remove_at(i)
	for i in range(birds.size() - 1, -1, -1):
		var f: Dictionary = birds[i]
		if f.node.global_position.distance_to(pp) > 320.0:
			f.node.queue_free()
			birds.remove_at(i)
	# Driving fast: no new animals (you'd be past them before they're seen, and
	# making and dropping them nonstop ate phone memory).
	var pl = main.player
	if pl.is_driving() and pl.vehicle is RigidBody3D and (pl.vehicle as RigidBody3D).linear_velocity.length() > 22.0:
		return
	_spawn_land(pp)
	_spawn_water(pp)
	_spawn_birds(pp)


func _count(kinds: Array) -> int:
	return animals.filter(func(a): return a.kind in kinds).size()


func _spawn_land(pp: Vector3) -> void:
	var T = main.terrain
	var in_city: bool = absf(pp.x) < main.world.city_half() + 20.0 and absf(pp.z) < main.world.city_half() + 20.0
	var town: bool = in_city or T.near_settlement(pp.x, pp.z, 140.0)
	# Pets: one or two strays in town.
	if town and _count(["dog", "cat"]) < 2 and _rng.randf() < 0.25:
		var a := _rng.randf() * TAU
		var p := pp + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(25.0, 45.0)
		_add(["dog", "dog", "cat"][_rng.randi() % 3], p)
	if in_city:
		return
	var land: int = animals.filter(func(x): return not (x.kind in ["fish", "dolphin", "dog", "cat"])).size()
	if land >= _max_land():
		return
	var a2 := _rng.randf() * TAU
	var q := pp + Vector3(cos(a2), 0, sin(a2)) * _rng.randf_range(60.0, 140.0)
	if T.is_water(q.x, q.z) or T.on_road(q.x, q.z) or T.near_settlement(q.x, q.z, 60.0) or T._city_k(q.x, q.z) > 0.05:
		return
	var biome: String = T.biome_at(q.x, q.z)
	var pool: Array = BY_BIOME.get(biome, ["rabbit"])
	var kind: String = pool[_rng.randi() % pool.size()]
	# Herds of grazers, single shy ones.
	var n := 1
	if kind in ["cow", "sheep", "deer", "goat", "horse", "camel"]:
		n = _rng.randi_range(2, 4)
	for i in n:
		_add(kind, q + Vector3(_rng.randf_range(-6, 6), 0, _rng.randf_range(-6, 6)))


func _spawn_water(pp: Vector3) -> void:
	var T = main.terrain
	# Fish in rivers and lakes (shallow inland water).
	if _count(["fish"]) < 6:
		for k in 4:
			var a := _rng.randf() * TAU
			var q := pp + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(8.0, 40.0)
			var h: float = T.height(q.x, q.z)
			if h < T.SEA - 0.8 and T.land_mask(q.x, q.z) > 0.6:
				var f := _add("fish", Vector3(q.x, T.SEA - _rng.randf_range(0.5, minf(2.0, T.SEA - h - 0.3)), q.z))
				f.home = f.node.global_position
				break
	# Dolphins out at sea (seen from the shore, a boat or the cliffs).
	if _count(["dolphin"]) < 3:
		var a2 := _rng.randf() * TAU
		var q2 := pp + Vector3(cos(a2), 0, sin(a2)) * _rng.randf_range(70.0, 160.0)
		if T.land_mask(q2.x, q2.z) < 0.3 and T.height(q2.x, q2.z) < T.SEA - 6.0 and _rng.randf() < 0.35:
			var dir := _rng.randf() * TAU
			for i in 3:
				var d := _add("dolphin", Vector3(q2.x + i * 3.0, T.SEA - 0.6, q2.z + _rng.randf_range(-2, 2)))
				d.node.rotation.y = dir
				d.t = i * 0.7


func _add(kind: String, p: Vector3) -> Dictionary:
	var mi := MeshInstance3D.new()
	var model: Node3D = _model(kind)
	if model == null:
		mi.mesh = _mesh(kind)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if kind in ["fish", "lizard", "rabbit"] else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(mi)
	if not (kind in ["fish", "dolphin"]):
		p.y = main.terrain.height(p.x, p.z) if absf(p.x) > main.world.city_half() or absf(p.z) > main.world.city_half() else 0.05
	mi.global_position = p
	mi.rotation.y = _rng.randf() * TAU
	var legs: Array = []
	var ap: AnimationPlayer = null
	if model != null:
		mi.add_child(model)
		var aps := model.find_children("*", "AnimationPlayer", true, false)
		if not aps.is_empty():
			ap = aps[0]
	elif _legs.has(kind):
		var li: Dictionary = _legs[kind]
		for hp in li.hips:
			var lg := MeshInstance3D.new()
			lg.mesh = li.mesh
			lg.position = hp
			lg.cast_shadow = mi.cast_shadow
			mi.add_child(lg)
			legs.append(lg)
	var d := {"node": mi, "model": model, "kind": kind, "state": "idle", "t": _rng.randf_range(1.0, 4.0), "target": p, "speed": 0.0, "home": p, "bark": _rng.randf_range(4.0, 12.0), "legs": legs, "phase": _rng.randf() * TAU, "ap": ap, "clip": ""}
	animals.append(d)
	return d


# A real animal model, scaled to its height and recoloured; null = use the blocks.
func _model(kind: String) -> Node3D:
	if MB.shape == 0 or not MODELS.has(kind):
		return null
	# Reuse a model put aside earlier: making a new skinned model every time an
	# animal appears (and freeing it when it's left behind) made phone graphics
	# memory climb until Android closed the game.
	var spare: Array = _spare.get(kind, [])
	if not spare.is_empty():
		var r: Node3D = spare.pop_back()
		for apn in r.find_children("*", "AnimationPlayer", true, false):
			(apn as AnimationPlayer).stop()
		return r
	var info: Array = MODELS[kind]
	var ps = load("res://assets/animals/" + String(info[0]))
	if ps == null:
		return null
	var root := Node3D.new()
	var inst: Node3D = ps.instantiate()
	root.add_child(inst)
	var h: float = _model_h.get(info[0], -1.0)
	if h < 0.0:
		h = _measure(inst)
		_model_h[info[0]] = h
	inst.scale = Vector3.ONE * (float(info[1]) / maxf(h, 0.001))
	var tints: Dictionary = info[2]
	for m in inst.find_children("*", "MeshInstance3D", true, false):
		var gi := m as MeshInstance3D
		gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if MB.detail >= 2 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if tints.is_empty():
			continue
		for si in gi.mesh.get_surface_count():
			var mat = gi.mesh.surface_get_material(si)
			if mat is BaseMaterial3D and tints.has(mat.resource_name):
				var key := "%s:%s:%s" % [kind, gi.name, si]
				var nm: BaseMaterial3D = _tinted.get(key, null)
				if nm == null:
					nm = mat.duplicate()
					nm.albedo_color = tints[mat.resource_name]
					_tinted[key] = nm
				gi.set_surface_override_material(si, nm)
	return root


var _tinted := {}
var _spare := {}          # kind -> [model roots kept for reuse]
const SPARE_MAX := 6


# An animal is being removed: keep its model to reuse for the next one.
func _keep_model(a: Dictionary) -> void:
	var m = a.get("model", null)
	if m == null or not is_instance_valid(m):
		return
	var list: Array = _spare.get(a.kind, [])
	if list.size() >= SPARE_MAX:
		return
	m.get_parent().remove_child(m)
	list.append(m)
	_spare[a.kind] = list


func _exit_tree() -> void:
	for k in _spare:
		for m in _spare[k]:
			if is_instance_valid(m):
				m.free()
	_spare.clear()


# Height of a freshly loaded model in its own units (meshes may sit under scaled
# armatures, so measure through the node transforms).
static func _measure(inst: Node3D) -> float:
	var lo := INF
	var hi := -INF
	for m in inst.find_children("*", "MeshInstance3D", true, false):
		var gi := m as MeshInstance3D
		var xf := Transform3D.IDENTITY
		var n: Node = gi
		while n != null and n != inst.get_parent():
			if n is Node3D:
				xf = (n as Node3D).transform * xf
			n = n.get_parent()
		var ab: AABB = xf * gi.get_aabb()
		lo = minf(lo, ab.position.y)
		hi = maxf(hi, ab.end.y)
	return hi - lo if hi > lo else 1.0


# Pick the clip that matches how fast the animal moves.
func _clip(a: Dictionary, spd: float, walk_spd: float) -> void:
	var ap: AnimationPlayer = a.get("ap", null)
	if ap == null:
		return
	var info: Array = MODELS[a.kind]
	var names: Array = CLIPS.get(info[0], ["Idle", "Walk", "Gallop", "Eating"])
	var want := String(names[0])
	var scale := 1.0
	if spd > walk_spd * 1.35 and names[2] != "":
		want = names[2]
		scale = clampf(spd / maxf(0.5, walk_spd * 2.5), 0.6, 1.6)
	elif spd > 0.08 and names[1] != "":
		want = names[1]
		scale = clampf(spd / maxf(0.3, walk_spd), 0.5, 1.6)
	elif a.state == "idle" and names[3] != "" and int(a.get("graze", 0)) == 1:
		want = names[3]
	if a.clip != want and ap.has_animation(want):
		var anim := ap.get_animation(want)
		anim.loop_mode = Animation.LOOP_LINEAR
		ap.play(want, 0.25)
		a.clip = want
	ap.speed_scale = scale


func _ground_y(p: Vector3) -> float:
	if absf(p.x) < main.world.city_half() and absf(p.z) < main.world.city_half():
		return 0.05
	return main.terrain.height(p.x, p.z)


func _update_animals(frame_dt: float, pp: Vector3) -> void:
	var delta := frame_dt
	var T = main.terrain
	for a in animals:
		var n: MeshInstance3D = a.node
		if not is_instance_valid(n):
			continue
		# Far animals think less often (terrain lookups aren't free on phones).
		var dpl: float = n.global_position.distance_squared_to(pp)
		a["acc"] = float(a.get("acc", 0.0)) + frame_dt
		if dpl > 1600.0 and a.acc < 0.1:
			continue
		var dt: float = a.acc
		a.acc = 0.0
		delta = dt
		var k: Array = KINDS[a.kind]
		var p: Vector3 = n.global_position
		a.t -= delta
		match a.kind:
			"fish":
				# Lazy circles round home; dart away from you.
				var hm: Vector3 = a.home
				var ang: float = Time.get_ticks_msec() * 0.0006 * (1.0 + float(hash(n.get_instance_id()) % 5) * 0.2)
				var tgt := hm + Vector3(cos(ang) * 2.5, sin(ang * 2.0) * 0.2, sin(ang) * 2.5)
				if p.distance_to(pp) < 3.0:
					tgt = p + (p - pp).normalized() * 3.0
					tgt.y = p.y
				var mv := (tgt - p)
				if mv.length() > 0.01:
					n.global_position = p + mv.limit_length(k[2] * delta * (3.0 if p.distance_to(pp) < 3.0 else 1.0))
					n.rotation.y = atan2(mv.x, mv.z)
				continue
			"dolphin":
				# Swim forward, leap out of the water now and then.
				var fwd := Vector3(sin(n.rotation.y), 0, cos(n.rotation.y))
				n.rotation.y += sin(Time.get_ticks_msec() * 0.0003 + p.x) * 0.15 * delta
				var np: Vector3 = p + fwd * float(k[2]) * delta
				var cyc := fmod(Time.get_ticks_msec() * 0.001 + a.t, 6.0)
				var y: float = T.SEA - 0.7
				var pitch := 0.0
				if cyc < 1.2:
					var u := cyc / 1.2
					y = T.SEA - 0.6 + sin(u * PI) * 2.2
					pitch = -cos(u * PI) * 0.8
					if absf(u - 0.05) < 0.03 or absf(u - 0.95) < 0.03:
						if main.audio != null and p.distance_to(pp) < 90.0:
							main.audio.at("splash", p, -10.0, 1.3)
				n.global_position = Vector3(np.x, y, np.z)
				n.rotation.x = pitch
				if T.height(np.x + fwd.x * 20.0, np.z + fwd.z * 20.0) > T.SEA - 4.0:
					n.rotation.y += PI * 0.6 * delta * 4.0
				continue
		var d2p := Vector2(p.x - pp.x, p.z - pp.z).length()
		# Shy animals bolt when you come close (or drive by fast).
		var scare := 9.0 if a.kind != "rabbit" else 6.0
		if main.player.is_driving():
			scare *= 2.2
		if k[4] and d2p < scare and a.state != "flee":
			a.state = "flee"
			a.t = _rng.randf_range(3.0, 5.0)
			var away := Vector3(p.x - pp.x, 0, p.z - pp.z).normalized()
			a.target = p + away.rotated(Vector3.UP, _rng.randf_range(-0.6, 0.6)) * 30.0
		# Pets come and sniff around you instead.
		if a.kind == "dog":
			a.bark -= delta
			if a.bark <= 0.0:
				a.bark = _rng.randf_range(8.0, 20.0)
				if d2p < 35.0 and main.audio != null:
					main.audio.at("bark", p + Vector3.UP * 0.5, -6.0, _rng.randf_range(0.9, 1.15))
			if d2p < 18.0 and d2p > 3.0 and a.state != "walk" and _rng.randf() < 0.02:
				a.state = "walk"
				a.target = pp + Vector3(_rng.randf_range(-2, 2), 0, _rng.randf_range(-2, 2))
				a.t = 5.0
		if a.t <= 0.0:
			if a.state == "idle":
				a.state = "walk"
				var ang2 := _rng.randf() * TAU
				a.target = p + Vector3(cos(ang2), 0, sin(ang2)) * _rng.randf_range(4.0, 14.0)
				a.t = _rng.randf_range(4.0, 9.0)
			else:
				a.state = "idle"
				a["graze"] = 1 if _rng.randf() < 0.5 and a.kind in ["cow", "horse", "deer", "goat", "camel", "dog", "snowfox", "cat"] else 0
				a.t = _rng.randf_range(2.0, 6.0)
		var spd := 0.0
		if a.state == "walk":
			spd = k[2]
		elif a.state == "flee":
			spd = k[3]
		var tgt2: Vector3 = a.target
		var dir := Vector3(tgt2.x - p.x, 0, tgt2.z - p.z)
		if dir.length() < 0.6:
			spd = 0.0
			if a.state != "idle":
				a.state = "idle"
				a["graze"] = 1 if _rng.randf() < 0.5 and a.kind in ["cow", "horse", "deer", "goat", "camel", "dog", "snowfox", "cat"] else 0
				a.t = _rng.randf_range(2.0, 5.0)
		a.speed = lerpf(a.speed, spd, 1.0 - exp(-5.0 * delta))
		if a.speed > 0.05:
			var step: Vector3 = dir.normalized() * float(a.speed) * delta
			var np2: Vector3 = p + step
			# Land animals stay on land.
			if T.is_water(np2.x, np2.z):
				a.target = p - step * 20.0
				continue
			np2.y = _ground_y(np2)
			# Stride: legs swing in diagonal pairs, faster and wider when running.
			var lh: float = float(_legs[a.kind].h) if _legs.has(a.kind) else 0.5
			a.phase = fmod(float(a.phase) + float(a.speed) / maxf(0.2, lh) * 2.2 * delta, TAU)
			var amp := clampf(float(a.speed) / maxf(0.5, float(k[2])), 0.0, 1.6) * 0.45
			_swing(a, amp)
			_clip(a, float(a.speed), float(k[2]))
			# A little bounce in the stride (bigger for a running or hopping animal).
			var hop := absf(sin(float(a.phase))) * (0.06 if a.kind != "rabbit" else 0.25) * clampf(a.speed / 3.0, 0.0, 1.0)
			if a.ap != null:
				hop = absf(sin(float(a.phase) * 1.5)) * 0.04 if CLIPS.get(MODELS[a.kind][0], ["", "x"])[1] == "" else 0.0
			n.global_position = np2 + Vector3.UP * hop
			var want_yaw := atan2(dir.x, dir.z)
			n.rotation.y = lerp_angle(n.rotation.y, want_yaw, 1.0 - exp(-8.0 * delta))
		else:
			_swing(a, 0.0)
			_clip(a, 0.0, float(k[2]))
			if a.ap != null:
				continue
			# Grazing: dip the head now and then (a small nod of the body).
			n.rotation.x = sin(Time.get_ticks_msec() * 0.002 + p.x) * 0.05 if a.kind in ["cow", "sheep", "horse", "deer", "goat", "camel"] else 0.0


# ---------------------------------------------------------------- birds

func _spawn_birds(pp: Vector3) -> void:
	var h: float = main.sky.hour
	if h < 6.0 or h > 20.0 or birds.size() >= 2 or main.sky.weather == "rain":
		return
	if _rng.randf() > 0.15:
		return
	var T = main.terrain
	var a := _rng.randf() * TAU
	var start := pp + Vector3(cos(a), 0, sin(a)) * 180.0
	var coast: bool = T.base_height(pp.x, pp.z) < T.SEA + 6.0 or T.land_mask(start.x, start.z) < 0.4
	var gy: float = maxf(_ground_y(start), T.SEA)
	start.y = gy + _rng.randf_range(25.0, 45.0)
	var flock := Node3D.new()
	add_child(flock)
	flock.global_position = start
	var dir := (Vector3(pp.x, 0, pp.z) - Vector3(start.x, 0, start.z)).normalized().rotated(Vector3.UP, _rng.randf_range(-0.5, 0.5))
	flock.rotation.y = atan2(dir.x, dir.z)
	var ms: Array = _bird_mesh(coast)
	var wings: Array = []
	var n := _rng.randi_range(4, 8)
	for i in n:
		var b := Node3D.new()
		flock.add_child(b)
		# A loose V.
		var row := (i + 1) / 2
		var side := 1.0 if i % 2 == 0 else -1.0
		b.position = Vector3(side * row * 1.6, _rng.randf_range(-0.4, 0.4), -row * 1.4)
		var body := MeshInstance3D.new()
		body.mesh = ms[0]
		body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b.add_child(body)
		for s in [-1.0, 1.0]:
			var w := MeshInstance3D.new()
			w.mesh = ms[1]
			w.scale = Vector3(s, 1, 1)
			w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			b.add_child(w)
			wings.append([w, s, _rng.randf() * TAU])
	birds.append({"node": flock, "wings": wings, "vel": dir * _rng.randf_range(9.0, 13.0), "t": 0.0})
	if coast and main.audio != null:
		main.audio.at("bird", start, -6.0, 0.6)


func _update_birds(delta: float, _pp: Vector3) -> void:
	for f in birds:
		var node: Node3D = f.node
		f.t += delta
		node.global_position += f.vel * delta
		node.global_position.y += sin(f.t * 0.7) * 0.3 * delta
		for w in f.wings:
			var wi: MeshInstance3D = w[0]
			wi.rotation.z = sin(f.t * 9.0 + w[2]) * 0.6 * w[1]


func _swing(a: Dictionary, amp: float) -> void:
	var legs: Array = a.get("legs", [])
	if legs.is_empty():
		return
	var ph: float = a.phase
	# hips order: (left back, left front, right back, right front)
	var offs := [0.0, PI, PI, 0.0]
	for i in legs.size():
		var lg: MeshInstance3D = legs[i]
		var want: float = sin(ph + offs[i]) * amp
		lg.rotation.x = lerpf(lg.rotation.x, want, 0.5) if amp > 0.0 else lg.rotation.x * 0.8
