@tool
extends Node3D
## Editor + Runtime lookdev & Scheme D Occlusion Setup for BeautyCornerDemo.tscn.

@export var cobble_normal_scale: float = 0.32
@export var wall_normal_scale: float = 0.50
@export var roof_normal_scale: float = 0.42


var _clouds: ShaderMaterial
var _glass: Dictionary[ShaderMaterial, float] = {}
var _lights: Dictionary[Light3D, float] = {}


func _ready() -> void:
	if not Engine.is_editor_hint():
		BeautyCornerDoorLink.apply_pending_spawn(self)
	_sync_editor_dof_visibility()
	Hd2dOcclusionSetup.apply_to_scene(self, cobble_normal_scale, wall_normal_scale, roof_normal_scale)
	_grade_street_materials()
	if not Engine.is_editor_hint():
		var sea := $DioramaWorld/AbyssSunsetCloudSea as MeshInstance3D
		_clouds = sea.get_active_material(0).duplicate() as ShaderMaterial
		sea.material_override = _clouds
		for light in [$PracticalLights/StreetlampPool, $PracticalLights/TavernPorchGlow,
				$PracticalLights/TavernWindowSpill, $DioramaWorld/UpperLampGlow]:
			_lights[light] = light.light_energy


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_clouds.set_shader_parameter("crest_color", CornerClock.horizon.lerp(CornerClock.top, 0.45 * Hd2dWeatherController.live_wetness))
	_clouds.set_shader_parameter("valley_color", CornerClock.top.darkened(0.25))
	var strength := maxf(CornerClock.lamps, Hd2dWeatherController.live_rain_intensity)
	for light in _lights:
		if light is FlickerLight:
			light.set_energy_scale(strength)
		else:
			light.light_energy = _lights[light] * strength
	for material in _glass:
		material.set_shader_parameter("emission_energy", _glass[material] * strength)
	$PracticalLights/AbyssSunsetBounce.light_energy = 0.35 * CornerClock.daylight
	$PracticalLights/StairBounce.light_energy = 1.7 * CornerClock.daylight


func _grade_street_materials() -> void:
	# Only edit per-instance overrides created by Hd2dOcclusionSetup, never the shared GLBs.
	for mesh: MeshInstance3D in $DioramaWorld.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null:
			continue
		for i in mesh.mesh.get_surface_count():
			var source := mesh.mesh.surface_get_material(i)
			var material := mesh.get_surface_override_material(i)
			if source == null or material == null:
				continue
			var key := source.resource_name.to_lower()
			if "cobble" in key and material is StandardMaterial3D:
				material.albedo_color = Color(0.72, 0.78, 0.9)
			elif material is ShaderMaterial:
				if mesh.get_meta("hd2d_is_mixed_terrace", false):
					# Keep the tops of the coping stones intact when looking down the stairs.
					material.set_shader_parameter("min_clip_height_offset", 0.20)
				if "window" in key:
					material.set_shader_parameter("emission_energy", 0.64)
					material.set_shader_parameter("albedo_color", Color(0.74, 0.76, 0.8))
				if "window" in key or "roseglass" in key or "lantern" in key or "lampglass" in key:
					_glass[material as ShaderMaterial] = float(material.get_shader_parameter("emission_energy"))
				elif "roof" in key:
					material.set_shader_parameter("albedo_color", Color(0.60, 0.66, 0.76))


func _sync_editor_dof_visibility() -> void:
	var dof_quad := get_node_or_null("OverworldCamera/DepthDofQuad") as MeshInstance3D
	if dof_quad != null:
		dof_quad.visible = not Engine.is_editor_hint()
	if Engine.is_editor_hint():
		RenderingServer.global_shader_parameter_set(&"hd2d_player_screen_depth", Vector4(0.5, 0.5, 0.0, 0.0))
