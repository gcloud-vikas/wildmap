extends Node
# Plays every scene in scripts/scenes_data.gd and saves two pictures of each
# (about a third in and about three quarters in) to /tmp/allscenes, for a visual
# check of people, clothes and sets. --only=a,b limits the scenes; Q env sets the
# quality (default 2: Medium).
const SD = preload("res://scripts/scenes_data.gd")
const MB = preload("res://scripts/mesh_builder.gd")
var main
var f := 0
var kinds: Array = []
var ki := 0
var st := 0
var wait := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	kinds = SD.SCENES.keys()
	kinds.sort()
	for a in OS.get_cmdline_user_args():
		if String(a).begins_with("--only="):
			kinds = Array(String(a).substr(7).split(","))
	var q := int(OS.get_environment("Q")) if OS.get_environment("Q") != "" else 2
	MB.detail = q
	MB.shape = 0 if q == 0 else (2 if q >= 3 else 1)


func _process(_d: float) -> void:
	f += 1
	if f < 30:
		return
	var P = main.people
	if f == 30:
		main.dialog.close()
		P.know("riya", true)
		P.rel.riya.partner = true
		DirAccess.make_dir_recursive_absolute("/tmp/allscenes")
	if ki >= kinds.size():
		print("ALLSCENES done ", kinds.size())
		get_tree().quit()
		return
	var cs = main.cutscene
	if not cs.playing and st == 0:
		wait += 1
		if wait < 5:
			return
		wait = 0
		var k: String = kinds[ki]
		main.story.flags["meena_pregnant"] = k in ["baby_scan", "baby_care", "baby_nursery"]
		main.story.flags["baby_born"] = k.begins_with("baby") and not main.story.flags["meena_pregnant"]
		P.scene(k, "rohan" if k.begins_with("baby") else "riya", [], Callable(), [], {"gift": "Flowers"})
		st = 1
		if not cs.playing:
			print("ALLSCENES no-play ", k)
			st = 0
			ki += 1
		return
	if st >= 1:
		if not cs.playing:
			st = 0
			ki += 1
			return
		var fr: float = cs._t / maxf(cs._len, 0.01)
		if OS.get_environment("MOTION") != "":
			# MOTION=1: a frame every tenth of the scene (to see it move)
			var k := int(fr * 10.0)
			if k >= st - 1 and k < 10:
				get_viewport().get_texture().get_image().save_jpg("/tmp/allscenes/%s_%02d.jpg" % [kinds[ki], k], 0.75)
				st = k + 2
			return
		if st == 1 and fr > 0.33:
			get_viewport().get_texture().get_image().save_png("/tmp/allscenes/%s_a.png" % kinds[ki])
			st = 2
		elif st == 2 and fr > 0.75:
			get_viewport().get_texture().get_image().save_png("/tmp/allscenes/%s_b.png" % kinds[ki])
			cs._finish()
			st = 0
			ki += 1
