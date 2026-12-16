extends Node
# Sunset over the sea, and the air in desert / snow / forest at midday.
var main
var f := 0
var shots := []
var i := 0
func _find(b: String) -> Vector3:
	var T = main.terrain
	for r in range(600, 4200, 200):
		for a in 24:
			var p := Vector3(cos(a * 0.26) * r, 0, sin(a * 0.26) * r)
			if T.biome_at(p.x, p.z) == b and T.height(p.x, p.z) > T.SEA + 2.0:
				return p
	return Vector3.ZERO
func _process(_d: float) -> void:
	f += 1
	if f == 5:
		main.papps.set_airplane(true)
		main.ui.visible = false
		var L = main.landmarks
		var bb := Basis(Vector3.UP, L.paradise.yaw)
		var bp: Vector3 = L.paradise.pos
		shots.append(["sunset", 19.6, bp + Vector3(0, 6, 0), bp + bb * Vector3(0, 0, 60)])
		for b in ["desert", "snow", "forest"]:
			var p := _find(b)
			shots.append([b, 12.5, p + Vector3(0, 14, 0), p + Vector3(60, 8, 40)])
	if f >= 10 and i < shots.size():
		var sh: Array = shots[i]
		var st := (f - 10) % 150
		if st == 0:
			main.sky.set_hour(sh[1])
			main.player.global_position = sh[2] + Vector3(0, 30, 0)
			main.terrain.ensure_loaded(sh[2])
			main.sky._area_t = 0.0
		if st == 5:
			main.sky._area_cur = main.sky._area_want
		if st == 100:
			main.cam_rig.set_target(null)
			var gp: Vector3 = sh[2]
			gp.y = main.terrain.height(gp.x, gp.z) + 6.0
			main.cam_rig.global_position = gp
			main.cam_rig.look_at(sh[3])
		if st == 140:
			get_viewport().get_texture().get_image().save_png("/tmp/fshots/gfx_%s.png" % sh[0])
			i += 1
	if i >= shots.size() and f > 20:
		get_tree().quit()
