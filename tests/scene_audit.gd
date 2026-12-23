extends Node
# Checks every library scene, line by line, the way the camera sees it:
#  - the person speaking is in the picture (not off screen, not behind the
#    camera, not hidden behind someone else)
#  - the speaker faces the people they talk to or the camera, not away
#  - nobody stands inside someone else (unless hugging / holding hands)
#  - the camera is not inside a person
# Walking / moved people are checked only before they move.
# Prints SCENE_AUDIT lines; --only=a,b limits the scenes.
const SD = preload("res://scripts/scenes_data.gd")
const FOV := 55.0
const ASPECT := 16.0 / 9.0
# Furniture people must not stand inside: set -> [[centre x, z, size x, z], ...]
const SOLID := {
	"flat": [[0.0, 0.0, 1.4, 0.9], [-2.6, -2.4, 1.6, 2.0]],
	"hospital": [[0.0, 0.6, 1.1, 2.2]],
	"garage": [[-2.2, -2.0, 1.9, 4.2]],
	"pub": [[-3.0, -3.6, 3.6, 0.8]],
}
const CLOSE_OK := ["cuddle_a", "cuddle_b", "hug", "kiss", "hold_hand", "hold_hand_l", "slow_dance", "heart_hands", "carry"]
var issues := 0
var main


func _ready() -> void:
	var only := []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.substr(7).split(",")
	var names: Array = SD.SCENES.keys()
	names.sort()
	var checked := 0
	for nm in names:
		if not only.is_empty() and not (nm in only):
			continue
		var sp: Dictionary = SD.SCENES[nm]
		if sp.has("bespoke") or not sp.has("actors") or not sp.has("shots"):
			continue
		checked += 1
		_audit(nm, sp)
	print("SCENE_AUDIT checked %d scenes, %d issues" % [checked, issues])
	print("SCENE_AUDIT: " + ("PASS" if issues == 0 else "FAIL"))
	get_tree().quit()


# Checked by eye and meant that way: people looking at what they are
# doing (the sea, a game, the sky, a screen) or a voice from off screen.
const INTENDED := {
	"airport_depart": "the gate agent waves after you",
	"baby_nursery": "building the crib",
	"big_catch": "fishing off the pier",
	"cove_raid": "watching the boat escape",
	"intro_ferry": "looking at the island from the bow",
	"love": "lying in bed: the side shot frames their heads on the pillow",
	"movie_marathon": "watching the screen",
	"ph_arcade": "playing the machine",
	"pickup_drive": "talking while driving",
	"rohan_walks": "you sit alone at the bar",
	"shower_together": "turning the tap",
	"starview": "looking at the sky",
	"storm": "steering the boat",
}


func _bad(nm: String, msg: String) -> void:
	if INTENDED.has(nm) and ("away" in msg or "not in the picture" in msg):
		print("SCENE_AUDIT (meant) %s: %s - %s" % [nm, msg, INTENDED[nm]])
		return
	issues += 1
	print("SCENE_AUDIT %s: %s" % [nm, msg])


func _cam_at(shots: Array, f: float) -> Array:
	var shot: Array = shots[0]
	for sh in shots:
		if f >= float(sh[0]):
			shot = sh
	var s0: float = shot[0]
	var s1 := 1.0
	for sh in shots:
		if float(sh[0]) > s0:
			s1 = float(sh[0])
			break
	var k := clampf((f - s0) / maxf(s1 - s0, 0.01), 0.0, 1.0)
	k = k * k * (3.0 - 2.0 * k)
	return [(shot[1] as Vector3).lerp(shot[2], k), shot[3]]


# Screen position (-1..1) of p for a camera at c looking at t; z < 0 = behind.
func _project(c: Vector3, t: Vector3, p: Vector3) -> Vector3:
	var fwd := (t - c).normalized()
	var right := fwd.cross(Vector3.UP).normalized()
	var up := right.cross(fwd)
	var d := p - c
	var z := d.dot(fwd)
	if z <= 0.05:
		return Vector3(0, 0, -1)
	var th := tan(deg_to_rad(FOV) / 2.0)
	return Vector3(d.dot(right) / (z * th * ASPECT), d.dot(up) / (z * th), z)


func _audit(nm: String, sp: Dictionary) -> void:
	var actors: Array = sp.actors
	var beats: Array = sp.get("beats", [])
	var lines: Array = sp.get("lines", [])
	# When each actor first moves (move_to / place / move / hide).
	var moves := {}
	var hugs := {}
	for b in beats:
		var who := int(b[1])
		if String(b[2]) in ["move_to", "place", "move", "hide", "turn", "mode"]:
			moves[who] = minf(float(moves.get(who, 9.0)), float(b[0]))
		if String(b[2]) == "hold" and String(b[3]) in CLOSE_OK:
			hugs[who] = true
	var by_idx := {}
	for a in actors:
		by_idx[int(a[0])] = a
		if String(a[4]) in CLOSE_OK:
			hugs[int(a[0])] = true
	# People inside furniture (lying in a bed is fine).
	for a in actors:
		if String(a[3]) == "lie":
			continue
		var pp: Vector3 = a[1]
		for r in SOLID.get(String(sp.get("set", "")), []):
			if absf(pp.x - r[0]) < r[2] / 2.0 + 0.12 and absf(pp.z - r[1]) < r[3] / 2.0 + 0.12 and pp.y < 0.5:
				_bad(nm, "cast %d stands inside the furniture at (%.1f, %.1f)" % [a[0], r[0], r[1]])
	# People inside each other.
	for i in actors.size():
		for j in range(i + 1, actors.size()):
			var a: Array = actors[i]
			var b: Array = actors[j]
			var pa: Vector3 = a[1]
			var pb: Vector3 = b[1]
			var d := Vector2(pa.x - pb.x, pa.z - pb.z).length()
			if d < 0.42 and absf(pa.y - pb.y) < 1.0 and not (hugs.has(int(a[0])) and hugs.has(int(b[0]))):
				_bad(nm, "cast %d and %d stand inside each other (%.2f m)" % [a[0], b[0], d])
	# Anyone (talking or not) turned away from everyone and the camera
	# while standing still with the group.
	var c0: Vector3 = (sp.shots[0] as Array)[1]
	for a in actors:
		var w0 := int(a[0])
		var md: String = a[3]
		if md.begins_with("lie") or md == "walk" or moves.has(w0):
			continue
		var p0: Vector3 = a[1]
		var yaw0 := deg_to_rad(float(a[2]))
		var fw0 := Vector3(-sin(yaw0), 0, -cos(yaw0))
		var best0 := -2.0
		var near := 0
		for o in actors:
			if o == a:
				continue
			var to_o := Vector3((o[1] as Vector3).x - p0.x, 0, (o[1] as Vector3).z - p0.z)
			if to_o.length() < 0.05 or to_o.length() > 4.0:
				continue
			near += 1
			best0 = maxf(best0, fw0.dot(to_o.normalized()))
		var to_c := Vector3(c0.x - p0.x, 0, c0.z - p0.z).normalized()
		if near > 0 and best0 < -0.1 and fw0.dot(to_c) < 0.3:
			_bad(nm, "cast %d turned away from the group (yaw %d)" % [w0, int(a[2])])
	var n := lines.size()
	if n == 0:
		return
	for li in n:
		var f := (li + 0.5) / n
		var cam := _cam_at(sp.shots, f)
		var c: Vector3 = cam[0]
		var t: Vector3 = cam[1]
		# Camera inside someone.
		for a in actors:
			var w := int(a[0])
			if float(moves.get(w, 9.0)) <= f:
				continue
			var p: Vector3 = a[1]
			if Vector2(c.x - p.x, c.z - p.z).length() < 0.35 and c.y > p.y and c.y < p.y + 1.9:
				_bad(nm, "line %d: camera inside cast %d" % [li, w])
		var who := int(lines[li][0])
		if who < 0 or not by_idx.has(who):
			continue
		if float(moves.get(who, 9.0)) <= f:
			continue
		var sa: Array = by_idx[who]
		var mode: String = sa[3]
		var sp_pos: Vector3 = sa[1]
		var head: Vector3 = sp_pos + Vector3(0, 1.0 if mode.begins_with("sit") or mode == "kneel" else (0.3 if mode.begins_with("lie") else 1.5), 0)
		var s := _project(c, t, head)
		if s.z < 0 or absf(s.x) > 1.0 or absf(s.y) > 1.0:
			_bad(nm, "line %d: speaker %d not in the picture (%.2f, %.2f)" % [li, who, s.x, s.y])
			continue
		# Hidden behind someone nearer the camera.
		for a in actors:
			var w2 := int(a[0])
			if w2 == who or float(moves.get(w2, 9.0)) <= f:
				continue
			var p2: Vector3 = a[1] + Vector3(0, 1.3, 0)
			var s2 := _project(c, t, p2)
			if s2.z > 0 and s2.z < s.z - 0.3:
				var dx := (s2.x - s.x) * ASPECT
				var dy := s2.y - s.y
				# Approximate body width on screen at that distance.
				var wdt := 0.22 / (s2.z * tan(deg_to_rad(FOV) / 2.0))
				if absf(dx) < wdt and dy > -0.6 * wdt * 3.0 and dy < 0.4:
					_bad(nm, "line %d: speaker %d hidden behind cast %d" % [li, who, w2])
		# Facing: toward the others or the camera, not away from both.
		if mode.begins_with("lie") or mode == "walk":
			continue
		var yaw := deg_to_rad(float(sa[2]))
		var fw := Vector3(-sin(yaw), 0, -cos(yaw))
		var to_cam := Vector3(c.x - sp_pos.x, 0, c.z - sp_pos.z).normalized()
		var best := -2.0
		for a in actors:
			if int(a[0]) == who:
				continue
			var to_o := Vector3((a[1] as Vector3).x - sp_pos.x, 0, (a[1] as Vector3).z - sp_pos.z)
			if to_o.length() < 0.05 or to_o.length() > 6.0:
				continue
			best = maxf(best, fw.dot(to_o.normalized()))
		if fw.dot(to_cam) < -0.35 and best < 0.2:
			_bad(nm, "line %d: speaker %d faces away from everyone and the camera" % [li, who])
