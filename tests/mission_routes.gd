extends Node
var main
var f := 0
func _process(_d: float) -> void:
	f += 1
	if f != 5:
		return
	var nav = main.nav
	var st = main.story
	var from: Vector3 = main.world.spawn_point
	var seen := {}
	var bad := 0
	var n := 0
	for id in st.missions:
		var m: Dictionary = st.missions[id]
		for s in m.get("steps", []):
			if not (s is Array) or s.size() < 2 or not (s[0] in ["goto", "escort", "drive_to"]):
				continue
			var a = s[1] if s[0] == "goto" else s[2]
			if not (a is String) or seen.has(a):
				continue
			seen[a] = true
			var p = st.anchor(a)
			if p == null:
				continue
			n += 1
			var r: PackedVector3Array = nav.find_route(from, p)
			var last: float = r[r.size() - 2].distance_to(p) if r.size() >= 2 else 0.0
			var connected: bool = r.size() > 3 or from.distance_to(p) < 200.0
			if not connected or last > 120.0:
				bad += 1
				print("ROUTE BAD %s conn=%s last=%d pts=%d p=%s" % [a, connected, int(last), r.size(), p])
	print("MROUTES n=%d bad=%d" % [n, bad])
	get_tree().quit()
