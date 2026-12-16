extends Node
var main
var f := 0
func _process(_d: float) -> void:
	f += 1
	if f == 5:
		# A few spots: countryside, forest, village edge.
		for p in [Vector3(1500, 0, 1500), Vector3(-2000, 0, 800), Vector3(500, 0, -2500), Vector3(-1200, 0, -1800)]:
			main.terrain.ensure_loaded(p)
	if f == 400:
		var total := 0
		var n := 0
		var dir := "user://chunkprobe"
		DirAccess.make_dir_recursive_absolute(dir)
		for k in main.terrain._chunks:
			var ch: Node = main.terrain._chunks[k].node
			if not is_instance_valid(ch):
				continue
			var sz := 0
			var meshes := 0
			for mi in ch.find_children("*", "MeshInstance3D", true, false):
				if mi.mesh == null:
					continue
				var path := "%s/m%d.res" % [dir, meshes + n * 1000]
				ResourceSaver.save(mi.mesh, path, ResourceSaver.FLAG_COMPRESS)
				sz += FileAccess.get_file_as_bytes(path).size()
				meshes += 1
			for mm in ch.find_children("*", "MultiMeshInstance3D", true, false):
				if mm.multimesh == null:
					continue
				var path2 := "%s/mm%d.res" % [dir, meshes + n * 1000]
				ResourceSaver.save(mm.multimesh, path2, ResourceSaver.FLAG_COMPRESS)
				sz += FileAccess.get_file_as_bytes(path2).size()
				meshes += 1
			if meshes > 0:
				total += sz
				n += 1
		print("CHUNKS ", n, " total_kb=", total / 1024, " avg_kb=", (total / maxi(n, 1)) / 1024)
		get_tree().quit()
