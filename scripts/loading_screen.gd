# The loading screen: the same picture as the boot splash (branding/splash.png,
# shown whole and centred on the splash colour, like Godot's boot splash), with
# a real progress bar and what's being built under it. main.gd builds the world
# step by step and calls step() between the steps, so the bar moves for real.
extends CanvasLayer

const BG := Color(0.02, 0.05, 0.09)
const NAVY := Color("1b2340")

var progress := 0.0
var shown := 0.0          # drawn value: eases towards progress
var status := "Loading"
var _pic: TextureRect
var _draw: Control
var _font: Font
var _fade := -1.0


func _ready() -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	var bg := ColorRect.new()
	bg.color = BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(bg)
	_pic = TextureRect.new()
	_pic.texture = load("res://branding/splash.png")
	_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_pic.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_pic)
	_draw = Control.new()
	_draw.set_anchors_preset(Control.PRESET_FULL_RECT)
	_draw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_draw.draw.connect(_on_draw)
	add_child(_draw)
	_font = ThemeDB.fallback_font


# Where the picture is on screen (shown whole, centred, like the boot splash).
func _pic_rect() -> Rect2:
	var vs: Vector2 = _draw.size
	var ts: Vector2 = _pic.texture.get_size() if _pic.texture != null else Vector2(16, 9)
	var k := minf(vs.x / ts.x, vs.y / ts.y)
	var sz := ts * k
	return Rect2((vs - sz) * 0.5, sz)


func step(p: float, what: String) -> void:
	progress = clampf(p, 0.0, 1.0)
	status = what
	shown = maxf(shown, progress - 0.12)
	_draw.queue_redraw()


func finish() -> void:
	progress = 1.0
	status = "Ready"
	_fade = 0.0


func _process(delta: float) -> void:
	shown = move_toward(shown, progress, delta * 0.9)
	if _fade >= 0.0:
		_fade += delta
		var a := clampf(1.0 - (_fade - 0.25) / 0.35, 0.0, 1.0)
		for c in get_children():
			(c as CanvasItem).modulate.a = a
		if _fade > 0.6:
			queue_free()
			return
	_draw.queue_redraw()


func _on_draw() -> void:
	var r := _pic_rect()
	var u := r.size.y / 900.0          # the picture is drawn for 1600 x 900
	var w := 620.0 * u
	var h := 34.0 * u
	var x0 := r.position.x + (r.size.x - w) * 0.5
	var y0 := r.position.y + 772.0 * u
	# Frame, track, fill (chunky blocks, like the old painted bar, but real).
	_draw.draw_rect(Rect2(x0 - 5 * u, y0 - 5 * u, w + 10 * u, h + 10 * u), NAVY)
	_draw.draw_rect(Rect2(x0, y0, w, h), Color(0.24, 0.27, 0.35))
	var seg := 19.0 * u
	var fill := w * clampf(shown, 0.0, 1.0)
	var k := 0
	while k * seg + seg * 0.6 <= fill:
		var bx := x0 + 3 * u + k * seg
		_draw.draw_rect(Rect2(bx, y0 + 4 * u, seg - 4 * u, h - 8 * u), Color(0.43, 0.86, 0.35))
		_draw.draw_rect(Rect2(bx, y0 + 4 * u, seg - 4 * u, 6 * u), Color(0.67, 0.96, 0.55))
		k += 1
	# What's happening, above the bar.
	var fs := int(round(26.0 * u))
	var txt := "%s...  %d%%" % [status.to_upper(), int(round(shown * 100.0))]
	var tw: float = _font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var tp := Vector2(r.position.x + (r.size.x - tw) * 0.5, y0 - 16 * u)
	_draw.draw_string(_font, tp + Vector2(2, 2) * u, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, NAVY)
	_draw.draw_string(_font, tp, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
