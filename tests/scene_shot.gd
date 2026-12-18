extends Node
# Pictures of library scenes: --scenes=a,b (3 frames each) into /tmp/fshots.
var main
var f := 0
var list := []
var cur := -1
var t0 := 0
func _process(_d):
	f += 1
	if main == null:
		main = get_tree().current_scene
		return
	if f == 5:
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--scenes="):
				list = a.substr(9).split(",")
		main.menu.home_active = false
		main.exit_menu()
		main.reset_state()
		main.dialog.close()
		main.papps.set_airplane(true)
		main.story._t = 9999.0
		if OS.get_environment("FEM") == "1":
			main.avatar._idx.female = 1
			main.avatar._apply()
	if f > 10 and not main.cutscene.playing and (cur < 0 or f - t0 > 30):
		cur += 1
		if cur >= list.size():
			get_tree().quit()
			return
		print("SHOT scene ", list[cur])
		main.people.scene(list[cur], "", [])
		t0 = f
		set_meta("ms", Time.get_ticks_msec())
		set_meta("taken", [])
	if main.cutscene.playing:
		var ms: int = Time.get_ticks_msec() - int(get_meta("ms"))
		var taken: Array = get_meta("taken")
		var times := [1500, 7000, 13000]
		if OS.get_environment("SHOT_TIMES") != "":
			times = Array(OS.get_environment("SHOT_TIMES").split(",")).map(func(x): return int(x))
		for at in times:
			if ms >= at and not (at in taken):
				taken.append(at)
				get_viewport().get_texture().get_image().save_png("/tmp/fshots/scene_%s_%05d.png" % [list[cur], at])
