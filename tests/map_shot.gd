extends Node
var main
var f := 0
func _process(_d: float) -> void:
	f += 1
	var ph = main.phone
	match f:
		30:
			main.sky.set_hour(12.0)
			main.nav.set_destination(Vector3(120, 0, -60))
			ph.show_phone()
			ph.open_app({"id": "map"})
			ph._set_span(320.0)
		60:
			get_viewport().get_texture().get_image().save_png("/tmp/fshots/map_close.png")
			ph._set_span(4000.0)
		80:
			get_viewport().get_texture().get_image().save_png("/tmp/fshots/map_far.png")
			get_tree().quit()
