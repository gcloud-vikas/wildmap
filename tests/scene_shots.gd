extends Node
var main
var f := 0
var kinds := ["cook", "tv", "cinema", "parents", "dinner_date", "night", "dress"]
var ki := 0
var st := 0
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
func _process(_d: float) -> void:
	f += 1
	if f < 30:
		return
	var P = main.people
	if f == 30:
		P.know("riya", true)
		P.rel.riya.partner = true
		DirAccess.make_dir_recursive_absolute("/tmp/sshots")
	if ki >= kinds.size():
		get_tree().quit()
		return
	var cs = main.cutscene
	if not cs.playing and st == 0:
		var k: String = kinds[ki]
		P.scene(k, "riya", [[1, "This is a test line for the caption."], [0, "And a reply."]], Callable(), P.parents_of("riya") if k == "parents" else [])
		st = 1
		return
	if st >= 1:
		var fr: float = cs._t / cs._len
		if st == 1 and fr > 0.22:
			get_viewport().get_texture().get_image().save_png("/tmp/sshots/%s_a.png" % kinds[ki])
			st = 2
		elif st == 2 and fr > 0.8:
			get_viewport().get_texture().get_image().save_png("/tmp/sshots/%s_b.png" % kinds[ki])
			cs._finish()
			st = 0
			ki += 1
