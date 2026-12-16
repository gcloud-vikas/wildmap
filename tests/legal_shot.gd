extends Node
var main
var f := 0
func _process(_d):
	f += 1
	if f == 10:
		main.story._t = 9999.0
		main.menu._consent()
	if f == 30:
		get_viewport().get_texture().get_image().save_png("/tmp/fshots/legal_consent.png")
		main.menu.Legal.show_doc(main, "Terms of Use", main.menu.Legal.TERMS, Callable())
	if f == 50:
		get_viewport().get_texture().get_image().save_png("/tmp/fshots/legal_terms.png")
		get_tree().quit()
