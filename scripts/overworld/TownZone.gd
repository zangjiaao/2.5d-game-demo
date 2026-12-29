extends OverworldZone

var _lamps: Dictionary[Light3D, float] = {}
var _windows: Dictionary[ShaderMaterial, float] = {}


func _setup_visuals() -> void:
	Hd2dOcclusionSetup.apply_to_scene(self, 0.32, 0.50, 0.42)
	for light: OmniLight3D in $OrthThreeTierCity.find_children("LampGlow_*", "OmniLight3D", false, false):
		_lamps[light] = light.light_energy
	for mesh: MeshInstance3D in $OrthThreeTierCity/OrthModularKits.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null:
			continue
		for i in mesh.mesh.get_surface_count():
			var source := mesh.mesh.surface_get_material(i)
			var material := mesh.get_surface_override_material(i) as ShaderMaterial
			if not source or not material:
				continue
			var key := source.resource_name.to_lower()
			if "window" in key or "lanternglass" in key or "roseglass" in key:
				_windows[material] = 0.8 if "window" in key else 2.4
				material.set_shader_parameter("albedo_color", Color(0.74, 0.76, 0.8))
			elif "roof" in key:
				material.set_shader_parameter("albedo_color", Color(0.60, 0.66, 0.76))


func _process(delta: float) -> void:
	super._process(delta)
	var intensity := maxf(CornerClock.lamps, Hd2dWeatherController.live_rain_intensity)
	for light in _lamps:
		light.light_energy = _lamps[light] * intensity
	for material in _windows:
		material.set_shader_parameter("emission_energy", _windows[material] * intensity)
