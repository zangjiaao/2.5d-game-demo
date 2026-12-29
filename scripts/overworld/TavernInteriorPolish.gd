@tool
extends Node3D
## Editor + Runtime lookdev polish for Dual-Floor BeautyCornerTavernInterior.tscn (Scheme C):
## 1. Crisp NEAREST_WITH_MIPMAPS_ANISOTROPIC pixel filtering + baked Vertex-Color AO on Floor 1, Staircase, Floor 2 & Balcony.
## 2. Upgrades Floor 2 & East Balcony surfaces to hd2d_interior_floor.gdshader for smooth unified 4x4 Bayer dynamic floor fade
##    + exterior balcony rain wetness sheen!
## 3. Hides gameplay DepthDofQuad in Godot Editor 3D Viewport so editing stays 100% sharp.
## 4. Syncs ALL Floor 1 & Floor 2 leaded-window glass tint/emission live with Hd2dWeatherController!
## 5. Animates the crackling NE fireplace flame sprite, refreshes FloorVisibilityController bindings & applies pending door spawn.

const FLOOR_FADE_SHADER := preload("res://assets/shaders/hd2d_interior_floor.gdshader")

var _std_window_mats: Array[StandardMaterial3D] = []
var _shd_window_mats: Array[ShaderMaterial] = []
var _fire_sprite: Sprite3D = null
var _fire_timer: float = 0.0


# The standalone demo owns its scene, while GameRoot supplies the inherited zone.
var zone_root: Node3D


func _ready() -> void:
	var room := zone_root if zone_root != null else self
	if zone_root == null and not Engine.is_editor_hint():
		BeautyCornerDoorLink.apply_pending_spawn(self)
	var dof_quad := room.get_node_or_null("OverworldCamera/DepthDofQuad") as MeshInstance3D
	if dof_quad != null:
		dof_quad.visible = not Engine.is_editor_hint()
	_fire_sprite = room.get_node_or_null("Architecture/Floor1/HearthFlameSprite") as Sprite3D

	var f1 := room.get_node_or_null("Architecture/Floor1")
	if f1 != null:
		_polish_standard_tree(f1)
	var st := room.get_node_or_null("Architecture/Staircase")
	if st != null:
		_polish_standard_tree(st)

	var f2 := room.get_node_or_null("Architecture/Floor2")
	if f2 != null:
		_upgrade_floor2_tree(f2, false)

	var vista := room.get_node_or_null("ExteriorVista")
	if vista != null:
		_polish_standard_tree(vista)

	if not Engine.is_editor_hint():
		var fvc := room.get_node_or_null("FloorVisibilityController") as FloorVisibilityController
		if fvc != null:
			fvc.refresh_bindings()
	_sync_window_weather()


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_sync_window_weather()
	if _fire_sprite != null:
		_fire_timer += delta * 8.5
		_fire_sprite.frame = int(floor(_fire_timer)) % maxi(1, _fire_sprite.hframes)


func _sync_window_weather() -> void:
	var w: float = clampf(Hd2dWeatherController.live_wetness, 0.0, 1.0)
	var col := CornerClock.tint.lerp(Color(0.36, 0.64, 1.0), w)
	var emi_e := lerpf(1.85, 1.45, w) * CornerClock.daylight
	for wm in _std_window_mats:
		wm.albedo_color = col
		wm.emission = col
		wm.emission_energy_multiplier = emi_e
	for sm in _shd_window_mats:
		sm.set_shader_parameter("albedo_color", col)
		sm.set_shader_parameter("emission_color", col)
		sm.set_shader_parameter("emission_energy", emi_e)


func _polish_standard_tree(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.name == "DepthDofQuad" or mi.name == "ContactShadow":
			return
		if mi.mesh != null:
			for i in range(mi.mesh.get_surface_count()):
				var mat := mi.get_active_material(i)
				if mat is StandardMaterial3D:
					var sm := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
					_tune_std_mat(sm)
					mi.set_surface_override_material(i, sm)
	for child in node.get_children():
		_polish_standard_tree(child)


func _tune_std_mat(sm: StandardMaterial3D) -> void:
	var key := sm.resource_name.to_lower()
	sm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS_ANISOTROPIC
	if "indoorwindow" in key:
		sm.vertex_color_use_as_albedo = false
		sm.emission_enabled = true
		sm.roughness = 0.22
		sm.metallic_specular = 0.45
		_std_window_mats.append(sm)
		return
	if "embers" in key or "candle" in key:
		sm.vertex_color_use_as_albedo = false
		sm.emission_enabled = true
		sm.emission_energy_multiplier = 3.4 if "candle" in key else 2.8
		return
	if "cutaway" in key or "soot" in key or "brass" in key or "abyssmap" in key:
		sm.vertex_color_use_as_albedo = false
		return

	sm.vertex_color_use_as_albedo = true
	sm.metallic_specular = 0.16
	if "oakfloor" in key:
		sm.normal_scale = 0.36
		sm.roughness = 0.74
		sm.metallic_specular = 0.24
	elif "wainscot" in key:
		sm.normal_scale = 0.44
		sm.roughness = 0.86
	elif "hearthstone" in key:
		sm.normal_scale = 0.52
		sm.roughness = 0.88
	elif "bottleshelf" in key:
		sm.normal_scale = 0.50
		sm.roughness = 0.48
		sm.metallic_specular = 0.42
	else:
		sm.normal_scale = 0.46
		sm.roughness = 0.84


func _upgrade_floor2_tree(node: Node, is_balcony: bool) -> void:
	var cur_balc := is_balcony or ("balcony" in node.name.to_lower())
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.name == "ContactShadow":
			return
		if mi.mesh != null:
			for i in range(mi.mesh.get_surface_count()):
				var mat := mi.get_active_material(i)
				if mat is StandardMaterial3D:
					var sh_mat := _convert_to_floor_shader(mat as StandardMaterial3D, cur_balc)
					mi.set_surface_override_material(i, sh_mat)
	for child in node.get_children():
		_upgrade_floor2_tree(child, cur_balc)


func _convert_to_floor_shader(src: StandardMaterial3D, is_balcony: bool) -> ShaderMaterial:
	var key := src.resource_name.to_lower()
	var sm := ShaderMaterial.new()
	sm.shader = FLOOR_FADE_SHADER
	sm.set_shader_parameter("floor_opacity", 1.0)
	sm.set_shader_parameter("is_exterior_surface", is_balcony)
	sm.set_shader_parameter("occlusion_enabled", false)

	var has_alb := src.albedo_texture != null
	sm.set_shader_parameter("use_albedo_tex", has_alb)
	if has_alb:
		sm.set_shader_parameter("albedo_tex", src.albedo_texture)
	sm.set_shader_parameter("albedo_color", src.albedo_color)

	var has_norm := src.normal_enabled and src.normal_texture != null
	sm.set_shader_parameter("use_normal_tex", has_norm)
	if has_norm:
		sm.set_shader_parameter("normal_tex", src.normal_texture)
	sm.set_shader_parameter("normal_scale", 0.38 if "oakfloor" in key else 0.46)

	var has_rough := src.roughness_texture != null
	sm.set_shader_parameter("use_roughness_tex", has_rough)
	if has_rough:
		sm.set_shader_parameter("roughness_tex", src.roughness_texture)
	sm.set_shader_parameter("roughness_val", 0.74 if "oakfloor" in key else clampf(src.roughness, 0.22, 0.96))
	sm.set_shader_parameter("metallic_val", src.metallic)
	sm.set_shader_parameter("specular_val", 0.24 if "oakfloor" in key else 0.16)

	var no_ao := ("indoorwindow" in key) or ("candle" in key) or ("cutaway" in key) or ("brass" in key)
	sm.set_shader_parameter("use_vertex_color", not no_ao)

	if "indoorwindow" in key:
		sm.set_shader_parameter("use_emission", true)
		sm.set_shader_parameter("use_emission_tex", src.emission_texture != null)
		if src.emission_texture != null:
			sm.set_shader_parameter("emission_tex", src.emission_texture)
		sm.set_shader_parameter("emission_color", Color(1.0, 0.84, 0.52, 1.0))
		sm.set_shader_parameter("emission_energy", 1.85)
		_shd_window_mats.append(sm)
	elif "candle" in key or src.emission_enabled:
		sm.set_shader_parameter("use_emission", true)
		sm.set_shader_parameter("use_emission_tex", src.emission_texture != null)
		if src.emission_texture != null:
			sm.set_shader_parameter("emission_tex", src.emission_texture)
		sm.set_shader_parameter("emission_color", Color(1.0, 0.88, 0.65, 1.0))
		sm.set_shader_parameter("emission_energy", 3.4 if "candle" in key else src.emission_energy_multiplier)
	else:
		sm.set_shader_parameter("use_emission", false)
		sm.set_shader_parameter("emission_energy", 0.0)
	return sm
