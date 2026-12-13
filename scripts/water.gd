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
void fragment() {
	float w = sin(wpos.x * 0.35 + TIME * 1.5) * cos(wpos.z * 0.3 + TIME * 1.2);
	ALBEDO = vec3(0.06, 0.24, 0.42) + w * 0.025;
	ROUGHNESS = 0.12;
	SPECULAR = 0.6;
	ALPHA = 0.82;
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	material_override = m
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	position.y = SEA


func _process(_delta: float) -> void:
	if follow:
		var p := follow.global_position
		global_position = Vector3(snappedf(p.x, 50.0), SEA, snappedf(p.z, 50.0))
