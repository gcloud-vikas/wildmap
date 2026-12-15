extends Node
var main
var f := 0
func _process(_d: float) -> void:
	f += 1
	match f:
		20:
			main.interiors.enter("clothes", main.player.global_position, Vector3.FORWARD, {"name": "Threads Clothing"})
		60:
			main.interiors._shop_menu()
		90:
			get_viewport().get_texture().get_image().save_png("/tmp/fshots/shop.png")
			get_tree().quit()
