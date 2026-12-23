extends Node
# Missions that buy things: offered only when affordable, they charge for it,
# the thing is really yours, and "Mission complete" shows earned and spent.
var main
var f := 0
var ok := true
func _check(what: String, c: bool) -> void:
	print("MONEY %s %s" % ["ok  " if c else "FAIL", what])
	ok = ok and c
func _process(_d):
	f += 1
	if main == null:
		main = get_tree().current_scene
		return
	var S = main.story
	if f == 5:
		main.menu.home_active = false
		main.exit_menu()
		main.reset_state()
		main.papps.set_airplane(true)
		S._t = 9999.0
		for id in ["c1_1", "c1_2", "c1_3", "c1_5", "c1_6", "c1_7"]:
			S.done[id] = 1
		main.sky.day = 5
		main.money = 500
		_check("loft costs $1,200 and the mission knows it", S.cost_of("c1_4") == 1200)
		_check("not offered with $500", not S.available("c1_4"))
		S.offered.clear()
		for id in ["c1_1", "c1_2", "c1_3", "c1_5", "c1_6", "c1_7"]:
			S.offered[id] = true
		for id in S.order:
			if not S.offered.has(id) and id != "c1_4":
				S.offered[id] = true
		main.dialog.close()
		S._send_offers()
		_check("Sam says how much to save", S.flags.get("cash_hint_c1_4", false))
		main.money = 1500
		_check("offered with $1,500", S.available("c1_4"))
		S.start("c1_4")
	if f == 10:
		var steps: Array = S.missions["c1_4"].steps
		S.step_i = steps.size() - 1
		S._begin_step()           # buy_home
		var loft = S._home("loft")
		_check("loft bought: money 1500 -> %d" % main.money, main.money == 300)
		_check("loft is yours", loft.owned)
	if f == 12:
		S._scene_done = true
		S._complete()
	if f == 14:
		var msg: String = main.dialog.message if main.dialog.get("message") != null else ""
		print("MONEY result box: ", main.dialog.title, " | ", msg.replace("\n", " | "))
		_check("result shows earned and spent", msg.contains("Earned +100 vix") and msg.contains("Spent -1200 vix"))
		_check("reward paid on top (%d, trophies may add more)" % main.money, main.money >= 400)
		main.dialog.close()
		# Sam's café: the $2,000 option needs $2,000
		S.done["c1_8"] = 1
		main.money = 300
		S.start("sam_1")
		var steps: Array = S.missions["sam_1"].steps
		for i in steps.size():
			if steps[i][0] == "choice":
				S.step_i = i
				S._begin_step()
				break
		var give = main.dialog.rows.filter(func(r): return r.label.begins_with("Give Sam"))[0]
		_check("can't give $2,000 with $300", give.get("enabled", true) == false)
		main.dialog.close()
		S.cancel()
		print("MONEY: ", "PASS" if ok else "FAIL")
		get_tree().quit()
