class_name FloorVisibilityController
extends Node
## Reusable Multi-Story HD-2D Dynamic Floor Visibility Controller (Scheme C).
## Smoothly reveals/hides Floor 2 via unified 4x4 Bayer dithering as the player climbs/descends
## the continuous staircase, keeping Floor 1 visible through the stairwell cutout when upstairs,
## while culling inactive floor meshes, particles & shadow-casting lights for Mac GPU safety!

@export var player_path: NodePath = NodePath("../Player")
@export var floor1_root_path: NodePath = NodePath("../Architecture/Floor1")
@export var floor2_root_path: NodePath = NodePath("../Architecture/Floor2")
@export var floor1_lights_path: NodePath = NodePath("../PracticalLights/Floor1Lights")
@export var floor2_lights_path: NodePath = NodePath("../PracticalLights/Floor2Lights")
@export var balcony_rain_path: NodePath = NodePath("../ExteriorVista/BalconyRain")
@export var exterior_vista_path: NodePath = NodePath("../ExteriorVista")
@export var camera_path: NodePath = NodePath("../OverworldCamera")

@export var floor2_start_y: float = 0.65
@export var floor2_full_y: float = 2.75
@export var blend_speed: float = 7.5

var current_floor2_opacity: float = 0.0
var current_zone_name: String = "1F 酒馆大厅"

var _player: Node3D = null
var _f1_root: Node3D = null
var _f2_root: Node3D = null
var _f1_lights: Node3D = null
var _f2_lights: Node3D = null
var _balcony_rain: GPUParticles3D = null
var _exterior_vista: Node3D = null
var _camera: FollowCamera = null

var _f2_shader_mats: Array[ShaderMaterial] = []
var _f2_npcs: Array[Node3D] = []
var _f1_light_base: Dictionary = {}
var _f2_light_base: Dictionary = {}
var _f1_shadow_lights: Array[Light3D] = []
var _f2_shadow_lights: Array[Light3D] = []
var _initialized: bool = false


func _ready() -> void:
	_bind_nodes()
	# Defer one step so TavernInteriorPolish finishes converting materials first,
	# then also allow explicit refresh_bindings() call from TavernInteriorPolish!
	call_deferred("refresh_bindings")


func _bind_nodes() -> void:
	_player = get_node_or_null(player_path) as Node3D
	_f1_root = get_node_or_null(floor1_root_path) as Node3D
	_f2_root = get_node_or_null(floor2_root_path) as Node3D
	_f1_lights = get_node_or_null(floor1_lights_path) as Node3D
	_f2_lights = get_node_or_null(floor2_lights_path) as Node3D
	_balcony_rain = get_node_or_null(balcony_rain_path) as GPUParticles3D
	_exterior_vista = get_node_or_null(exterior_vista_path) as Node3D
	_camera = get_node_or_null(camera_path) as FollowCamera


func refresh_bindings() -> void:
	_bind_nodes()
	_f2_shader_mats.clear()
	_f2_npcs.clear()
	_f1_light_base.clear()
	_f2_light_base.clear()
	_f1_shadow_lights.clear()
	_f2_shadow_lights.clear()

	if _f2_root != null:
		_collect_f2_mats(_f2_root)
		for child in _f2_root.get_children():
			if child is Node3D:
				var is_sprite_holder := child.is_in_group("floor2_npc")
				if not is_sprite_holder:
					for gc in child.get_children():
						if gc is Sprite3D:
							is_sprite_holder = true
							break
				if is_sprite_holder:
					_f2_npcs.append(child as Node3D)

	if _f1_lights != null:
		for child in _f1_lights.get_children():
			if child is Light3D:
				var l := child as Light3D
				_f1_light_base[l] = l.light_energy
				if l.shadow_enabled:
					_f1_shadow_lights.append(l)

	if _f2_lights != null:
		for child in _f2_lights.get_children():
			if child is Light3D:
				var l := child as Light3D
				_f2_light_base[l] = l.light_energy
				if l.shadow_enabled:
					_f2_shadow_lights.append(l)

	_initialized = true
	var py := _player.global_position.y if _player != null else 0.0
	current_floor2_opacity = _target_opacity_for_y(py)
	_apply_floor_state(current_floor2_opacity, true)


func _collect_f2_mats(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for i in range(mi.mesh.get_surface_count()):
				var mat := mi.get_active_material(i)
				if mat is ShaderMaterial:
					var sm := mat as ShaderMaterial
					if not _f2_shader_mats.has(sm):
						_f2_shader_mats.append(sm)
	for child in node.get_children():
		_collect_f2_mats(child)


func _target_opacity_for_y(py: float) -> float:
	if py <= floor2_start_y:
		return 0.0
	if py >= floor2_full_y:
		return 1.0
	var t := (py - floor2_start_y) / maxf(0.01, floor2_full_y - floor2_start_y)
	return smoothstep(0.0, 1.0, t)


func _process(delta: float) -> void:
	if not _initialized or _player == null:
		return
	var target := _target_opacity_for_y(_player.global_position.y)
	var step_t := 1.0 - exp(-blend_speed * delta)
	current_floor2_opacity = lerpf(current_floor2_opacity, target, step_t)
	if absf(current_floor2_opacity - target) < 0.008:
		current_floor2_opacity = target
	_apply_floor_state(current_floor2_opacity, false)


func force_sync_now() -> void:
	if not _initialized:
		refresh_bindings()
	if _player == null:
		return
	current_floor2_opacity = _target_opacity_for_y(_player.global_position.y)
	_apply_floor_state(current_floor2_opacity, true)


func _apply_floor_state(f2_vis: float, _immediate: bool) -> void:
	var show_f2 := f2_vis > 0.012
	if _f2_root != null:
		_f2_root.visible = show_f2
	if _exterior_vista != null:
		_exterior_vista.visible = show_f2
	for sm in _f2_shader_mats:
		sm.set_shader_parameter("floor_opacity", f2_vis)

	# Keep 2F NPCs hidden until Floor 2 floorboards underneath them are already mostly solid (f2_vis >= 0.72),
	# then fade them in smoothly via GeometryInstance3D.transparency (hardware dither, works with ALPHA_CUT_DISCARD!)
	# so upstairs NPCs NEVER appear floating in mid-air above a faint/invisible floor!
	var npc_vis := clampf((f2_vis - 0.72) / 0.24, 0.0, 1.0)
	var show_f2_npc := npc_vis > 0.01
	for npc in _f2_npcs:
		npc.visible = show_f2_npc
		for ch in npc.get_children():
			if ch is GeometryInstance3D:
				(ch as GeometryInstance3D).transparency = 1.0 - npc_vis

	# GPU-safe dynamic lighting handoff:
	# - Only ONE floor casts Omni shadows at any time!
	# - Floor 1 lights dim softly (to 40%) upstairs so looking down the stairwell still glows warmly!
	var on_f2_primary := f2_vis >= 0.55
	for l in _f1_light_base.keys():
		if not is_instance_valid(l):
			continue
		var light := l as Light3D
		var base_e := float(_f1_light_base[l])
		var scale_e := lerpf(1.0, 0.42, f2_vis)
		if light.has_method("set_energy_scale"):
			light.call("set_energy_scale", scale_e)
		else:
			light.light_energy = base_e * scale_e
	for sl in _f1_shadow_lights:
		if is_instance_valid(sl):
			sl.shadow_enabled = not on_f2_primary

	if _f2_lights != null:
		_f2_lights.visible = show_f2
	for l in _f2_light_base.keys():
		if not is_instance_valid(l):
			continue
		var light := l as Light3D
		var base_e := float(_f2_light_base[l])
		if light.has_method("set_energy_scale"):
			light.call("set_energy_scale", f2_vis)
		else:
			light.light_energy = base_e * f2_vis
	for sl in _f2_shadow_lights:
		if is_instance_valid(sl):
			sl.shadow_enabled = on_f2_primary

	# Exterior East Balcony rain streaks only emit when 2F is visible AND it is raining outside!
	if _balcony_rain != null:
		_balcony_rain.emitting = show_f2 and Hd2dWeatherController.live_rain_intensity > 0.08

	# Update current zone label for HUD readability
	if _player != null:
		var p := _player.global_position
		if p.y < 0.70:
			current_zone_name = "1F 酒馆大厅"
		elif p.y < 2.65:
			current_zone_name = "木楼梯（无缝上下楼）"
		elif p.x > 7.30:
			current_zone_name = "2F 东侧室外木阳台"
		elif p.z < -1.15 and p.x < -1.45:
			current_zone_name = "2F 西侧探窟者客房"
		elif p.z < -1.15 and p.x < 4.05:
			current_zone_name = "2F 东侧壁炉客房"
		else:
			current_zone_name = "2F 旅店走廊"
