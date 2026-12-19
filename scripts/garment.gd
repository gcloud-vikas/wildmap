# Untitled Needleworks clothes made from Vikas's drawings (tools/fashion/fashion_import.py
# makes fashion/<id>.bin + .png). Each piece is one small skinned mesh worn over the
# body; its texture is the drawing itself, so it looks exactly like the design.
# Colours: a hue shift (or a colour wash for white/grey/black pieces) in the shader,
# so the pattern, stitching and shading stay as drawn.
extends RefCounted

const BONES := ["hips", "spine", "chest", "head", "ua_l", "la_l", "ua_r", "la_r", "th_l", "sh_l", "ft_l", "th_r", "sh_r", "ft_r"]

# Colour choices for every piece: [name, hue (0-1, -1 = keep), saturation, value x, lift to white]
const COLOURS := [
	["Original", -1.0, 1.0, 1.0, 0.0],
	["Red", 0.0, 0.78, 1.0, 0.0],
	["Rose", 0.94, 0.45, 1.05, 0.0],
	["Orange", 0.07, 0.8, 1.0, 0.0],
	["Mustard", 0.12, 0.72, 1.0, 0.0],
	["Olive", 0.2, 0.5, 0.85, 0.0],
	["Green", 0.36, 0.6, 0.9, 0.0],
	["Teal", 0.5, 0.6, 0.9, 0.0],
	["Sky blue", 0.56, 0.5, 1.05, 0.0],
	["Navy", 0.62, 0.7, 0.55, 0.0],
	["Purple", 0.76, 0.55, 0.9, 0.0],
	["Black", -2.0, 0.0, 0.28, 0.0],
	["White", -2.0, 0.04, 1.0, 0.75],
	["Beige", 0.09, 0.25, 1.0, 0.25],
]

const SHADER := """
shader_type spatial;
render_mode cull_back, depth_draw_opaque;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
uniform float hue = -1.0;      // -1 keep, -2 grey (black / white), else target hue
uniform float base_hue = -1.0; // the piece's own main hue, -1 = it's white/grey/black
uniform float sat = 1.0;
uniform float vmul = 1.0;
uniform float lift = 0.0;
uniform float clip_y = 99.0;   // bottoms under a long top: nothing above this (rest height)
uniform float bias = 0.0;      // layer: drawn this many metres "in front" (jewellery over tops...)

void vertex() {
	if (bias > 0.0) {
		vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
		v.xyz -= normalize(v.xyz) * bias;
		POSITION = PROJECTION_MATRIX * v;
	}
}

vec3 rgb2hsv(vec3 c) {
	vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	float e = 1.0e-10;
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + e)), d / (q.x + e), q.x);
}

vec3 hsv2rgb(vec3 c) {
	vec3 p = abs(fract(c.xxx + vec3(1.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0);
	return c.z * mix(vec3(1.0), clamp(p - 1.0, 0.0, 1.0), c.y);
}

void fragment() {
	vec4 c = texture(tex, UV);
	// UV.v is the sheet height, i.e. the rest-pose height on the body.
	if (c.a < 0.5 || 2.1 - 2.2 * UV.y > clip_y) {
		discard;
	}
	vec3 col = c.rgb;
	if (hue > -1.5 && hue >= 0.0) {
		vec3 h = rgb2hsv(col);
		if (base_hue >= 0.0) {
			// Colourful piece: turn the whole palette, so patterns keep their contrast.
			h.x = fract(h.x + hue - base_hue);
			h.y = clamp(h.y * (0.4 + sat), 0.0, 1.0);
		} else {
			// White / grey / black piece: wash it with the colour, keep the shading.
			h.x = hue;
			h.y = sat;
		}
		h.z = clamp(h.z * vmul, 0.0, 1.0);
		col = hsv2rgb(h);
	} else if (hue < -1.5) {
		vec3 h = rgb2hsv(col);
		h.y *= sat;
		h.z = mix(h.z * vmul, 1.0, lift);
		col = hsv2rgb(h);
	}
	ALBEDO = col;
	ROUGHNESS = 0.85;
}
"""

static var _meta = null
static var _meshes := {}
static var _shader: Shader
static var _mats := {}


static func meta() -> Dictionary:
	if _meta == null:
		_meta = {}
		var f := FileAccess.open("res://fashion/meta.json", FileAccess.READ)
		if f != null:
			var d = JSON.parse_string(f.get_as_text())
			if d is Dictionary:
				_meta = d
	return _meta


static func exists(id: String) -> bool:
	return meta().has(id)


# The mesh for one piece, built from fashion/<id>.bin. `w` = the body's width.
static func mesh(id: String, w := 1.0) -> ArrayMesh:
	var key := "%s:%.2f" % [id, w]
	if _meshes.has(key):
		return _meshes[key]
	var f := FileAccess.open("res://fashion/%s.bin" % id, FileAccess.READ)
	if f == null:
		return null
	if f.get_buffer(4).get_string_from_ascii() != "WMG1":
		return null
	var nv := f.get_32()
	var ni := f.get_32()
	var pos := PackedVector3Array()
	var nor := PackedVector3Array()
	var uv := PackedVector2Array()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	pos.resize(nv)
	nor.resize(nv)
	uv.resize(nv)
	bones.resize(nv * 4)
	weights.resize(nv * 4)
	for i in nv:
		pos[i] = Vector3(f.get_float() * w, f.get_float(), f.get_float())
		nor[i] = Vector3(f.get_float(), f.get_float(), f.get_float())
		uv[i] = Vector2(f.get_float(), f.get_float())
		var b := f.get_8()
		f.get_buffer(3)
		bones[i * 4] = b
		weights[i * 4] = 1.0
	var idx := PackedInt32Array()
	idx.resize(ni)
	for i in ni:
		idx[i] = f.get_32()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pos
	arr[Mesh.ARRAY_NORMAL] = nor
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_BONES] = bones
	arr[Mesh.ARRAY_WEIGHTS] = weights
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_meshes[key] = m
	return m


# Layers, inside to outside, so any combination wears cleanly.
const BIAS := {"shoes": 0.0, "bottom": 0.004, "top": 0.010, "dress": 0.010, "outfit": 0.010, "hat": 0.012, "neck": 0.02, "wrist": 0.022}


static func material(id: String, colour := 0, clip := 99.0) -> ShaderMaterial:
	var key := "%s:%d:%.2f" % [id, colour, clip]
	if _mats.has(key):
		return _mats[key]
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	var m := ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter("tex", load("res://fashion/%s.png" % id))
	var c: Array = COLOURS[clampi(colour, 0, COLOURS.size() - 1)]
	var md: Dictionary = meta().get(id, {})
	m.set_shader_parameter("hue", c[1])
	m.set_shader_parameter("base_hue", float(md.get("hue", -1.0)))
	m.set_shader_parameter("sat", c[2])
	m.set_shader_parameter("vmul", c[3])
	m.set_shader_parameter("lift", c[4])
	m.set_shader_parameter("clip_y", clip)
	m.set_shader_parameter("bias", float(BIAS.get(String(md.get("slot", "")), 0.0)))
	_mats[key] = m
	return m


# The shader's colour change, for one colour (the under-layer has to match).
static func tint(c: Color, id: String, colour: int) -> Color:
	var cc: Array = COLOURS[clampi(colour, 0, COLOURS.size() - 1)]
	var base_hue := float(meta().get(id, {}).get("hue", -1.0))
	var h := c.h
	var s := c.s
	var v := c.v
	if cc[1] >= 0.0:
		if base_hue >= 0.0:
			h = fposmod(h + cc[1] - base_hue, 1.0)
			s = clampf(s * (0.4 + cc[2]), 0.0, 1.0)
		else:
			h = cc[1]
			s = cc[2]
		v = clampf(v * cc[3], 0.0, 1.0)
	elif cc[1] < -1.5:
		s *= cc[2]
		v = lerpf(v * cc[3], 1.0, cc[4])
	return Color.from_hsv(h, s, v)


# Where the small leather patch goes on this piece (rest space), or [].
static func slot(id: String) -> String:
	return String(meta().get(id, {}).get("slot", ""))


# For a bottom worn under these pieces: cut it just above the lowest top hem.
static func clip_for(id: String, worn: Array) -> float:
	if slot(id) != "bottom":
		return 99.0
	var c := 99.0
	for p in worn:
		var pid := String(p[0])
		if slot(pid) in ["top", "outfit"]:
			var hem := float(meta().get(pid, {}).get("hem", -1.0))
			if hem > 0.0:
				c = minf(c, hem + 0.03)
	return c


static func logo(id: String) -> Array:
	var l = meta().get(id, {}).get("logo", null)
	return l if l is Array else []


# The body under Needleworks pieces: whatever a piece covers is set to plain skin
# (a skin-coloured base layer), so open backs, necklines and short sleeves show
# skin, never the old outfit poking through.
static func base_look(look: Dictionary) -> Dictionary:
	var g: Array = look.get("garments", [])
	if g.is_empty():
		return look
	var slots := {}
	for p in g:
		var s: String = meta().get(String(p[0]), {}).get("slot", "")
		match s:
			"dress":
				slots["top"] = true
				slots["bottom"] = true
			"outfit":
				slots["top"] = true
				slots["bottom"] = true
				slots["shoes"] = true
			_:
				slots[s] = true
	var l := look.duplicate()
	var skin: Color = look.get("skin", Color("d9a77e"))
	if slots.has("top"):
		# A plain skin-toned tank under the piece. Never the bikini (top 9): for
		# women that also turns the hips and legs into the swimsuit, so a top
		# worn with your own trousers looked like nothing below the waist.
		l["top"] = 6
		l["shirt"] = skin
		l["print"] = 0
		l["brand"] = ""
		l["pattern"] = 0
	if slots.has("bottom"):
		l["bottom"] = 5
		l["pants"] = skin
		l["belt"] = 0
		l["brand"] = ""
	# Closed tops / long trousers: the body under them takes the cloth's colour.
	for p in g:
		var b: Dictionary = meta().get(String(p[0]), {}).get("base", {})
		var col := int(p[1]) if p.size() > 1 else 0
		if b.has("top"):
			l["top"] = int(b.top)
			l["shirt"] = tint(Color(String(b.top_col)), String(p[0]), col)
		if b.has("bottom"):
			l["bottom"] = int(b.bottom)
			l["pants"] = tint(Color(String(b.bottom_col)), String(p[0]), col)
	if slots.has("shoes"):
		# Under the shoe piece, a plain shoe in its main colour (not skin), so
		# no bare foot shows through a gap in the canvas.
		l["shoe"] = 0
		l["shoes"] = Color("ececec")
		for p in g:
			if slot(String(p[0])) in ["shoes", "outfit"]:
				var sc: String = meta().get(String(p[0]), {}).get("base", {}).get("shoes_col", "ececec")
				l["shoes"] = tint(Color(sc), String(p[0]), int(p[1]) if p.size() > 1 else 0)
	if slots.has("hat"):
		l["hat"] = 0
	return l
