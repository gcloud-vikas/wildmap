extends Node
# Poses check: a kissing couple, a dancing couple and the four bump stages,
# set up on the open floor of a home interior (known, clear layout).
var main
var f := 0
var shots := []
var i := 0
var hs: Array = []
func _process(_d: float) -> void:
	f += 1
	if f == 5:
		main.papps.set_airplane(true)
		main.interiors.enter("home", main.life.homes[0].door, Vector3.FORWARD, {"id": main.life.homes[0].id, "name": "Home"})
	if f == 20:
		main.ui.visible = false
		var o: Vector3 = main.interiors.ORIGIN
		var L = main.landmarks
		var pairs := [["kiss", Vector3(-1.6, 0, 1.2)], ["slow_dance", Vector3(1.4, 0, 1.2)]]
		for pr in pairs:
			var a = _h(L._look_of(false, o), o + pr[1], PI * 0.5)
			var b = _h(L._look_of(true, o), o + pr[1] + Vector3(-0.42, 0, 0), -PI * 0.5)
			a.hold(pr[0])
			b.hold(pr[0])
		for st in 4:
			var h = _h({"female": true, "top": 0, "shirt": Color("b3e5fc"), "pants": Color("37474f"), "hair_style": 4, "pregnant": st}, o + Vector3(-1.8 + st * 1.2, 0, -1.4), -PI * 0.5)
		shots.append(["couples", o + Vector3(0, 1.6, 4.6), o + Vector3(0, 1.1, 1.2)])
		shots.append(["bumps", o + Vector3(0, 1.1, 1.2), o + Vector3(0, 0.95, -1.4)])
	for h in hs:
		h.animate(_d)
	if f >= 30 and i < shots.size():
		var sh: Array = shots[i]
		var st2 := (f - 30) % 40
		if st2 == 0:
			if main.dialog.has_method("close"):
				main.dialog.close()
			main.cam_rig.set_target(null)
			main.cam_rig.global_position = sh[1]
			main.cam_rig.look_at(sh[2])
		if st2 == 30:
			get_viewport().get_texture().get_image().save_png("/tmp/fshots/c_%s.png" % sh[0])
			i += 1
	if i >= shots.size() and f > 40:
		get_tree().quit()

func _h(look: Dictionary, pos: Vector3, yaw: float):
	var h = preload("res://scripts/humanoid.gd").new()
	main.add_child(h)
	h.build(look)
	h.global_position = pos
	h.rotation.y = yaw
	hs.append(h)
	return h
