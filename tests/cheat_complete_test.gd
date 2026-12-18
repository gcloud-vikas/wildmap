extends Node
# Cheat: "Mark as completed" finishes the running mission, keeping what its
# skipped steps leave behind (home bought, choice made, trophy...).
var main
var f := 0
var bad := 0


func _check(name: String, ok: bool, info := "") -> void:
	print(("CHEATC ok   " if ok else "CHEATC FAIL ") + name + ("  (" + info + ")" if info != "" else ""))
	if not ok:
		bad += 1


func _process(_d):
	f += 1
	if main == null:
		main = get_tree().current_scene
		return
	var st = main.story
	if f == 5:
		main.menu.home_active = false
		main.exit_menu()
		main.papps.set_airplane(true)
		st.reset()
		main.cutscene.skip_all = true
		st.cheat_complete()
		_check("nothing running: no crash", st.active == "")
		st.start("c1_7")
	if f == 30:
		_check("fight mission running", st.active == "c1_7", st.active)
		st.cheat_complete()
	if f == 60:
		_check("fight mission done", st.is_done("c1_7") and st.active == "")
		for h in main.life.homes:
			if h.id == "loft":
				h.owned = false
		st.start("c1_4")
	if f == 90:
		st.cheat_complete()
	if f == 120:
		var owned := false
		for h in main.life.homes:
			if h.id == "loft":
				owned = h.owned
		_check("home mission done", st.is_done("c1_4"))
		_check("its home is yours", owned)
		st.start("ic_1")
	if f == 150:
		st.cheat_complete()
	if f == 180:
		_check("trek done", st.is_done("ic_1"))
		_check("first answer taken (help Tara)", st.flags.get("ic_team", false))
		_check("its scene is the team finish", main.cutscene.last_kind == "trek_team", main.cutscene.last_kind)
		_check("trophy given", st.trophies.has("trek_done"))

		st.start("c1_5")
	if f == 200:
		st.debug_menu()
		var labels: Array = main.dialog.rows.map(func(r): return r.label)
		_check("picker offers Mark as completed", labels.any(func(l): return String(l).begins_with("Mark as completed")), str(labels.slice(0, 3)))
		print("CHEATC: " + ("PASS" if bad == 0 else "FAIL"))
		get_tree().quit()
