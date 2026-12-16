# The real brand logos as flat pictures, so they look exactly like the artwork
# everywhere in the game (billboards, signs, posters). Never redraw a logo with
# boxes or text: use these.
#   VI     branding/vi_games_logo.png  white "VI [dice] Games" (tools/branding/vi_logo.py)
#   VI_C   branding/copyright.png      white "(c) VI [dice] Games" (tools/branding/mark.py)
#   UN     branding/un_logo.png        Untitled Needleworks patch + wordmark (Vikas's artwork)
#   UN_PATCH branding/un_patch.jpg     the leather patch alone
extends RefCounted

const VI := "res://branding/vi_games_logo.png"
const VI_C := "res://branding/copyright.png"
const UN := "res://branding/un_logo.png"
const UN_PATCH := "res://branding/un_patch.jpg"

static var _mats := {}


static func material(path: String) -> StandardMaterial3D:
	if _mats.has(path):
		return _mats[path]
	var m := StandardMaterial3D.new()
	var tex: Texture2D = load(path)
	m.albedo_texture = tex
	if path != UN_PATCH:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.4
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_mats[path] = m
	return m


# A quad facing +Z, `height` tall, as wide as the picture's own shape (never
# stretched). If max_w > 0 it is shrunk to fit that width.
static func quad(path: String, height: float, max_w := 0.0, tint := Color.WHITE) -> MeshInstance3D:
	var mat := material(path)
	var tex: Texture2D = mat.albedo_texture
	var aspect := 1.0
	if tex != null:
		aspect = float(tex.get_width()) / float(tex.get_height())
	var h := height
	if max_w > 0.0 and h * aspect > max_w:
		h = max_w / aspect
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(h * aspect, h)
	q.mesh = qm
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if tint != Color.WHITE:
		var m2: StandardMaterial3D = mat.duplicate()
		m2.albedo_color = tint
		q.material_override = m2
	else:
		q.material_override = mat
	return q
