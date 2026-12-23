extends Node
# After a mission the next job's giver rings: a real "Incoming call" you can
# answer, not a "...is calling" note. Finish the first mission, close the
# "Mission complete" box, and check the call screen appears and can be answered.
var main
var f := 0
var seen := []
var closed_ms := -1
func _process(_d):
	f += 1
	if main == null:
		main = get_tree().current_scene
		return
	var S = main.story
	if f == 5:
		main.menu.home_active = false
		main.exit_menu()
		if main.tutorial != null:
			main.tutorial.finish(true)
	if f == 30:
		S.offered.clear()
		var first: String = S.order[0]
		S.offered[first] = true
		S.start(first)
	if f == 40:
		S._scene_done = true
		S._complete()
		print("CALL dialog after mission: ", main.dialog.title)
	if f > 40 and main.dialog.is_open and not (main.dialog.title in seen):
		seen.append(main.dialog.title)
	if f == 400:
		main.dialog.close()      # tap OK on "Mission complete"
		closed_ms = Time.get_ticks_msec()
	# Check by real time, not frames (fast headless or slow rendered): as soon as
	# the call screen is up, or give up after 20 s (it rings for 25 s).
	if closed_ms >= 0 and ((main.dialog.is_open and main.dialog.title == "Incoming call" and Time.get_ticks_msec() - closed_ms > 1000) or Time.get_ticks_msec() - closed_ms > 20000):
		closed_ms = -2
		_finish()


func _finish() -> void:
	var S = main.story
	var nx := []
	for id in S.order.slice(0, 6):
		nx.append("%s off=%s av=%s done=%s" % [id, S.offered.has(id), S.available(id), S.is_done(id)])
	print("CALL debug: cut=%s active=%s held=%d tut=%s next=%s" % [main.cutscene.playing, S.active, main.papps._held.size(), main.tutorial.active() if main.tutorial else "-", nx])
	print("CALL titles seen: ", seen)
	var ok: bool = main.dialog.title == "Incoming call" and main.dialog.is_open and main.papps.ringing
	print("CALL ringing=%s dialog=%s open=%s phone=%s" % [main.papps.ringing, main.dialog.title, main.dialog.is_open, main.phone.open])
	if ok:
		main.papps._answer()
		print("CALL answered -> ", main.dialog.title, " rows=", main.dialog.rows.size())
		ok = main.dialog.rows.size() >= 2
	print("CALL: ", "PASS" if ok else "FAIL")
	get_tree().quit()
