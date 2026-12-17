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
		# Native crash: Android keeps the crash record ("tombstone") with the thread
		# and the code it crashed in. Pull the readable parts into the report.
		if r == 5 and crash_where == "":
			crash_where = _tombstone(e)
			if crash_where != "":
				out += "crash location (%s):\n%s\n" % [Time.get_datetime_string_from_unix_time(when), crash_where]
	return out


var crash_where := ""


func _tombstone(e) -> String:
	var ins = e.getTraceInputStream()
	if ins == null:
		return "(no crash record kept by Android)"
	var bytes = ins.readAllBytes()
	ins.close()
	if not (bytes is PackedByteArray) or bytes.is_empty():
		return "(crash record unreadable)"
	return _decode_tombstone(bytes)


# Android's tombstone.proto (the parts we need):
#   Tombstone: tid=6, signal_info=10 {name=2, code_name=4, fault_address=9}, abort_message=14,
#              threads=16 (map entry {key=1, value=2 Thread})
#   Thread: id=1, name=2, current_backtrace=4 (BacktraceFrame)
#   BacktraceFrame: rel_pc=1, function_name=4, function_offset=5, file_name=6, build_id=8
func _decode_tombstone(b: PackedByteArray) -> String:
	var top := _pb(b, 0, b.size())
	var tid := 0
	var out := ""
	for f in top:
		if f[0] == 6 and f[1] == 0:
			tid = f[2]
		elif f[0] == 10 and f[1] == 2:
			var sig := _pb(b, f[2], f[3])
			var name := ""
			var code := ""
			var addr := 0
			for g in sig:
				if g[0] == 2 and g[1] == 2:
					name = b.slice(g[2], g[3]).get_string_from_utf8()
				elif g[0] == 4 and g[1] == 2:
					code = b.slice(g[2], g[3]).get_string_from_utf8()
				elif g[0] == 9 and g[1] == 0:
					addr = g[2]
			out += "signal %s %s fault 0x%x\n" % [name, code, addr]
		elif f[0] == 14 and f[1] == 2:
			out += "abort: %s\n" % b.slice(f[2], f[3]).get_string_from_utf8().substr(0, 200)
	var crashed := ""
	var others: Array = []
	for f in top:
		if f[0] != 16 or f[1] != 2:
			continue
		var key := 0
		var th: Array = []
		for g in _pb(b, f[2], f[3]):
			if g[0] == 1 and g[1] == 0:
				key = g[2]
			elif g[0] == 2 and g[1] == 2:
				th = [g[2], g[3]]
		if th.is_empty():
			continue
		var tname := ""
		var frames: Array = []
		for g in _pb(b, th[0], th[1]):
			if g[0] == 2 and g[1] == 2:
				tname = b.slice(g[2], g[3]).get_string_from_utf8()
			elif g[0] == 4 and g[1] == 2 and frames.size() < 16:
				var pc := 0
				var fn := ""
				var fo := 0
				var file := ""
				var bid := ""
				for h in _pb(b, g[2], g[3]):
					match h[0]:
						1:
							pc = h[2]
						4:
							fn = b.slice(h[2], h[3]).get_string_from_utf8()
						5:
							fo = h[2]
						6:
							file = b.slice(h[2], h[3]).get_string_from_utf8().get_file()
						8:
							bid = b.slice(h[2], h[3]).get_string_from_utf8()
				frames.append("  %s +0x%x %s%s%s" % [file, pc, fn, ("+%d" % fo) if fn != "" else "", (" [%s]" % bid.substr(0, 16)) if file.contains("godot") and bid != "" else ""])
		var txt := "thread %d '%s'\n%s" % [key, tname, "\n".join(frames)]
		if key == tid:
			crashed = txt
		elif others.size() < 3 and (tname.to_lower().contains("godot") or tname.to_lower().contains("gl")):
			others.append("thread %d '%s' (also running)" % [key, tname])
	out += "crashed in " + (crashed if crashed != "" else "(thread %d not found)" % tid) + "\n"
	for o in others:
		out += o + "\n"
	return out


# Minimal protobuf reader: [field, wire type, value or start, end] for one message.
func _pb(b: PackedByteArray, from: int, to: int) -> Array:
	var out: Array = []
	var i := from
	while i < to:
		var r := _varint(b, i)
		if r[1] <= i:
			break
		i = r[1]
		var field: int = r[0] >> 3
		var wt: int = r[0] & 7
		match wt:
			0:
				var v := _varint(b, i)
				out.append([field, 0, v[0]])
				i = v[1]
			1:
				out.append([field, 1, 0])
				i += 8
			2:
				var ln := _varint(b, i)
				var st: int = ln[1]
				var en: int = st + ln[0]
				if en > to or ln[0] < 0:
					break
				out.append([field, 2, st, en])
				i = en
			5:
				out.append([field, 5, 0])
				i += 4
			_:
				break
	return out


func _varint(b: PackedByteArray, i: int) -> Array:
	var v := 0
	var shift := 0
	while i < b.size() and shift < 64:
		var c: int = b[i]
		v |= (c & 0x7f) << shift
		i += 1
		if c < 0x80:
			return [v, i]
		shift += 7
	return [v, i]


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
	if main.get("console") != null:
		out += main.console.text_for_report()
	var tp := FileAccess.open(TRACE_PREV, FileAccess.READ)
	if tp:
		var tl := tp.get_as_text().strip_edges().split("\n")
		out += "--- last session ---\n" + "\n".join(tl.slice(maxi(0, tl.size() - 40)))
	return out


func copy_report() -> void:
	DisplayServer.clipboard_set(report())
	main.ui.toast("Report copied - paste it to the developer")
