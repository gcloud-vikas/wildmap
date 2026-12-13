# Tiny visual effects: bullet tracers, muzzle flashes, hit puffs.
extends Node3D

var _items: Array = []
var _tracer_mat: StandardMaterial3D
var _flash_mat: StandardMaterial3D
var _blood_mat: StandardMaterial3D
var _box := BoxMesh.new()


func _ready() -> void:
	add_to_group("fx")
	_tracer_mat = _mat(Color(1.0, 0.9, 0.5))
	_flash_mat = _mat(Color(1.0, 0.75, 0.2))
	_blood_mat = _mat(Color(0.7, 0.05, 0.05))


func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	return m


func _spawn(xf: Transform3D, mat: Material, life: float) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _box
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.global_transform = xf
	_items.append([mi, life])


func tracer(a: Vector3, b: Vector3) -> void:
	var d := b - a
	var l := d.length()
	if l < 0.1:
		return
	var basis := Basis.looking_at(d / l, Vector3.UP if absf(d.normalized().y) < 0.99 else Vector3.RIGHT)
	basis = basis.scaled(Vector3(0.025, 0.025, l))
	_spawn(Transform3D(basis, a + d * 0.5), _tracer_mat, 0.05)
	_spawn(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.18), a), _flash_mat, 0.04)


func blood(p: Vector3) -> void:
	_spawn(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.22), p), _blood_mat, 0.15)


func _process(delta: float) -> void:
	for i in range(_items.size() - 1, -1, -1):
		_items[i][1] -= delta
		if _items[i][1] <= 0.0:
			_items[i][0].queue_free()
			_items.remove_at(i)
