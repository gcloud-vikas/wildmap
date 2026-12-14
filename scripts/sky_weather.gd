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
	var we := WorldEnvironment.new()
	we.environment = env
	parent.add_child(we)

	sun = DirectionalLight3D.new()
	sun.shadow_enabled = shadows_allowed
	sun.directional_shadow_max_distance = 70.0
	parent.add_child(sun)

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


func _apply() -> void:
	# Sun angle: rises at 6, highest at 13, sets at 20.
	var day := clampf(sin((hour - 6.0) / 14.0 * PI), -1.0, 1.0)
	var light := clampf(day * 1.4, 0.0, 1.0)
	var dusk := clampf(1.0 - absf(day) * 3.0, 0.0, 1.0) if day > -0.2 else 0.0
	var elev := deg_to_rad(lerpf(8.0, 62.0, maxf(day, 0.0)))
	sun.rotation = Vector3(-elev, deg_to_rad(-38.0 + (hour - 13.0) * 12.0), 0)
	# At night the same light acts as a dim blue moon.
	sun.light_energy = maxf(1.15 * light, 0.45 * (1.0 - light))
	sun.light_color = Color(1.0, 0.92, 0.85).lerp(Color(1.0, 0.6, 0.35), dusk).lerp(Color(0.55, 0.65, 1.0), 1.0 - light)
	if light < 0.05:
		sun.rotation = Vector3(-deg_to_rad(45.0), deg_to_rad(30.0), 0)
	sun.shadow_enabled = shadows_allowed
	var day_top := Color("4a86c8")
	var day_hor := Color("bcd4e6")
	var night_top := Color("0b1226")
	var night_hor := Color("2e3c58")
	var top := night_top.lerp(day_top, light)
	var hor := night_hor.lerp(day_hor, light).lerp(Color("f08a4b"), dusk * 0.6)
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
			env.fog_density = 0.0011
	_rain.emitting = rainy and not (main != null and main.interiors != null and main.interiors.inside())
	if main and main.world and main.world._bld_mat:
		main.world._bld_mat.set_shader_parameter("night", 1.0 - light)
