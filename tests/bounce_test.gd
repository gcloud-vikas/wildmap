extends Node
# The trampoline scene really bounces you (actor height changes).
var main
var f := 0
var ys := []
func _process(_d):
	f += 1
	if main == null:
		main = get_tree().current_scene
		return
	if f == 5:
		main.menu.home_active = false
		main.exit_menu()
		main.people.scene("ph_trampoline", "", [])
	if main.cutscene.playing and f % 5 == 0:
		for a in main.cutscene._actors:
			if a.get_meta("cast_i", -1) == 0:
				ys.append(a.position.y)
	if f > 30 and not main.cutscene.playing:
		print("BOUNCE min=%.2f max=%.2f samples=%d" % [ys.min(), ys.max(), ys.size()])
		print("BOUNCE: ", "PASS" if ys.max() - ys.min() > 0.5 else "FAIL")
		get_tree().quit()
