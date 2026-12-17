extends Node
# Every made-in-code sound must have sample data past the last sample Godot
# reads (looping: index loop_end is read; one-shot: index len-1). Without it
# Godot 4.5.1 read past the buffer and Android crashed the game (0.13/0.14).
var main
var f := 0
func _process(_d):
	f += 1
	if main == null:
		main = get_tree().current_scene
		return
	var A = main.audio
	if not (A.ready_ok and A.music_ok):
		if f > 3000:
			print("AUDIO PAD: sounds never finished")
			get_tree().quit()
		return
	var bad := []
	var loops := 0
	for k in A.streams:
		var w: AudioStreamWAV = A.streams[k]
		var samples: int = w.data.size() / 2
		if w.loop_mode != AudioStreamWAV.LOOP_DISABLED:
			loops += 1
			if w.loop_end + 1 >= samples - 2:
				bad.append(k)
			# the wrap samples repeat the start, so the loop is seamless
			if w.data.decode_s16(w.loop_end * 2) != w.data.decode_s16(0):
				bad.append(k + " (wrap)")
	print("AUDIO PAD: %d sounds, %d loops, bad=%s" % [A.streams.size(), loops, bad])
	print("AUDIO PAD: ", "PASS" if bad.is_empty() and loops > 5 else "FAIL")
	get_tree().quit()
