extends Node
var main
# Lists bridge spans (runs of bridge segments) by length.
func _process(_d):
	var m = get_tree().current_scene
	if m == null or m.terrain == null:
		return
	var t = m.terrain
	var spans := []
	var cur := []
	for i in t.roads.size():
		if t.road_bridge[i] and (cur.is_empty() or (t.roads[cur[-1]][1] as Vector3).distance_to(t.roads[i][0]) < 0.5):
			cur.append(i)
		else:
			if not cur.is_empty():
				spans.append(cur)
			cur = [i] if t.road_bridge[i] else []
	if not cur.is_empty():
		spans.append(cur)
	var out := []
	for s in spans:
		var a: Vector3 = t.roads[s[0]][0]
		var b: Vector3 = t.roads[s[-1]][1]
		out.append([a.distance_to(b), a, b, t.road_dirt[s[0]], s.size()])
	out.sort_custom(func(x, y): return x[0] > y[0])
	for o in out.slice(0, 12):
		print("SPAN len=%.0f a=%s b=%s dirt=%s segs=%d" % o)
	print("spans: ", out.size())
	get_tree().quit()
