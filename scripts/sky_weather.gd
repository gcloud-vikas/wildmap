# Day/night cycle and weather. One in-game hour = one real minute.
extends Node

var main
var hour := 13.0
var weather := "clear"        # clear | rain | fog
var shadows_allowed := true
var env: Environment
var sun: DirectionalLight3D
var sky_mat: ProceduralSkyMaterial
var _rain: CPUParticles3D


func setup(parent: Node3D) -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky_mat = ProceduralSkyMaterial.new()
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_sky_affect = 0.3
	# A touch richer colour (the low-poly look): mild saturation and contrast.
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.05
	env.adjustment_contrast = 1.04
	sky_mat.sky_curve = 0.11
	sky_mat.sun_angle_max = 18.0
	var we := WorldEnvironment.new()
	we.environment = env
	parent.add_child(we)

	sun = DirectionalLight3D.new()
	sun.shadow_enabled = shadows_allowed
	sun.directional_shadow_max_distance = 70.0
	# Softer, lighter shadows (bright day light, like the reference look).
	sun.shadow_opacity = 0.78
	sun.shadow_blur = 1.4
	parent.add_child(sun)
	_build_clouds(parent)

	_rain = CPUParticles3D.new()
	_rain.amount = 900
	_rain.lifetime = 0.9
	_rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_rain.emission_box_extents = Vector3(22, 1, 22)
	_rain.direction = Vector3(0.05, -1, 0)
	_rain.spread = 2.0
	_rain.initial_velocity_min = 22.0
	_rain.initial_velocity_max = 26.0
	_rain.gravity = Vector3(0, -10, 0)
	var q := QuadMesh.new()
	q.size = Vector2(0.03, 0.7)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.75, 0.82, 0.95, 0.45)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	q.material = m
	_rain.mesh = q
	_rain.emitting = false
	parent.add_child(_rain)
	_apply()


var day := 1          # in-game day counter (time only moves forward)


# Per-area air: horizon tint (rgb) and haze multiplier (w).
const AREA_AIR := {
	"default": Vector4(0.74, 0.83, 0.9, 1.0),
	"city": Vector4(0.78, 0.82, 0.86, 1.3),
	"snow": Vector4(0.8, 0.87, 0.97, 1.25),
	"desert": Vector4(0.93, 0.8, 0.6, 1.6),
	"dry": Vector4(0.88, 0.82, 0.68, 1.2),
	"forest": Vector4(0.62, 0.78, 0.66, 1.5),
	"coast": Vector4(0.7, 0.86, 0.95, 0.8),
}
var _area_t := 0.0
var _area_want := Vector4(0.74, 0.83, 0.9, 1.0)
var _area_cur := Vector4(0.74, 0.83, 0.9, 1.0)


func set_hour(h: float) -> void:
	var nh := fposmod(h, 24.0)
	if nh < hour - 0.01:
		day += 1
	hour = nh
	_apply()


func set_weather(w: String) -> void:
	weather = w
	_apply()


func is_night() -> bool:
	return hour < 6.0 or hour > 19.5


func _process(delta: float) -> void:
	var nh := hour + delta / 60.0
	if nh >= 24.0:
		day += 1
	hour = fposmod(nh, 24.0)
	_apply()
	if main and main.cam_rig:
		_rain.global_position = main.cam_rig.global_position + Vector3.UP * 14.0
		_move_clouds(delta)


func _apply() -> void:
	# Sun angle: rises at 6, highest at 13, sets at 20.
	var day := clampf(sin((hour - 6.0) / 14.0 * PI), -1.0, 1.0)
	var light := clampf(day * 1.4, 0.0, 1.0)
	var dusk := clampf(1.0 - absf(day) * 3.0, 0.0, 1.0) if day > -0.2 else 0.0
	var elev := deg_to_rad(lerpf(8.0, 62.0, maxf(day, 0.0)))
	sun.rotation = Vector3(-elev, deg_to_rad(-38.0 + (hour - 13.0) * 12.0), 0)
	# At night the same light acts as a dim blue moon.
	sun.light_energy = maxf(1.22 * light, 0.45 * (1.0 - light))
	sun.light_color = Color(1.0, 0.95, 0.86).lerp(Color(1.0, 0.6, 0.35), dusk).lerp(Color(0.55, 0.65, 1.0), 1.0 - light)
	if light < 0.05:
		sun.rotation = Vector3(-deg_to_rad(45.0), deg_to_rad(30.0), 0)
	sun.shadow_enabled = shadows_allowed
	var day_top := Color("3f8fe0")
	var day_hor := Color("cfe7f6")
	var night_top := Color("0b1226")
	var night_hor := Color("2e3c58")
	var top := night_top.lerp(day_top, light).lerp(Color("5b4a8e"), dusk * 0.45)
	var hor := night_hor.lerp(day_hor, light).lerp(Color("ff7d45"), dusk * 0.8)
	# Each area has its own air: crisp snow, hazy desert, deep green forest.
	_area_t -= get_process_delta_time()
	if _area_t <= 0.0 and main != null and main.player != null and main.terrain != null:
		_area_t = 0.5
		var pp: Vector3 = main.player.global_position
		var b: String = "city" if maxf(absf(pp.x), absf(pp.z)) < main.world.city_half() else main.terrain.biome_at(pp.x, pp.z)
		_area_want = AREA_AIR.get(b, AREA_AIR["default"])
	_area_cur = _area_cur.lerp(_area_want, 0.02)
	hor = hor.lerp(Color(_area_cur.x, _area_cur.y, _area_cur.z), 0.35 * light)
	var rainy := weather == "rain"
	if rainy:
		top = top.lerp(Color("5a6470"), 0.7 * light)
		hor = hor.lerp(Color("8a939c"), 0.7 * light)
	sky_mat.sky_top_color = top
	sky_mat.sky_horizon_color = hor
	sky_mat.ground_horizon_color = hor
	sky_mat.ground_bottom_color = Color("2a3322").lerp(Color("6a7a5a"), light)
	env.ambient_light_energy = lerpf(0.75, 0.55, light) * (0.8 if rainy else 1.0)
	env.fog_light_color = hor
	match weather:
		"fog":
			env.fog_density = 0.018
		"rain":
			env.fog_density = 0.006
		_:
			env.fog_density = 0.0011 * _area_cur.w
	if main != null and main.water != null and main.water.has_method("set_sky"):
		main.water.set_sky(hor.lerp(top, 0.3))
	_rain.emitting = rainy and not (main != null and main.interiors != null and main.interiors.inside())
	if main and main.world and main.world._bld_mat:
		main.world._bld_mat.set_shader_parameter("night", 1.0 - light)


# ---------------------------------------------------------------- clouds
# Puffy low-poly clouds high over the island (not on Low): a few clusters of
# faceted balls that drift with the wind and wrap around you.
var _clouds: Node3D = null
var _cloud_mat: StandardMaterial3D = null
const CLOUD_N := 14
const CLOUD_R := 1600.0


func _build_clouds(parent: Node3D) -> void:
	_clouds = Node3D.new()
	_clouds.name = "Clouds"
	parent.add_child(_clouds)
	_cloud_mat = StandardMaterial3D.new()
	_cloud_mat.vertex_color_use_as_albedo = true
	_cloud_mat.roughness = 1.0
	_cloud_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	_cloud_mat.disable_receive_shadows = true
	var MBs = preload("res://scripts/mesh_builder.gd")
	var r := RandomNumberGenerator.new()
	r.seed = 4242
	for i in CLOUD_N:
		var mb = MBs.new()
		var n := r.randi_range(4, 7)
		for k in n:
			var o := Vector3(r.randf_range(-40, 40), r.randf_range(-6, 8), r.randf_range(-22, 22))
			var rr := r.randf_range(14.0, 26.0)
			mb.add_blob(o, Vector3(rr, rr * 0.62, rr), Color("ffffff").darkened(0.04 * (k % 3)), Basis.IDENTITY, 0.08, i * 11 + k)
		var mi := MeshInstance3D.new()
		mi.mesh = mb.build(_cloud_mat)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(r.randf_range(-CLOUD_R, CLOUD_R), r.randf_range(330.0, 420.0), r.randf_range(-CLOUD_R, CLOUD_R))
		_clouds.add_child(mi)
	_clouds.visible = preload("res://scripts/mesh_builder.gd").shape > 0


func _move_clouds(delta: float) -> void:
	if _clouds == null:
		return
	_clouds.visible = preload("res://scripts/mesh_builder.gd").shape > 0 and weather != "fog"
	if not _clouds.visible:
		return
	var c: Vector3 = main.cam_rig.global_position
	for mi in _clouds.get_children():
		var p: Vector3 = mi.position + Vector3(3.0, 0, 1.2) * delta
		# keep them around you: wrap across the box
		if p.x - c.x > CLOUD_R: p.x -= CLOUD_R * 2.0
		elif p.x - c.x < -CLOUD_R: p.x += CLOUD_R * 2.0
		if p.z - c.z > CLOUD_R: p.z -= CLOUD_R * 2.0
		elif p.z - c.z < -CLOUD_R: p.z += CLOUD_R * 2.0
		mi.position = p
	# grey in the rain, warm at dusk, dark at night
	var day := clampf(sin((hour - 6.0) / 14.0 * PI) * 1.4, 0.0, 1.0)
	var col := Color(0.2, 0.22, 0.3).lerp(Color(1, 1, 1), day)
	if weather == "rain":
		col = col.lerp(Color(0.55, 0.58, 0.62), 0.7)
	_cloud_mat.albedo_color = col
