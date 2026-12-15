extends Node
var main
var f := 0
func _process(_d: float) -> void:
	f += 1
	if f != 3:
		return
	var SD = load("res://scripts/scenes_data.gd")
	for k in SD.SCENES:
		var s: Dictionary = SD.SCENES[k]
		var acts: Array = s.get("actors", [])
		if acts.size() < 2:
			continue
		var out := []
		for a in acts:
			var p: Vector3 = a[1]
			var c := Vector3.ZERO
			for b in acts:
				if b != a:
					c += b[1]
			c /= acts.size() - 1
			var to := Vector3(c.x - p.x, 0, c.z - p.z).normalized()
			var y := deg_to_rad(float(a[2]))
			var fw := Vector3(-sin(y), 0, -cos(y))
			out.append("%d:%.2f" % [a[0], fw.dot(to)])
		print("FACE %s %s" % [k, " ".join(out)])
	get_tree().quit()
