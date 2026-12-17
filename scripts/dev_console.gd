# Developer console (like a browser's console), on while Wildmap is in testing.
# Every engine and script error and warning is caught as it happens, with the
# file, line and the script call stack, shown on screen, saved on the phone
# (so it survives a crash) and added to problem reports.
#   - A small red/amber counter in the top corner when something went wrong;
#     tap it (or Settings -> Developer console) to open the console.
#   - Errors only / everything, Copy, Clear, and live fps / memory / jobs.
# Before a public release: set ENABLED_DEFAULT to false (docs/release checklist).
extends CanvasLayer

const ENABLED_DEFAULT := true
const KEEP := 300
const FILE := "user://console.log"
const FILE_MAX := 200_000

var main
var enabled := ENABLED_DEFAULT
var entries: Array = []          # [time, kind "E"/"W"/"M", text]
var errors := 0
var warnings := 0
var _mutex := Mutex.new()
var _new := false
var _logger: Logger
var _badge: Button
var _panel: PanelContainer
var _text: RichTextLabel
var _stats: Label
var _errors_only := true
var _start_ms := 0


class Catch extends Logger:
	var con

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, script_backtraces: Array[ScriptBacktrace]) -> void:
		var kind := "W" if error_type == Logger.ERROR_TYPE_WARNING else "E"
		var msg := rationale if rationale != "" else code
		var where := "%s:%d %s()" % [file.get_file(), line, function]
		var bt := ""
		for b in script_backtraces:
			if b != null and not b.is_empty():
				for i in mini(b.get_frame_count(), 5):
					bt += "\n    at %s:%d %s()" % [b.get_frame_file(i).get_file(), b.get_frame_line(i), b.get_frame_function(i)]
		con._add(kind, "%s  [%s]%s" % [msg, where, bt])

	func _log_message(message: String, error: bool) -> void:
		if error:
			con._add("E", message.strip_edges())
		elif message.begins_with("[wildmap]"):
			con._add("M", message.strip_edges())


func _ready() -> void:
	layer = 120
	_start_ms = Time.get_ticks_msec()
	_logger = Catch.new()
	_logger.con = self
	OS.add_logger(_logger)
	# Keep the last session's console next to this one's.
	if FileAccess.file_exists(FILE):
		var old := FileAccess.get_file_as_string(FILE)
		var f := FileAccess.open(FILE + ".prev", FileAccess.WRITE)
		if f:
			f.store_string(old)
	var f2 := FileAccess.open(FILE, FileAccess.WRITE)
	if f2:
		f2.store_string("Wildmap console, session %s\n" % Time.get_datetime_string_from_system())
	_build_ui()


func _exit_tree() -> void:
	if _logger != null:
		OS.remove_logger(_logger)


# Any thread can call this (errors come from worker threads too).
func _add(kind: String, text: String) -> void:
	var t := (Time.get_ticks_msec() - _start_ms) / 1000.0
	_mutex.lock()
	entries.append([t, kind, text])
	if entries.size() > KEEP:
		entries.pop_front()
	if kind == "E":
		errors += 1
	elif kind == "W":
		warnings += 1
	_new = true
	_mutex.unlock()
	if kind != "M":
		_save_line.call_deferred("%7.1f %s %s" % [t, kind, text])


func _save_line(line: String) -> void:
	var f := FileAccess.open(FILE, FileAccess.READ_WRITE)
	if f == null:
		return
	if f.get_length() > FILE_MAX:
		return
	f.seek_end()
	f.store_line(line)


func _build_ui() -> void:
	_badge = Button.new()
	_badge.focus_mode = Control.FOCUS_NONE
	_badge.visible = false
	_badge.add_theme_font_size_override("font_size", 14)
	_badge.pressed.connect(func(): show_console(not _panel.visible))
	add_child(_badge)
	_panel = PanelContainer.new()
	_panel.visible = false
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.06, 0.08, 0.92)
	sb.set_content_margin_all(8)
	_panel.add_theme_stylebox_override("panel", sb)
	add_child(_panel)
	var vb := VBoxContainer.new()
	_panel.add_child(vb)
	var top := HBoxContainer.new()
	vb.add_child(top)
	_stats = Label.new()
	_stats.add_theme_font_size_override("font_size", 13)
	_stats.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_stats)
	for b in [["Errors only", func(): _errors_only = not _errors_only; _refresh()], ["Copy", func(): _copy()], ["Clear", func(): _clear()], ["Close", func(): show_console(false)]]:
		var bt := Button.new()
		bt.text = b[0]
		bt.focus_mode = Control.FOCUS_NONE
		bt.add_theme_font_size_override("font_size", 14)
		bt.pressed.connect(b[1])
		top.add_child(bt)
	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.scroll_following = true
	_text.selection_enabled = true
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_text.add_theme_font_size_override("normal_font_size", 12)
	vb.add_child(_text)
	_layout()
	get_viewport().size_changed.connect(_layout)


func _layout() -> void:
	var vs := get_viewport().get_visible_rect().size
	var s := clampf(vs.y / 720.0, 0.8, 2.5)
	_badge.position = Vector2(vs.x * 0.5 - 60 * s, 4)
	_badge.size = Vector2(120 * s, 30 * s)
	_panel.position = Vector2(vs.x * 0.05, vs.y * 0.06)
	_panel.size = Vector2(vs.x * 0.9, vs.y * 0.7)


func show_console(on: bool) -> void:
	_panel.visible = on and enabled
	if on:
		_refresh()


func _process(_d: float) -> void:
	if not enabled:
		_badge.visible = false
		_panel.visible = false
		return
	_badge.visible = errors + warnings > 0 and not _panel.visible
	if _badge.visible:
		_badge.text = "E %d  W %d" % [errors, warnings]
		_badge.modulate = Color(1, 0.4, 0.4) if errors > 0 else Color(1, 0.8, 0.3)
	if _panel.visible:
		if Engine.get_process_frames() % 30 == 0:
			var hb := ""
			if main != null and main.diag != null:
				hb = main.diag.heartbeat().replace("[wildmap] hb ", "")
			_stats.text = "E %d  W %d   %s" % [errors, warnings, hb]
		if _new:
			_refresh()


func _refresh() -> void:
	_mutex.lock()
	var list := entries.duplicate()
	_new = false
	_mutex.unlock()
	var out := ""
	for e in list:
		if _errors_only and e[1] == "M":
			continue
		var col := "#ff6b6b" if e[1] == "E" else ("#ffd166" if e[1] == "W" else "#9fb3c8")
		out += "[color=%s]%7.1f %s %s[/color]\n" % [col, e[0], e[1], String(e[2]).replace("[", "[lb]")]
	_text.text = out


func text_for_report(n := 60) -> String:
	_mutex.lock()
	var list := entries.duplicate()
	_mutex.unlock()
	var lines: Array = []
	for e in list:
		if e[1] != "M":
			lines.append("%7.1f %s %s" % e)
	var out := "--- console: %d errors, %d warnings this session ---\n%s\n" % [errors, warnings, "\n".join(lines.slice(maxi(0, lines.size() - n)))]
	if FileAccess.file_exists(FILE + ".prev"):
		var prev := FileAccess.get_file_as_string(FILE + ".prev").strip_edges().split("\n")
		out += "--- console, last session (end) ---\n%s\n" % "\n".join(prev.slice(maxi(0, prev.size() - 40)))
	return out


func _copy() -> void:
	DisplayServer.clipboard_set(text_for_report(300))
	if main != null:
		main.ui.toast("Console copied")


func _clear() -> void:
	_mutex.lock()
	entries.clear()
	errors = 0
	warnings = 0
	_mutex.unlock()
	_refresh()
