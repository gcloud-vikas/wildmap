extends Node
# fg_7 Riverside Rumble: meet by the river, fight the rivals with your
# friends beside you, get shot (scene), wake up in hospital after surgery,
# discharged three days later.
var main
var f := 0
var bad := 0
var t0 := 0
func _check(name: String, ok: bool, info := "") -> void:
	print(("RIVER ok   " if ok else "RIVER FAIL ") + name + ("  (" + info + ")" if info != "" else ""))
	if not ok:
		bad += 1
func _process(_d):
	f += 1
	if main == null:
		main = get_tree().current_scene
		return
	var st = main.story
	var p = main.player
	if f == 5:
		main.menu.home_active = false
		main.exit_menu()
		main.papps.set_airplane(true)
		main.cutscene.skip_all = true
		st.start("fg_7")
		_check("mission starts", st.active == "fg_7")
		var a = st.anchor("x:-3300,-40")
		_check("river spot is on dry land", main.terrain.height(a.x, a.z) > main.terrain.SEA + 0.3, "%.1f" % main.terrain.height(a.x, a.z))
		main.terrain.ensure_loaded(a)
		main.teleport(a + Vector3.UP)
		t0 = main.sky.day
	if f == 120:
		_check("at the fight", st._step()[0] == "fight", str(st._step()[0]))
		_check("rivals spawned", st._st.get("foes", []).size() == 6)
		_check("four friends fight beside you", st._st.get("allies", []).size() == 4)
		var attacking := 0
		for al in st._st.get("allies", []):
			if al.state == "attack":
				attacking += 1
		_check("friends attack the rivals", attacking >= 3, "%d" % attacking)
	if f == 200:
		# Did the friends land any hits by themselves?
		var hurt := 0
		for fo in st._st.get("foes", []):
			if not is_instance_valid(fo) or fo.hp < fo._max_hp or fo.is_dead():
				hurt += 1
		_check("friends hit rivals", hurt >= 1, "%d hurt" % hurt)
		for fo in st._st.get("foes", []):
			if is_instance_valid(fo) and not fo.is_dead():
				fo.take_damage(9999.0, p)
	if f == 400:
		_check("mission done", st.is_done("fg_7") and st.active == "", "active=" + st.active)
		var h = st.anchor("hospital")
		_check("you're at the hospital", p.global_position.distance_to(h) < 30.0, "%.0f m" % p.global_position.distance_to(h))
		_check("three days passed", main.sky.day - t0 >= 3, "%d -> %d" % [t0, main.sky.day])
		_check("health full", p.health >= 99.0)
		var friends_left := 0
		for n in main.npcs.get_children():
			if n.has_meta("ally"):
				friends_left += 1
		_check("fighting friends gone afterwards", friends_left == 0, "%d" % friends_left)
		print("RIVER: " + ("PASS" if bad == 0 else "FAIL"))
		get_tree().quit()
