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
	# Prefer an Indian English voice, then any local English one.
	for v in DisplayServer.tts_get_voices():
		var lang: String = v.get("language", "")
		if lang.begins_with("en_IN") or lang.begins_with("en-IN"):
			_voice = v.id
			break
	_ok = true


func available() -> bool:
	if not _checked:
		_check()
	return _ok


func stop() -> void:
	if _ok:
		DisplayServer.tts_stop()


# who: a person id (for their voice) or "" for a narrator.
func say(text: String, who := "", female := false) -> void:
	if not enabled or main == null or main.settings == null or not main.settings.voices or not available():
		return
	var t := text.replace("\"", "").replace("*", "").strip_edges()
	if t == "" or t.length() > 400:
		return
	var pitch := 1.3 if female else 0.85
	var rate := 1.0
	match who:
		"meera":
			pitch = 1.1
			rate = 0.85
		"anya":
			pitch = 1.55
			rate = 1.1
		"rohan", "kabir", "dex":
			rate = 1.12
		"tom", "dev", "varga":
			pitch = 0.7
			rate = 0.9
	if who != "":
		pitch += (float(abs(who.hash()) % 11) - 5.0) * 0.02
	var vol: int = [0, 60, 80, 100][clampi(main.settings.sound, 0, 3)]
	if vol == 0:
		return
	if main.diag != null:
		main.diag.log_event("voice")
	DisplayServer.tts_stop()
	DisplayServer.tts_speak(t, _voice, vol, clampf(pitch, 0.5, 2.0), rate)
