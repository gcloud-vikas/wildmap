extends Node
# What you choose in a mission decides the scene you see at the end.
const SD = preload("res://scripts/scenes_data.gd")
var main
var f := 0
var bad := 0


func _check(name: String, ok: bool, info := "") -> void:
	print(("CHS ok   " if ok else "CHS FAIL ") + name + ("  (" + info + ")" if info != "" else ""))
	if not ok:
		bad += 1


func _process(_d):
	f += 1
	if main == null:
		main = get_tree().current_scene
		return
	if f < 5:
		return
	var special := ["parents_cafe"]
	for mid in SD.CHOICE_SCENES:
		var e: Dictionary = SD.CHOICE_SCENES[mid]
		for flag in e:
			var r: Array = SD.choice_scene(mid if not mid.begins_with("_") else "riya" + mid, {flag: true})
			var sc: String = r[0]
			_check("%s / %s -> %s" % [mid, flag, sc], sc != "" and (SD.SCENES.has(sc) or sc in special))
		# Choice flags must be real choices in the story.
	var st = main.story
	for mid in SD.CHOICE_SCENES:
		if mid.begins_with("_"):
			continue
		var m: Dictionary = st.missions.get(mid, {})
		var flags_in := []
		for s in m.get("steps", []):
			if s[0] == "choice":
				for o in s[2]:
					flags_in.append(o[1])
		for flag in SD.CHOICE_SCENES[mid]:
			_check("%s has choice %s" % [mid, flag], flag in flags_in)
	# A replay picks by this run's choice, not an old one.
	st.flags["ic_team"] = true
	st._run_flags = {"ic_solo": true}
	_check("replay uses this run's choice", SD.choice_scene("ic_1", st._mission_flags())[0] == "trek_solo")
	st._run_flags = {}
	_check("after loading mid-mission: saved flags", SD.choice_scene("ic_1", st._mission_flags())[0] == "trek_team")
	_check("no choice scene for plain missions", SD.choice_scene("c1_3", {})[0] == "")
	print("CHS: " + ("PASS" if bad == 0 else "FAIL"))
	get_tree().quit()
