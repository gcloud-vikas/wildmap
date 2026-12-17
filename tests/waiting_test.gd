extends Node
# "Wait for the evening" doesn't hold you: the mission waits on the side, you
# can play another one, and it comes back by itself when its time comes.
var main
var f := 0
var ok := true
func _check(what: String, c: bool) -> void:
	print("WAIT %s %s" % ["ok  " if c else "FAIL", what])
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
		main.sky.set_hour(10.0)
		# a mission whose step is "hour 18-23"
		S.missions["t_wait"] = {"id": "t_wait", "title": "Evening Test", "giver": "sam", "kind": "people", "after": [], "steps": [["hour", 18.0, 23.0, "Wait for the evening"], ["talk", "sam", "Evening!"]], "reward": {"money": 10}}
		S.missions["t_other"] = {"id": "t_other", "title": "Other Test", "giver": "sam", "kind": "people", "after": [], "steps": [["talk", "sam", "Hi"]], "reward": {"money": 5}}
		S.start("t_wait")
		_check("waiting mission steps aside (active='%s')" % S.active, S.active == "" and S.waiting.has("t_wait"))
		_check("not offered again while waiting", not S.available("t_wait"))
		S.start("t_other")
		_check("another mission can be played meanwhile", S.active == "t_other")
		main.sky.set_hour(19.0)
		S._check_waiting()
		_check("evening comes while busy: stays waiting", S.active == "t_other" and S.waiting.has("t_wait"))
		S.cancel()
		main.dialog.close()
		var saved: Dictionary = JSON.parse_string(JSON.stringify(S.to_save()))
		S.from_save(saved)
		_check("waiting survives save/load", S.waiting.has("t_wait"))
		S._check_waiting()
		_check("free + evening: it resumes by itself", S.active == "t_wait" and S.objective != "")
		print("WAIT: ", "PASS" if ok else "FAIL")
		get_tree().quit()
