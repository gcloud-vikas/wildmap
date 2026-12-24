# Characters speak their lines with the phone's own text-to-speech (works
# offline). Each person gets a steady voice: pitch and speed from who they are.
extends Node

var main
var enabled := true
var _voice := ""
var _ok := false
var _checked := false


var _next_try := 3000
var _tries := 0


func _check() -> void:
	# Android starts its speech engine in the background: ask again a bit later
	# if it isn't ready yet, instead of giving up for the whole session.
	if Time.get_ticks_msec() < _next_try:
		return
	_next_try = Time.get_ticks_msec() + 4000
	# Give up after a few tries: some phones never start the engine, and asking
	# over and over only fills the log (and the voice engine has crashed on us).
	_tries += 1
	if _tries > 2:
		_checked = true
		return
	if not DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		_checked = true
		return
	var vs: PackedStringArray = DisplayServer.tts_get_voices_for_language("en")
	if vs.is_empty():
		return
	_checked = true
	_voice = vs[0]
	# The best English voice on this device: Indian English first, then British
	# or American; voices kept on the device over ones that need the internet
	# (the game is offline), and the fuller "high quality" voices first.
	var best := -1000
	for v in DisplayServer.tts_get_voices():
		var lang: String = String(v.get("language", "")).replace("-", "_")
		if not lang.begins_with("en"):
			continue
		var nm: String = (String(v.get("name", "")) + " " + String(v.get("id", ""))).to_lower()
		var sc := 0
		if lang.begins_with("en_IN"):
			sc += 30
		elif lang.begins_with("en_GB") or lang.begins_with("en_US"):
			sc += 10
		if "network" in nm or "online" in nm:
			sc -= 25
		if "local" in nm or "offline" in nm:
			sc += 5
		if "high" in nm or "enhanced" in nm or "premium" in nm or "natural" in nm or "neural" in nm:
			sc += 8
		if "espeak" in nm or "robot" in nm or "compact" in nm:
			sc -= 15
		if sc > best:
			best = sc
			_voice = String(v.id)
	_ok = true


func available() -> bool:
	if not _checked:
		_check()
	return _ok


func stop() -> void:
	if _ok:
		DisplayServer.tts_stop()


# How long a line takes to say (seconds), for timing scenes round the voice.
static func estimate(text: String, rate := 1.0) -> float:
	var words := text.split(" ", false).size()
	return words / (2.6 * maxf(rate, 0.5)) + 0.6


# True while a line is still being spoken.
func speaking() -> bool:
	return _ok and enabled and DisplayServer.tts_is_speaking()


# who: a person id (for their voice), "player" for you, or "" for a narrator.
# Each sentence is said its own way: a question lifts, an exclamation is
# quicker and brighter, a trailing "..." slows down. Pitch only nudges each
# person's voice (pushing it far is what made it sound like a robot).
func say(text: String, who := "", female := false) -> void:
	if not enabled or main == null or main.settings == null or not main.settings.voices or not available():
		return
	var t := text.replace("\"", "").replace("*", "").strip_edges()
	if t == "" or t.length() > 400:
		return
	var pitch := 1.12 if female else 0.93
	var rate := 0.96
	match who:
		"meera":
			pitch = 1.06
			rate = 0.88
		"anya":
			pitch = 1.2
			rate = 1.04
		"rohan", "kabir", "dex":
			rate = 1.04
		"tom", "dev", "varga":
			pitch = 0.86
			rate = 0.9
		"player":
			pitch = 1.08 if female else 0.97
	if who != "" and who != "player":
		pitch += (float(abs(who.hash()) % 7) - 3.0) * 0.012
	var vol: int = [0, 60, 80, 100][clampi(main.settings.sound, 0, 3)]
	if vol == 0:
		return
	if main.diag != null:
		main.diag.log_event("voice")
	DisplayServer.tts_stop()
	for sen in _sentences(t):
		var p := pitch
		var r := rate
		if sen.ends_with("?"):
			p += 0.05
		elif sen.ends_with("!"):
			p += 0.04
			r += 0.07
		elif sen.ends_with("..."):
			r -= 0.1
		DisplayServer.tts_speak(sen, _voice, vol, clampf(p, 0.5, 2.0), clampf(r, 0.5, 2.0), 0, false)


# The line cut into sentences (keeping their . ? ! or ...).
static func _sentences(t: String) -> PackedStringArray:
	var out := PackedStringArray()
	var cur := ""
	var i := 0
	while i < t.length():
		var ch := t[i]
		cur += ch
		if ch in [".", "?", "!"]:
			while i + 1 < t.length() and t[i + 1] in [".", "?", "!"]:
				i += 1
				cur += t[i]
			if i + 1 >= t.length() or t[i + 1] == " ":
				if cur.strip_edges() != "":
					out.append(cur.strip_edges())
				cur = ""
		i += 1
	if cur.strip_edges() != "":
		out.append(cur.strip_edges())
	return out
