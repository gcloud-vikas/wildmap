extends Node
var main
var f := 0
func _process(_d: float) -> void:
	f += 1
	if f == 10:
		main.papps.set_airplane(true)
		main.tutorial.start()
	if f == 40:
		get_viewport().get_texture().get_image().save_png("/tmp/fshots/tutorial.png")
		get_tree().quit()
