# In-world advertising: billboards by the highways and landmarks, a big VI6
# Games mural on the mall, and movie posters outside the mall (and inside, by
# the Starlight Cinema). For now every ad is one of ours: VI6 Games, GameBox,
# the Playhouse and the island's own businesses.
#
# Ads are built only when you're near them (like the name boards), so they
# cost nothing far away. AD_SET is the "ad version": it goes up when the ads
# change (later, a one-time report can count views per ad set).
extends Node

const Logo = preload("res://scripts/logo.gd")
const Glow = preload("res://scripts/glow.gd")

const AD_SET := 1
const SHOW := 260.0

# [id, headline, small line, background, text colour, art]
# art: "dice" (the VI6 Games dice showing six), "gamebox", "film", "radio", "wave", "cup", "dumbbell", "boat", "cart"
const ADS := [
	["vi6", "GAMES", "Play more at the VI6 Games Playhouse · city centre", Color("311b92"), Color.WHITE, "dice"],
	["gamebox", "GAMEBOX", "One app, many games. No ads. By VI6 Games", Color("00897b"), Color.WHITE, "gamebox"],
	["cinema", "STARLIGHT CINEMA", "Now showing at Wildmap Mall", Color("1a237e"), Color("ffd54f"), "film"],
	["fm", "WILDMAP FM", "The island's sound. Tune in on your car radio", Color("e65100"), Color.WHITE, "radio"],
	["beach", "PARADISE BEACH", "Sun, sea and snacks. Follow the coast road", Color("0288d1"), Color("fff59d"), "wave"],
	["bean", "BEAN & BREW", "The island's best coffee. By the park", Color("5d4037"), Color("ffe0b2"), "cup"],
	["gym", "IRON GYM", "Get fit at Iron Gym in Wildmap Life. Join today", Color("263238"), Color("ff5252"), "dumbbell"],
	["marina", "ISLAND MARINA", "Jet skis and speedboats for rent", Color("01579b"), Color.WHITE, "boat"],
	["fresh", "FRESHMART", "Fresh food daily at Wildmap Mall", Color("2e7d32"), Color.WHITE, "cart"],
	["needleworks", "UNTITLED NEEDLEWORKS", "Handmade fashion. The store is by the park", Color("f3e9dc"), Color("3e2723"), "patch"],
	["playhouse", "GAMES PLAYHOUSE", "Arcade, bouncy castle, ball pit. Kids play free!", Color("7e57c2"), Color("ffca28"), "dice"],
]

var main
var spots: Array = []         # {pos, n, ad, kind: billboard|mural|poster|poster_in, w, h, node}
var _t := 0.0
var seen := {}                # ad id -> times it came into view (for the future view count)


func ad(id: String) -> Array:
	for a in ADS:
		if a[0] == id:
			return a
	return ADS[0]


func setup() -> void:
	var t = main.terrain
	var w = main.world
	var ch: float = w.city_half()
	# Billboards along the four highways, both ways, a little off the road.
	var k := 0
	for d in [Vector3(0, 0, -1), Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(-1, 0, 0)]:
		var side := Vector3(-d.z, 0, d.x)
		for dist in [140.0, 420.0, 900.0]:
			for sgn in [1.0, -1.0]:
				var p: Vector3 = d * (ch + dist + (30.0 if sgn < 0 else 0.0)) + side * sgn * (t.ROAD_W * 0.5 + 9.0)
				if t.is_water(p.x, p.z) or t.on_road(p.x, p.z):
					continue
				p.y = t.height(p.x, p.z)
				# Face the drivers coming towards it.
				var facing: Vector3 = d if sgn > 0 else -d
				spots.append({"pos": p, "n": facing, "ad": ADS[k % ADS.size()][0], "kind": "billboard", "w": 9.0, "h": 4.5, "node": null})
				k += 1
	# Near the landmarks: what's there.
	var L = main.landmarks
	if L != null:
		for pair in [[L.paradise, "beach", Vector3(-24, 0, -30)], [L.marina, "marina", Vector3(20, 0, -30)], [L.airport, "vi6", Vector3(-30, 0, -70)]]:
			var pl = pair[0]
			if pl == null:
				continue
			var b := Basis(Vector3.UP, pl.yaw)
			var p2: Vector3 = pl.pos + b * pair[2]
			if t.is_water(p2.x, p2.z):
				continue
			p2.y = t.height(p2.x, p2.z)
			spots.append({"pos": p2, "n": b * Vector3(0, 0, 1), "ad": pair[1], "kind": "billboard", "w": 9.0, "h": 4.5, "node": null})
		if L.playhouse != null:
			var pp: Vector3 = L.playhouse.pos
			spots.append({"pos": pp + Vector3(-20.5, 0, 12), "n": Vector3.LEFT, "ad": "playhouse", "kind": "billboard", "w": 7.0, "h": 3.5, "node": null})
	# The mall: a big VI6 mural on its side wall, movie posters by the entrance.
	for sf in w.shop_fronts:
		if sf.type == "boutique":
			var bf: Vector3 = sf.door - sf.normal * 1.6 - Vector3(0, 0.1, 0)
			spots.append({"pos": bf + sf.normal * 0.22 + Vector3(0, 6.0, 0), "n": sf.normal, "ad": "needleworks", "kind": "mural", "w": 12.0, "h": 4.2, "node": null})
		if sf.type != "mall":
			continue
		var n: Vector3 = sf.normal
		var lat := Vector3(n.z, 0, -n.x)
		var face: Vector3 = sf.door - n * 1.6 - Vector3(0, 0.1, 0)
		var c: Vector3 = face - n * 18.0
		spots.append({"pos": c + lat * 18.06 + Vector3(0, 2.0, 0), "n": lat, "ad": "vi6", "kind": "mural", "w": 16.0, "h": 9.0, "node": null})
		spots.append({"pos": c - lat * 18.06 + Vector3(0, 2.0, 0), "n": -lat, "ad": "needleworks", "kind": "mural", "w": 16.0, "h": 9.0, "node": null})
		spots.append({"pos": face + n * 0.14 + Vector3(0, 7.0, 0), "n": n, "ad": "gamebox", "kind": "mural", "w": 10.0, "h": 4.0, "node": null})
		var m := 0
		for sx in [-13.5, -16.5, 13.5, 16.5]:
			spots.append({"pos": face + n * 0.14 + lat * sx + Vector3(0, 0.6, 0), "n": n, "ad": "movie:%d" % (m % 3), "kind": "poster", "w": 2.4, "h": 3.4, "node": null})
			m += 1


func _process(delta: float) -> void:
	if main == null or main.player == null:
		return
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.5
	var pp: Vector3 = main.player.global_position
	var inside: bool = main.interiors.inside()
	for s in spots:
		var near: bool = not inside and Vector2(s.pos.x - pp.x, s.pos.z - pp.z).length() < SHOW
		var has: bool = s.node != null and is_instance_valid(s.node)
		if near and not has:
			s.node = _build(s)
			seen[s.ad] = int(seen.get(s.ad, 0)) + 1
		elif not near and has:
			s.node.queue_free()
			s.node = null


# ---------------------------------------------------------------- building

func _build(s: Dictionary) -> Node3D:
	var root := Node3D.new()
	add_child(root)
	root.global_transform = Transform3D(Basis.looking_at(-s.n, Vector3.UP), s.pos)
	var MB = preload("res://scripts/mesh_builder.gd")
	var mb = MB.new()
	var w: float = s.w
	var h: float = s.h
	var lift := 0.0
	if s.kind == "billboard":
		lift = 4.5
		for sx in [-w * 0.3, w * 0.3]:
			mb.add_box(Vector3(sx, lift / 2.0, -0.3), Vector3(0.35, lift + h * 0.5, 0.35), Color("546e7a"))
		mb.add_box(Vector3(0, lift - 0.2, 0.25), Vector3(w * 0.9, 0.12, 0.8), Color("455a64"))
		mb.add_box(Vector3(0, lift + h / 2.0, -0.12), Vector3(w + 0.3, h + 0.3, 0.2), Color("eceff1"))
	elif s.kind == "poster":
		mb.add_box(Vector3(0, h / 2.0, -0.04), Vector3(w + 0.16, h + 0.16, 0.06), Color("212121"))
	var cy: float = lift + h / 2.0
	if String(s.ad).begins_with("movie:"):
		_movie_art(root, mb, int(String(s.ad).substr(6)), w, h, cy)
	else:
		_ad_art(root, mb, ad(s.ad), w, h, cy, s.kind == "mural")
	var mi := MeshInstance3D.new()
	mi.mesh = mb.build(MB.vc_material())
	root.add_child(mi)
	if s.kind == "billboard":
		# Little lamps along the top that light up at night.
		var lm = MB.new()
		for lx in [-w * 0.3, 0.0, w * 0.3]:
			lm.add_box(Vector3(lx, lift + h + 0.35, 0.35), Vector3(0.5, 0.15, 0.3), Color.WHITE)
		var lmi := MeshInstance3D.new()
		lmi.mesh = lm.build(Glow.lamp())
		lmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(lmi)
	return root


func _text(root: Node3D, text: String, pos: Vector3, height: float, max_w: float, col: Color) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = 64
	l.outline_size = 8
	l.outline_modulate = Color(0, 0, 0, 0.5)
	l.modulate = col
	l.pixel_size = minf(height / 64.0, max_w / (maxf(1.0, text.length()) * 0.6 * 64.0))
	l.double_sided = false
	l.shaded = false
	l.position = pos
	root.add_child(l)


func _ad_art(root: Node3D, mb, a: Array, w: float, h: float, cy: float, mural: bool) -> void:
	var bg: Color = a[3]
	var fg: Color = a[4]
	mb.add_box(Vector3(0, cy, 0), Vector3(w, h, 0.06 if mural else 0.1), bg)
	# A lighter band along the bottom for the small line.
	mb.add_box(Vector3(0, cy - h * 0.36, 0.04), Vector3(w, h * 0.22, 0.04), bg.lightened(0.18))
	var art_x := -w * 0.32
	if String(a[0]) in ["vi6", "playhouse"]:
		# The real VI6 Games logo picture (never redrawn), PLAYHOUSE under it.
		var play: bool = String(a[0]) == "playhouse"
		var lg := Logo.quad(Logo.VI, h * (0.3 if play else 0.36), w * 0.86)
		lg.position = Vector3(0, cy + h * (0.2 if play else 0.12), 0.09)
		root.add_child(lg)
		if play:
			_text(root, "PLAYHOUSE", Vector3(0, cy - h * 0.06, 0.1), h * 0.16, w * 0.6, fg)
	elif String(a[5]) == "patch":
		# Untitled Needleworks: Vikas's artwork exactly (patch + wordmark).
		var q := Logo.quad(Logo.UN, h * 0.66, w * 0.9)
		q.position = Vector3(0, cy + h * 0.13, 0.09)
		root.add_child(q)
	else:
		_art(mb, String(a[5]), Vector3(art_x, cy + h * 0.1, 0.08), minf(h * 0.55, w * 0.3))
		_text(root, a[1], Vector3(w * 0.14, cy + h * 0.12, 0.1), h * 0.3, w * 0.6, fg)
	_text(root, a[2], Vector3(0, cy - h * 0.36, 0.08), h * 0.12, w * 0.92, Color.WHITE)
	if String(a[0]) in ["vi6", "playhouse", "gamebox"]:
		# © VI [dice] Games, small in the corner: the approved mark picture.
		var cm := Logo.quad(Logo.VI_C, h * 0.07, w * 0.22)
		cm.position = Vector3(w * 0.36, cy + h * 0.41, 0.1)
		root.add_child(cm)


# Simple, bold pictures made of boxes.
func _art(mb, kind: String, c: Vector3, s: float) -> void:
	match kind:
		"dice":
			mb.add_box(c, Vector3(s, s, 0.1), Color("fafafa"))
			for dx in [-0.25, 0.25]:
				for dy in [-0.3, 0.0, 0.3]:
					mb.add_box(c + Vector3(dx * s, dy * s, 0.06), Vector3(s * 0.17, s * 0.17, 0.04), Color("1a1a1a"))
		"gamebox":
			mb.add_box(c, Vector3(s * 1.1, s * 0.8, 0.1), Color("263238"))
			mb.add_box(c + Vector3(0, 0, 0.06), Vector3(s * 0.8, s * 0.55, 0.04), Color("4dd0e1"))
			mb.add_box(c + Vector3(-s * 0.2, 0, 0.09), Vector3(s * 0.2, s * 0.06, 0.03), Color("ffca28"))
			mb.add_box(c + Vector3(-s * 0.2, 0, 0.09), Vector3(s * 0.06, s * 0.2, 0.03), Color("ffca28"))
			mb.add_box(c + Vector3(s * 0.2, s * 0.05, 0.09), Vector3(s * 0.1, s * 0.1, 0.03), Color("ef5350"))
			mb.add_box(c + Vector3(s * 0.28, -s * 0.05, 0.09), Vector3(s * 0.1, s * 0.1, 0.03), Color("66bb6a"))
		"film":
			mb.add_box(c, Vector3(s, s * 0.7, 0.1), Color("212121"))
			for i in 4:
				mb.add_box(c + Vector3(-s * 0.36 + i * s * 0.24, s * 0.28, 0.06), Vector3(s * 0.12, s * 0.08, 0.03), Color("fafafa"))
				mb.add_box(c + Vector3(-s * 0.36 + i * s * 0.24, -s * 0.28, 0.06), Vector3(s * 0.12, s * 0.08, 0.03), Color("fafafa"))
			mb.add_box(c + Vector3(0, 0, 0.06), Vector3(s * 0.8, s * 0.4, 0.03), Color("ffd54f"))
		"radio":
			mb.add_box(c, Vector3(s, s * 0.6, 0.1), Color("3e2723"))
			mb.add_box(c + Vector3(-s * 0.2, 0, 0.06), Vector3(s * 0.4, s * 0.4, 0.03), Color("bcaaa4"))
			mb.add_box(c + Vector3(s * 0.25, s * 0.1, 0.06), Vector3(s * 0.25, s * 0.08, 0.03), Color("ffcc80"))
			mb.add_box(c + Vector3(s * 0.2, s * 0.5, 0), Vector3(s * 0.03, s * 0.5, 0.03), Color("9e9e9e"))
		"wave":
			mb.add_box(c + Vector3(0, s * 0.3, 0), Vector3(s * 0.45, s * 0.45, 0.1), Color("ffeb3b"))
			for i in 3:
				mb.add_box(c + Vector3((i - 1) * s * 0.3, -s * 0.15 - (i % 2) * s * 0.06, 0.04), Vector3(s * 0.32, s * 0.1, 0.05), Color("e1f5fe"))
		"cup":
			mb.add_box(c, Vector3(s * 0.5, s * 0.6, 0.1), Color("fafafa"))
			mb.add_box(c + Vector3(s * 0.33, 0, 0), Vector3(s * 0.15, s * 0.3, 0.1), Color("fafafa"))
			mb.add_box(c + Vector3(0, s * 0.25, 0.06), Vector3(s * 0.45, s * 0.08, 0.03), Color("6d4c41"))
		"dumbbell":
			mb.add_box(c, Vector3(s * 0.8, s * 0.1, 0.1), Color("9e9e9e"))
			for dx in [-0.4, 0.4]:
				mb.add_box(c + Vector3(dx * s, 0, 0), Vector3(s * 0.15, s * 0.45, 0.14), Color("212121"))
		"boat":
			mb.add_box(c + Vector3(0, -s * 0.15, 0), Vector3(s, s * 0.2, 0.1), Color("fafafa"))
			mb.add_box(c + Vector3(-s * 0.1, s * 0.05, 0), Vector3(s * 0.4, s * 0.2, 0.1), Color("29b6f6"))
			mb.add_box(c + Vector3(0, -s * 0.35, 0.03), Vector3(s * 1.2, s * 0.08, 0.06), Color("81d4fa"))
		"cart":
			mb.add_box(c, Vector3(s * 0.7, s * 0.45, 0.1), Color("fafafa"))
			for wx in [-0.22, 0.22]:
				mb.add_box(c + Vector3(wx * s, -s * 0.35, 0), Vector3(s * 0.14, s * 0.14, 0.1), Color("212121"))
			mb.add_box(c + Vector3(0, s * 0.05, 0.06), Vector3(s * 0.5, s * 0.25, 0.03), Color("66bb6a"))


# A movie poster: "NOW SHOWING", a picture and the title.
func _movie_art(root: Node3D, mb, i: int, w: float, h: float, cy: float) -> void:
	var mv: Array = main.interiors.MOVIES[i % main.interiors.MOVIES.size()]
	var col: Color = mv[2]
	mb.add_box(Vector3(0, cy, 0), Vector3(w, h, 0.05), col.darkened(0.55))
	mb.add_box(Vector3(0, cy + h * 0.08, 0.03), Vector3(w * 0.86, h * 0.48, 0.02), col.darkened(0.2))
	var c := Vector3(0, cy + h * 0.08, 0.05)
	var s := w * 0.6
	match i % 3:
		0:   # Neon Highway: a car on a road with neon stripes
			mb.add_box(c + Vector3(0, -s * 0.3, 0), Vector3(s * 1.2, s * 0.08, 0.02), Color("212121"))
			mb.add_box(c + Vector3(0, -s * 0.12, 0.01), Vector3(s * 0.7, s * 0.22, 0.02), Color("ff4081"))
			mb.add_box(c + Vector3(0, s * 0.04, 0.01), Vector3(s * 0.4, s * 0.14, 0.02), Color("1a1a1a"))
			for k in 3:
				mb.add_box(c + Vector3(-s * 0.4 + k * s * 0.4, s * 0.3, 0.01), Vector3(s * 0.25, s * 0.04, 0.02), Color("18ffff"))
		1:   # The Frozen Peak: a mountain with snow
			mb.add_box(c + Vector3(0, -s * 0.1, 0), Vector3(s * 0.9, s * 0.4, 0.02), Color("90a4ae"))
			mb.add_box(c + Vector3(0, s * 0.15, 0.01), Vector3(s * 0.5, s * 0.2, 0.02), Color("b0bec5"))
			mb.add_box(c + Vector3(0, s * 0.3, 0.02), Vector3(s * 0.22, s * 0.12, 0.02), Color("fafafa"))
		_:   # Pirates of Saltwater Cove: a ship on the waves
			mb.add_box(c + Vector3(0, -s * 0.15, 0), Vector3(s * 0.8, s * 0.18, 0.02), Color("6d4c41"))
			mb.add_box(c + Vector3(0, s * 0.12, 0.01), Vector3(s * 0.05, s * 0.4, 0.02), Color("4e342e"))
			mb.add_box(c + Vector3(s * 0.12, s * 0.15, 0.01), Vector3(s * 0.25, s * 0.25, 0.02), Color("fafafa"))
			mb.add_box(c + Vector3(0, -s * 0.32, 0.01), Vector3(s * 1.1, s * 0.07, 0.02), Color("0288d1"))
	_text(root, "NOW SHOWING", Vector3(0, cy + h * 0.42, 0.06), h * 0.06, w * 0.8, Color("ffd54f"))
	_text(root, mv[0], Vector3(0, cy - h * 0.25, 0.06), h * 0.09, w * 0.9, Color.WHITE)
	_text(root, mv[1], Vector3(0, cy - h * 0.36, 0.06), h * 0.045, w * 0.9, Color(1, 1, 1, 0.85))
	_text(root, "STARLIGHT CINEMA · WILDMAP MALL", Vector3(0, cy - h * 0.45, 0.06), h * 0.035, w * 0.9, Color("ffd54f"))
