extends Node
# Every shop person behind a counter faces the customers (their nearest
# button), in every kind of room.
var main
var f := 0
var ok := true
var kinds := ["mall", "life", "clothes", "gun", "cafe", "pub", "boutique", "hospital"]
var k := 0
func _process(_d):
	f += 1
	if main == null:
		main = get_tree().current_scene
		return
	var I = main.interiors
	if f == 5:
		main.menu.home_active = false
		main.exit_menu()
		main.papps.set_airplane(true)
		main.story._t = 9999.0
	if f > 5 and f % 6 == 0 and k < kinds.size():
		var kind: String = kinds[k]
		k += 1
		I.leave()
		var sh = main.life.shops.filter(func(s): return s.type == kind)
		if kind == "hospital":
			I.enter("hospital", main.player.global_position, Vector3.FORWARD, {"name": "Hospital"})
		elif sh.is_empty():
			print("KEEP skip ", kind)
			return
		else:
			I.enter(kind, sh[0].door, sh[0].front, {"name": sh[0].name})
		var bad := 0
		var n := 0
		for lf in I._life:
			if lf.kind != "keeper":
				continue
			n += 1
			var hm: Node3D = lf.hm
			var y: float = lf.yaw0
			var face := Vector3(-sin(y), 0, -cos(y))
			var best := Vector3.ZERO
			var bd := 1e9
			for st in I.stations:
				var sp: Vector3 = st[0] - I.ORIGIN
				if st[2] == "EXIT":
					continue
				var dd: float = Vector2(sp.x - hm.position.x, sp.z - hm.position.z).length()
				if dd < bd:
					bd = dd
					best = sp
			var to := best - hm.position
			to.y = 0
			if bd < 6.0 and face.dot(to.normalized()) < 0.5:
				bad += 1
		print("KEEP %s: %d shop people, %d facing the wrong way" % [kind, n, bad])
		ok = ok and bad == 0
	if k >= kinds.size() and f % 6 == 3:
		print("KEEP: ", "PASS" if ok else "FAIL")
		get_tree().quit()
