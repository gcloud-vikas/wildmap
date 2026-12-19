extends Node
# Mission Maker: a mission made of blocks is registered, plays from start to
# end (talk, go somewhere, a message, a scene), pays its reward once, and
# saves / loads. Also every block type turns into valid steps.
var main
var f := 0
var bad := 0
var t0 := 0
var money0 := 0
var phase := 0


func _check(n: String, ok: bool, info := "") -> void:
	print(("MAKER ok   " if ok else "MAKER FAIL ") + n + ("" if info == "" else "  (" + info + ")"))
	if not ok:
		bad += 1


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
		var M = main.maker
		_check("maker exists", M != null)
		# every block type makes steps
		for bk in M.BLOCKS:
			var steps: Array = M.steps_of({"type": bk[0], "place": "park"})
			_check("block %s -> steps" % bk[0], not steps.is_empty(), str(steps).left(80))
		_check("scenes to choose from", M._scene_ids().size() >= 20, str(M._scene_ids().size()))
		M.list = [{"name": "Test run", "reward": 150, "blocks": [
			{"type": "talk", "who": "sam", "text": "Let's go!"},
			{"type": "goto", "place": "park"},
			{"type": "toast", "text": "Nice one"},
		]}]
		M._save()
		M._load()
		_check("saved and loaded", M.list.size() == 1 and String(M.list[0].name) == "Test run")
		M._register_all()
		_check("registered as a mission", main.story.missions.has("my_0"))
		money0 = main.money
		main.player.global_position = main.world.spawn_point + Vector3(60, 0.5, 60)
		main.story.start("my_0")
		_check("started", main.story.active == "my_0")
		t0 = f
		return
	if f < 6 or phase == 9:
		return
	var S = main.story
	# press through dialogs; walk to the park
	if main.dialog.is_open and not main.dialog.rows.is_empty():
		var r: Dictionary = main.dialog.rows[0]
		if r.has("call"):
			r.call.call()
	if S.active == "my_0" and S.objective != "":
		main.player.global_position = main.world.spawn_point + Vector3(0, 0.5, 0)
	if S.active == "" and phase == 0:
		phase = 1
		_check("finished", S.is_done("my_0"))
		_check("reward paid", main.money >= money0 + 150, "%d -> %d" % [money0, main.money])
		M_cleanup()
		print("MAKER: " + ("PASS" if bad == 0 else "FAIL"))
		phase = 9
		get_tree().quit()
	elif f - t0 > 1800:
		_check("finished in time", false, "step %d obj %s" % [S.step_i, S.objective])
		M_cleanup()
		print("MAKER: FAIL")
		phase = 9
		get_tree().quit()


func M_cleanup() -> void:
	main.maker.list = []
	main.maker._save()
