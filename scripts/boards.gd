# Name boards fixed to the world: "Welcome to ... / Leaving ..." at every
# settlement and city entrance, FOR SALE boards in front yards, signposts at
# special places, and names painted on shop fronts and stall awnings.
# The board and posts are built here; text is a flat Label3D on the board.
extends Node

const MB = preload("res://scripts/mesh_builder.gd")

var main
var boards: Array = []       # see add()
var _by_key := {}
var _t := 0.0
const SHOW := 230.0


# pos: ground point under the board's centre. normal: the way the front faces.
# h: board height, w: width, lift: bottom edge height above ground.
# mounted = text only (the board is part of a building).
func add(key: String, pos: Vector3, normal: Vector3, text: String, back := "", w := 3.0, h := 1.0, lift := 1.2,
		col := Color("1b5e20"), tcol := Color.WHITE, mounted := false) -> void:
	var n := normal
	n.y = 0.0
	n = n.normalized() if n.length() > 0.01 else Vector3.BACK
	var b := {"key": key, "pos": pos, "n": n, "text": text, "back": back, "w": w, "h": h, "lift": lift,
		"col": col, "tcol": tcol, "mounted": mounted, "node": null}
	boards.append(b)
	_by_key[key] = b


func set_text(key: String, text: String, col = null) -> void:
	if not _by_key.has(key):
		return
	var b: Dictionary = _by_key[key]
	if b.text == text and (col == null or b.col == col):
		return
	b.text = text
	if col != null:
		b.col = col
	if b.node != null and is_instance_valid(b.node):
		b.node.queue_free()
	b.node = null


func _label(text: String, w: float, h: float, tcol: Color) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = 64
	l.outline_size = 10
	l.outline_modulate = Color(0, 0, 0, 0.6)
	l.modulate = tcol
	# Fit the text on the board.
	var by_h := h * 0.62 / 64.0
	var by_w := w * 0.9 / (maxf(1.0, text.length()) * 0.6 * 64.0)
	l.pixel_size = minf(by_h, by_w)
	l.double_sided = false
	l.shaded = false
	return l


func _build(b: Dictionary) -> Node3D:
	var root := Node3D.new()
	main.add_child(root)
	var n: Vector3 = b.n
	var basis := Basis.looking_at(-n, Vector3.UP)       # +Z of the node = front
	root.global_transform = Transform3D(basis, b.pos)
	var cy: float = b.lift + b.h / 2.0
	if not b.mounted:
		var mb := MB.new()
		for sx in [-b.w * 0.38, b.w * 0.38]:
			mb.add_box(Vector3(sx, (b.lift + b.h) / 2.0 - 0.1, -0.08), Vector3(0.14, b.lift + b.h + 0.2, 0.14), Color("5d4037"))
		mb.add_box(Vector3(0, cy, 0), Vector3(b.w, b.h, 0.1), b.col)
		mb.add_box(Vector3(0, cy, 0), Vector3(b.w + 0.12, b.h + 0.12, 0.06), Color("efebe9"))
		var mi := MeshInstance3D.new()
		mi.mesh = mb.build(MB.vc_material())
		root.add_child(mi)
	var front := _label(b.text, b.w, b.h, b.tcol)
	root.add_child(front)
	front.position = Vector3(0, cy, 0.07)
	if b.back != "" and not b.mounted:
		var back := _label(b.back, b.w, b.h, b.tcol)
		root.add_child(back)
		back.position = Vector3(0, cy, -0.07)
		back.rotation.y = PI
	return root


func _process(delta: float) -> void:
	if main == null or main.player == null:
		return
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.5
	var pp: Vector3 = main.player.global_position
	for b in boards:
		var near: bool = Vector2(b.pos.x - pp.x, b.pos.z - pp.z).length() < SHOW
		var has: bool = b.node != null and is_instance_valid(b.node)
		if near and not has:
			b.node = _build(b)
		elif not near and has:
			b.node.queue_free()
			b.node = null


# ---------------------------------------------------------------- setup

func setup() -> void:
	var t = main.terrain
	var ch: float = main.world.city_half()
	# City entrances on the four highways.
	for d in [Vector3(0, 0, -1), Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(-1, 0, 0)]:
		var side := Vector3(-d.z, 0, d.x)
		var p: Vector3 = d * (ch + 35.0) + side * (t.ROAD_W * 0.5 + 3.0)
		p.y = t.height(p.x, p.z)
		add("city_%s" % str(d), p, d, "WELCOME TO WILDMAP CITY", "LEAVING WILDMAP CITY", 5.5, 1.4, 1.6, Color("0d47a1"))
	# Settlement entrances: wherever a road crosses a circle round the centre.
	for v in t.villages:
		var c: Vector2 = v.pos
		var r := 95.0 if v.kind == "town" else 75.0
		var hits: Array = []
		var was := false
		for k in 145:
			var a := k * TAU / 144.0
			var q := c + Vector2(cos(a), sin(a)) * r
			var on: bool = t.on_road(q.x, q.y)
			if on and not was:
				var dup := false
				for hq in hits:
					if (hq as Vector2).distance_to(q) < 25.0:
						dup = true
				if not dup:
					hits.append(q)
			was = on
		var i := 0
		for q in hits:
			var out: Vector2 = (q - c).normalized()
			var rd = t._road_info(q.x, q.y)
			var half: float = (rd[2] if rd != null else t.ROAD_W) * 0.5
			# Find the road's centre line near q, then stand the board beside it.
			var sidev := Vector2(-out.y, out.x)
			var bp: Vector2 = q + sidev * (half + 2.6)
			if t.on_road(bp.x, bp.y):
				bp = q - sidev * (half + 2.6)
			var pos := Vector3(bp.x, t.height(bp.x, bp.y), bp.y)
			add("v_%s_%d" % [v.name, i], pos, Vector3(out.x, 0, out.y), "WELCOME TO " + v.name.to_upper(), "LEAVING " + v.name.to_upper(), 4.2, 1.1, 1.4, Color("33691e"))
			i += 1
	# Special places: a wooden signpost beside the end of the track.
	for pl in t.places:
		var front: Vector3 = pl.front
		var side := Vector3(-front.z, 0, front.x)
		var p: Vector3 = pl.pos + front * (pl.r * 0.75 + 4.0) + side * 4.5
		p.y = t.height(p.x, p.z)
		add("pl_" + pl.id, p, front, pl.name.to_upper(), "", 3.6, 0.9, 1.3, Color("6d4c41"), Color("fff3c4"))
	# Town shop fronts and stall awnings (text on the building itself).
	for hd in t.houses:
		var bas := Basis(Vector3.UP, hd[1])
		var sz: Vector3 = hd[3]
		var fr: Vector3 = bas * Vector3(0, 0, -1)
		match hd[4]:
			"shop":
				var p: Vector3 = hd[0] + bas * Vector3(0, 0, -(sz.z / 2.0 + 0.06))
				add("shop_%s" % str(hd[0]), p, fr, "", "", sz.x * 0.6, 0.8, sz.y - 1.2, Color.WHITE, Color("263238"), true)
			"kiosk", "stall":
				var p2: Vector3 = hd[0] + bas * Vector3(0, 0, -sz.z * 0.5 - 0.02)
				add("food_%s" % str(hd[0]), p2, fr, "FOOD", "", sz.x * 0.85, 0.5, sz.y + 0.05, Color.WHITE, Color.WHITE, true)
