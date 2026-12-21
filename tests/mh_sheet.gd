extends SceneTree
# Sample sheet of the MakeHuman bodies (tools/mh_body.py): front, three-quarter,
# side and back, man on top, woman below, like a modelling turnaround.
#   godot --path . --rendering-driver opengl3 -s tests/mh_sheet.gd   (env SRC, OUT)

func _init() -> void:
	var src := OS.get_environment("SRC") if OS.get_environment("SRC") != "" else "/tmp/mh_sample.json"
	var d = JSON.parse_string(FileAccess.get_file_as_string(src))
	var root := Node3D.new()
	get_root().add_child(root)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("3a3a3c")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("9aa0a8")
	env.environment.ambient_light_energy = 0.55
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 30, 0)
	sun.light_energy = 1.1
	root.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-10, 200, 0)
	fill.light_energy = 0.45
	root.add_child(fill)
	var rows := {"m": 1.0, "f": -1.0}
	for sx in ["m", "f"]:
		var b: Dictionary = d[sx]
		var mesh := _mesh(b)
		var yaws := [0.0, -35.0, -90.0, 180.0]
		for k in 4:
			var mi := MeshInstance3D.new()
			mi.mesh = mesh
			mi.position = Vector3(-1.95 + k * 1.3, (0.95 if sx == "m" else -0.95), 0)
			mi.rotation_degrees.y = yaws[k] + 180.0
			root.add_child(mi)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 4.0
	cam.position = Vector3(0, 0.9, 8)
	root.add_child(cam)
	cam.current = true
	await process_frame
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var out := OS.get_environment("OUT") if OS.get_environment("OUT") != "" else "/tmp/fshots/mh_sheet.png"
	get_root().get_texture().get_image().save_png(out)
	print("SHEET ", out)
	quit()


func _mesh(b: Dictionary) -> ArrayMesh:
	var P := PackedVector3Array()
	var N := PackedVector3Array()
	var C := PackedColorArray()
	var p: Array = b.p
	var n: Array = b.n
	var c: Array = b.c
	for k in range(0, p.size(), 3):
		P.append(Vector3(p[k], p[k + 1], p[k + 2]))
		N.append(Vector3(n[k], n[k + 1], n[k + 2]))
		C.append(Color(c[k], c[k + 1], c[k + 2]))
	# winding: make each triangle face along its normal
	for t in range(0, P.size(), 3):
		var fn := (P[t + 1] - P[t]).cross(P[t + 2] - P[t])
		if fn.dot(N[t] + N[t + 1] + N[t + 2]) > 0.0:
			var tmp := P[t + 1]; P[t + 1] = P[t + 2]; P[t + 2] = tmp
			var tn := N[t + 1]; N[t + 1] = N[t + 2]; N[t + 2] = tn
			var tc := C[t + 1]; C[t + 1] = C[t + 2]; C[t + 2] = tc
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = P
	arr[Mesh.ARRAY_NORMAL] = N
	arr[Mesh.ARRAY_COLOR] = C
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.6
	m.surface_set_material(0, mat)
	return m
