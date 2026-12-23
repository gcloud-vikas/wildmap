# First-time tutorial: a short card at the top of the screen, one tip at a
# time, that moves on by itself when you've done the thing (walk, look, run and
# jump, get in a car, drive, open the phone, missions, the map, money).
# Skippable; can be replayed from Settings. Done state is kept in story.flags.
extends CanvasLayer

var main
var step := -1
var _t := 0.0
var _start_pos := Vector3.ZERO
var _yaw0 := 0.0
var _seen := {}
var _panel: PanelContainer
var _label: Label
var _count: Label

const STEPS := [
	["walk", "Move with the LEFT stick (bottom left). Walk a few steps."],
	["look", "Drag on the RIGHT side of the screen to look around."],
	["jump", "Tap JUMP to jump. Hold RUN while moving to sprint."],
	["car", "Walk up to a car and tap the action button (ENTER) to get in."],
	["drive", "Drive! Left stick steers, GAS and BRAKE move you. Get some speed up."],
	["exit", "Tap the action button again to get out of the car."],
	["phone", "Tap PHONE (top right) to open your phone. Everything is an app."],
	["missions", "Open the Missions app: new story missions arrive by message and call."],
	["map", "Open the Map app and tap anywhere to set a destination. Follow the GPS line."],
	["money", "Money: part-time jobs (Jobs app), missions and selling. Spend it in shops and on homes. Have fun!"],
]

# The same steps told for a computer (keyboard and mouse).
const STEPS_PC := {
	"walk": "Walk with W A S D (or the arrow keys). Walk a few steps.",
	"look": "Hold the left mouse button and drag to look around.",
	"jump": "Press SPACE to jump. Hold SHIFT while moving to sprint.",
	"car": "Walk up to a car and press E to get in.",
	"drive": "Drive! W and S for gas and brake, A and D to steer. Get some speed up.",
	"exit": "Press E again to get out of the car.",
	"phone": "Press P (or TAB) to open your phone. Everything is an app.",
	"missions": "Click the Missions app: new story missions arrive by message and call.",
	"map": "Open the Map app and click anywhere to set a destination (the wheel zooms). Follow the GPS line.",
}


# What step i says on this device.
func _text(i: int) -> String:
	if not OS.has_feature("mobile") and STEPS_PC.has(STEPS[i][0]):
		return STEPS_PC[STEPS[i][0]]
	return STEPS[i][1]


func _ready() -> void:
	layer = 20
	_panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.1, 0.16, 0.88)
	sb.border_color = Color("ffca28")
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	_panel.add_theme_stylebox_override("panel", sb)
	_panel.anchor_left = 0.22
	_panel.anchor_right = 0.78
	_panel.anchor_top = 0.02
	_panel.offset_top = 8
	add_child(_panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_panel.add_child(row)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	_count = Label.new()
	_count.add_theme_font_size_override("font_size", 15)
	_count.add_theme_color_override("font_color", Color("ffca28"))
	col.add_child(_count)
	_label = Label.new()
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.add_theme_font_size_override("font_size", 21)
	col.add_child(_label)
	var skip := Button.new()
	skip.text = "Skip"
	skip.add_theme_font_size_override("font_size", 18)
	skip.pressed.connect(func(): finish(true))
	row.add_child(skip)
	_panel.visible = false


func active() -> bool:
	return step >= 0


func start() -> void:
	step = 0
	_enter()


func finish(skipped := false) -> void:
	step = -1
	_panel.visible = false
	if main != null and main.story != null:
		main.story.flags["tutorial_done"] = true
	if main != null and not skipped:
		main.ui.toast("Tutorial done. Explore Wildmap!")


# Things other systems report: "app:missions", "app:map", "phone".
func note(what: String) -> void:
	_seen[what] = true


func _enter() -> void:
	_t = 0.0
	_seen.clear()
	if main != null and main.player != null:
		_start_pos = main.player.global_position
		_yaw0 = main.cam_rig.yaw
	_count.text = "TUTORIAL  %d / %d" % [step + 1, STEPS.size()]
	_label.text = _text(step)
	_panel.visible = true


func _process(delta: float) -> void:
	if step < 0 or main == null or main.player == null:
		return
	# Hide while in menus, dialogs or videos; carry on after.
	var busy: bool = main.in_menu or (main.cutscene != null and main.cutscene.get("playing") == true) or (main.dialog != null and main.dialog.is_open and STEPS[step][0] != "missions")
	_panel.visible = not busy
	if busy:
		return
	_t += delta
	var p = main.player
	var ok := false
	match STEPS[step][0]:
		"walk":
			ok = p.global_position.distance_to(_start_pos) > 4.0
		"look":
			ok = absf(angle_difference(_yaw0, main.cam_rig.yaw)) > 0.8
		"jump":
			ok = not p.is_on_floor() and p.velocity.y > 1.5 and not p.is_driving()
		"car":
			ok = p.is_driving()
			if not ok and _t > 4.0 and not _seen.has("hint"):
				_seen["hint"] = true
				_label.text = _text(step) + " (Parked cars are by the park. Or wave at traffic for a lift.)"
		"drive":
			ok = p.is_driving() and absf(p.vehicle.linear_velocity.length()) > 8.0
		"exit":
			ok = not p.is_driving()
		"phone":
			ok = main.phone.open or _seen.has("phone")
		"missions":
			ok = _seen.has("app:missions")
		"map":
			ok = _seen.has("app:map") and main.nav.destination != null
		"money":
			ok = _t > 9.0
	if ok:
		step += 1
		if main.audio != null:
			main.audio.ui("notify", -8.0, 1.3)
		if step >= STEPS.size():
			finish()
		else:
			_enter()
