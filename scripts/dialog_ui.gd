# A simple touch dialog: a title, an optional message and a list of buttons.
# Used by the main menu, pause menu, settings, shops, homes and jobs.
#   open(title, rows, message := "", on_close := Callable())
#   rows: [{label, sub, call: Callable, enabled := true, value := ""}]
extends Control

var main
var is_open := false
var title := ""
var message := ""
var rows: Array = []
var scroll := 0
var _max_scroll := 0       # worked out while drawing (rows can be taller: chat bubbles)
var _drag_acc := 0.0
var _dragged := false
var on_close := Callable()
var big_title := false           # main menu style
var transparent := false         # draw over the live world without dimming much
var left := false                # panel on the left (avatar preview on the right)
var _turn_i := -1                # a finger turning you round beside the left panel
var logo: Texture2D
var text_mul := 1.0              # Settings > Text size

var _hits: Array = []
var _font: Font
var _press := Vector2.ZERO
var _press_i := -1


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font
	visible = false


func _s() -> float:
	var vs := get_viewport_rect().size
	if size != vs:
		size = vs
	return size.y / 720.0 * text_mul


func open(t: String, r: Array, msg := "", close_cb := Callable()) -> void:
	# Re-opening the same screen (tapping a row in a long list) keeps your place.
	var keep: bool = t == title and (is_open or Time.get_ticks_msec() - _closed_at < 1500)
	var new_words: bool = msg != message or not keep
	if main != null and main.diag != null and t != title:
		main.diag.log_event("dialog: " + t)
	title = t
	rows = r
	message = msg
	scroll = clampi(scroll, 0, maxi(0, rows.size() - 1)) if keep else 0
	on_close = close_cb
	is_open = true
	visible = true
	# A person talking: read it aloud.
	if main != null and main.voice != null and main.people != null and msg != "" and new_words:
		var who: String = main.people.id_for_name(t)
		if who != "" and not main.voice.clip_playing():
			main.voice.say(msg, who, main.people.is_female(who))
	if main and main.ui:
		main.ui.blocked = true
		main.ui.release_all()
	queue_redraw()


var _closed_at := 0


func close() -> void:
	_closed_at = Time.get_ticks_msec()
	is_open = false
	if main != null and main.voice != null:
		_stop_voice.call_deferred()
	visible = false
	big_title = false
	transparent = false
	left = false
	if main and main.ui and not main.phone.open:
		main.ui.blocked = false
	# The pause menu pauses the game; any way of closing the last dialog resumes it.
	if is_inside_tree():
		get_tree().paused = false
	if on_close.is_valid():
		var cb := on_close
		on_close = Callable()
		cb.call()
	# Closing something on the home screen goes back to the home screen.
	_back_home.call_deferred()


func _stop_voice() -> void:
	if not is_open and main != null and main.voice != null:
		main.voice.stop()


func _back_home() -> void:
	if main != null and main.in_menu and not is_open and main.menu.home_active:
		main.menu.show_home()


# Splits text into lines that fit the panel.
func _wrap(t: String, width: float, fs: int) -> PackedStringArray:
	var out := PackedStringArray()
	for para in t.split("\n"):
		var line := ""
		for w in para.split(" "):
			var tryl := w if line == "" else line + " " + w
			if line != "" and _font.get_string_size(tryl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > width:
				out.append(line)
				line = w
			else:
				line = tryl
		out.append(line)
	return out


func refresh(r: Array) -> void:
	rows = r
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not is_open:
		return
	# With the menu on the left (trying on, tattoos, your look), dragging on you
	# beside it turns you round instead of scrolling the list.
	if left and event is InputEventScreenTouch and event.pressed and _press_i == -1 and event.position.x > 510.0 * _s():
		_turn_i = event.index
		get_viewport().set_input_as_handled()
		return
	if event is InputEventScreenTouch and not event.pressed and event.index == _turn_i:
		_turn_i = -1
		get_viewport().set_input_as_handled()
		return
	if event is InputEventScreenDrag and event.index == _turn_i:
		var sc = get_tree().current_scene
		if sc != null and sc.has_method("preview_turn"):
			sc.preview_turn(event.relative.x / _s())
		get_viewport().set_input_as_handled()
		return
	if event is InputEventScreenTouch:
		if event.pressed and _press_i == -1:
			_press_i = event.index
			_press = event.position
			_drag_acc = 0.0
			_dragged = false
		elif not event.pressed and event.index == _press_i:
			_press_i = -1
			var d: Vector2 = event.position - _press
			if _dragged:
				pass                  # it was a scroll, not a tap
			elif d.length() < 25.0 * _s():
				for h in _hits:
					if (h[0] as Rect2).has_point(event.position):
						h[1].call()
						break
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		# The list follows your finger, a row at a time.
		if event.index == _press_i:
			_drag_acc += event.relative.y
			var step := 44.0 * _s()
			while absf(_drag_acc) >= step:
				_dragged = true
				var dir := -1 if _drag_acc > 0.0 else 1
				_drag_acc -= step * -dir
				scroll = clampi(scroll + dir, 0, _max_scroll)
			if (event.position - _press).length() > 25.0 * _s():
				_dragged = true
			queue_redraw()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		# Computers: the mouse wheel / touchpad scrolls the list a row at a time.
		scroll = clampi(scroll + (1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1), 0, _max_scroll)
		queue_redraw()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE and not big_title:
		close()


func _visible_rows() -> int:
	return 8 if not big_title else 9


func _process(_d: float) -> void:
	if is_open:
		queue_redraw()


func _draw() -> void:
	if not is_open or size.y < 10.0:
		return
	_hits.clear()
	var s := _s()
	if not transparent:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.55))
	var pw := 520.0 * s
	var px := size.x * 0.5 - pw / 2.0
	if left:
		pw = 440.0 * s
		px = 50.0 * s
	if big_title:
		px = 70.0 * s
		draw_rect(Rect2(Vector2.ZERO, Vector2(px + pw + 50 * s, size.y)), Color(0.03, 0.05, 0.08, 0.72))
	var y := 40.0 * s
	if big_title:
		if logo:
			var lh := 175.0 * s
			var lw := lh * logo.get_width() / logo.get_height()
			draw_texture_rect(logo, Rect2(Vector2(px, y), Vector2(lw, lh)), false)
			y += lh + 20.0 * s
		else:
			_text(Vector2(px, y + 70 * s), title, 72, Color.WHITE)
			y += 100.0 * s
	else:
		var box := Rect2(Vector2(px - 20 * s, 24 * s), Vector2(pw + 40 * s, size.y - 48 * s))
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.08, 0.11, 0.15, 0.96)
		sb.set_corner_radius_all(int(18 * s))
		draw_style_box(sb, box)
		_text(Vector2(px, y + 30 * s), title, 30, Color.WHITE)
		var cr := Rect2(Vector2(px + pw - 40 * s, y), Vector2(44, 44) * s)
		_text(cr.position + Vector2(12, 32) * s, "x", 30, Color(1, 1, 1, 0.8))
		_hits.append([cr, close])
		y += 60.0 * s
	if message != "":
		for line in _wrap(message, pw, int(17 * s)):
			_text(Vector2(px, y + 18 * s), line, 17, Color(1, 1, 1, 0.8))
			y += 26.0 * s
		y += 10.0 * s
	var rh := 52.0 * s
	var shown := 0
	var bottom := size.y - 40.0 * s
	# How far you can scroll: until the last rows fill the space.
	var room := bottom - y
	var acc := 0.0
	_max_scroll = 0
	for i in range(rows.size() - 1, -1, -1):
		acc += _row_h(rows[i], pw)
		if acc > room:
			_max_scroll = i + 1
			break
	scroll = clampi(scroll, 0, _max_scroll)
	for i in range(scroll, rows.size()):
		var r: Dictionary = rows[i]
		if r.has("bubble"):
			var bh := _row_h(r, pw)
			if y + bh > bottom:
				break
			var lines := _wrap(String(r.bubble), pw * 0.78 - 28 * s, int(17 * s))
			var mine: bool = r.get("mine", false)
			var bw := pw * 0.8
			var bx := px + (pw - bw if mine else 0.0)
			var sbb := StyleBoxFlat.new()
			sbb.bg_color = Color("1b5e20") if mine else Color("37474f")
			sbb.set_corner_radius_all(int(14 * s))
			draw_style_box(sbb, Rect2(Vector2(bx, y), Vector2(bw, bh - 8 * s)))
			var ly := y + 24 * s
			for ln in lines:
				_text(Vector2(bx + 14 * s, ly), ln, 17, Color.WHITE)
				ly += 23 * s
			_text(Vector2(bx + 14 * s, ly - 2 * s), String(r.get("sub", "")), 11, Color(1, 1, 1, 0.55))
			y += bh
			shown += 1
			continue
		if y + rh > bottom:
			break
		var en: bool = r.get("enabled", true)
		var rr := Rect2(Vector2(px, y), Vector2(pw, rh - 8 * s))
		var sb2 := StyleBoxFlat.new()
		sb2.bg_color = Color(r.get("color", Color("2b3a4c"))) if en else Color(0.18, 0.2, 0.23, 0.8)
		sb2.set_corner_radius_all(int(10 * s))
		draw_style_box(sb2, rr)
		var sub: String = r.get("sub", "")
		_text(rr.position + Vector2(16, 28 if sub == "" else 21) * s, r.label, 20 if not big_title else 22, Color.WHITE if en else Color(1, 1, 1, 0.4))
		if sub != "":
			var sl := _wrap(sub, pw - 120 * s, int(12 * s))
			_text(rr.position + Vector2(16, 38) * s, sl[0] + ("..." if sl.size() > 1 else ""), 12, Color(1, 1, 1, 0.6 if en else 0.3))
		var val: String = r.get("value", "")
		# Option rows ("prev" given): < value > arrows to step back and forth,
		# so you never have to go all the way round to see the one before.
		var arrows: bool = en and r.has("prev") and r.has("call")
		var aw := 46.0 * s
		if val != "":
			var fs := int(18 * s)
			var tw := _font.get_string_size(val, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var vx := rr.size.x - tw - 16 * s - (aw if arrows else 0.0)
			draw_string(_font, rr.position + Vector2(vx, 29 * s), val, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("ffd23f"))
		if arrows:
			var tw2 := _font.get_string_size(val, HORIZONTAL_ALIGNMENT_LEFT, -1, int(18 * s)).x if val != "" else 0.0
			var right := Rect2(rr.position + Vector2(rr.size.x - aw, 0), Vector2(aw, rr.size.y))
			var left := Rect2(rr.position + Vector2(rr.size.x - aw * 2.0 - tw2 - 22 * s, 0), Vector2(aw, rr.size.y))
			for k in 2:
				var ar: Rect2 = [left, right][k]
				var sb3 := StyleBoxFlat.new()
				sb3.bg_color = Color(1, 1, 1, 0.12)
				sb3.set_corner_radius_all(int(8 * s))
				draw_style_box(sb3, ar.grow(-5 * s))
				var c := ar.get_center()
				var d := 8.0 * s * (1.0 if k == 1 else -1.0)
				draw_colored_polygon(PackedVector2Array([c + Vector2(d, 0), c + Vector2(-d, -9 * s), c + Vector2(-d, 9 * s)]), Color.WHITE)
			_hits.append([left, r.prev])
			_hits.append([right, r.call])
		if en and r.has("call"):
			_hits.append([rr, r.call])
		y += rh
		shown += 1
	if scroll > 0 or scroll + shown < rows.size():
		_text(Vector2(px, size.y - 30 * s), ("scroll or drag for more" if not OS.has_feature("mobile") else "swipe up/down for more"), 13, Color(1, 1, 1, 0.45))


func _row_h(r: Dictionary, pw: float) -> float:
	var s := _s()
	if r.has("bubble"):
		return (_wrap(String(r.bubble), pw * 0.78 - 28 * s, int(17 * s)).size() * 23.0 + 30.0) * s
	return 52.0 * s


func scroll_to_end() -> void:
	scroll = 1 << 20          # clamped to the last page when drawn
	queue_redraw()


func _text(p: Vector2, t: String, fs: int, col: Color) -> void:
	draw_string(_font, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, int(fs * _s()), col)
