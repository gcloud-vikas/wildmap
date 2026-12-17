extends Node
# Walking animals move their legs (diagonal pairs swing opposite ways).
var main
var f := 0
var seen := 0.0
func _process(_d):
	f += 1
	if main == null:
		main = get_tree().current_scene
		return
	var W = main.wildlife
	if f == 5:
		main.menu.home_active = false
		main.exit_menu()
		var p: Vector3 = main.world.spawn_point + Vector3(0, 0, 900)
		main.teleport(p)
		var a = W._add("deer", p + Vector3(6, 0, 6))
		a.state = "walk"
		a.target = a.node.global_position + Vector3(30, 0, 0)
		a.t = 20.0
		set_meta("a", a)
	if f > 10 and f < 200:
		var a = get_meta("a")
		a.state = "walk"
		a.t = 20.0
		for lg in a.legs:
			seen = maxf(seen, absf(lg.rotation.x))
	if f == 200:
		var a = get_meta("a")
		print("LEGS deer legs=%d max swing=%.2f rad" % [a.legs.size(), seen])
		print("LEGS: ", "PASS" if a.legs.size() == 4 and seen > 0.2 else "FAIL")
		get_tree().quit()
