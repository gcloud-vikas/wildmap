# The cinema: a short full-screen "movie" (title, a little animated scene,
# THE END), then time moves on two hours.
extends Control

var _t := 0.0
var _len := 9.0
var _title := ""
var _col := Color.WHITE
var _done := Callable()
var _font: Font


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_font = ThemeDB.fallback_font
	set_process(false)


func play(title: String, col: Color, done: Callable) -> void:
	_title = title
	_col = col
	_done = done
	_t = 0.0
	visible = true
	set_process(true)
	var main = get_tree().root.get_node_or_null("Main")
	if main and main.ui:
		main.ui.blocked = true


func _gui_input(event: InputEvent) -> void:
	# Tap to skip after the title.
	if (event is InputEventScreenTouch or event is InputEventMouseButton) and event.pressed and _t > 2.0:
		_t = _len


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()
	if _t >= _len:
		visible = false
		set_process(false)
		var main = get_tree().root.get_node_or_null("Main")
		if main and main.ui and not main.dialog.is_open:
			main.ui.blocked = false
		if _done.is_valid():
			_done.call()


func _draw() -> void:
	var sz := size
	draw_rect(Rect2(Vector2.ZERO, sz), Color.BLACK)
	var s := sz.y / 720.0
	var fs := int(46 * s)
	if _t < 2.2:
		var a := clampf(_t, 0.0, 1.0)
		_center("STARLIGHT CINEMA presents", sz.y * 0.42, int(22 * s), Color(1, 1, 1, a * 0.8))
		_center(_title, sz.y * 0.55, fs, Color(_col, a))
	elif _t < _len - 1.6:
		# A little scene: a road, a sunset and something racing across.
		var k := (_t - 2.2) / (_len - 3.8)
		var horizon := sz.y * 0.62
		draw_rect(Rect2(0, 0, sz.x, horizon), _col.darkened(0.55).lerp(Color("1a237e"), k))
		draw_circle(Vector2(sz.x * 0.7, horizon - 80 * s + k * 60 * s), 70 * s, Color("ffcc80"))
		draw_rect(Rect2(0, horizon, sz.x, sz.y - horizon), Color("263238"))
		for i in 8:
			var x := fmod(i * sz.x / 6.0 - k * sz.x * 2.0, sz.x + 200 * s)
			draw_rect(Rect2(x, horizon + 60 * s, 80 * s, 10 * s), Color("ffd54f"))
		var cx := -200 * s + k * (sz.x + 400 * s)
		draw_rect(Rect2(cx, horizon + 10 * s, 220 * s, 50 * s), _col)
		draw_rect(Rect2(cx + 50 * s, horizon - 25 * s, 110 * s, 40 * s), _col.darkened(0.3))
		draw_circle(Vector2(cx + 45 * s, horizon + 62 * s), 18 * s, Color.BLACK)
		draw_circle(Vector2(cx + 175 * s, horizon + 62 * s), 18 * s, Color.BLACK)
		_center(_title, sz.y * 0.12, int(26 * s), Color(1, 1, 1, 0.5))
	else:
		_center("THE END", sz.y * 0.5, fs, Color.WHITE)
	_center("tap to skip" if OS.has_feature("mobile") else "click to skip", sz.y * 0.95, int(16 * s), Color(1, 1, 1, 0.4))


func _center(text: String, y: float, fs: int, col: Color) -> void:
	var w := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(_font, Vector2((size.x - w) / 2.0, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
