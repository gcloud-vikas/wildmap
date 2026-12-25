# Characters speak their lines. Scene lines are acted recordings
# (assets/voice/*.ogg, made by tools/voice/make_voices.py); anything without a
# recording uses the phone's own text-to-speech (works offline), where each
# person gets a steady voice: pitch and speed from who they are.
extends Node

const VOICE_DIR := "res://assets/voice/"

var main
var enabled := true
var _player: AudioStreamPlayer      # the recorded lines


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS     # scenes pause the game
	_player = AudioStreamPlayer.new()
	_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_player)


# Which recorded voice a scene's cast member speaks with. Cast members carry
# "vo" (set in people.gd from the scene's cast token): "player", "partner",
# "fr1".."fr3" and "crowd" come in a man's and a woman's voice.
static func voice_id(c: Dictionary) -> String:
	var f: bool = bool(c.get("female", false))
	var vo: String = String(c.get("vo", ""))
	if vo == "":
		if bool(c.get("kid", false)):
			return "kid"
		vo = String(c.get("id", ""))
		if vo == "":
			vo = "crowd"
	match vo:
		"player":
			return "player_f" if f else "player_m"
		"partner":
			return "partner_f" if f else "partner_m"
		"fr1", "fr2", "fr3":
			return vo + ("_f" if f else "_m")
		"crowd":
			return "woman" if f else "man"
	return vo


# The file of an acted line: <line> is the line as written in the scene, with
# the player's gender words filled in but {name} left as it is.
static func clip_path(vid: String, line: String) -> String:
	return VOICE_DIR + ("%s|%s" % [vid, line]).md5_text().substr(0, 12) + ".ogg"


static func has_clip(vid: String, line: String) -> bool:
	return vid != "" and ResourceLoader.exists(clip_path(vid, line))


# How long the acted recording of a line is (0 if there is none).
static func clip_length(vid: String, line: String) -> float:
	if not has_clip(vid, line):
		return 0.0
	var s: AudioStream = load(clip_path(vid, line))
	return s.get_length() if s != null else 0.0


# Plays the acted recording of a line. Returns its length in seconds, or 0
# when there is no recording (then say() can read it with the phone's voice).
func play_line(vid: String, line: String) -> float:
	if not enabled or main == null or main.settings == null or not main.settings.voices:
		return 0.0
	var vol: int = clampi(main.settings.sound, 0, 3)
	if vol == 0 or not has_clip(vid, line):
		return 0.0
	var s: AudioStream = load(clip_path(vid, line))
	if s == null:
		return 0.0
	stop()
	_player.stream = s
	_player.volume_db = [-80.0, -7.0, -2.5, 1.0][vol]
	_player.play()
	if main.diag != null:
		main.diag.log_event("voice clip")
	return s.get_length()


# Scene music steps back while someone is talking.
func _process(_d: float) -> void:
	if main == null or main.audio == null or main.audio.get("_scene_mp") == null:
		return
	var mp: AudioStreamPlayer = main.audio._scene_mp
	if mp.playing:
		var want: float = main.audio._mdb() - (9.0 if _player.playing else 0.0)
		mp.volume_db = lerpf(mp.volume_db, want, 0.15)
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
	if _player != null:
		_player.stop()
	if _ok:
		DisplayServer.tts_stop()


# How long a line takes to say (seconds), for timing scenes round the voice.
static func estimate(text: String, rate := 1.0) -> float:
	var words := text.split(" ", false).size()
	return words / (2.6 * maxf(rate, 0.5)) + 0.6


# True while an acted recording is playing.
func clip_playing() -> bool:
	return _player != null and _player.playing


# True while a line is still being spoken.
func speaking() -> bool:
	if _player != null and _player.playing:
		return true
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
