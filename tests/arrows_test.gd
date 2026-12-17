extends Node
# Option rows have < > arrows: tapping < steps back. The character creator
# has "Back: your profile".
var main
var f := 0
func _row(label: String) -> Dictionary:
	for r in main.dialog.rows:
		if r.label == label:
			return r
	return {}
func _tap(p: Vector2) -> void:
	for pressed in [true, false]:
		var e := InputEventScreenTouch.new()
		e.index = 0
		e.position = p
		e.pressed = pressed
		main.dialog._input(e)
func _process(_d):
	f += 1
	if main == null:
		main = get_tree().current_scene
		return
	if f == 5:
		main.new_game()
	if f == 20:
		print("ARR first screen: ", main.dialog.title, " country prev=", _row("Country").has("prev"))
		_row("Next: your look").call.call()
	if f == 40:
		var A = main.avatar
		A._idx.style = 0
		A._show("Create your character")
	if f == 60:
		# tap the left arrow of "Hair style" (the 1st hit before the row's own hit)
		var A = main.avatar
		var r := _row("Hair style")
		var hits: Array = main.dialog._hits.filter(func(h): return h[1] == r.prev)
		print("ARR hair style left arrow on screen: ", hits.size())
		if hits.size() > 0:
			_tap((hits[0][0] as Rect2).get_center())
		print("ARR style after < : %d of %d" % [A._idx.style, A.STYLES.size()])
		set_meta("ok", hits.size() == 1 and A._idx.style == A.STYLES.size() - 1)
		if DisplayServer.get_name() != "headless":
			get_viewport().get_texture().get_image().save_png("/tmp/fshots/arrows.png")
	if f == 80:
		_row("Back: your profile").call.call()
	if f == 100:
		var ok: bool = get_meta("ok") and main.dialog.title == "Your profile"
		print("ARR back -> ", main.dialog.title)
		print("ARR: ", "PASS" if ok else "FAIL")
		get_tree().quit()
