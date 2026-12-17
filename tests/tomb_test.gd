extends Node
var main
func _ready():
	var d = load("res://scripts/diag.gd").new()
	print(d._decode_tombstone(FileAccess.get_file_as_bytes("/tmp/tomb.pb")))
	get_tree().quit()
