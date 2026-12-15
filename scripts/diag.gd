# Crash diagnostics. Logs to user://logs (file logging is on for phones too),
# writes a heartbeat with memory and object counts every 15 s, and notices
# when the previous run ended without closing properly, so the player can copy
# a report (device, memory trend, last errors) and send it to the developer.
extends Node

const FLAG := "user://running.flag"
const TRACE := "user://trace.txt"
const EXIT_GUARD := "user://exit_check.flag"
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
	# Why did Android close us last time? (Guarded: if asking ever crashed,
	# we never ask again.)
	if crashed_last_time and not FileAccess.file_exists(EXIT_GUARD):
		var g := FileAccess.open(EXIT_GUARD, FileAccess.WRITE)
		if g:
			g.close()
		exit_info = read_exit_reasons()
		DirAccess.remove_absolute(EXIT_GUARD)
	var f := FileAccess.open(TRACE, FileAccess.WRITE)
	if f:
		f.store_line("start v%s %s" % [preload("res://scripts/menu.gd").VERSION, Time.get_datetime_string_from_system()])
		if exit_info != "":
			f.store_string(exit_info)
		f.close()
	print("[wildmap] start v%s  %s %s  cpu=%s  cores=%d  video=%s" % [preload("res://scripts/menu.gd").VERSION, OS.get_name(), OS.get_model_name(), OS.get_processor_name(), OS.get_processor_count(), RenderingServer.get_video_adapter_name()])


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
			log_event("paused / left the game")
			_set_flag(false)
		NOTIFICATION_APPLICATION_RESUMED:
			log_event("back in the game")
			_set_flag(true)
		NOTIFICATION_OS_MEMORY_WARNING:
			log_event("ANDROID LOW MEMORY WARNING")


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


# ---- Android: ask the system why the game closed last time (Android 11+).
# Reasons from ApplicationExitInfo.
const EXIT_REASONS := {0: "unknown", 1: "closed itself", 2: "killed by a signal", 3: "low memory",
	4: "crash (Java)", 5: "crash (native)", 6: "not responding (ANR)", 7: "start-up failed",
	8: "permission change", 9: "too much resource use", 10: "user request", 11: "user stopped",
	12: "dependency died", 13: "other", 14: "frozen", 15: "package state", 16: "app updated"}
var exit_info := ""
var _debug_cls = null


var exit_debug := ""


func _android_ctx():
	if OS.get_name() != "Android":
		return null
	var ctx = null
	if Engine.has_singleton("AndroidRuntime"):
		var rt = Engine.get_singleton("AndroidRuntime")
		if rt != null:
			ctx = rt.getApplicationContext()
		exit_debug += "runtime=%s ctx=%s; " % [rt != null, ctx != null]
	else:
		exit_debug += "no AndroidRuntime; "
	if ctx == null:
		# Fallback: the current Application through plain Java.
		var at = JavaClassWrapper.wrap("android.app.ActivityThread")
		if at != null:
			ctx = at.currentApplication()
		exit_debug += "activitythread ctx=%s; " % [ctx != null]
	return ctx


func read_exit_reasons() -> String:
	var ctx = _android_ctx()
	if ctx == null:
		return "exit check: " + exit_debug + "\n" if OS.get_name() == "Android" else ""
	var am = ctx.getSystemService("activity")
	exit_debug += "am=%s; " % [am != null]
	if am == null:
		return "exit check: " + exit_debug + "\n"
	var lst = am.getHistoricalProcessExitReasons(ctx.getPackageName(), 0, 3)
	exit_debug += "list=%s; " % [lst != null]
	if lst == null:
		return "exit check: " + exit_debug + "\n"
	var items: Array = []
	if lst is Array:
		items = lst
	else:
		var n: int = int(lst.size())
		for i in n:
			items.append(lst.get(i))
	var out := ""
	for e in items:
		if e == null:
			continue
		var r: int = int(e.getReason())
		var when: int = int(e.getTimestamp()) / 1000
		var desc = e.getDescription()
		out += "exit: %s (reason %d, status %d) at %s, memory pss=%dMB rss=%dMB %s\n" % [
			EXIT_REASONS.get(r, "?"), r, int(e.getStatus()),
			Time.get_datetime_string_from_unix_time(when),
			int(e.getPss()) / 1024, int(e.getRss()) / 1024,
			str(desc) if desc != null else ""]
	return out


# Real memory use of the game on Android (MB), or -1.
func used_mb() -> int:
	if OS.get_name() != "Android":
		return int(OS.get_static_memory_usage() / 1048576)
	if _debug_cls == null:
		_debug_cls = JavaClassWrapper.wrap("android.os.Debug")
	if _debug_cls == null:
		return -1
	return int(_debug_cls.getPss()) / 1024


func heartbeat() -> String:
	var s := "[wildmap] hb mem=%dMB vram=%.0fMB fps=%d objs=%d nodes=%d" % [
		used_mb(),
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
		Performance.get_monitor(Performance.TIME_FPS),
		Performance.get_monitor(Performance.OBJECT_COUNT),
		Performance.get_monitor(Performance.OBJECT_NODE_COUNT)]
	if main and main.player:
		var p: Vector3 = main.player.global_position
		s += " chunks=%d npcs=%d cars=%d pos=(%d,%d,%d) drive=%s" % [main.terrain.loaded_chunks(), main.npcs.npcs().size(), main.traffic.cars.size(), p.x, p.y, p.z, main.player.is_driving()]
		if main.player.is_driving():
			s += " spd=%d" % int((main.player.vehicle.get("linear_velocity") if main.player.vehicle.get("linear_velocity") != null else Vector3.ZERO).length() * 3.6)
		s += " jobs=%d" % main.terrain.pending_jobs()
	return s


# Text to paste to the developer: device, this session's heartbeat and the
# end of the previous session's log (where a crash would show).
func report() -> String:
	var out := "Wildmap %s problem report\n" % main.menu.VERSION
	out += "Device: %s %s, %s, %d cores, GPU %s\n" % [OS.get_name(), OS.get_model_name(), OS.get_processor_name(), OS.get_processor_count(), RenderingServer.get_video_adapter_name()]
	out += "Closed unexpectedly last time: %s\n" % ("yes" if crashed_last_time else "no")
	if exit_info != "":
		out += exit_info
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
