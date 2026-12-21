# Drivable low-poly car. Built entirely in code: no model or texture files.
# Drives along its +Z axis.
extends VehicleBody3D

const MB = preload("res://scripts/mesh_builder.gd")
const Glow = preload("res://scripts/glow.gd")

const BRAKE := 60.0
const MAX_REVERSE := 10.0

# Vehicle types: size (w, body h, length), cabin (w, h, length, z offset),
# engine force, top speed in m/s, wheel radius.
const TYPES := {
	"sedan": {"name": "Sedan", "size": Vector3(1.8, 0.6, 4.2), "cabin": Vector4(1.58, 0.56, 2.1, -0.3), "engine": 5200.0, "top": 38.0, "wheel": 0.38},
	"sports": {"name": "Sports car", "size": Vector3(1.9, 0.45, 4.4), "cabin": Vector4(1.5, 0.42, 1.8, -0.4), "engine": 7800.0, "top": 55.0, "wheel": 0.36},
	"van": {"name": "Van", "size": Vector3(2.0, 0.8, 4.9), "cabin": Vector4(1.94, 1.05, 3.6, -0.5), "engine": 5000.0, "top": 30.0, "wheel": 0.4},
	"taxi": {"name": "Taxi", "size": Vector3(1.8, 0.6, 4.3), "cabin": Vector4(1.58, 0.56, 2.1, -0.3), "engine": 5200.0, "top": 38.0, "wheel": 0.38},
	"bus": {"name": "Bus", "size": Vector3(2.5, 1.0, 10.5), "cabin": Vector4(2.46, 1.6, 10.3, 0.0), "engine": 20000.0, "top": 26.0, "wheel": 0.5},
	"truck": {"name": "Truck", "size": Vector3(2.4, 0.7, 8.2), "cabin": Vector4(2.3, 1.5, 2.2, 2.9), "engine": 21000.0, "top": 28.0, "wheel": 0.5},
	"police": {"name": "Police car", "size": Vector3(1.85, 0.6, 4.4), "cabin": Vector4(1.6, 0.56, 2.1, -0.3), "engine": 6500.0, "top": 46.0, "wheel": 0.38},
	# Rare cars - hidden around the island.
	"hypercar": {"name": "Hypercar", "size": Vector3(2.0, 0.38, 4.6), "cabin": Vector4(1.4, 0.36, 1.6, -0.2), "engine": 11000.0, "top": 78.0, "wheel": 0.36, "rare": true},
	"supercar": {"name": "Supercar", "size": Vector3(1.95, 0.42, 4.5), "cabin": Vector4(1.45, 0.38, 1.7, -0.35), "engine": 9500.0, "top": 66.0, "wheel": 0.36, "rare": true},
	"muscle": {"name": "Muscle car", "size": Vector3(1.9, 0.6, 4.7), "cabin": Vector4(1.6, 0.48, 1.9, -0.5), "engine": 8500.0, "top": 56.0, "wheel": 0.4, "rare": true},
	"rally": {"name": "Rally car", "size": Vector3(1.85, 0.6, 4.2), "cabin": Vector4(1.6, 0.55, 2.0, -0.3), "engine": 8000.0, "top": 52.0, "wheel": 0.42, "grip": 4.5, "rare": true},
	"monster": {"name": "Monster truck", "size": Vector3(2.3, 0.9, 4.6), "cabin": Vector4(2.0, 0.8, 2.2, -0.2), "engine": 9000.0, "top": 40.0, "wheel": 0.85, "grip": 4.0, "rare": true},
	# Motorbikes (two visible wheels; physics keeps them upright, the body leans).
	"bike": {"name": "Street bike", "bike": true, "engine": 2300.0, "top": 46.0, "wheel": 0.33, "grip": 3.6},
	"dirtbike": {"name": "Dirt bike", "bike": true, "engine": 2000.0, "top": 36.0, "wheel": 0.36, "grip": 4.6, "dirt": true},
	"superbike": {"name": "Super bike", "bike": true, "engine": 3400.0, "top": 74.0, "wheel": 0.33, "grip": 4.0, "fairing": true, "rare": true},
	"classic": {"name": "Classic roadster", "size": Vector3(1.8, 0.55, 4.4), "cabin": Vector4(1.5, 0.3, 1.2, -0.4), "engine": 6500.0, "top": 48.0, "wheel": 0.4, "rare": true, "open": true},
	"convertible": {"name": "Convertible", "size": Vector3(1.9, 0.5, 4.5), "cabin": Vector4(1.5, 0.35, 1.4, -0.2), "engine": 7500.0, "top": 54.0, "wheel": 0.37, "open": true},
}

const SEA := -3.0
var rare_id := ""

var vtype := "sedan"
var ENGINE := 5200.0
var MAX_SPEED := 38.0

var driver = null
var ai := false        # traffic: moved along the roads by traffic.gd until hit or taken
var fuel := 100.0
static var fuel_on := false     # Settings > Fuel
var throttle := 0.0   # -1..1 (joystick up/down)
var steer_in := 0.0   # -1..1 (joystick left/right, +1 = right)
var handbrake := false
var body_color := Color("c0392b")

var _steer := 0.0
var _flip_t := 0.0
var is_bike := false
var is_open := false    # open roof: the driver is visible
var _lean_node: Node3D
var _lean := 0.0


func _ready() -> void:
	add_to_group("vehicles")
	if TYPES.get(vtype, {}).get("bike", false):
		_build_bike(TYPES[vtype])
		return
	mass = 1000.0
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	# Low centre of mass (just below the axles) so cars don't roll in fast turns.
	center_of_mass = Vector3(0, 0.05, 0)
	angular_damp = 0.4

	var T: Dictionary = TYPES.get(vtype, TYPES.sedan)
	is_open = T.get("open", false)
	ENGINE = T.engine
	MAX_SPEED = T.top
	if vtype == "taxi":
		body_color = Color("f4c20d")
	elif vtype == "police":
		body_color = Color("f2f2f2")
	var sz: Vector3 = T.size
	var cb: Vector4 = T.cabin
	var body_y := 0.48 + sz.y / 2.0
	var cab_y := 0.48 + sz.y + cb.y / 2.0
	var hl := sz.z / 2.0

	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(sz.x, sz.y + 0.1, sz.z)
	cs.shape = b
	cs.position = Vector3(0, body_y, 0)
	add_child(cs)
	var cs2 := CollisionShape3D.new()
	var b2 := BoxShape3D.new()
	b2.size = Vector3(cb.x, cb.y, cb.z) if not is_open else Vector3(cb.x, 0.4, 0.15)
	cs2.shape = b2
	cs2.position = Vector3(0, cab_y, cb.w) if not is_open else Vector3(0, 0.48 + sz.y + 0.2, cb.w + cb.z * 0.5)
	add_child(cs2)
	if vtype == "truck":
		var cs3 := CollisionShape3D.new()
		var b3 := BoxShape3D.new()
		b3.size = Vector3(2.4, 2.5, 5.4)
		cs3.shape = b3
		cs3.position = Vector3(0, 0.48 + sz.y + 1.25, -1.3)
		add_child(cs3)
	if vtype in ["bus", "truck"]:
		mass = 2600.0
		center_of_mass = Vector3(0, 0.25, 0)

	var bkey := "%s:%s:%d" % [vtype, body_color.to_html(), MB.shape]
	var bmesh: ArrayMesh = _mesh_cache.get(bkey, null)
	if bmesh == null:
		bmesh = _body_mesh(sz, cb, body_y, cab_y, hl)
		_mesh_cache[bkey] = bmesh
	var mi := MeshInstance3D.new()
	mi.mesh = bmesh
	add_child(mi)
	# Head and tail lights that glow at night.
	var hy := body_y + 0.08
	var hw := sz.x / 2.0 - 0.35
	_lights([Vector3(hw, hy, hl + 0.04), Vector3(-hw, hy, hl + 0.04)], [Vector3(hw, hy, -hl - 0.04), Vector3(-hw, hy, -hl - 0.04)], Vector3(0.4, 0.18, 0.04), self)

	var wr: float = T.wheel
	var wx := sz.x / 2.0 - 0.05
	var wz := sz.z / 2.0 - (1.6 if vtype in ["bus", "truck"] else 0.75)
	var wheel_mesh := CylinderMesh.new()
	wheel_mesh.top_radius = wr
	wheel_mesh.bottom_radius = wr
	wheel_mesh.height = 0.28
	wheel_mesh.radial_segments = 10
	wheel_mesh.rings = 1
	var wmat := StandardMaterial3D.new()
	wmat.albedo_color = Color("222222")
	wheel_mesh.material = wmat
	for p in [Vector3(wx, 0.5, wz), Vector3(-wx, 0.5, wz), Vector3(wx, 0.5, -wz), Vector3(-wx, 0.5, -wz)]:
		var w := VehicleWheel3D.new()
		w.position = p if vtype != "monster" else p + Vector3(0, 0.3, 0)
		w.wheel_radius = wr
		w.wheel_rest_length = 0.22
		w.suspension_travel = 0.25
		w.suspension_stiffness = 45.0
		w.suspension_max_force = 20000.0
		w.damping_compression = 1.2
		w.damping_relaxation = 1.6
		w.wheel_friction_slip = float(T.get("grip", 3.0))
		w.wheel_roll_influence = 0.06
		w.use_as_steering = p.z > 0.0
		w.use_as_traction = p.z < 0.0
		var wm := MeshInstance3D.new()
		wm.mesh = wheel_mesh
		wm.rotation.z = PI / 2.0
		w.add_child(wm)
		add_child(w)


# Car bodies depend only on type and colour: build each once and share it
# (spawning traffic no longer rebuilds the mesh every time).
static var _mesh_cache := {}


func _body_mesh(sz: Vector3, cb: Vector4, body_y: float, cab_y: float, hl: float) -> ArrayMesh:
	var mb := MB.new()
	var dark := Color("1d2329")
	var shaped: bool = MB.shape > 0 and not is_open and vtype not in ["bus", "truck", "van"]
	var modelled := false
	if shaped and MODELS.has(vtype):
		# Graphics Medium and up: a ready-made low-poly car (Kenney, CC0),
		# fitted to this car's size, its paint in this car's colour.
		modelled = _model_body(mb, sz, body_y)
	if modelled:
		pass
	elif shaped:
		_shaped_body(mb, sz, cb, body_y, cab_y, dark)
	else:
		mb.add_box(Vector3(0, body_y, 0), sz, body_color)
	if modelled:
		return mb.build(MB.vc_material())
	if shaped:
		pass
	elif vtype == "bus":
		mb.add_box(Vector3(0, cab_y, cb.w), Vector3(cb.x, cb.y, cb.z), body_color)
		for sx in [-1.0, 1.0]:
			mb.add_box(Vector3(sx * (cb.x / 2.0 + 0.01), cab_y + 0.25, -0.3), Vector3(0.02, cb.y * 0.45, cb.z - 2.0), dark)
		mb.add_box(Vector3(0, cab_y + 0.2, cb.w + cb.z / 2.0 + 0.01), Vector3(cb.x - 0.2, cb.y * 0.55, 0.02), dark)
		mb.add_box(Vector3(0, cab_y - cb.y * 0.32, 0), Vector3(cb.x + 0.03, 0.18, cb.z), Color("f2f2f2"))
		mb.add_box(Vector3(cb.x / 2.0 + 0.02, cab_y - 0.1, cb.w + cb.z / 2.0 - 1.4), Vector3(0.03, cb.y * 0.85, 0.9), Color("37474f"))
	elif vtype == "truck":
		mb.add_box(Vector3(0, cab_y, cb.w), Vector3(cb.x, cb.y, cb.z), body_color)
		mb.add_box(Vector3(0, cab_y + 0.2, cb.w + cb.z / 2.0 + 0.01), Vector3(cb.x - 0.2, cb.y * 0.45, 0.02), dark)
		mb.add_box(Vector3(0, 0.48 + sz.y + 1.25, -1.3), Vector3(2.4, 2.5, 5.4), Color("eceff1"))
		mb.add_box(Vector3(0, 0.48 + sz.y + 1.25, -1.3), Vector3(2.42, 0.4, 5.42), body_color)
	elif is_open:
		# Open top: windshield, seats and the cabin tub; the driver shows.
		var top_y := 0.48 + sz.y
		mb.add_box(Vector3(0, top_y + 0.22, cb.w + cb.z * 0.5), Vector3(cb.x, 0.42, 0.06), dark, Basis(Vector3.RIGHT, -0.45))
		mb.add_box(Vector3(0, top_y - 0.14, cb.w - 0.1), Vector3(cb.x - 0.1, 0.3, cb.z), Color("2b2b2b"))
		for sx in [-0.42, 0.42]:
			mb.add_box(Vector3(sx, top_y - 0.05, cb.w - 0.45), Vector3(0.55, 0.12, 0.55), Color("6d4c41"))
			mb.add_box(Vector3(sx, top_y + 0.22, cb.w - 0.78), Vector3(0.55, 0.55, 0.12), Color("6d4c41"))
		mb.add_box(Vector3(0.42, top_y + 0.12, cb.w + 0.25), Vector3(0.36, 0.36, 0.05), Color("1a1a1a"), Basis(Vector3.RIGHT, -0.6))
	elif vtype == "van":
		mb.add_box(Vector3(0, cab_y, cb.w), Vector3(cb.x, cb.y, cb.z), body_color)
		mb.add_box(Vector3(0, cab_y + 0.15, cb.w + cb.z / 2.0 + 0.01), Vector3(cb.x - 0.2, cb.y * 0.5, 0.02), dark)
		for sx in [-1.0, 1.0]:
			mb.add_box(Vector3(sx * (cb.x / 2.0 + 0.01), cab_y + 0.15, cb.w + cb.z / 2.0 - 0.5), Vector3(0.02, cb.y * 0.45, 0.8), dark)
	else:
		mb.add_box(Vector3(0, cab_y, cb.w), Vector3(cb.x, cb.y, cb.z), dark)
		mb.add_box(Vector3(0, cab_y + cb.y / 2.0 + 0.04, cb.w), Vector3(cb.x + 0.06, 0.08, cb.z - 0.15), body_color)
	if vtype == "police":
		mb.add_box(Vector3(0, body_y, 0), Vector3(sz.x + 0.02, sz.y * 0.4, sz.z * 0.5), Color("1f3b73"))
		mb.add_box(Vector3(-0.3, cab_y + cb.y / 2.0 + 0.16, cb.w), Vector3(0.5, 0.14, 0.3), Color("e53935"))
		mb.add_box(Vector3(0.3, cab_y + cb.y / 2.0 + 0.16, cb.w), Vector3(0.5, 0.14, 0.3), Color("1e88e5"))
	if vtype == "taxi":
		mb.add_box(Vector3(0, cab_y + cb.y / 2.0 + 0.18, cb.w), Vector3(0.7, 0.2, 0.3), Color("222222"))
	if vtype in ["sports", "hypercar", "supercar"]:
		mb.add_box(Vector3(0, body_y + sz.y / 2.0 + 0.12, -hl + 0.2), Vector3(sz.x - 0.1, 0.06, 0.35), dark)
	mb.add_box(Vector3(0, body_y - sz.y / 2.0 + 0.1, hl + 0.02), Vector3(sz.x + 0.04, 0.22, 0.1), Color("555555"))
	mb.add_box(Vector3(0, body_y - sz.y / 2.0 + 0.1, -hl - 0.02), Vector3(sz.x + 0.04, 0.22, 0.1), Color("555555"))
	for sx in [-0.65, 0.65]:
		mb.add_box(Vector3(sx, body_y + 0.08, hl + 0.01), Vector3(0.36, 0.16, 0.06), Color("fff6c8"))
		mb.add_box(Vector3(sx, body_y + 0.08, -hl - 0.01), Vector3(0.36, 0.16, 0.06), Color("d0201a"))
	if vtype == "muscle":
		mb.add_box(Vector3(0, body_y + sz.y / 2.0 + 0.08, hl * 0.55), Vector3(0.6, 0.16, 1.0), dark)
		for sx in [-0.35, 0.35]:
			mb.add_box(Vector3(sx, body_y + sz.y / 2.0 + 0.01, 0), Vector3(0.22, 0.02, sz.z), Color("f2f2f2"))
	if vtype == "rally":
		mb.add_box(Vector3(0, body_y + sz.y / 2.0 + 0.01, 0), Vector3(0.5, 0.02, sz.z), Color("f2f2f2"))
		mb.add_box(Vector3(0, cab_y + cb.y / 2.0 + 0.12, cb.w + 0.3), Vector3(1.2, 0.1, 0.25), Color("222222"))
	if vtype == "monster":
		mb.add_box(Vector3(0, body_y - sz.y / 2.0 - 0.3, 0), Vector3(1.2, 0.3, sz.z * 0.8), Color("333333"))
	if vtype == "hypercar":
		mb.add_box(Vector3(0, body_y + 0.05, 0), Vector3(sz.x + 0.02, 0.06, sz.z * 0.9), Color("111111"))
	return mb.build(MB.vc_material())


const MODELS := {"sedan": "sedan", "sports": "sedan-sports", "taxi": "taxi", "police": "police", "van": "van",
	"supercar": "sedan-sports", "hypercar": "race", "muscle": "hatchback-sports", "rally": "suv"}


func _model_body(mb, sz: Vector3, body_y: float) -> bool:
	var ML = preload("res://scripts/model_lib.gd")
	var nm: String = MODELS[vtype]
	if not ML.models.has(nm):
		return false
	var ab: AABB = ML.models[nm].aabb
	var kx := sz.x / maxf(ab.size.x, 0.01)
	var kz := sz.z / maxf(ab.size.z, 0.01)
	var ky := (kx + kz) * 0.5
	var b := Basis.from_scale(Vector3(kx, ky, kz))
	# its lowest point (under the body; wheels are ours) at the body's bottom
	var y0: float = body_y - sz.y * 0.5 - 0.12
	var c := Vector3(-(ab.position.x + ab.size.x * 0.5) * kx, y0 - ab.position.y * ky, -(ab.position.z + ab.size.z * 0.5) * kz)
	var keep_paint: bool = vtype in ["taxi", "police"]
	return mb.add_model(nm, Transform3D(b, c), Color(1, 1, 1), null if keep_paint else body_color)


# Low-poly car (Graphics Medium and up): a body with a sloped bonnet and boot,
# a cabin with a raked windscreen and rear window, dark glass all round.
# Same size as the box car, so nothing about driving changes.
func _shaped_body(mb, sz: Vector3, cb: Vector4, body_y: float, cab_y: float, dark: Color) -> void:
	var hl := sz.z * 0.5
	var y0 := body_y - sz.y * 0.5
	var y1 := body_y + sz.y * 0.5
	var sporty: bool = vtype in ["sports", "hypercar", "supercar"]
	var nose: float = 0.55 if sporty else 0.32
	# side profile (z forward = +z, y up), going round
	var body := [Vector2(-hl, y0 + 0.06), Vector2(-hl, y1 - 0.12), Vector2(-hl + 0.3, y1), Vector2(hl - 0.75, y1),
		Vector2(hl, y1 - nose * sz.y), Vector2(hl, y0 + 0.08), Vector2(hl - 0.2, y0), Vector2(-hl + 0.2, y0)]
	var bc := body_color
	mb.add_extrude(body, -sz.x * 0.5, sz.x * 0.5, [bc.darkened(0.08), bc, bc.lightened(0.04), bc, bc.lightened(0.06), bc.darkened(0.1), bc.darkened(0.3), bc.darkened(0.1)], bc)
	# cabin: trapezoid, front glass raked further on sporty cars
	var zb0: float = cb.w - cb.z * 0.5
	var zb1: float = cb.w + cb.z * 0.5
	var ct := cab_y - cb.y * 0.5
	var top := cab_y + cb.y * 0.5
	var rake_f: float = cb.z * (0.38 if sporty else 0.28)
	var rake_r: float = cb.z * (0.3 if sporty else 0.18)
	var cab := [Vector2(zb0, ct), Vector2(zb0 + rake_r, top), Vector2(zb1 - rake_f, top), Vector2(zb1, ct)]
	var w2: float = cb.x * 0.5
	mb.add_extrude(cab, -w2, w2, [dark, bc, dark, bc], dark.lightened(0.05))
	# a body-coloured strip under the side windows and pillars
	for sx in [-1.0, 1.0]:
		mb.add_box(Vector3(sx * (w2 + 0.005), ct + 0.04, cb.w), Vector3(0.02, 0.08, cb.z), bc)


func _build_bike(T: Dictionary) -> void:
	is_bike = true
	can_sleep = false
	ENGINE = T.engine
	MAX_SPEED = T.top
	mass = 240.0
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, 0.18, 0)
	angular_damp = 1.0
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(0.6, 0.6, 1.9)
	cs.shape = b
	cs.position = Vector3(0, 0.75, 0)
	add_child(cs)
	_lean_node = Node3D.new()
	add_child(_lean_node)
	var mb := MB.new()
	var dark := Color("1e1e1e")
	var metal := Color("8a8f96")
	var wr: float = T.wheel
	if MB.shape > 0:
		_bike_shape(mb, T, metal, dark)
	else:
		_bike_blocks(mb, T, metal, dark)
	var mi := MeshInstance3D.new()
	mi.mesh = mb.build(MB.vc_material())
	_lean_node.add_child(mi)
	if MB.shape > 0:
		var hl := Vector3(0, 0.86, 0.92) if T.get("fairing", false) else Vector3(0, 0.88, 0.82)
		_lights([hl], [Vector3(0, 0.84, -1.04)], Vector3(0.12, 0.06, 0.03), _lean_node)
	else:
		_lights([Vector3(0, 0.88, 0.82)], [Vector3(0, 0.7, -1.05)], Vector3(0.16, 0.12, 0.04), _lean_node)
	var wheel_mesh: Mesh = _bike_wheel(wr)
	# Four physics wheels close together; only one wheel of each pair is drawn.
	for p in [Vector3(0.14, 0.5, 0.72), Vector3(-0.14, 0.5, 0.72), Vector3(0.14, 0.5, -0.72), Vector3(-0.14, 0.5, -0.72)]:
		var w := VehicleWheel3D.new()
		w.position = p
		w.wheel_radius = wr
		w.wheel_rest_length = 0.2
		w.suspension_travel = 0.2
		w.suspension_stiffness = 50.0
		w.suspension_max_force = 8000.0
		w.damping_compression = 1.2
		w.damping_relaxation = 1.6
		w.wheel_friction_slip = float(T.grip)
		w.wheel_roll_influence = 0.02
		w.use_as_steering = p.z > 0.0
		w.use_as_traction = p.z < 0.0
		add_child(w)
		if p.x > 0.0:
			var wm := MeshInstance3D.new()
			wm.mesh = wheel_mesh
			wm.rotation.z = PI / 2.0
			wm.position = Vector3(-0.14, 0, 0)
			w.add_child(wm)


# Blocks (Low graphics): the classic box bike.
func _bike_blocks(mb, T: Dictionary, metal: Color, dark: Color) -> void:
	mb.add_box(Vector3(0, 0.62, 0), Vector3(0.22, 0.22, 1.2), metal)
	mb.add_box(Vector3(0, 0.82, 0.25), Vector3(0.36, 0.26, 0.55), body_color)
	mb.add_box(Vector3(0, 0.86, -0.3), Vector3(0.3, 0.1, 0.6), dark)
	mb.add_box(Vector3(0, 0.62, -0.75), Vector3(0.24, 0.12, 0.5), body_color)
	mb.add_box(Vector3(0, 0.95, 0.62), Vector3(0.7, 0.05, 0.05), dark)
	mb.add_box(Vector3(0, 0.78, 0.68), Vector3(0.06, 0.4, 0.06), metal, Basis(Vector3.RIGHT, -0.35))
	mb.add_box(Vector3(0, 0.88, 0.78), Vector3(0.14, 0.1, 0.06), Color("fff6c8"))
	mb.add_box(Vector3(0, 0.7, -1.02), Vector3(0.12, 0.08, 0.04), Color("d0201a"))
	mb.add_box(Vector3(0.12, 0.42, -0.4), Vector3(0.08, 0.08, 0.6), metal)
	if T.get("fairing", false):
		mb.add_box(Vector3(0, 0.82, 0.62), Vector3(0.44, 0.36, 0.4), body_color, Basis(Vector3.RIGHT, -0.5))
		mb.add_box(Vector3(0, 1.02, 0.6), Vector3(0.3, 0.16, 0.04), Color("1d2329"), Basis(Vector3.RIGHT, -0.6))
		mb.add_box(Vector3(0, 0.6, 0.15), Vector3(0.42, 0.3, 0.7), body_color)
	if T.get("dirt", false):
		mb.add_box(Vector3(0, 0.88, 0.78), Vector3(0.18, 0.04, 0.5), body_color)
		mb.add_box(Vector3(0, 0.82, -0.85), Vector3(0.18, 0.04, 0.5), body_color)


# A tube from a to b (low-poly), for frames, forks, bars and pipes.
static func _tube(mb, a: Vector3, b: Vector3, r: float, col: Color, sides := 6) -> void:
	var d := b - a
	var l := d.length()
	if l < 0.001:
		return
	var y := d / l
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	mb.add_cyl(a, r, l, col, sides, Basis(x, y, z))


# Medium and up: a proper low-poly motorbike (tank, seat, tail, engine, frame,
# forks, bars, exhaust, mudguards; a fairing on the super bike, tall mudguards and
# a number board on the dirt bike). Drives along +Z.
func _bike_shape(mb, T: Dictionary, metal: Color, dark: Color) -> void:
	var c := body_color
	var chrome := Color("c9ced4")
	var engine := Color("3a3d42")
	var dirt: bool = T.get("dirt", false)
	var fair: bool = T.get("fairing", false)
	var hub_f := Vector3(0, 0.36, 0.72)
	var hub_r := Vector3(0, 0.36, -0.72)
	var head := Vector3(0, 0.98, 0.56)       # steering head
	# Engine and frame
	mb.add_rbox(Vector3(0, 0.5, 0.08), Vector3(0.28, 0.3, 0.42), engine, Basis.IDENTITY, 0.05)
	mb.add_rbox(Vector3(0, 0.44, 0.08), Vector3(0.34, 0.12, 0.2), metal, Basis.IDENTITY, 0.03)
	for sx in [-0.09, 0.09]:
		_tube(mb, Vector3(sx, 0.92, 0.5), Vector3(sx, 0.62, -0.25), 0.025, metal)
		_tube(mb, Vector3(sx, 0.48, -0.12), hub_r + Vector3(sx, 0, 0), 0.03, metal)   # swingarm
	_tube(mb, Vector3(0, 0.95, 0.52), Vector3(0, 0.42, 0.3), 0.03, metal)
	# Tank, seat, tail
	var tank := [Vector2(-0.02, 0.8), Vector2(0.42, 0.82), Vector2(0.5, 0.93), Vector2(0.38, 1.02), Vector2(0.05, 1.0), Vector2(-0.06, 0.9)]
	mb.add_extrude(tank, -0.15, 0.15, [c, c.darkened(0.08)], c.lightened(0.05))
	var seat_top := 0.95 if not dirt else 1.0
	var seat := [Vector2(-0.04, 0.86), Vector2(-0.68, 0.84), Vector2(-0.74, 0.9), Vector2(-0.62, seat_top), Vector2(-0.04, seat_top)]
	mb.add_extrude(seat, -0.12, 0.12, [dark], dark.lightened(0.05))
	var tail := [Vector2(-0.6, 0.8), Vector2(-1.02, 0.88), Vector2(-1.04, 0.93), Vector2(-0.7, 0.92)]
	mb.add_extrude(tail, -0.09, 0.09, [c], c.lightened(0.05))
	# Front forks, handlebar, mirrors, headlight
	for sx in [-0.085, 0.085]:
		_tube(mb, Vector3(sx, 1.0, 0.56), hub_f + Vector3(sx, 0, 0), 0.028, chrome)
	_tube(mb, Vector3(-0.34, 1.04, 0.52), Vector3(0.34, 1.04, 0.52), 0.018, dark)
	for sx in [-0.3, 0.3]:
		_tube(mb, Vector3(sx * 0.9, 1.04, 0.52), Vector3(sx * 1.13, 1.04, 0.52), 0.026, dark)   # grips
		if not dirt:
			_tube(mb, Vector3(sx * 0.8, 1.04, 0.53), Vector3(sx * 0.85, 1.2, 0.5), 0.008, dark)
			mb.add_rbox(Vector3(sx * 0.86, 1.22, 0.5), Vector3(0.09, 0.05, 0.02), dark, Basis.IDENTITY, 0.008)
	if not fair:
		_tube(mb, Vector3(0, 0.88, 0.66), Vector3(0, 0.88, 0.8), 0.07, dark, 8)
		mb.add_cyl(Vector3(0, 0.88, 0.8), 0.06, 0.01, Color("fff6c8"), 8, Basis(Vector3.RIGHT, PI / 2.0))
	# Exhaust
	_tube(mb, Vector3(0.1, 0.42, 0.25), Vector3(0.15, 0.4, -0.2), 0.03, chrome)
	_tube(mb, Vector3(0.15, 0.4, -0.2), Vector3(0.17, 0.6, -0.82), 0.045, chrome, 8)
	mb.add_cone(Vector3(0.17, 0.6, -0.82) + Vector3(0, 0, 0), 0.045, 0.0, dark, 8)
	# Mudguards
	if dirt:
		var ff := [Vector2(0.55, 0.78), Vector2(1.0, 0.8), Vector2(1.05, 0.76), Vector2(0.6, 0.74)]
		mb.add_extrude(ff, -0.07, 0.07, [c], c)
		mb.add_rbox(Vector3(0, 0.98, 0.66), Vector3(0.24, 0.2, 0.03), Color("fafafa"), Basis(Vector3.RIGHT, -0.3), 0.01)   # number board
		var rf := [Vector2(-0.7, 0.9), Vector2(-1.15, 0.96), Vector2(-1.16, 0.92), Vector2(-0.75, 0.86)]
		mb.add_extrude(rf, -0.07, 0.07, [c], c)
	else:
		var ff2 := [Vector2(0.5, 0.66), Vector2(0.72, 0.74), Vector2(0.95, 0.66), Vector2(0.92, 0.62), Vector2(0.72, 0.7), Vector2(0.53, 0.62)]
		mb.add_extrude(ff2, -0.07, 0.07, [c], c)
	mb.add_rbox(Vector3(0, 0.84, -1.02), Vector3(0.14, 0.06, 0.03), Color("d0201a"), Basis.IDENTITY, 0.01)
	# Super bike: full fairing, windscreen, belly pan
	if fair:
		var nose := [Vector2(0.32, 0.5), Vector2(0.78, 0.62), Vector2(0.92, 0.84), Vector2(0.8, 1.02), Vector2(0.5, 1.06), Vector2(0.3, 0.86)]
		mb.add_extrude(nose, -0.21, 0.21, [c, c.darkened(0.08)], c.lightened(0.04))
		var scr := [Vector2(0.55, 1.05), Vector2(0.78, 1.03), Vector2(0.6, 1.18), Vector2(0.5, 1.12)]
		mb.add_extrude(scr, -0.13, 0.13, [Color("2a3440")], Color("2a3440"))
		var belly := [Vector2(0.4, 0.32), Vector2(-0.15, 0.32), Vector2(-0.2, 0.5), Vector2(0.4, 0.56)]
		mb.add_extrude(belly, -0.19, 0.19, [c.darkened(0.05)], c)
		mb.add_rbox(Vector3(0, 0.86, 0.9), Vector3(0.18, 0.06, 0.02), Color("fff6c8"), Basis.IDENTITY, 0.01)


# A wheel: tyre, rim and hub (Medium+), a plain dark disc on Low. Axis along Y
# (the wheel node turns it on its side).
static var _wheels := {}


static func _bike_wheel(r: float) -> Mesh:
	var key := "%.2f:%d" % [r, MB.shape]
	if _wheels.has(key):
		return _wheels[key]
	if MB.shape == 0:
		var cm := CylinderMesh.new()
		cm.top_radius = r
		cm.bottom_radius = r
		cm.height = 0.16
		cm.radial_segments = 12
		cm.rings = 1
		var wmat := StandardMaterial3D.new()
		wmat.albedo_color = Color("1a1a1a")
		cm.material = wmat
		_wheels[key] = cm
		return cm
	var mb := MB.new()
	var flip := Basis(Vector3.RIGHT, PI)
	# tyre (both faces), then rim and hub on each side
	mb.add_cyl(Vector3(0, -0.06, 0), r, 0.12, Color("1a1a1a"), 14)
	mb.add_cyl(Vector3(0, 0.06, 0), r, 0.12, Color("1a1a1a"), 14, flip)
	mb.add_cyl(Vector3(0, 0.06, 0), r * 0.62, 0.006, Color("9aa0a8"), 10)
	mb.add_cyl(Vector3(0, 0.066, 0), r * 0.16, 0.012, Color("2b2e33"), 6)
	mb.add_cyl(Vector3(0, -0.06, 0), r * 0.62, 0.006, Color("9aa0a8"), 10, flip)
	mb.add_cyl(Vector3(0, -0.066, 0), r * 0.16, 0.012, Color("2b2e33"), 6, flip)
	var m: Mesh = mb.build(MB.vc_material())
	_wheels[key] = m
	return m


func _lights(heads: Array, tails: Array, size: Vector3, parent: Node3D) -> void:
	var lk := var_to_str([heads, tails, size])
	var meshes: Array = _mesh_cache.get(lk, [])
	if meshes.is_empty():
		for pair in [[heads, Glow.head()], [tails, Glow.tail()]]:
			var mb := MB.new()
			for p in pair[0]:
				mb.add_box(p, size, Color.WHITE)
			meshes.append(mb.build(pair[1]))
		_mesh_cache[lk] = meshes
	for mesh in meshes:
		var m := MeshInstance3D.new()
		m.mesh = mesh
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(m)


# Turn indicators (amber, blinking): side -1 left, 1 right, 0 off. Built on
# first use, so cars that never indicate cost nothing.
var _ind: Array = []


func set_indicator(side: int) -> void:
	if _ind.is_empty():
		if side == 0:
			return
		var T: Dictionary = TYPES.get(vtype, TYPES.sedan)
		var sz: Vector3 = T.size if T.has("size") else Vector3(0.5, 0.5, 2.0)
		var y: float = 0.48 + sz.y / 2.0 + 0.08 if not is_bike else 0.8
		var hx: float = sz.x / 2.0 + 0.02 if not is_bike else 0.2
		var hz: float = sz.z / 2.0 + 0.03 if not is_bike else 1.0
		for sx in [1.0, -1.0]:          # +x is the car's left, -x its right
			var mb := MB.new()
			mb.add_box(Vector3(sx * hx, y, hz), Vector3(0.14, 0.1, 0.05), Color(1.0, 0.7, 0.1))
			mb.add_box(Vector3(sx * hx, y, -hz), Vector3(0.14, 0.1, 0.05), Color(1.0, 0.7, 0.1))
			var mi := MeshInstance3D.new()
			mi.mesh = mb.build(Glow.indicator())
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visible = false
			(_lean_node if is_bike and _lean_node != null else self).add_child(mi)
			_ind.append(mi)
	var on: bool = side != 0 and fmod(Time.get_ticks_msec() / 1000.0, 0.8) < 0.4
	_ind[0].visible = on and side < 0
	_ind[1].visible = on and side > 0


# Where a rider sits (local space) for showing the player on a bike.
var speed_mul := 1.0            # auto drive goes faster than normal


func seat_transform(passenger := false) -> Transform3D:
	# The rider faces -Z, the bike drives along +Z, so turn the rider around.
	if is_open:
		var T: Dictionary = TYPES.get(vtype, TYPES.sedan)
		var sz: Vector3 = T.size
		var cb: Vector4 = T.cabin
		var seat_y: float = 0.48 + sz.y - 0.08 - 0.9
		return global_transform * Transform3D(Basis(Vector3.UP, PI), Vector3(-0.42 if passenger else 0.42, seat_y, cb.w - 0.4))
	var lean := Basis(Vector3.BACK, _lean) if is_bike else Basis.IDENTITY
	return global_transform * Transform3D(lean, Vector3.ZERO) * Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0.0 if passenger else -0.06, -0.85 if passenger else -0.3))


func forward_speed() -> float:
	return linear_velocity.dot(global_basis.z)


# Traffic and other script-driven (frozen) vehicles: their wheels are
# plain meshes. Physics wheels on a frozen body divide by zero mass and
# turn NaN every frame (invisible wheels, and thousands of engine errors).
var _puppet_wheels: Array = []


func _puppet_check() -> void:
	var want: bool = freeze
	if want and _puppet_wheels.is_empty():
		for w in get_children():
			if w is VehicleWheel3D:
				var h := Node3D.new()
				add_child(h)
				h.position = Vector3(w.position.x, w.wheel_radius - (0.03 if is_bike else 0.08), w.position.z)
				for m in w.get_children():
					m.reparent(h, false)
				remove_child(w)
				_puppet_wheels.append([w, h])
	elif not want and not _puppet_wheels.is_empty():
		for pair in _puppet_wheels:
			var w: VehicleWheel3D = pair[0]
			var h: Node3D = pair[1]
			add_child(w)
			for m in h.get_children():
				m.reparent(w, false)
			h.queue_free()
		_puppet_wheels.clear()


func _exit_tree() -> void:
	for pair in _puppet_wheels:
		if is_instance_valid(pair[0]) and pair[0].get_parent() == null:
			pair[0].queue_free()


func _on_ground() -> bool:
	for w in get_children():
		if w is VehicleWheel3D and w.is_in_contact():
			return true
	return false


var _safe_v := Vector3.ZERO
var _safe_p := Vector3.ZERO
var _rescue_t := 0.0


# A physics glitch (a hard overlap with something) can fling a car at hundreds
# of m/s or push it under the ground. Catch both and put the car back.
func _sanity(delta: float) -> void:
	if freeze:
		return
	var v := linear_velocity
	if not v.is_finite() or v.length() > 110.0:
		linear_velocity = _safe_v * 0.5
		angular_velocity = Vector3.ZERO
		global_position = _safe_p
		if main_ref() != null and main_ref().diag != null:
			main_ref().diag.log_event("car fling caught")
		return
	var m = main_ref()
	if m != null and m.terrain != null:
		var g: float = m.terrain.ground_height(global_position.x, global_position.z)
		if global_position.y < g - 6.0:
			_rescue_t += delta
			if _rescue_t > 0.3:
				_rescue_t = 0.0
				global_position = Vector3(global_position.x, g + 1.5, global_position.z)
				linear_velocity = Vector3.ZERO
				angular_velocity = Vector3.ZERO
				rotation = Vector3(0, rotation.y, 0)
				if m.diag != null:
					m.diag.log_event("car under the ground: lifted back up")
				return
		else:
			_rescue_t = 0.0
	_safe_v = v
	_safe_p = global_position


func main_ref():
	var t := get_tree()
	if t == null or t.current_scene == null:
		return null
	return t.current_scene if t.current_scene.get("terrain") != null else null


func _physics_process(delta: float) -> void:
	_puppet_check()
	if ai:
		return
	_sanity(delta)
	var fwd := forward_speed()
	var spd := linear_velocity.length()
	# Steering gets gentler with speed (in m/s, the same for every vehicle), so a
	# full turn at 150 km/h is a wide sweep, not a flip.
	var max_steer := lerpf(0.55, 0.07, clampf(spd / 42.0, 0.0, 1.0))
	# Turn in smoothly, but let go / counter-steer quicker (feels responsive, not floaty).
	var want_steer := -steer_in * max_steer
	var back: bool = absf(want_steer) < absf(_steer) or signf(want_steer) != signf(_steer)
	_steer = move_toward(_steer, want_steer, (4.5 if back else 2.5) * delta)
	steering = _steer

	var ef := 0.0
	var br := 0.0
	if driver == null:
		br = BRAKE
	elif throttle > 0.05:
		if fwd < -1.0:
			br = BRAKE * throttle
			ef = ENGINE * 0.6 * throttle
		elif fwd < MAX_SPEED * speed_mul:
			ef = ENGINE * throttle * speed_mul
	elif throttle < -0.05:
		if fwd > 1.0:
			br = BRAKE * -throttle
			ef = -ENGINE * 0.6 * -throttle      # engine braking too
		elif fwd > -MAX_REVERSE:
			ef = ENGINE * 0.6 * throttle
	else:
		br = 3.0
	if fuel_on and driver != null:
		fuel = maxf(0.0, fuel - absf(throttle) * delta * (100.0 / 420.0))
		if fuel <= 0.0:
			ef = 0.0
	if handbrake:
		br = BRAKE
	if global_position.y < SEA - 0.6:
		ef = 0.0          # flooded engine
		linear_damp = 2.0
	else:
		linear_damp = 0.0
	engine_force = ef
	brake = br

	if is_bike:
		# Keep the bike upright (roll only); show a lean into turns instead.
		var fwd_axis := global_basis.z
		var roll_err := global_basis.y.cross(Vector3.UP).dot(fwd_axis)
		var roll_rate := angular_velocity.dot(fwd_axis)
		apply_torque(fwd_axis * (roll_err * 4800.0 - roll_rate * 760.0))
		# Lean from what the rider asks for (steering itself is gentle at speed).
		var target_lean := clampf(steer_in * clampf(spd / 12.0, 0.0, 1.0) * 0.55, -0.6, 0.6)
		_lean = lerpf(_lean, target_lean, 1.0 - exp(-6.0 * delta))
		_lean_node.rotation.z = _lean

	elif _on_ground():
		# Anti-roll: lean the car back toward upright in hard turns, and press it
		# onto the road a little at speed (more grip, no tipping over).
		var fa := global_basis.z
		var re := global_basis.y.cross(Vector3.UP).dot(fa)
		var rr := angular_velocity.dot(fa)
		apply_torque(fa * (re * mass * 18.0 - rr * mass * 2.0))
		apply_central_force(-global_basis.y * mass * minf(spd * spd * 0.004, 6.0))
		# Strongest at everyday speeds; fades out at high speed, where extra
		# force would tip a car over in a full-lock turn.
		var assist: float = clampf((32.0 - spd) / 12.0, 0.0, 1.0)
		# Only while the car sits flat on its wheels: pushing a leaning car only tips it further.
		if global_basis.y.y < 0.92:
			assist = 0.0
		if driver != null and not handbrake and spd > 4.0 and assist > 0.0:
			# Stability assist: if the car rotates much faster than the steering
			# asks for (a spin starting), ease the rotation back...
			var want_yaw := fwd * tan(steering) / 2.6
			var yaw_rate := angular_velocity.dot(global_basis.y)
			# Only correct over-rotation (a spin): turning less than asked is
			# left alone (pushing it into the turn would roll the car).
			var excess := 0.0
			if signf(yaw_rate) != signf(want_yaw) and absf(yaw_rate) > 0.25:
				excess = yaw_rate
			elif absf(yaw_rate) > absf(want_yaw):
				excess = yaw_rate - want_yaw
			if absf(excess) > 0.25:
				apply_torque(-global_basis.y * signf(excess) * (absf(excess) - 0.25) * mass * 6.0 * assist)
			# ...and grip: soak up some sideways slide so it goes where it points.
			var side := global_basis.x
			var slip := linear_velocity.dot(side)
			# (Only small slides: after a crash the car must be free to slide.)
			if absf(slip) < 2.5 and global_basis.y.y > 0.97:
				apply_central_force(-side * slip * mass * 1.2 * assist)

	# Put the car back on its wheels if it ends up on its side or roof.
	if global_basis.y.y < 0.3 and spd < 2.0:
		_flip_t += delta
		if _flip_t > 2.0:
			_flip_t = 0.0
			var f := global_basis.z
			f.y = 0.0
			if f.length() < 0.1:
				f = Vector3.FORWARD
			global_transform = Transform3D(Basis.looking_at(-f.normalized(), Vector3.UP), global_position + Vector3.UP * 1.5)
			linear_velocity = Vector3.ZERO
			angular_velocity = Vector3.ZERO
	else:
		_flip_t = 0.0
