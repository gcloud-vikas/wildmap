# Crash diagnostics. Logs to user://logs (file logging is on for phones too),
# writes a heartbeat with memory and object counts every 15 s, and notices
# when the previous run ended without closing properly, so the player can copy
# a report (device, memory trend, last errors) and send it to the developer.
extends Node

const FLAG := "user://running.flag"
const TRACE := "user://trace.txt"
const TRACE_PREV := "user://trace_prev.txt"

var main
var crashed_last_time := false
var _t := 0.0


func _ready() -> void:
	crashed_last_time = FileAccess.file_exists(FLAG)
	_set_flag(true)
	# Our own small log, written straight to disk line by line, so the last
	# moments before a crash survive even when the engine's log doesn't.
	if FileAccess.file_exists(TRACE):
		DirAccess.rename_absolute(TRACE, TRACE_PREV)
	var f := FileAccess.open(TRACE, FileAccess.WRITE)
	if f:
		f.store_line("start v%s %s" % [main.menu.VERSION if main and main.menu else "?", Time.get_datetime_string_from_system()])
		f.close()
	print("[wildmap] start v%s  %s %s  cpu=%s  cores=%d  video=%s" % [main.menu.VERSION if main and main.menu else "?", OS.get_name(), OS.get_model_name(), OS.get_processor_name(), OS.get_processor_count(), RenderingServer.get_video_adapter_name()])


func _set_flag(on: bool) -> void:
	if on:
		var f := FileAccess.open(FLAG, FileAccess.WRITE)
		if f:
			f.store_string(str(Time.get_unix_time_from_system()))
	elif FileAccess.file_exists(FLAG):
		DirAccess.remove_absolute(FLAG)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_PREDELETE:
			print("[wildmap] closing / paused (clean)")
			_set_flag(false)
		NOTIFICATION_APPLICATION_RESUMED:
			_set_flag(true)


var _lines := 0


func log_event(msg: String) -> void:
	_lines += 1
	if _lines > 3000:
		return
	var f := FileAccess.open(TRACE, FileAccess.READ_WRITE)
	if f:
		f.seek_end()
		var tm := Time.get_ticks_msec() / 1000
		f.store_line("%02d:%02d %s" % [tm / 60, tm % 60, msg])
		f.close()


func _process(delta: float) -> void:
	_t += delta
	if _t < 10.0:
		return
	_t = 0.0
	var hb := heartbeat()
	print(hb)
	log_event(hb)


func heartbeat() -> String:
	var mi: Dictionary = OS.get_memory_info()
	var s := "[wildmap] hb free=%.0fMB vram=%.0fMB fps=%d objs=%d nodes=%d" % [
		float(mi.get("available", mi.get("free", 0))) / 1048576.0,
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
		Performance.get_monitor(Performance.TIME_FPS),
		Performance.get_monitor(Performance.OBJECT_COUNT),
		Performance.get_monitor(Performance.OBJECT_NODE_COUNT)]
	if main and main.player:
		var p: Vector3 = main.player.global_position
		s += " chunks=%d npcs=%d cars=%d pos=(%d,%d,%d) drive=%s" % [main.terrain.loaded_chunks(), main.npcs.npcs().size(), main.traffic.cars.size(), p.x, p.y, p.z, main.player.is_driving()]
	return s


# Text to paste to the developer: device, this session's heartbeat and the
# end of the previous session's log (where a crash would show).
func report() -> String:
	var out := "Wildmap %s problem report\n" % main.menu.VERSION
	out += "Device: %s %s, %s, %d cores, GPU %s\n" % [OS.get_name(), OS.get_model_name(), OS.get_processor_name(), OS.get_processor_count(), RenderingServer.get_video_adapter_name()]
	out += "Closed unexpectedly last time: %s\n" % ("yes" if crashed_last_time else "no")
	out += heartbeat() + "\n"
	var logs: Array = []
	var d := DirAccess.open("user://logs")
	if d:
		for f in d.get_files():
			if f.ends_with(".log") and f != "godot.log":
				logs.append(f)
	logs.sort()
	if not logs.is_empty():
		var fa := FileAccess.open("user://logs/" + logs[-1], FileAccess.READ)
		if fa:
			var lines := fa.get_as_text().split("\n")
			var keep: Array = []
			for ln in lines:
				if ln.find("ERROR") >= 0 or ln.find("[wildmap]") >= 0 or ln.find("at:") >= 0 or ln.find("WARNING") >= 0:
					keep.append(ln)
			out += "--- engine log (" + logs[-1] + ") ---\n" + "\n".join(keep.slice(maxi(0, keep.size() - 30))) + "\n"
	var tp := FileAccess.open(TRACE_PREV, FileAccess.READ)
	if tp:
		var tl := tp.get_as_text().strip_edges().split("\n")
		out += "--- last session ---\n" + "\n".join(tl.slice(maxi(0, tl.size() - 40)))
	return out


func copy_report() -> void:
	DisplayServer.clipboard_set(report())
	main.ui.toast("Report copied - paste it to the developer")
