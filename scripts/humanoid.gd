# A low-poly human body on a skeleton, animated entirely in code.
# One skinned mesh = one draw call per character, so crowds stay cheap.
#
# Owner sets:  mode  ("idle", "walk", "run", "jump", "fall", "climb", "mantle",
#                     "sit_bench", "sit_ground", "dead")
#              speed (m/s, drives the step rate)
# Upper-body / full-body actions:  play(name, seconds)  or  hold(name) / clear()
#   punch_r, punch_l, kick, block, aim_pistol, aim_rifle, wave, raise_hand,
#   point, hands_up, eat, phone, hit, dance1, dance2, dance3
extends Node3D

const MB = preload("res://scripts/mesh_builder.gd")

const BONES := [
	["hips", "", Vector3(0, 0.95, 0)],
	["spine", "hips", Vector3(0, 0.08, 0)],
	["chest", "spine", Vector3(0, 0.26, 0)],
	["head", "chest", Vector3(0, 0.32, 0)],
	["ua_l", "chest", Vector3(-0.3, 0.26, 0)],
	["la_l", "ua_l", Vector3(0, -0.31, 0)],
	["ua_r", "chest", Vector3(0.3, 0.26, 0)],
	["la_r", "ua_r", Vector3(0, -0.31, 0)],
	["th_l", "hips", Vector3(-0.12, 0, 0)],
	["sh_l", "th_l", Vector3(0, -0.46, 0)],
	["ft_l", "sh_l", Vector3(0, -0.44, 0)],
	["th_r", "hips", Vector3(0.12, 0, 0)],
	["sh_r", "th_r", Vector3(0, -0.46, 0)],
	["ft_r", "sh_r", Vector3(0, -0.44, 0)],
]

var mode := "idle"
var speed := 0.0
var overlay := ""
var overlay_t := 0.0
var overlay_len := 0.0      # 0 = hold until clear()
var t := 0.0
var phase := 0.0

var skel: Skeleton3D
var _idx := {}
var _rest := {}
var _cur := {}
var _hips_off := Vector3.ZERO
var _held_item: MeshInstance3D
var _seed := 0.0


func build(look: Dictionary) -> void:
	_seed = randf() * 100.0
	skel = Skeleton3D.new()
	add_child(skel)
	var global_rest := {}
	for b in BONES:
		var i := skel.add_bone(b[0])
		_idx[b[0]] = i
		if b[1] != "":
			skel.set_bone_parent(i, _idx[b[1]])
		skel.set_bone_rest(i, Transform3D(Basis.IDENTITY, b[2]))
		skel.set_bone_pose_position(i, b[2])
		_rest[b[0]] = b[2]
		_cur[b[0]] = Vector3.ZERO
		global_rest[b[0]] = (global_rest[b[1]] if b[1] != "" else Vector3.ZERO) + b[2]

	var skin: Color = look.get("skin", Color("d9a77e"))
	var shirt: Color = look.get("shirt", Color("2f6db5"))
	var pants: Color = look.get("pants", Color("2c3240"))
	var shoes: Color = look.get("shoes", Color("1a1a1a"))
	var hair: Color = look.get("hair", Color("2a1b10"))
	var hair_style: int = look.get("hair_style", 0)
	var w: float = look.get("width", 1.0)

	var mb := MB.new()
	var box := func(bname: String, center: Vector3, size: Vector3, col: Color) -> void:
		mb.bone = _idx[bname]
		mb.add_box(global_rest[bname] + center, size, col)

	var female: bool = look.get("female", false)
	var bottom: int = look.get("bottom", 0)        # 0 trousers, 1 shorts, 2 skirt
	var hat: int = look.get("hat", 0)              # 0 none, 1 cap, 2 beanie, 3 sun hat, 4 cowboy
	var hat_col: Color = look.get("hat_color", Color("c62828"))
	var jacket: bool = look.get("jacket", false)
	var beard: bool = look.get("beard", false) and not female
	var j := 1.12 if jacket else 1.0
	var chest_w := (0.46 if female else 0.52) * w * j
	var hip_w := (0.46 if female else 0.42) * w

	box.call("hips", Vector3(0, 0.02, 0), Vector3(hip_w, 0.2, 0.24), pants if bottom != 2 else shirt.darkened(0.1))
	box.call("spine", Vector3(0, 0.13, 0), Vector3((0.38 if female else 0.44) * w * j, 0.28, 0.25 * j), shirt)
	box.call("chest", Vector3(0, 0.15, 0), Vector3(chest_w, 0.32, 0.28 * j), shirt)
	if female:
		box.call("chest", Vector3(0, 0.12, -0.15), Vector3(chest_w * 0.72, 0.13, 0.06), shirt)
	if jacket:
		box.call("chest", Vector3(0, 0.3, 0), Vector3(chest_w * 0.7, 0.08, 0.3), shirt.darkened(0.25))
		box.call("chest", Vector3(0, 0.1, -0.155), Vector3(0.03, 0.3, 0.02), Color("cfd8dc"))
	if bottom == 2:
		# Skirt: flares out from the hips.
		box.call("hips", Vector3(0, -0.12, 0), Vector3(hip_w + 0.12, 0.34, 0.34), pants)
	box.call("head", Vector3(0, 0.03, 0), Vector3(0.12, 0.08, 0.12), skin)
	box.call("head", Vector3(0, 0.2, 0), Vector3(0.28, 0.3, 0.28), skin)
	var cover_top := hat == 2 or hat == 4
	if not cover_top:
		box.call("head", Vector3(0, 0.36, 0.02), Vector3(0.3, 0.06, 0.3), hair)
	box.call("head", Vector3(0, 0.26, 0.135), Vector3(0.3, 0.16, 0.04), hair)
	match hair_style:
		1:      # long
			box.call("head", Vector3(0, 0.12, 0.13), Vector3(0.3, 0.34, 0.06), hair)
			box.call("head", Vector3(-0.15, 0.17, 0.03), Vector3(0.03, 0.26, 0.22), hair)
			box.call("head", Vector3(0.15, 0.17, 0.03), Vector3(0.03, 0.26, 0.22), hair)
		2:      # buzz
			if not cover_top:
				box.call("head", Vector3(0, 0.4, 0.02), Vector3(0.22, 0.06, 0.22), hair)
		3:      # ponytail
			box.call("head", Vector3(0, 0.2, 0.2), Vector3(0.09, 0.09, 0.1), hair)
			box.call("head", Vector3(0, 0.04, 0.24), Vector3(0.08, 0.26, 0.07), hair)
		4:      # bun
			box.call("head", Vector3(0, 0.36, 0.14), Vector3(0.14, 0.13, 0.12), hair)
		5:      # curly / afro
			if not cover_top:
				box.call("head", Vector3(0, 0.36, 0.02), Vector3(0.38, 0.16, 0.38), hair)
			box.call("head", Vector3(-0.17, 0.24, 0.03), Vector3(0.06, 0.18, 0.3), hair)
			box.call("head", Vector3(0.17, 0.24, 0.03), Vector3(0.06, 0.18, 0.3), hair)
		6:      # mohawk
			if not cover_top:
				box.call("head", Vector3(0, 0.44, 0.03), Vector3(0.07, 0.1, 0.28), hair)
		7:      # bob
			box.call("head", Vector3(-0.155, 0.2, 0.02), Vector3(0.03, 0.2, 0.28), hair)
			box.call("head", Vector3(0.155, 0.2, 0.02), Vector3(0.03, 0.2, 0.28), hair)
			box.call("head", Vector3(0, 0.18, 0.15), Vector3(0.3, 0.24, 0.03), hair)
	match hat:
		1:      # cap with a peak
			box.call("head", Vector3(0, 0.37, 0.01), Vector3(0.31, 0.08, 0.31), hat_col)
			box.call("head", Vector3(0, 0.34, -0.2), Vector3(0.26, 0.03, 0.14), hat_col.darkened(0.15))
		2:      # beanie
			box.call("head", Vector3(0, 0.36, 0.01), Vector3(0.32, 0.12, 0.32), hat_col)
			box.call("head", Vector3(0, 0.3, 0.01), Vector3(0.33, 0.04, 0.33), hat_col.darkened(0.2))
		3:      # wide sun hat
			box.call("head", Vector3(0, 0.36, 0.01), Vector3(0.5, 0.03, 0.5), hat_col)
			box.call("head", Vector3(0, 0.41, 0.01), Vector3(0.28, 0.08, 0.28), hat_col)
		4:      # cowboy hat
			box.call("head", Vector3(0, 0.37, 0.01), Vector3(0.54, 0.03, 0.42), hat_col)
			box.call("head", Vector3(0, 0.43, 0.01), Vector3(0.27, 0.12, 0.27), hat_col.darkened(0.1))
	box.call("head", Vector3(-0.07, 0.22, -0.141), Vector3(0.05, 0.04, 0.01), Color("1a1a1a"))
	box.call("head", Vector3(0.07, 0.22, -0.141), Vector3(0.05, 0.04, 0.01), Color("1a1a1a"))
	box.call("head", Vector3(0, 0.17, -0.15), Vector3(0.05, 0.06, 0.03), skin.darkened(0.08))
	box.call("head", Vector3(0, 0.1, -0.141), Vector3(0.1, 0.02, 0.01), Color("b0414a") if female else Color("8a4a3a"))
	if female:
		box.call("head", Vector3(-0.07, 0.245, -0.142), Vector3(0.06, 0.012, 0.01), Color("1a1a1a"))
		box.call("head", Vector3(0.07, 0.245, -0.142), Vector3(0.06, 0.012, 0.01), Color("1a1a1a"))
	if beard:
		box.call("head", Vector3(0, 0.08, -0.12), Vector3(0.29, 0.1, 0.07), hair)
		box.call("head", Vector3(0, 0.13, -0.142), Vector3(0.14, 0.03, 0.01), hair)
	var legs_bare := bottom != 0
	for s in ["l", "r"]:
		var sx := -1.0 if s == "l" else 1.0
		box.call("ua_" + s, Vector3(0, -0.14, 0), Vector3(0.15 * j, 0.32, 0.15 * j), shirt)
		box.call("la_" + s, Vector3(0, -0.13, 0), Vector3(0.12 * j, 0.28, 0.12 * j), skin if not jacket else shirt)
		box.call("la_" + s, Vector3(0, -0.31, -0.01), Vector3(0.11, 0.1, 0.13), skin)
		if bottom == 1:
			box.call("th_" + s, Vector3(0, -0.13, 0), Vector3(0.19 * w, 0.28, 0.21), pants)
			box.call("th_" + s, Vector3(0, -0.37, 0), Vector3(0.16 * w, 0.2, 0.18), skin)
		elif bottom == 2:
			box.call("th_" + s, Vector3(0, -0.28, 0), Vector3(0.16 * w, 0.38, 0.18), skin)
		else:
			box.call("th_" + s, Vector3(0, -0.23, 0), Vector3(0.19 * w, 0.48, 0.21), pants)
		box.call("sh_" + s, Vector3(0, -0.21, 0), Vector3(0.15 if legs_bare else 0.17, 0.44, 0.17 if legs_bare else 0.19), skin if legs_bare else pants)
		box.call("ft_" + s, Vector3(0, -0.02, -0.06), Vector3(0.18, 0.08, 0.3), shoes)
		box.call("chest", Vector3(0.18 * sx * (0.9 if female else 1.0), 0.26, 0), Vector3(0.14 * j, 0.1, 0.26 * j), shirt)

	var mi := MeshInstance3D.new()
	mi.mesh = mb.build(MB.vc_material())
	skel.add_child(mi)
	mi.skeleton = NodePath("..")

	var ba := BoneAttachment3D.new()
	ba.bone_name = "la_r"
	skel.add_child(ba)
	_held_item = MeshInstance3D.new()
	ba.add_child(_held_item)


# Shows a small weapon mesh in the right hand ("" = empty hand).
func set_held(item: String) -> void:
	if _held_item == null:
		return
	if item == "" or item == "fist":
		_held_item.mesh = null
		return
	var mb := MB.new()
	var dark := Color("2b2b2b")
	match item:
		"bat":
			mb.add_box(Vector3(0, -0.3, -0.35), Vector3(0.06, 0.06, 0.8), Color("a0743c"), Basis(Vector3.RIGHT, -0.4))
		"pistol":
			mb.add_box(Vector3(0, -0.33, -0.1), Vector3(0.05, 0.08, 0.2), dark)
		"smg":
			mb.add_box(Vector3(0, -0.33, -0.15), Vector3(0.06, 0.1, 0.38), dark)
		"shotgun":
			mb.add_box(Vector3(0, -0.33, -0.25), Vector3(0.07, 0.09, 0.75), Color("4a3326"))
		"rifle":
			mb.add_box(Vector3(0, -0.33, -0.25), Vector3(0.06, 0.1, 0.8), dark)
		"food":
			mb.add_box(Vector3(0, -0.35, -0.05), Vector3(0.1, 0.1, 0.14), Color("e0a040"))
		"phone":
			mb.add_box(Vector3(0, -0.35, -0.05), Vector3(0.08, 0.02, 0.15), Color("111111"))
	_held_item.mesh = mb.build(MB.vc_material())


func play(name: String, seconds: float) -> void:
	overlay = name
	overlay_t = 0.0
	overlay_len = seconds


func hold(name: String) -> void:
	if overlay != name:
		overlay = name
		overlay_t = 0.0
	overlay_len = 0.0


func clear() -> void:
	overlay = ""
	overlay_len = 0.0


func is_dancing() -> bool:
	return overlay.begins_with("dance")


func animate(delta: float) -> void:
	t += delta
	if overlay != "":
		overlay_t += delta
		if overlay_len > 0.0 and overlay_t >= overlay_len:
			overlay = ""
	match mode:
		"walk":
			phase += delta * (2.0 + speed * 1.7)
		"run":
			phase += delta * (3.0 + speed * 1.15)
		"climb":
			phase += delta * speed * 2.4
		"swim":
			phase += delta * (2.2 + speed * 0.8)

	var res := _target_pose()
	var p: Dictionary = res[0]
	var fast := overlay.begins_with("punch") or overlay == "kick" or overlay == "hit"
	var k := 1.0 - exp(-(30.0 if fast else 14.0) * delta)
	for b in _cur:
		var target: Vector3 = p.get(b, Vector3.ZERO)
		_cur[b] = (_cur[b] as Vector3).lerp(target, k)
		skel.set_bone_pose_rotation(_idx[b], Quaternion.from_euler(_cur[b]))
	_hips_off = _hips_off.lerp(res[1], k)
	skel.set_bone_pose_position(_idx["hips"], _rest["hips"] + _hips_off)


func _target_pose() -> Array:
	var p := {}
	var off := Vector3.ZERO
	var s := sin(phase)
	var c := cos(phase)
	match mode:
		"idle":
			var br := sin(t * 1.7 + _seed)
			p["chest"] = Vector3(br * 0.025, 0, 0)
			p["spine"] = Vector3(0, 0, sin(t * 0.45 + _seed) * 0.03)
			p["head"] = Vector3(sin(t * 0.3 + _seed) * 0.08, sin(t * 0.37 + _seed * 2.0) * 0.45, 0)
			p["ua_l"] = Vector3(0.02, 0, -0.07 - br * 0.015)
			p["ua_r"] = Vector3(0.02, 0, 0.07 + br * 0.015)
			p["la_l"] = Vector3(0.15, 0, 0)
			p["la_r"] = Vector3(0.15, 0, 0)
			off.y = br * 0.004
		"walk", "run":
			var run := mode == "run"
			var a := 0.85 if run else 0.5
			var knee := 1.7 if run else 0.95
			p["th_l"] = Vector3(a * s, 0, 0)
			p["th_r"] = Vector3(-a * s, 0, 0)
			p["sh_l"] = Vector3(-knee * maxf(0.0, c) - 0.05, 0, 0)
			p["sh_r"] = Vector3(-knee * maxf(0.0, -c) - 0.05, 0, 0)
			p["ft_l"] = Vector3(-(a * s - knee * maxf(0.0, c)) * 0.5, 0, 0)
			p["ft_r"] = Vector3(-(-a * s - knee * maxf(0.0, -c)) * 0.5, 0, 0)
			var arm := a * (1.0 if run else 0.85)
			p["ua_l"] = Vector3(-arm * s, 0, -0.1)
			p["ua_r"] = Vector3(arm * s, 0, 0.1)
			p["la_l"] = Vector3(1.4 if run else 0.3 + maxf(0.0, -s) * 0.3, 0, 0)
			p["la_r"] = Vector3(1.4 if run else 0.3 + maxf(0.0, s) * 0.3, 0, 0)
			p["spine"] = Vector3(-0.2 if run else -0.04, s * 0.12, 0)
			p["chest"] = Vector3(0, -s * 0.1, 0)
			p["head"] = Vector3(0.15 if run else 0.03, -s * 0.05, 0)
			off.y = (absf(s) * 0.06 - 0.05) if run else (absf(s) * 0.03 - 0.02)
		"jump":
			p["th_l"] = Vector3(0.9, 0, 0)
			p["sh_l"] = Vector3(-1.3, 0, 0)
			p["th_r"] = Vector3(-0.15, 0, 0)
			p["sh_r"] = Vector3(-0.5, 0, 0)
			p["ua_l"] = Vector3(0.6, 0, -0.6)
			p["ua_r"] = Vector3(0.6, 0, 0.6)
			p["la_l"] = Vector3(0.7, 0, 0)
			p["la_r"] = Vector3(0.7, 0, 0)
			p["spine"] = Vector3(-0.1, 0, 0)
		"fall":
			p["th_l"] = Vector3(0.4, 0, -0.1)
			p["th_r"] = Vector3(-0.1, 0, 0.1)
			p["sh_l"] = Vector3(-0.6, 0, 0)
			p["sh_r"] = Vector3(-0.3, 0, 0)
			p["ua_l"] = Vector3(0.3, 0, -1.3 + sin(t * 9.0) * 0.2)
			p["ua_r"] = Vector3(0.3, 0, 1.3 - sin(t * 9.0) * 0.2)
			p["la_l"] = Vector3(0.4, 0, 0)
			p["la_r"] = Vector3(0.4, 0, 0)
		"climb":
			p["ua_l"] = Vector3(2.75 + s * 0.35, 0, 0.1)
			p["ua_r"] = Vector3(2.75 - s * 0.35, 0, -0.1)
			p["la_l"] = Vector3(0.5 - s * 0.3, 0, 0)
			p["la_r"] = Vector3(0.5 + s * 0.3, 0, 0)
			p["th_l"] = Vector3(0.9 - s * 0.5, 0, 0)
			p["th_r"] = Vector3(0.9 + s * 0.5, 0, 0)
			p["sh_l"] = Vector3(-1.4 + s * 0.3, 0, 0)
			p["sh_r"] = Vector3(-1.4 - s * 0.3, 0, 0)
			p["head"] = Vector3(-0.3, 0, 0)
		"mantle":
			p["ua_l"] = Vector3(2.3, 0, 0)
			p["ua_r"] = Vector3(2.3, 0, 0)
			p["la_l"] = Vector3(0.9, 0, 0)
			p["la_r"] = Vector3(0.9, 0, 0)
			p["th_l"] = Vector3(1.4, 0, 0)
			p["sh_l"] = Vector3(-1.9, 0, 0)
			p["th_r"] = Vector3(0.5, 0, 0)
			p["sh_r"] = Vector3(-0.9, 0, 0)
			p["spine"] = Vector3(-0.35, 0, 0)
		"sit_bench":
			p["th_l"] = Vector3(1.57, 0, -0.06)
			p["th_r"] = Vector3(1.57, 0, 0.06)
			p["sh_l"] = Vector3(-1.5, 0, 0)
			p["sh_r"] = Vector3(-1.5, 0, 0)
			p["ua_l"] = Vector3(0.3, 0, -0.05)
			p["ua_r"] = Vector3(0.3, 0, 0.05)
			p["la_l"] = Vector3(0.9, 0, 0)
			p["la_r"] = Vector3(0.9, 0, 0)
			p["spine"] = Vector3(0.06, 0, 0)
			p["head"] = Vector3(sin(t * 0.3) * 0.1, sin(t * 0.25 + _seed) * 0.5, 0)
		"sit_ground":
			off.y = -0.8
			p["th_l"] = Vector3(1.35, 0, -0.15)
			p["th_r"] = Vector3(1.35, 0, 0.15)
			p["sh_l"] = Vector3(-0.9, 0, 0)
			p["sh_r"] = Vector3(-0.9, 0, 0)
			p["ft_l"] = Vector3(-0.4, 0, 0)
			p["ft_r"] = Vector3(-0.4, 0, 0)
			p["ua_l"] = Vector3(-0.5, 0, -0.25)
			p["ua_r"] = Vector3(-0.5, 0, 0.25)
			p["spine"] = Vector3(0.2, 0, 0)
			p["head"] = Vector3(-0.1, sin(t * 0.25 + _seed) * 0.5, 0)
		"swim":
			# Front crawl; the owner tilts the whole body flat on the water.
			p["ua_l"] = Vector3(1.6 + sin(phase) * 1.6, 0, -0.25 - maxf(0.0, cos(phase)) * 0.5)
			p["ua_r"] = Vector3(1.6 - sin(phase) * 1.6, 0, 0.25 + maxf(0.0, -cos(phase)) * 0.5)
			p["la_l"] = Vector3(0.3, 0, 0)
			p["la_r"] = Vector3(0.3, 0, 0)
			p["th_l"] = Vector3(sin(phase * 2.0) * 0.3 - 0.1, 0, 0)
			p["th_r"] = Vector3(-sin(phase * 2.0) * 0.3 - 0.1, 0, 0)
			p["sh_l"] = Vector3(-0.2, 0, 0)
			p["sh_r"] = Vector3(-0.2, 0, 0)
			p["ft_l"] = Vector3(0.6, 0, 0)
			p["ft_r"] = Vector3(0.6, 0, 0)
			p["head"] = Vector3(-0.9, sin(phase) * 0.4, 0)
		"ride":
			# Leaning forward to the handlebars, knees bent, feet on the pegs.
			p["th_l"] = Vector3(1.25, 0, -0.22)
			p["th_r"] = Vector3(1.25, 0, 0.22)
			p["sh_l"] = Vector3(-1.75, 0, 0)
			p["sh_r"] = Vector3(-1.75, 0, 0)
			p["ft_l"] = Vector3(0.5, 0, 0)
			p["ft_r"] = Vector3(0.5, 0, 0)
			# Torso, shoulders and elbows solved so both hands sit on the grips
			# (grips are 0.92 m ahead of the hips at hip height).
			p["spine"] = Vector3(-0.9, 0, 0)
			p["chest"] = Vector3(-0.15, 0, 0)
			p["head"] = Vector3(0.95, 0, 0)
			p["ua_l"] = Vector3(1.7, 0, -0.1)
			p["ua_r"] = Vector3(1.7, 0, 0.1)
			p["la_l"] = Vector3(0.7, 0, 0)
			p["la_r"] = Vector3(0.7, 0, 0)
		"tread":
			p["ua_l"] = Vector3(0.4, 0, -1.1 + sin(t * 3.0) * 0.3)
			p["ua_r"] = Vector3(0.4, 0, 1.1 - sin(t * 3.0) * 0.3)
			p["th_l"] = Vector3(0.4 + sin(t * 3.0) * 0.3, 0, 0)
			p["th_r"] = Vector3(0.4 - sin(t * 3.0) * 0.3, 0, 0)
			p["sh_l"] = Vector3(-0.6, 0, 0)
			p["sh_r"] = Vector3(-0.6, 0, 0)
		"dead":
			p["ua_l"] = Vector3(0, 0, -1.2)
			p["ua_r"] = Vector3(0, 0, 1.4)
			p["la_l"] = Vector3(0.3, 0, 0)
			p["th_l"] = Vector3(0.1, 0, -0.15)
			p["th_r"] = Vector3(0.0, 0, 0.2)
			p["sh_l"] = Vector3(-0.4, 0, 0)
			p["head"] = Vector3(0, 0.6, 0)

	if overlay != "":
		var k := clampf(overlay_t / maxf(overlay_len, 0.01), 0.0, 1.0)
		var ext := sin(k * PI)
		match overlay:
			"punch_r":
				p["ua_r"] = Vector3(0.7 + 0.9 * ext, 0, 0.1)
				p["la_r"] = Vector3(1.8 * (1.0 - ext), 0, 0)
				p["ua_l"] = Vector3(1.0, 0, -0.2)
				p["la_l"] = Vector3(1.9, 0, 0)
				p["chest"] = Vector3(0, -0.45 * ext, 0)
				p["spine"] = Vector3(-0.1, -0.2 * ext, 0)
			"punch_l":
				p["ua_l"] = Vector3(0.7 + 0.9 * ext, 0, -0.1)
				p["la_l"] = Vector3(1.8 * (1.0 - ext), 0, 0)
				p["ua_r"] = Vector3(1.0, 0, 0.2)
				p["la_r"] = Vector3(1.9, 0, 0)
				p["chest"] = Vector3(0, 0.45 * ext, 0)
				p["spine"] = Vector3(-0.1, 0.2 * ext, 0)
			"kick":
				p["th_r"] = Vector3(1.6 * ext, 0, 0)
				p["sh_r"] = Vector3(-0.3 * (1.0 - ext), 0, 0)
				p["th_l"] = Vector3(-0.1, 0, 0)
				p["sh_l"] = Vector3(-0.2, 0, 0)
				p["ua_l"] = Vector3(1.45, 0, -0.2)
				p["la_l"] = Vector3(1.9, 0, 0)
				p["ua_r"] = Vector3(0.4, 0, 0.6)
				p["spine"] = Vector3(0.25 * ext, 0, 0)
			"block":
				p["ua_l"] = Vector3(1.4, 0, 0.35)
				p["ua_r"] = Vector3(1.4, 0, -0.35)
				p["la_l"] = Vector3(2.0, 0, 0)
				p["la_r"] = Vector3(2.0, 0, 0)
				p["spine"] = Vector3(-0.15, 0, 0)
			"aim_pistol":
				p["ua_r"] = Vector3(1.55, 0, 0)
				p["la_r"] = Vector3(0.0, 0, 0)
				p["ua_l"] = Vector3(1.45, 0, 0.45)
				p["la_l"] = Vector3(0.35, 0, 0)
				p["chest"] = Vector3(0, 0.1, 0)
				p["head"] = Vector3.ZERO
			"aim_rifle":
				p["ua_r"] = Vector3(1.25, 0, 0.1)
				p["la_r"] = Vector3(0.6, 0, 0)
				p["ua_l"] = Vector3(1.5, 0, 0.5)
				p["la_l"] = Vector3(0.15, 0, 0)
				p["chest"] = Vector3(0, 0.25, 0)
				p["head"] = Vector3(0.05, -0.2, 0)
			"wave":
				p["ua_r"] = Vector3(0.2, 0, 2.6)
				p["la_r"] = Vector3(0, 0, sin(overlay_t * 9.0) * 0.55)
				p["head"] = Vector3(0, 0, 0.1)
			"raise_hand":
				p["ua_r"] = Vector3(3.0, 0, -0.1)
				p["la_r"] = Vector3(0.1, 0, 0)
			"point":
				p["ua_r"] = Vector3(1.55, 0, -0.1)
				p["la_r"] = Vector3(0.0, 0, 0)
				p["chest"] = Vector3(0, -0.25, 0)
			"hands_up":
				p["ua_l"] = Vector3(2.9, 0, 0.25)
				p["ua_r"] = Vector3(2.9, 0, -0.25)
				p["la_l"] = Vector3(0.6, 0, 0)
				p["la_r"] = Vector3(0.6, 0, 0)
			"eat":
				p["ua_r"] = Vector3(0.95, 0, 0.1)
				p["la_r"] = Vector3(2.3 + sin(overlay_t * 7.0) * 0.15, 0, 0)
				p["head"] = Vector3(0.12, 0, 0)
			"phone":
				p["ua_r"] = Vector3(0.6, 0, 0.1)
				p["la_r"] = Vector3(1.9, 0, 0)
				p["head"] = Vector3(0.4, 0, 0)
			"hit":
				p["spine"] = Vector3(0.35 * (1.0 - k), 0, 0.1)
				p["head"] = Vector3(-0.3 * (1.0 - k), 0, 0)
				p["ua_l"] = Vector3(0.5, 0, -0.5)
				p["ua_r"] = Vector3(0.5, 0, 0.5)
			"dance1":
				var d := sin(overlay_t * 4.5)
				p["ua_l"] = Vector3(0, 0, -2.6 + d * 0.3)
				p["ua_r"] = Vector3(0, 0, 2.6 + d * 0.3)
				p["la_l"] = Vector3(0, 0, -0.4 * d)
				p["la_r"] = Vector3(0, 0, -0.4 * d)
				p["spine"] = Vector3(0, 0, d * 0.15)
				p["chest"] = Vector3(0, 0, -d * 0.1)
				p["th_l"] = Vector3(0.2, 0, 0)
				p["th_r"] = Vector3(0.2, 0, 0)
				p["sh_l"] = Vector3(-0.35 - absf(d) * 0.2, 0, 0)
				p["sh_r"] = Vector3(-0.35 - absf(d) * 0.2, 0, 0)
				p["head"] = Vector3(0, d * 0.3, 0)
				off = Vector3(d * 0.06, -0.06 + absf(d) * 0.04, 0)
			"dance2":
				var d := sin(overlay_t * 8.0)
				var step := sin(overlay_t * 4.0)
				p["ua_r"] = Vector3(2.0 + d * 0.8, 0, 0.2)
				p["la_r"] = Vector3(0.5, 0, 0)
				p["ua_l"] = Vector3(0.5, 0, -0.3)
				p["la_l"] = Vector3(1.6, 0, 0)
				p["th_l"] = Vector3(maxf(0.0, step) * 0.7, 0, 0)
				p["sh_l"] = Vector3(-maxf(0.0, step) * 1.2, 0, 0)
				p["th_r"] = Vector3(maxf(0.0, -step) * 0.7, 0, 0)
				p["sh_r"] = Vector3(-maxf(0.0, -step) * 1.2, 0, 0)
				p["head"] = Vector3(d * 0.15, 0, 0)
				p["spine"] = Vector3(-0.1, step * 0.2, 0)
				off.y = absf(d) * 0.05
			"dance3":
				var b1 := 1.0 if sin(overlay_t * 3.0) > 0.0 else 0.0
				var b2 := 1.0 - b1
				p["ua_l"] = Vector3(1.57 * b1, 0, -0.2)
				p["la_l"] = Vector3(1.57 * b2, 0, 0)
				p["ua_r"] = Vector3(1.57 * b2, 0, 0.2)
				p["la_r"] = Vector3(1.57 * b1, 0, 0)
				p["head"] = Vector3(0, 0.6 * (b1 - b2), 0)
				p["spine"] = Vector3(0, 0.3 * (b1 - b2), 0)
				p["th_l"] = Vector3(0.3 * b1, 0, 0)
				p["sh_l"] = Vector3(-0.6 * b1, 0, 0)
				p["th_r"] = Vector3(0.3 * b2, 0, 0)
				p["sh_r"] = Vector3(-0.6 * b2, 0, 0)
	return [p, off]
