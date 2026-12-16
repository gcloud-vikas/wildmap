extends Node
var main
var f := 0
func _process(_d):
	f += 1
	if f == 120:
		get_tree().quit()
