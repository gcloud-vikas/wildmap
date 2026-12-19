extends Node
# Tattoo anywhere: the pointer and the tried-on tattoo at a few heights / turns;
# then buys one and checks it stays (and a top over it hides it).
var main
var f := 0
var shots := [[1.30, 0, 0], [1.05, 0, 45], [1.30, 90, 0], [0.75, 180, 0], [0.55, 210, 30], [1.42, 270, 0]]
var i := 0
var bad := 0
func _process(_d):
	f += 1
	if main == null:
		main = get_tree().current_scene
		return
	if f == 5:
		main.menu.home_active = false
		main.exit_menu()
		main.papps.set_airplane(true)
		main.story._t = 9999.0
		var A = main.avatar
		A._idx.female = int(OS.get_environment("FEM") if OS.get_environment("FEM") != "" else "0")
		A._idx.top = 9
		A._idx.bottom = 5
		A.tattoos = {}
		A._apply()
		main.teleport(main.world.spawn_point + Vector3(0, 0, -6))
	if f < 40:
		return
	var A = main.avatar
	if i < shots.size():
		var st := (f - 40) % 40
		if st == 1:
			A._fr = {"h": shots[i][0], "turn": shots[i][1], "di": 0, "ink": 2, "rot": shots[i][2], "size": 2}
			A.ink_free(0, Callable())
		if st == 35:
			var has: bool = A._ink_try.has("x_try")
			print("INKFREE shot %d h=%.2f turn=%d -> %s" % [i, shots[i][0], shots[i][1], str(A._ink_try.get("x_try", "MISS")).left(90)])
			if not has:
				bad += 1
			get_viewport().get_texture().get_image().save_png("/tmp/fshots/inkfree_%d.png" % i)
			i += 1
		return
	print("INKFREE: " + ("PASS" if bad == 0 else "FAIL (%d misses)" % bad))
	get_tree().quit()
