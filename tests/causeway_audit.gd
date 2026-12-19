extends Node
# Roads that run over water on an embankment instead of a bridge (block the
# river / sea). Lists each stretch: start, end, length.
var main
var f := 0
func _process(_d):
	f += 1
	if main == null:
		main = get_tree().current_scene
		return
	if f == 5:
		var T = main.terrain
		var runs: Array = []
		var cur = null
		for i in T.roads.size():
			var a: Vector3 = T.roads[i][0]
			var b: Vector3 = T.roads[i][1]
			var wet := false
			if not T.road_bridge[i]:
				for k in 5:
					var q := a.lerp(b, k / 4.0)
					if T.base_height(q.x, q.z) < T.SEA - 0.6 and T._city_k(q.x, q.z) < 0.3:
						wet = true
			if wet:
				if cur != null and (cur[1] as Vector3).distance_to(a) < 1.0:
					cur[1] = b
					cur[2] += a.distance_to(b)
				else:
					cur = [a, b, a.distance_to(b), T.road_dirt[i]]
					runs.append(cur)
		var n := 0
		for r in runs:
			if r[2] > 8.0:
				n += 1
				print("CAUSEWAY %s -> %s  %.0f m%s" % [str(r[0].snapped(Vector3.ONE)), str(r[1].snapped(Vector3.ONE)), r[2], " (track)" if r[3] else ""])
		print("CAUSEWAY %d stretches" % n)
		get_tree().quit()
