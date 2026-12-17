extends Node
var main
var f := 0
func _process(_d):
	f += 1
	if main == null:
		main = get_tree().current_scene
		return
	if f == 5:
		var W = main.world
		var parks := []
		for k in W.blocks:
			if W.blocks[k].park:
				parks.append(k)
		parks.sort()
		var verts := 0
		for ch in W.get_children():
			for m in ch.get_children():
				if m is MeshInstance3D and m.mesh != null:
					verts += m.mesh.surface_get_array_len(0)
		print("CITY parks=%s ladders=%d kiosks=%d verts=%d" % [str(parks).md5_text(), W.ladders.size(), W.kiosks.size(), verts])
		print("CITY shops=%s" % str(main.life.shops.map(func(s): return s.type)))
		get_tree().quit()
