extends SceneTree
# Sitting poses against the ground and the seat, measured on the skinned real
# bodies (every vertex moved by its bones on the CPU):
#   xvfb-run -a godot --path . --rendering-driver opengl3 -s tests/sit_probe.gd
# sit_ground / kneel: nothing below the ground (y 0).
# sit_bench (as scenes place it: feet level + 0.48 + SIT): feet not below the
# floor, the seat of the trousers on the 0.45-0.48 m seat (not floating).
# Prints SITP lines and SITP: PASS / FAIL.

const Hum := preload("res://scripts/humanoid.gd")
const MB := preload("res://scripts/mesh_builder.gd")
const SIT := -0.88


func _skinned_min(hm) -> Dictionary:
	var sk: Skeleton3D = hm.skel
	var xf: Array = []
	for i in sk.get_bone_count():
		xf.append(sk.get_bone_global_pose(i) * sk.get_bone_global_rest(i).affine_inverse())
	var lo := INF
	var lo_leg := INF       # lowest point of the legs below the knees
	var seat := INF         # lowest point of the hips/thighs (what sits on the seat)
	var lab := ""
	var lo_r := INF
	for c in sk.get_children():
		if not (c is MeshInstance3D) or c.mesh == null:
			continue
		var m: Mesh = c.mesh
		for s in m.get_surface_count():
			var a: Array = m.surface_get_arrays(s)
			var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			if a[Mesh.ARRAY_BONES] == null or a[Mesh.ARRAY_WEIGHTS] == null:
				continue
			var bs = a[Mesh.ARRAY_BONES]
			var ws = a[Mesh.ARRAY_WEIGHTS]
			for v in vs.size():
				var p := Vector3.ZERO
				var tw := 0.0
				var main := -1
				var mw := 0.0
				for k in 4:
					var w: float = ws[v * 4 + k]
					if w <= 0.0:
						continue
					var b: int = bs[v * 4 + k]
					p += (xf[b] * vs[v]) * w
					tw += w
					if w > mw:
						mw = w
						main = b
				if tw <= 0.0:
					continue
				p /= tw
				var wy: float = (hm.global_transform * (sk.transform * p)).y
				var bn: String = sk.get_bone_name(main)
				if wy < lo:
					lo = wy
					lab = bn
				if bn.begins_with("sh_") or bn.begins_with("ft_"):
					lo_leg = minf(lo_leg, wy)
				if bn == "hips" or bn.begins_with("th_"):
					seat = minf(seat, wy)
				if bn == "sh_r" or bn == "ft_r":
					lo_r = minf(lo_r, wy)
	return {"lo": lo, "leg": lo_leg, "seat": seat, "at": lab, "r": lo_r}


func _init() -> void:
	MB.shape = int(OS.get_environment("SHAPE")) if OS.get_environment("SHAPE") != "" else 1
	MB.detail = 2
	var bad := 0
	var people := []
	var looks := [["man", {"female": false}], ["woman", {"female": true}], ["kid", {"female": false, "kid": true}], ["girl", {"female": true, "kid": true}]]
	var modes := ["sit_ground", "kneel", "sit_bench"]
	var i := 0
	for lk in looks:
		for md in modes:
			var hm = Hum.new()
			root.add_child(hm)
			var l: Dictionary = lk[1].duplicate()
			l["garments"] = []
			hm.build(l)
			hm.position = Vector3(i * 2.0, 0.48 + SIT if md == "sit_bench" else 0.0, 0)
			hm.mode = md
			people.append([lk[0], md, hm])
			i += 1
	for _f in 60:
		for e in people:
			e[2].animate(0.05)
		await process_frame
	for e in people:
		var r := _skinned_min(e[2])
		var ok := true
		var info := ""
		if e[1] == "sit_bench":
			ok = r.leg >= -0.005 and r.leg <= 0.035 and r.seat >= 0.42 and r.seat <= 0.47
			info = "feet %.3f  seat %.3f (seat top 0.45, feet 0-3.5 cm)" % [r.leg, r.seat]
		else:
			ok = r.lo >= -0.005
			info = "lowest %.3f (%s)" % [r.lo, r.at]
			if e[1] == "kneel":
				# the back knee/shin must rest on the ground, not hover
				ok = ok and r.r < 0.05
				info += "  back leg %.3f" % r.r
		print("SITP %s %-5s %-10s %s" % ["ok  " if ok else "FAIL", e[0], e[1], info])
		if not ok:
			bad += 1
	print("SITP: " + ("PASS" if bad == 0 else "FAIL"))
	quit()
