extends Node
# Flags scene actors that (a) hug/kiss/dance with someone they don't face, or
# (b) have their back to the opening camera while talking or posing.
var main
var f := 0
func _fwd(y: float) -> Vector3:
	var r := deg_to_rad(y)
	return Vector3(-sin(r), 0, -cos(r))
func _process(_d):
	f += 1
	if f != 3:
		return
	var SD = load("res://scripts/scenes_data.gd")
	var pairs_bad := 0
	var back_bad := 0
	for k in SD.SCENES:
		var sc: Dictionary = SD.SCENES[k]
		var acts: Array = sc.get("actors", [])
		var shots: Array = sc.get("shots", [])
		var close := {}
		for i in acts.size():
			var ov := String(acts[i][4]) if acts[i].size() > 4 else ""
			if ov in ["hug", "kiss", "slow_dance", "hold_hand"]:
				close[i] = true
		for b in sc.get("beats", []):
			if b[2] == "hold" and String(b[3]) in ["hug", "kiss", "slow_dance"] and int(b[1]) >= 0:
				close[int(b[1])] = true
		# intimate pairs: nearest other close actor must be in front
		for i in close:
			if i >= acts.size():
				continue
			var pi: Vector3 = acts[i][1]
			var best := -1
			var bd := 9.0
			for j in close:
				if j != i and j < acts.size():
					var d: float = (acts[j][1] - pi).length()
					if d < bd:
						bd = d
						best = j
			if best < 0 or bd > 1.6:
				continue
			var to: Vector3 = acts[best][1] - pi
			to.y = 0
			if to.length() < 0.05:
				continue
			var dot := _fwd(float(acts[i][2])).dot(to.normalized())
			if dot < 0.5:
				print("PAIR %s actor %d (yaw %d) faces away from actor %d (dot %.2f)" % [k, i, int(acts[i][2]), best, dot])
				pairs_bad += 1
		if shots.is_empty():
			continue
		var cam: Vector3 = shots[0][1]
		for i in acts.size():
			var mode := String(acts[i][3])
			if mode in ["lie", "walk", "swim", "bath", "sleeping"]:
				continue
			var to2: Vector3 = cam - (acts[i][1] as Vector3)
			to2.y = 0
			var dot2 := _fwd(float(acts[i][2])).dot(to2.normalized())
			if dot2 < -0.7 and not close.has(i):
				print("BACK %s actor %d (cast %s, yaw %d) has its back to the first camera (dot %.2f)" % [k, i, str(sc.cast[acts[i][0]]) if acts[i][0] < sc.cast.size() else "?", int(acts[i][2]), dot2])
				back_bad += 1
	# Second pass: play the beats (move, move_to, turn) and check every hug /
	# kiss / slow dance at the moment it starts.
	var live_bad := 0
	for k in SD.SCENES:
		var sc: Dictionary = SD.SCENES[k]
		var pos := {}
		var yaw := {}
		for a in sc.get("actors", []):
			pos[int(a[0])] = a[1]
			yaw[int(a[0])] = float(a[2])
		var beats: Array = sc.get("beats", []).duplicate()
		beats.sort_custom(func(x, y): return float(x[0]) < float(y[0]))
		var holds: Array = []
		for bt in beats:
			var w := int(bt[1])
			if w < 0 or not pos.has(w):
				continue
			match String(bt[2]):
				"move":
					pos[w] = pos[w] + bt[3]
				"move_to":
					var d: Vector3 = bt[3] - pos[w]
					if Vector2(d.x, d.z).length() > 0.05:
						yaw[w] = rad_to_deg(atan2(-d.x, -d.z))
					pos[w] = bt[3]
				"turn":
					yaw[w] = float(bt[3])
				"hold":
					if String(bt[3]) in ["hug", "kiss", "slow_dance"]:
						holds.append([float(bt[0]), w])
		# Evaluate holds with the state at the end of all beats at that time.
		for hd in holds:
			var w2: int = hd[1]
			var best := -1
			var bd := 9.0
			for o in pos:
				if o != w2:
					var dd: float = Vector2(pos[o].x - pos[w2].x, pos[o].z - pos[w2].z).length()
					if dd < bd:
						bd = dd
						best = o
			if best < 0 or bd > 1.6:
				continue
			var to: Vector3 = pos[best] - pos[w2]
			to.y = 0
			if to.length() < 0.05:
				continue
			var dt := _fwd(yaw[w2]).dot(to.normalized())
			if dt < 0.4:
				print("LIVE %s cast %d holds with cast %d but faces away (dot %.2f, yaw %d)" % [k, w2, best, dt, int(yaw[w2])])
				live_bad += 1
	print("AUDIT pairs_bad=%d back=%d live_bad=%d scenes=%d" % [pairs_bad, back_bad, live_bad, SD.SCENES.size()])
	get_tree().quit()
