# Tattoos: the designs (pictures in tattoos/, drawn by
# tools/tattoos/make_tattoos.py), the inks, the places on the body, prices.
# A look carries "tattoos": {spot id: [design id, ink index]}. Each one is a
# small picture on the skin that only shows where the skin is bare.

const DESIGNS := [
	["rose", "Rose"], ["heart", "Heart"], ["star", "Star"], ["anchor", "Anchor"],
	["butterfly", "Butterfly"], ["moon", "Moon & stars"], ["tribal", "Tribal waves"],
	["infinity", "Infinity"], ["lotus", "Lotus"], ["feather", "Feather"], ["wave", "Ocean wave"],
	["paw", "Paw print"], ["compass", "Compass"], ["lightning", "Lightning"], ["sun", "Sun"],
	["music", "Music notes"], ["crown", "Crown"], ["dice", "Lucky six"], ["script", "Love (script)"],
]

const INKS := [["Black", Color("17171f")], ["Navy", Color("1a2a6c")], ["Red", Color("a31515")],
	["Green", Color("1b5e20")], ["Purple", Color("4a148c")], ["Teal", Color("00695c")]]

# id, name, bone, skin zone it needs bare, size (m), price
const SPOTS := [
	["ua_r", "Right upper arm", "ua_r", "ua", 0.125, 90],
	["ua_l", "Left upper arm", "ua_l", "ua", 0.125, 90],
	["fa_r", "Right forearm", "la_r", "fa", 0.1, 70],
	["fa_l", "Left forearm", "la_l", "fa", 0.1, 70],
	["wrist_r", "Right wrist", "la_r", "wrist", 0.065, 40],
	["hand_l", "Back of left hand", "la_l", "hand", 0.07, 45],
	["nape", "Back of the neck", "chest", "nape", 0.085, 60],
	["back", "Shoulder blade", "chest", "back", 0.16, 120],
	["collar", "Collarbone", "chest", "collar", 0.08, 55],
	["calf_r", "Right calf", "sh_r", "calf", 0.13, 90],
	["calf_l", "Left calf", "sh_l", "calf", 0.13, 90],
	["ankle_r", "Right ankle", "sh_r", "ankle", 0.065, 40],
]

const REMOVE_PRICE := 60

# What each Needleworks piece covers.
const GARMENT_COVERS := {
	"f_halter_dress": ["collar"], "f_plunge_dress": [], "f_kurti": ["ua", "back", "collar"],
	"f_crop_shirt": ["ua", "back", "collar"], "f_crop_hoodie": ["ua", "fa", "wrist", "back", "collar", "nape"],
	"f_crop_sweater": ["ua", "fa", "wrist", "back", "collar"], "f_jeans": ["calf", "ankle"],
	"f_cargo_jeans": ["calf", "ankle"], "f_sneakers": ["ankle"], "f_bangles": ["wrist"],
	"m_hoodie": ["ua", "fa", "wrist", "back", "collar", "nape"], "m_polo": ["ua", "back", "collar"],
	"m_camp_shirt": ["ua", "back"], "m_henley": ["ua", "fa", "wrist", "back", "collar"],
	"m_knit_vest": ["back", "collar"], "m_tuxedo": ["ua", "fa", "wrist", "back", "collar", "nape", "calf", "ankle"],
	"m_jeans": ["calf", "ankle"], "m_cargo_jeans": ["calf", "ankle"], "m_linen_trousers": ["calf", "ankle"],
	"m_sneakers": ["ankle"], "m_bracelet": [], "f_string_bikini": [], "m_swim_briefs": [], "m_chain": [], "f_necklace": [], "f_denim_shorts": [],
	"f_cap": [], "m_cap": [],
	"f_wrap_top": [], "f_rib_bralette": [], "f_denim_jacket": ["ua", "fa", "wrist", "back", "collar"],
	"f_satin_set": [], "f_stick_set": [], "f_maxi_skirt": ["calf", "ankle"], "f_pleated_skirt": [], "f_sarong": ["calf"],
	"f_tiered_pants": ["calf", "ankle"], "f_bike_shorts": [], "m_tee": ["ua", "back", "collar"],
	"m_denim_jacket": ["ua", "fa", "wrist", "back", "collar"], "m_lounge_set": ["ua", "back", "collar"], "m_shorts": [],
	"f_glasses": [], "f_earrings": [], "f_pendant": [], "f_backpack": ["back"],
	"m_glasses": [], "m_earrings": [], "m_chunky_chain": [], "m_backpack": ["back"],
}

static var _mats := {}


static func spot(id: String) -> Array:
	for s in SPOTS:
		if s[0] == id:
			return s
	return []


static func design_name(id: String) -> String:
	for d in DESIGNS:
		if d[0] == id:
			return d[1]
	return id


static func design_index(id: String) -> int:
	for i in DESIGNS.size():
		if DESIGNS[i][0] == id:
			return i
	return 0


# The tattoos a look shows (older saves: the old "arm tattoo" switch becomes
# tribal waves on the right upper arm).
static func of(look: Dictionary) -> Dictionary:
	var t: Dictionary = look.get("tattoos", {})
	if t.is_empty() and look.get("acc", {}).get("tattoo", false):
		return {"ua_r": ["tribal", 0]}
	return t


# Where on the bone a spot sits and which way it faces, from the body sizes.
static func place(id: String, dims: Dictionary) -> Array:
	var ua: float = dims.get("ua", 0.075) + 0.004
	var fa: float = dims.get("fa", 0.06) + 0.004
	var cd: float = dims.get("chest_d", 0.14) + 0.004
	var sd: float = dims.get("shin_d", 0.085) + 0.004
	var sw: float = dims.get("shin_w", 0.075) + 0.004
	match id:
		"ua_r": return [Vector3(ua, -0.15, 0), PI * 0.5]
		"ua_l": return [Vector3(-ua, -0.15, 0), -PI * 0.5]
		"fa_r": return [Vector3(fa, -0.12, 0), PI * 0.5]
		"fa_l": return [Vector3(-fa, -0.12, 0), -PI * 0.5]
		"wrist_r": return [Vector3(0, -0.235, -fa), PI]
		"hand_l": return [Vector3(-0.059, -0.31, -0.01), -PI * 0.5]
		"nape": return [Vector3(0, 0.285, cd), 0.0]
		"back": return [Vector3(0.1, 0.16, cd), 0.0]
		"collar": return [Vector3(-0.1, 0.285, -cd), PI]
		"calf_r", "calf_l": return [Vector3(0, -0.17, sd), 0.0]
		"ankle_r": return [Vector3(sw, -0.35, 0), PI * 0.5]
	return [Vector3.ZERO, 0.0]


# The ink, cut by the mask: only where the skin under it is bare (a strap or
# a band over part of a tattoo hides just that part).
const SHADER := """
shader_type spatial;
render_mode cull_back;
uniform sampler2D design : source_color, filter_linear_mipmap;
uniform sampler2D mask : filter_nearest;
uniform vec4 ink : source_color;
void fragment() {
	vec4 d = texture(design, UV);
	float m = texture(mask, UV).r;
	if (d.a * m < 0.4) {
		discard;
	}
	ALBEDO = ink.rgb * d.rgb;
	ROUGHNESS = 0.8;
}
"""
static var _shader: Shader = null
static var _mask_tex := {}


static func material(design: String, ink: int, mask: PackedByteArray = PackedByteArray(), n := 0) -> Material:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	var m := ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter("design", load("res://tattoos/%s.png" % design))
	m.set_shader_parameter("ink", INKS[clampi(ink, 0, INKS.size() - 1)][1])
	var key := mask.hex_encode() if not mask.is_empty() else "full"
	if not _mask_tex.has(key):
		var img: Image
		if mask.is_empty():
			img = Image.create(1, 1, false, Image.FORMAT_L8)
			img.fill(Color.WHITE)
		else:
			img = Image.create_from_data(n, n, false, Image.FORMAT_L8, mask)
		if _mask_tex.size() > 300:
			_mask_tex.clear()
		_mask_tex[key] = ImageTexture.create_from_image(img)
	m.set_shader_parameter("mask", _mask_tex[key])
	return m