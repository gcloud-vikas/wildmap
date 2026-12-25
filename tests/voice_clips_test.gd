extends Node
# Every spoken scene line has an acted recording for every voice it can be
# spoken in (both player genders, both partner genders, man/woman extras...),
# found the way the game finds it (voice.gd voice_id + clip_path), and a real
# scene plays it: the voice is heard and the scene waits for it.
var main
var f := 0
var _phase := 0
var _t0 := 0


func _cast_for(tok: String) -> Array:
	match tok:
		"you":
			return [{"vo": "player", "female": false}, {"vo": "player", "female": true}]
		"partner":
			return [{"vo": "partner", "female": true}, {"vo": "partner", "female": false}]
		"f1", "f2", "f3":
			return [{"vo": "fr" + tok.substr(1), "female": true}, {"vo": "fr" + tok.substr(1), "female": false}]
		"x":
			return [{"vo": "crowd", "female": true}, {"vo": "crowd", "female": false}]
		"xm":
			return [{"vo": "crowd", "female": false}]
		"xf":
			return [{"vo": "crowd", "female": true}]
		"kid":
			return [{"vo": "kid", "kid": true}]
		"doc", "nurse":
			return [{"vo": tok, "female": true}]
	return [{"id": tok, "female": false}]


func _process(_d):
	f += 1
	if main == null:
		main = get_tree().current_scene
		return
	if f < 30:
		return
	var V = preload("res://scripts/voice.gd")
	var W = preload("res://scripts/words.gd")
	if _phase == 0:
		var SD = preload("res://scripts/scenes_data.gd")
		var total := 0
		var missing: Array = []
		var longest := 0.0
		for k in SD.SCENES:
			var sp: Dictionary = SD.SCENES[k]
			var cast: Array = sp.get("cast", [])
			for ln in sp.get("lines", []):
				var w: int = ln[0]
				if w < 0 or w >= cast.size():
					continue
				for c in _cast_for(String(cast[w])):
					for fem in [false, true]:
						var key: String = W.fill(String(ln[1]), "{name}", fem)
						var vid: String = V.voice_id(c)
						total += 1
						var l: float = V.clip_length(vid, key)
						longest = maxf(longest, l)
						if l <= 0.0:
							missing.append("%s/%s: %s" % [k, vid, key])
		# Mission talk steps (story_data.gd): named people and you.
		var ST = preload("res://scripts/story_data.gd")
		for m in ST.all():
			for st in m.get("steps", []):
				if st.size() < 3 or String(st[0]) != "talk" or String(st[1]) == "" or "%" in String(st[2]):
					continue
				for fem in [false, true]:
					var who: String = st[1]
					var vid: String = ("player_f" if fem else "player_m") if who == "me" else who
					var PC = preload("res://scripts/people.gd").CAST
					if PC.has(who) and PC[who][5]:
						vid = "partner_f" if PC[who][1] else "partner_m"
					var key: String = W.fill(String(st[2]), "{name}", fem)
					total += 1
					if V.clip_length(vid, key) <= 0.0:
						missing.append("mission %s/%s: %s" % [m.get("id", "?"), vid, key])
		print("VOICE CLIPS: %d line voicings, %d missing, longest %.1f s" % [total, missing.size(), longest])
		for m in missing.slice(0, 12):
			print("  missing ", m)
		if not missing.is_empty() or total < 600:
			print("VOICE CLIPS: FAIL")
			get_tree().quit()
			return
		# A real scene: Sam at the pier.
		main.settings.voices = true
		main.settings.sound = 2
		main.people.scene("arrival", "sam", [])
		_phase = 1
		_t0 = Time.get_ticks_msec()
		return
	var cs = main.cutscene
	if _phase == 1:
		if cs.playing and cs._line >= 1:
			var heard: bool = main.voice._player.playing and main.voice._player.stream != null
			var vo: Array = cs._vo_lines[cs._line]
			var clip: float = V.clip_length(vo[0], vo[1])
			var slice: float = cs._len / maxf(1.0, cs._lines.size())
			print("VOICE CLIPS: scene line %d voice=%s clip=%.1f s slice=%.1f s heard=%s" % [cs._line, vo[0], clip, slice, heard])
			var ok: bool = vo[0] == "sam" and clip > 0.5 and slice >= clip and heard
			print("VOICE CLIPS: ", "PASS" if ok else "FAIL")
			get_tree().quit()
		elif Time.get_ticks_msec() - _t0 > 30000:
			print("VOICE CLIPS: scene never reached Sam's line; FAIL")
			get_tree().quit()
