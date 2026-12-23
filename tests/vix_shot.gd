extends Node
# Screenshot of the money on screen and in the phone (the Vix coin):
#   xvfb-run -a godot --path . --rendering-driver opengl3 -- --tscript=vix_shot
var main
var f := 0
func _process(_d):
	f += 1
	if main == null:
		main = get_tree().current_scene
		return
	if f == 5:
		main.menu.home_active = false
		main.exit_menu()
		main.story._t = 9999.0
		main.money = 12500
	if f == 60:
		get_viewport().get_texture().get_image().save_png("/tmp/vix_hud.png")
		main.phone.show_phone()
	if f == 100:
		get_viewport().get_texture().get_image().save_png("/tmp/vix_phone.png")
		print("VIXSHOT: done")
		get_tree().quit()
