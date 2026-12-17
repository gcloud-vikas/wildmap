extends Node
# Chats: one bubble per message, opens at the newest, follows a finger drag.
var main
var f := 0
var ok := true
func _check(what: String, c: bool) -> void:
	print("CHAT %s %s" % ["ok  " if c else "FAIL", what])
	ok = ok and c
func _ev(t, pos: Vector2, pressed := true, rel := Vector2.ZERO):
	var e
	if t == "touch":
		e = InputEventScreenTouch.new()
		e.pressed = pressed
	else:
		e = InputEventScreenDrag.new()
		e.relative = rel
	e.index = 0
	e.position = pos
	main.dialog._input(e)
func _process(_d):
	f += 1
	if main == null:
		main = get_tree().current_scene
		return
	var D = main.dialog
	if f == 5:
		main.menu.home_active = false
		main.exit_menu()
		main.papps.set_airplane(true)
		main.story._t = 9999.0
		main.people.know("sam", true)
		for i in 25:
			main.people.messages.append({"from": "sam", "text": "Message number %d. %s" % [i + 1, "A longer one that wraps onto a second line to test the bubbles." if i % 3 == 0 else "Short."], "day": 1 + i / 5, "hour": 9 + i % 10, "read": false})
		main.papps.thread_open("sam")
	if f == 10:
		_check("one bubble per message (%d)" % D.rows.filter(func(r): return r.has("bubble")).size(), D.rows.filter(func(r): return r.has("bubble")).size() >= 25)
		_check("opens at the newest (scroll %d of %d)" % [D.scroll, D._max_scroll], D._max_scroll > 0 and D.scroll == D._max_scroll)
		var start: int = D.scroll
		var p := Vector2(300, 400)
		_ev("touch", p, true)
		for k in 10:
			p += Vector2(0, 30)
			_ev("drag", p, true, Vector2(0, 30))
		_ev("touch", p, false)
		_check("dragging down scrolls back to older ones (%d -> %d)" % [start, D.scroll], D.scroll < start)
		set_meta("s", D.scroll)
	if f == 14:
		if DisplayServer.get_name() != "headless":
			get_viewport().get_texture().get_image().save_png("/tmp/fshots/chat.png")
		print("CHAT: ", "PASS" if ok else "FAIL")
		get_tree().quit()
