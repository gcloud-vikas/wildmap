extends Node
var main
var f := 0
func _process(_d):
	f += 1
	if f != 3:
		return
	var H = preload("res://scripts/humanoid.gd")
	for st in [0, 1, 2, 3, true]:
		var h = H.new()
		add_child(h)
		h.build({"female": true, "top": 0, "pregnant": st})
		var mi: MeshInstance3D = h.skel.get_child(0)
		var v: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var mnz := 9.0
		for p in v:
			if p.y > 0.9 and p.y < 1.3:
				mnz = minf(mnz, p.z)
		print("BUMP ", st, " verts=", v.size(), " min_z_belly=", mnz)
	get_tree().quit()
