extends Node
# Prints every mission with the scene(s) it plays and their lines, for review.
const SD = preload("res://scripts/scenes_data.gd")
var main
var f := 0
func _process(_d):
	f += 1
	if main == null:
		main = get_tree().current_scene
		return
	if f < 5:
		return
	var st = main.story
	var ids: Array = st.missions.keys()
	for id in ids:
		var m: Dictionary = st.missions[id]
		var out := []
		for w in ["start", "end"]:
			var sc: String = SD.scene_for(id, w)
			if sc != "":
				out.append(w + ":" + sc)
		var ch = SD.CHOICE_SCENES.get(id, null)
		if ch == null:
			for suf in ["_p1", "_p2", "_p3", "_p4", "_p5"]:
				if String(id).ends_with(suf):
					ch = SD.CHOICE_SCENES.get(suf, null)
		if ch != null:
			out.append("choice:" + str(ch.keys()))
		for s in m.get("steps", []):
			if s[0] == "scene":
				out.append("step:" + String(s[1]))
		if out.is_empty() or String(id).begins_with("mini_"):
			continue
		var talk := []
		for s in m.get("steps", []):
			if s[0] == "talk" and talk.size() < 2:
				talk.append(String(s[2]).substr(0, 60))
		print("FLOW %s | %s | %s | %s" % [id, m.get("title", ""), ", ".join(out), " / ".join(talk)])
		for o in out:
			var nm: String = o.split(":")[1] if not o.begins_with("choice") else ""
			if nm != "" and SD.SCENES.has(nm):
				var ls := []
				for ln in SD.SCENES[nm].get("lines", []):
					ls.append(String(ln[1]).substr(0, 50))
				print("     %s: %s" % [nm, " / ".join(ls)])
	get_tree().quit()
