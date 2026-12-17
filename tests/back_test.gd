extends Node
var main
var f := 0
func back():
	main.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	for i in 4:
		await get_tree().process_frame
func _process(_d):
	f += 1
	if main == null:
		main = get_tree().current_scene
		return
	if f == 20:
		_go()
func _go():
	var D = main.dialog
	preload("res://scripts/legal.gd").accept()
	main.menu.show_home()
	for r in D.rows:
		if r.label == "Settings":
			r.call.call()
	await back()
	print("BACK settings -> ", D.title, " open=", D.is_open)
	await back()
	print("BACK home -> ", D.title)
	await back()
	print("BACK on leave dialog -> ", D.title)
	# into the game
	main.menu.home_active = false
	main.reset_state()
	main.player.revive_at(main.world.spawn_point)
	D.close()
	main.exit_menu()
	await get_tree().process_frame
	await back()
	print("BACK in game -> ", D.title, " open=", D.is_open, " paused=", get_tree().paused)
	await back()
	print("BACK on pause -> open=", D.is_open, " paused=", get_tree().paused)
	main.phone.show_phone()
	await get_tree().process_frame
	await back()
	print("BACK on phone -> phone open=", main.phone.open)
	get_tree().quit()
