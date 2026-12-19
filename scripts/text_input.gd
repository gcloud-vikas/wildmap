# A small on-screen box for typing a line of text (the phone's keyboard pops
# up on Android). ask(title, current, done(text)).
extends Control

var _edit: LineEdit
var _title: Label
var _done := Callable()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.7)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	box.position = Vector2(-260, 80)
	box.custom_minimum_size = Vector2(520, 0)
	box.add_theme_constant_override("separation", 16)
	add_child(box)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 30)
	box.add_child(_title)
	_edit = LineEdit.new()
	_edit.custom_minimum_size = Vector2(520, 64)
	_edit.add_theme_font_size_override("font_size", 30)
	_edit.max_length = 18
	_edit.text_submitted.connect(func(_t): _ok())
	box.add_child(_edit)
	var ok := Button.new()
	ok.text = "OK"
	ok.custom_minimum_size = Vector2(520, 64)
	ok.add_theme_font_size_override("font_size", 28)
	ok.pressed.connect(_ok)
	box.add_child(ok)


func ask(title: String, current: String, done: Callable, secret := false, max_len := 18) -> void:
	_title.text = title
	_edit.max_length = max_len
	_edit.text = current
	_edit.secret = secret
	_done = done
	visible = true
	var vp := get_viewport_rect().size
	var s := vp.y / 720.0
	scale = Vector2.ONE
	for c in get_children():
		if c is VBoxContainer:
			c.scale = Vector2(s, s)
			c.position = Vector2(vp.x / 2.0 - 260.0 * s, 70.0 * s)
	_edit.grab_focus()
	_edit.select_all()


func _ok() -> void:
	var t := _edit.text.strip_edges()
	visible = false
	_edit.release_focus()
	if _done.is_valid():
		_done.call(t)
