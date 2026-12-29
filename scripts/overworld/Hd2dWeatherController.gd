class_name Hd2dWeatherController
extends Node3D
## Global HD-2D Wind Field & Independent Rain Weather Manager.
## Broadcasts hd2d_wind_params + hd2d_rain_params to all foliage, trunks, roofs & bunting,
## dynamically tunes sunlight/sky/wetness/particles, and supports live [1]/[2]/[3] switching!

# Fast CPU-side mirror of current wind/gust state (avoids expensive RenderingServer.global_shader_parameter_get!)
static var live_wind_strength: float = 0.28
static var live_wind_speed: float = 1.55
static var live_gust_strength: float = 0.28
static var live_rain_intensity: float = 0.0
static var live_wetness: float = 0.0
static var persisted_preset: int = 0
static var has_persisted_preset: bool = false

enum Preset {
	SUNNY_BREEZE = 0,  # [1] 晴朗微风
	WINDY_GUST   = 1,  # [2] 强劲阵风
	RAINY_DUSK   = 2,  # [3] 绵绵细雨
}

@export var current_preset: Preset = Preset.SUNNY_BREEZE
@export var transition_speed: float = 2.6
@export var show_hud_hint: bool = true
@export_range(10, 3600) var cycle_seconds := 240.0
@onready var ambience := preload("res://scripts/overworld/CornerAmbience.gd").new()
var _last_phase := -1
@export var follow_player := false
@export var is_indoor: bool = false
@export var building_label := "探窟酒馆"

var _wind_dir := Vector2(0.92, 0.38)
var _cur_wind_str := 0.28
var _cur_wind_spd := 1.55
var _cur_gust := 0.28
var _cur_rain := 0.0
var _cur_wetness := 0.0

var _target_wind_str := 0.28
var _target_wind_spd := 1.55
var _target_gust := 0.28
var _target_rain := 0.0
var _target_wetness := 0.0

var _sun: DirectionalLight3D = null
var _lane_light: SpotLight3D = null
var _window_shafts: Array[SpotLight3D] = []
var _env: Environment = null
var _sky_mat: ProceduralSkyMaterial = null
var _rain_particles: GPUParticles3D = null
var _splash_particles: GPUParticles3D = null
var _leaf_particles: GPUParticles3D = null
var _dust_particles: GPUParticles3D = null
var _hint_label: Label = null
var _floor_vis: FloorVisibilityController = null
var _last_zone_name: String = ""

# Cached dry baseline lighting so weather interpolates smoothly back and forth
var _base_sun_energy := 1.62
var _base_lane_energy := 16.0
var _base_amb_col := Color(0.22, 0.34, 0.62)
var _base_amb_energy := 0.56
var _base_fog_col := Color(0.82, 0.66, 0.58)
var _base_fog_density := 0.0062


func _ready() -> void:
	var root := get_parent()
	if root != null:
		_sun = root.get_node_or_null("OctopathGoldenSun") as DirectionalLight3D
		if _sun == null:
			_sun = root.get_node_or_null("DuskSun") as DirectionalLight3D
		_lane_light = root.get_node_or_null("PracticalLights/LaneLight") as SpotLight3D
		var shafts_root := root.get_node_or_null("WindowShaftLights")
		if shafts_root != null:
			for c in shafts_root.get_children():
				if c is SpotLight3D:
					_window_shafts.append(c as SpotLight3D)
		var we := root.get_node_or_null("WorldEnvironment") as WorldEnvironment
		if we != null and we.environment != null:
			_env = we.environment
			if _env.sky != null and _env.sky.sky_material is ProceduralSkyMaterial:
				_sky_mat = _env.sky.sky_material as ProceduralSkyMaterial
		_dust_particles = root.get_node_or_null("WarmDustMotes") as GPUParticles3D
		_floor_vis = root.get_node_or_null("FloorVisibilityController") as FloorVisibilityController

	if _sun != null:
		_base_sun_energy = _sun.light_energy
	if _lane_light != null:
		_base_lane_energy = _lane_light.light_energy
	if _env != null:
		_base_amb_col = _env.ambient_light_color
		_base_amb_energy = _env.ambient_light_energy
		_base_fog_col = _env.fog_light_color
		_base_fog_density = _env.fog_density

	add_child(ambience)
	ambience.setup(root, is_indoor)
	if not is_indoor:
		_build_weather_particles()
		if follow_player:
			for particles in [_rain_particles, _leaf_particles, _splash_particles]:
				particles.local_coords = false
				particles.visibility_aabb = AABB(Vector3(-20, -14, -18), Vector3(40, 28, 36))
	if show_hud_hint:
		_build_hud_hint()
	var init_preset: Preset = (persisted_preset as Preset) if has_persisted_preset else current_preset
	set_weather_preset(init_preset, true)


func _unhandled_input(event: InputEvent) -> void:
	if not ambience.player.control_enabled:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var kc := (event as InputEventKey).keycode
		if kc == KEY_T:
			CornerClock.target = roundf(CornerClock.phase) + 1.0
		elif kc == KEY_1:
			set_weather_preset(Preset.SUNNY_BREEZE)
		elif kc == KEY_2:
			set_weather_preset(Preset.WINDY_GUST)
		elif kc == KEY_3:
			set_weather_preset(Preset.RAINY_DUSK)


func set_weather_preset(preset: Preset, immediate: bool = false) -> void:
	current_preset = preset
	persisted_preset = int(preset)
	has_persisted_preset = true
	match preset:
		Preset.SUNNY_BREEZE:
			_target_wind_str = 0.28
			_target_wind_spd = 1.55
			_target_gust = 0.28
			_target_rain = 0.0
			_target_wetness = 0.0
		Preset.WINDY_GUST:
			_target_wind_str = 0.82
			_target_wind_spd = 2.65
			_target_gust = 0.92
			_target_rain = 0.0
			_target_wetness = 0.0
		Preset.RAINY_DUSK:
			_target_wind_str = 0.56
			_target_wind_spd = 2.15
			_target_gust = 0.52
			_target_rain = 0.92
			_target_wetness = 0.88

	if immediate:
		_cur_wind_str = _target_wind_str
		_cur_wind_spd = _target_wind_spd
		_cur_gust = _target_gust
		_cur_rain = _target_rain
		_cur_wetness = _target_wetness
		_apply_globals_and_mood()
	_update_hint_text()


func _process(delta: float) -> void:
	if follow_player and not is_indoor:
		global_position = ambience.player.global_position
	CornerClock.advance(delta, cycle_seconds)
	var nearest := roundi(CornerClock.phase) % 4
	if nearest != _last_phase:
		_last_phase = nearest
		_update_hint_text()
	var t := 1.0 - exp(-transition_speed * delta)
	_cur_wind_str = lerpf(_cur_wind_str, _target_wind_str, t)
	_cur_wind_spd = lerpf(_cur_wind_spd, _target_wind_spd, t)
	_cur_gust = lerpf(_cur_gust, _target_gust, t)
	_cur_rain = lerpf(_cur_rain, _target_rain, t)
	_cur_wetness = lerpf(_cur_wetness, _target_wetness, t)
	_apply_globals_and_mood()
	if _floor_vis != null and _floor_vis.current_zone_name != _last_zone_name:
		_last_zone_name = _floor_vis.current_zone_name
		_update_hint_text()


func _apply_globals_and_mood() -> void:
	live_wind_strength = _cur_wind_str
	live_wind_speed = _cur_wind_spd
	live_gust_strength = _cur_gust
	live_rain_intensity = _cur_rain
	live_wetness = _cur_wetness

	RenderingServer.global_shader_parameter_set(
		&"hd2d_wind_params",
		Vector4(_wind_dir.x, _wind_dir.y, _cur_wind_str, _cur_wind_spd)
	)
	RenderingServer.global_shader_parameter_set(
		&"hd2d_rain_params",
		Vector4(_cur_rain, _cur_wetness, _cur_gust, 0.0)
	)

	var w := _cur_wetness
	var day := CornerClock.daylight
	var tint := CornerClock.tint.lerp(Color(0.55, 0.7, 1.0), w)
	if _sun:
		_sun.rotation_degrees = CornerClock.angles
		_sun.light_color = tint
		_sun.light_energy = _base_sun_energy * day * lerpf(1.0, 0.36, w)
	if _sky_mat:
		_sky_mat.sky_top_color = CornerClock.top.lerp(Color(0.06, 0.10, 0.20), w * 0.75)
		_sky_mat.sky_horizon_color = CornerClock.horizon.lerp(Color(0.24, 0.31, 0.46), w * 0.75)
		_sky_mat.ground_horizon_color = _sky_mat.sky_horizon_color.darkened(0.25)
	if is_indoor:
		for sp in _window_shafts:
			sp.light_color = tint
			sp.light_energy = day * lerpf(13.0, 6.0, w)
		if _env:
			_env.ambient_light_color = _base_amb_col.lerp(Color(0.18, 0.28, 0.52), w)
			_env.ambient_light_energy = _base_amb_energy * lerpf(0.62, 1.0, day)
		return

	if _lane_light:
		_lane_light.light_energy = _base_lane_energy * day * lerpf(1.0, 0.24, w)
		_lane_light.light_color = tint
	if _env:
		_env.ambient_light_color = _base_amb_col.lerp(Color(0.16, 0.25, 0.44), w)
		_env.ambient_light_energy = lerpf(_base_amb_energy, 0.62, w) * lerpf(0.4, 1.0, day)
		_env.fog_light_color = _base_fog_col.lerp(Color(0.32, 0.40, 0.56), w).darkened(0.68 * (1.0 - minf(day, 1.0)))
		_env.fog_density = lerpf(_base_fog_density, 0.0135, w)

	if _rain_particles != null:
		_rain_particles.emitting = _cur_rain > 0.08
	if _splash_particles != null:
		_splash_particles.emitting = _cur_rain > 0.15
	if _leaf_particles != null:
		_leaf_particles.emitting = _cur_wind_str > 0.35
		var pm := _leaf_particles.process_material as ParticleProcessMaterial
		if pm != null:
			pm.initial_velocity_min = 1.0 + _cur_wind_str * 2.6
			pm.initial_velocity_max = 1.8 + _cur_wind_str * 4.0
			pm.direction = Vector3(_wind_dir.x, -0.32, _wind_dir.y).normalized()
	if _dust_particles != null:
		_dust_particles.emitting = _cur_rain < 0.25
		var dpm := _dust_particles.process_material as ParticleProcessMaterial
		if dpm != null:
			dpm.direction = Vector3(_wind_dir.x * (0.4 + _cur_wind_str * 1.8), 0.18, _wind_dir.y * (0.4 + _cur_wind_str * 1.8)).normalized()
			dpm.initial_velocity_min = 0.14 + _cur_wind_str * 1.25
			dpm.initial_velocity_max = 0.36 + _cur_wind_str * 2.15


func _build_weather_particles() -> void:
	# 1. Slanted crisp rain streaks (HD-2D stylized rain!)
	_rain_particles = GPUParticles3D.new()
	_rain_particles.name = "RainStreaks"
	_rain_particles.position = Vector3(-1.0, 9.5, 0.5)
	_rain_particles.amount = 240
	_rain_particles.lifetime = 0.85
	_rain_particles.preprocess = 0.8
	_rain_particles.emitting = false
	_rain_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var rpm := ParticleProcessMaterial.new()
	rpm.particle_flag_align_y = true
	rpm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	rpm.emission_box_extents = Vector3(11.0, 1.5, 9.0)
	rpm.direction = Vector3(0.24, -1.0, 0.08).normalized()
	rpm.spread = 2.0
	rpm.initial_velocity_min = 14.0
	rpm.initial_velocity_max = 17.5
	rpm.gravity = Vector3(0.0, -4.0, 0.0)
	_rain_particles.process_material = rpm

	var rqm := QuadMesh.new()
	rqm.size = Vector2(0.024, 0.68)
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.albedo_color = Color(0.76, 0.87, 1.0, 0.38)
	rmat.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
	rmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	rqm.material = rmat
	_rain_particles.draw_pass_1 = rqm
	add_child(_rain_particles)

	# 2. Delicate cobblestone ground raindrop ripples / splashes
	_splash_particles = GPUParticles3D.new()
	_splash_particles.name = "RainSplashes"
	_splash_particles.position = Vector3(-1.2, 0.08, 1.2)
	_splash_particles.amount = 64
	_splash_particles.lifetime = 0.35
	_splash_particles.preprocess = 0.35
	_splash_particles.emitting = false
	_splash_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var spm := ParticleProcessMaterial.new()
	spm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	spm.emission_box_extents = Vector3(7.0, 0.04, 4.8)
	spm.direction = Vector3(0.0, 1.0, 0.0)
	spm.spread = 45.0
	spm.initial_velocity_min = 0.45
	spm.initial_velocity_max = 0.95
	spm.gravity = Vector3(0.0, -4.2, 0.0)
	_splash_particles.process_material = spm

	var sqm := QuadMesh.new()
	sqm.size = Vector2(0.11, 0.11)
	var smat := ShaderMaterial.new()
	smat.shader = load("res://assets/shaders/soft_particle.gdshader")
	smat.set_shader_parameter("base_color", Color(0.80, 0.90, 1.0, 0.55))
	smat.set_shader_parameter("core_brightness", 1.2)
	smat.set_shader_parameter("softness", 2.0)
	sqm.material = smat
	_splash_particles.draw_pass_1 = sqm
	add_child(_splash_particles)

	# 3. Wind-blown crisp pixel-leaf shapes (muted warm olive-amber, active during strong gusts!)
	_leaf_particles = GPUParticles3D.new()
	_leaf_particles.name = "WindBlownLeaves"
	_leaf_particles.position = Vector3(-5.0, 3.8, 0.5)
	_leaf_particles.amount = 28
	_leaf_particles.lifetime = 4.2
	_leaf_particles.preprocess = 2.8
	_leaf_particles.emitting = false
	_leaf_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var lpm := ParticleProcessMaterial.new()
	lpm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	lpm.emission_box_extents = Vector3(4.5, 2.4, 5.2)
	lpm.direction = Vector3(0.92, -0.32, 0.38).normalized()
	lpm.spread = 22.0
	lpm.initial_velocity_min = 1.6
	lpm.initial_velocity_max = 3.2
	lpm.gravity = Vector3(0.30, -0.38, 0.12)
	lpm.angular_velocity_min = -220.0
	lpm.angular_velocity_max = 220.0
	lpm.scale_min = 0.75
	lpm.scale_max = 1.25
	_leaf_particles.process_material = lpm

	var lqm := QuadMesh.new()
	lqm.size = Vector2(0.13, 0.085)
	var lmat := ShaderMaterial.new()
	var lsh := Shader.new()
	lsh.code = """
shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
void fragment() {
	vec2 p = abs(UV - vec2(0.5)) * 2.0;
	if (p.x * 0.85 + p.y > 0.92) discard;
	float edge = smoothstep(0.55, 0.92, p.x * 0.85 + p.y);
	ALBEDO = mix(vec3(0.46, 0.52, 0.24), vec3(0.22, 0.26, 0.14), edge);
	ROUGHNESS = 0.88;
}
"""
	lmat.shader = lsh
	lqm.material = lmat
	_leaf_particles.draw_pass_1 = lqm
	add_child(_leaf_particles)


func _build_hud_hint() -> void:
	var cl := CanvasLayer.new()
	cl.name = "WeatherHintHud"
	var panel := PanelContainer.new()
	panel.position = Vector2(18, 16)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.09, 0.14, 0.72)
	sb.border_color = Color(0.86, 0.72, 0.44, 0.75)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	panel.add_theme_stylebox_override("panel", sb)

	_hint_label = Label.new()
	_hint_label.add_theme_color_override("font_color", Color(0.98, 0.94, 0.84))
	_hint_label.add_theme_font_size_override("font_size", 15)
	panel.add_child(_hint_label)
	cl.add_child(panel)
	add_child(cl)


func _update_hint_text() -> void:
	if _hint_label == null:
		return
	var names: Array[String] = ["晴朗微风", "强劲阵风", "绵绵细雨"]
	var cur: String = names[int(current_preset)]
	if is_indoor:
		var zone: String = _floor_vis.current_zone_name if _floor_vis != null else "1F 酒馆大厅"
		if building_label != "探窟酒馆":
			zone = zone.replace("酒馆大厅", "大厅").replace("旅店走廊", "走廊")
		_hint_label.text = "%s · %s · 窗外天气：%s  ｜  [1] 晴  [2] 风  [3] 雨  ｜  东楼梯直上二楼 / 南门按 E 出门" % [building_label, zone, cur]
	else:
		_hint_label.text = "当前天气：%s  ｜  [1] 晴朗微风  [2] 强劲阵风  [3] 绵绵细雨  ｜  酒馆门口按 E 进门" % cur
	_hint_label.text += "  ｜  %s [T] 切换时段" % CornerClock.NAMES[roundi(CornerClock.phase) % 4]
