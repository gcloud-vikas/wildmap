# Sea, rivers and lakes share one water surface at sea level.
# The plane follows the camera so it always reaches the horizon.
extends MeshInstance3D

const SEA := -3.0
var follow: Node3D


func _ready() -> void:
	var pm := PlaneMesh.new()
	pm.size = Vector2(3000, 3000)
	pm.subdivide_width = 30
	pm.subdivide_depth = 30
	mesh = pm
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
varying vec3 wpos;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += sin(TIME * 1.3 + wpos.x * 0.12) * 0.06 + cos(TIME * 1.1 + wpos.z * 0.1) * 0.06;
}
uniform vec3 sky_col = vec3(0.55, 0.7, 0.85);
void fragment() {
	float w = sin(wpos.x * 0.35 + TIME * 1.5) * cos(wpos.z * 0.3 + TIME * 1.2);
	// Wavy normal (cheap): bends the highlights and the sky reflection.
	vec3 n = normalize(vec3(cos(wpos.x * 0.35 + TIME * 1.5) * 0.08, 1.0, sin(wpos.z * 0.3 + TIME * 1.2) * 0.08));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	// Fresnel: looking across the water you see the sky in it, looking down
	// you see into it.
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	vec3 deep = vec3(0.05, 0.22, 0.38) + w * 0.025;
	ALBEDO = mix(deep, sky_col, fres * 0.75);
	ROUGHNESS = 0.08;
	SPECULAR = 0.7;
	ALPHA = mix(0.8, 0.95, fres);
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	material_override = m
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	position.y = SEA


func set_sky(c: Color) -> void:
	(material_override as ShaderMaterial).set_shader_parameter("sky_col", Vector3(c.r, c.g, c.b))


func _process(_delta: float) -> void:
	if follow:
		var p := follow.global_position
		global_position = Vector3(snappedf(p.x, 50.0), SEA, snappedf(p.z, 50.0))
