extends Node
# Dumps the bare body's boxes (rest pose) for tools/fashion_import.py.
var main
const Humanoid = preload("res://scripts/humanoid.gd")
const MB = preload("res://scripts/mesh_builder.gd")
func _ready():
	var out := {}
	for fem in [false, true]:
		MB.log_boxes = []
		var g := Color("c3c8cc")
		var h = Humanoid.new()
		add_child(h)
		Humanoid._mesh_cache.clear()
		h.build({"female": fem, "mannequin": true, "bare": true, "skin": g, "shirt": g, "pants": g, "shoes": g, "hair": g, "hair_style": 2, "top": 6 if fem else 0, "bottom": 0, "facial": 0, "lips": g, "eyes": g, "brows": g})
		var names := {}
		for b in Humanoid.BONES:
			names[h._idx[b[0]]] = b[0]
		var arr := []
		for bx in MB.log_boxes:
			if bx[0] < 0:
				continue
			arr.append({"bone": names[bx[0]], "c": [bx[1].x, bx[1].y, bx[1].z], "s": [bx[2].x, bx[2].y, bx[2].z], "axis": bx[3]})
		out["female" if fem else "male"] = arr
		MB.log_boxes = null
	var f := FileAccess.open("res://tools/fashion/body_boxes.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	print("BOXES ", out.male.size(), " ", out.female.size())
	get_tree().quit()
