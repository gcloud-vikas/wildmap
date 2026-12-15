extends Node
var main
var f := 0
func _process(_d: float) -> void:
	f += 1
	if f != 5:
		return
	for pl in main.terrain.places:
		if pl.kind in ["cave", "mine"]:
			var out := []
			for z in [0, 4, 8, 12, 14]:
				var q: Vector3 = pl.pos + Basis(Vector3.UP, pl.yaw) * Vector3(0, 0, z)
				out.append("%d:%.1f" % [z, main.terrain.height(q.x, q.z) - pl.pos.y])
			print("CAVE %s floor0=%.1f %s" % [pl.id, pl.pos.y, " ".join(out)])
	get_tree().quit()
