# Builds low-poly vertex-coloured meshes from boxes.
# Many props are merged into one mesh so the game needs very few draw calls
# and no texture files at all.
extends RefCounted

var verts := PackedVector3Array()
var norms := PackedVector3Array()
var cols := PackedColorArray()
var bones := PackedInt32Array()
var weights := PackedFloat32Array()
var bone := -1   # when >= 0, every new vertex is skinned to this bone


static func vc_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.9
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return m


func add_quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, col: Color) -> void:
	# Godot front faces are clockwise when seen from outside.
	if (b - a).cross(c - a).dot(n) > 0.0:
		var t := b
		b = d
		d = t
	var lin := col.srgb_to_linear()
	for p in [a, b, c, a, c, d]:
		verts.append(p)
		norms.append(n)
		cols.append(lin)
		if bone >= 0:
			bones.append_array([bone, 0, 0, 0])
			weights.append_array([1.0, 0.0, 0.0, 0.0])


func add_box(center: Vector3, size: Vector3, col: Color, basis := Basis.IDENTITY) -> void:
	var h := size * 0.5
	var axes := [basis.x.normalized(), basis.y.normalized(), basis.z.normalized()]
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
