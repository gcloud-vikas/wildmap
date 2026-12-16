extends Node
var main
var f := 0
var kinds := ["baby_scan", "baby_birth"]
var ki := 0
var st := 0
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if String(a).begins_with("--kinds="):
			kinds = Array(String(a).substr(8).split(","))
func _process(_d: float) -> void:
	f += 1
	if f < 30:
		return
	var P = main.people
	if f == 5:
		main.story._t = 9999.0
	if f == 30:
		main.dialog.close()
		P.know("riya", true)
		P.rel.riya.partner = true
		DirAccess.make_dir_recursive_absolute("/tmp/sshots")
	if ki >= kinds.size():
		get_tree().quit()
		return
	var cs = main.cutscene
	if not cs.playing and st == 0:
		var k: String = kinds[ki]
		main.story.flags["meena_pregnant"] = k in ["baby_scan", "baby_care", "baby_nursery"]
		main.story.flags["baby_born"] = not (k in ["baby_scan", "baby_care", "baby_nursery"])
		P.scene(k, "riya" if not k.begins_with("baby") else "rohan", [], Callable(), [], {})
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
