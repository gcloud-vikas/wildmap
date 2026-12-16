extends Node
var main
var f := 0
var i := 0
# [label, activities for elena & riya, cam pos, look at]
var shots := [
	["sofa_cook", ["tv", "phone"], Vector3(-4.3, 1.0, 4.2), Vector3(-4.0, 0.4, 0.8)],
	["cook", ["cook", "laptop"], Vector3(3.0, 1.9, 1.0), Vector3(6.5, 0.8, -2.6)],
	["laptop", ["laptop", "eat"], Vector3(1.2, 1.8, 0.5), Vector3(3.5, 0.6, -2.0)],
	["bath", ["bath", "tv"], Vector3(-5.3, 2.7, -3.9), Vector3(-5.5, 0.3, -5.45)],
	["bed", ["read", "nap"], Vector3(0.5, 2.2, 1.5), Vector3(3.0, 0.6, 4.2)],
	["changing", ["changing", "workout"], Vector3(2.0, 2.4, -3.5), Vector3(1.5, 0.5, 2.0)],
]
func _process(_d: float) -> void:
	f += 1
	if f == 10:
		var P = main.people
		for id in ["elena", "riya"]:
			P.rel[id].known = true
			P.rel[id].partner = true
			P.rel[id].living = true
			P.rel[id].home = main.life.homes[0].id
		main.papps.set_airplane(true)
		main.sky.set_hour(15.0)
		main.ui.visible = false
	if f < 15 or i >= shots.size():
		if i >= shots.size():
			get_tree().quit()
		return
	var sh: Array = shots[i]
	var st := (f - 15) % 60
	if st == 0:
		if main.interiors.inside():
			main.interiors.leave()
	if st == 10:
		main.people.force_acts = sh[1].duplicate()
		main.interiors.enter("home", main.life.homes[0].door, Vector3.FORWARD, {"id": main.life.homes[0].id, "name": "Home"})
		main.people.force_acts.clear()
	if st == 40:
		if main.dialog.has_method("close"):
			main.dialog.close()
		for id in main.people._home_guests:
			var g = main.people._nodes.get(id)
			if g: print("  ", id, " ", g.get_meta("activity", ""), " pos=", g.global_position - main.interiors.ORIGIN, " rot=", g.rotation, " mode=", g.mode)
		print("SHOT ", sh[0], " guests=", main.people._home_guests, " ", main.people.home_partners(main.life.homes[0].id))
		main.ui.visible = false
		main.cam_rig.set_target(null)
		var o: Vector3 = main.interiors.ORIGIN
		main.cam_rig.global_position = o + sh[2]
		main.cam_rig.look_at(o + sh[3])
	if st == 55:
		get_viewport().get_texture().get_image().save_png("/tmp/fshots/act_%s.png" % sh[0])
		i += 1
