extends SceneTree
# Builds people in every look option (tops, bottoms, hats, hair, accessories,
# facial hair, Needleworks pieces; men, women, kids, pregnant, wide) and writes
# their meshes (rest pose) to /tmp/float/<variant>.json for tools/float_audit.py,
# which finds parts that float away from the body.
#   godot --headless --path . -s tests/float_dump.gd   (Q env: quality, default 2)

const Hum := preload("res://scripts/humanoid.gd")
const MB := preload("res://scripts/mesh_builder.gd")
const Garment := preload("res://scripts/garment.gd")


func _variants() -> Array:
	var out: Array = []
	var bases := {
		"f": {"female": true, "hair_style": 1},
		"m": {"female": false, "hair_style": 0},
		"kf": {"female": true, "kid": true, "hair_style": 3},
		"km": {"female": false, "kid": true, "hair_style": 0},
		"fp": {"female": true, "pregnant": true, "hair_style": 1},
		"mw": {"female": false, "width": 1.35, "hair_style": 0},
	}
	for bk in bases:
		var b: Dictionary = bases[bk]
		var only_main: bool = bk in ["fp", "mw"]
		for t in 38:
			out.append([bk + "_top%d" % t, b.merged({"top": t})])
		for bt in 12:
			out.append([bk + "_bot%d" % bt, b.merged({"bottom": bt})])
		if only_main:
			continue
		for h in range(1, 6):
			out.append([bk + "_hat%d" % h, b.merged({"hat": h})])
			out.append([bk + "_hat%d_jacket" % h, b.merged({"hat": h, "top": 2})])
		for hs in 18:
			out.append([bk + "_hair%d" % hs, b.merged({"hair_style": hs})])
		for fc in range(1, 6):
			out.append([bk + "_facial%d" % fc, b.merged({"facial": fc})])
		for gl in range(1, 4):
			out.append([bk + "_glasses%d" % gl, b.merged({"glasses": gl})])
		for sh in 6:
			out.append([bk + "_shoes%d" % sh, b.merged({"shoes": sh})])
		for a in ["backpack", "earrings", "gloves", "necklace", "scarf", "watch"]:
			out.append([bk + "_acc_" + a, b.merged({"acc": {a: true}})])
		out.append([bk + "_belt", b.merged({"belt": true})])
		out.append([bk + "_jacket", b.merged({"jacket": true})])
		out.append([bk + "_towel", b.merged({"towel_wrap": true})])
		out.append([bk + "_bandage", b.merged({"bandage": true})])
		out.append([bk + "_toned", b.merged({"toned": true, "top": 6})])
		for pt in [1, 2]:
			out.append([bk + "_pattern%d" % pt, b.merged({"pattern": pt})])
	# every Needleworks piece on its body, alone
	var meta: Dictionary = Garment.meta()
	for id in meta:
		var fem := String(id).begins_with("f_")
		out.append(["un_" + id, {"female": fem, "hair_style": 1 if fem else 0, "garments": [[id, 0]]}])
	return out


func _init() -> void:
	var q := int(OS.get_environment("Q")) if OS.get_environment("Q") != "" else 2
	MB.detail = q
	MB.shape = 0 if q == 0 else (2 if q >= 3 else 1)
	DirAccess.make_dir_recursive_absolute("/tmp/float")
	var root := Node3D.new()
	get_root().add_child(root)
	var vs := _variants()
	var only := OS.get_environment("ONLY")
	if only != "":
		vs = vs.filter(func(v): return Array(only.split(",")).any(func(o): return o in String(v[0])))
	var n := 0
	for v in vs:
		var hm = Hum.new()
		root.add_child(hm)
		var lk: Dictionary = v[1]
		lk["skin"] = Color("b07a52")
		lk["hair"] = Color("2a1a10")
		lk["hat_color"] = Color("c62828")
		hm.build(lk)
		var meshes: Array = []
		for mi in hm.find_children("*", "MeshInstance3D", true, false):
			var m: Mesh = mi.mesh
			if m == null:
				continue
			var xf: Transform3D = hm.global_transform.affine_inverse() * mi.global_transform
			for s in m.get_surface_count():
				var arr := m.surface_get_arrays(s)
				var vv: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var ii = arr[Mesh.ARRAY_INDEX]
				var flat := PackedFloat32Array()
				flat.resize(vv.size() * 3)
				for k in vv.size():
					var p: Vector3 = xf * vv[k]
					flat[k * 3] = p.x
					flat[k * 3 + 1] = p.y
					flat[k * 3 + 2] = p.z
				var idx := PackedInt32Array()
				if ii == null or (ii is PackedInt32Array and ii.is_empty()):
					idx.resize(vv.size())
					for k in vv.size():
						idx[k] = k
				else:
					idx = ii
				meshes.append({"name": String(mi.name) + "#" + str(s), "v": Array(flat), "i": Array(idx)})
		var f := FileAccess.open("/tmp/float/%s.json" % v[0], FileAccess.WRITE)
		f.store_string(JSON.stringify({"meshes": meshes}))
		f.close()
		hm.queue_free()
		n += 1
		if n % 20 == 0:
			await process_frame
	print("FLOAT_DUMP ", n)
	quit()
