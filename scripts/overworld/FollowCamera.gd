class_name FollowCamera
extends Camera3D

@export var target_path: NodePath
@export var offset: Vector3 = Vector3(0.0, 10.6, 22.0)
@export var base_fov: float = 29.0
@export var smooth_speed: float = 6.5
@export var min_bounds: Vector2 = Vector2(-22.0, -22.0)
@export var max_bounds: Vector2 = Vector2(22.0, 22.0)
@export var occluder_transparency: float = 0.74
@export var fade_speed: float = 10.0

var _target: Node3D
var _faded_meshes: Dictionary = {}
var _dof_mat: ShaderMaterial = null

# Dynamic Panoramic Vista Override (for Abyss Overlook & Great Rim!)
var _in_vista: bool = false
var _vista_offset: Vector3 = Vector3(0.0, 12.2, 24.0)
var _vista_look_offset: Vector3 = Vector3(0.0, -2.2, -7.2)
var _vista_fov: float = 46.0
var _cur_offset: Vector3 = Vector3(0.0, 10.6, 22.0)
var _cur_look_offset: Vector3 = Vector3(0.0, 0.7, 0.0)


func _ready() -> void:
	_cur_offset = offset
	fov = base_fov
	var dof_quad := get_node_or_null("DepthDofQuad") as MeshInstance3D
	if dof_quad != null and dof_quad.mesh != null:
		var m := dof_quad.get_active_material(0)
		if m is ShaderMaterial:
			_dof_mat = m.duplicate() as ShaderMaterial
			dof_quad.set_surface_override_material(0, _dof_mat)
	if not target_path.is_empty():
		_target = get_node_or_null(target_path) as Node3D
	if _target != null:
		global_position = _desired_pos()
		look_at(_target.global_position + _cur_look_offset, Vector3.UP)
		_sync_dof_focus()


func configure_dof_grade(haze_col: Color, haze_str: float, max_blur: float, vig_str: float, vig_col: Color, near_margin: float = 2.6, far_margin: float = 4.8, halo_col: Color = Color(1.0, 0.84, 0.56, 1.0), halo_str: float = 0.30, flare_str: float = 0.85) -> void:
	if _dof_mat == null:
		return
	_dof_mat.set_shader_parameter("far_haze_color", haze_col)
	_dof_mat.set_shader_parameter("far_haze_strength", haze_str)
	_dof_mat.set_shader_parameter("max_blur_px", max_blur)
	_dof_mat.set_shader_parameter("vignette_strength", vig_str)
	_dof_mat.set_shader_parameter("vignette_color", vig_col)
	_dof_mat.set_shader_parameter("focus_near_margin", near_margin)
	_dof_mat.set_shader_parameter("focus_far_margin", far_margin)
	_dof_mat.set_shader_parameter("sun_halo_color", halo_col)
	_dof_mat.set_shader_parameter("sun_halo_strength", halo_str)
	_dof_mat.set_shader_parameter("lens_flare_strength", flare_str)


func set_dof_enabled(enabled: bool) -> void:
	if _dof_mat != null:
		_dof_mat.set_shader_parameter("dof_enabled", 1.0 if enabled else 0.0)


func _sync_dof_focus() -> void:
	if _dof_mat == null or _target == null:
		return
	var dist := global_position.distance_to(_target.global_position + Vector3(0.0, 0.7, 0.0))
	_dof_mat.set_shader_parameter("focus_distance", dist)
	# Subtle photographic parallax: lens flare sun anchor drifts gently as camera pans horizontally!
	var sun_u := clampf(0.48 - global_position.x * 0.0045, 0.34, 0.62)
	_dof_mat.set_shader_parameter("sun_screen_uv", Vector2(sun_u, 0.03))


func enter_vista(vista_cam_offset: Vector3, v_look: Vector3, v_fov: float) -> void:
	_in_vista = true
	_vista_offset = vista_cam_offset
	_vista_look_offset = v_look
	_vista_fov = v_fov


func exit_vista() -> void:
	_in_vista = false


func is_in_vista() -> bool:
	return _in_vista


func _process(delta: float) -> void:
	if _target == null:
		return
	var blend := 1.0 - exp(-4.2 * delta)
	var goal_off := _vista_offset if _in_vista else offset
	var goal_look := _vista_look_offset if _in_vista else Vector3(0.0, 0.7, 0.0)
	var goal_fov := _vista_fov if _in_vista else base_fov
	_cur_offset = _cur_offset.lerp(goal_off, blend)
	_cur_look_offset = _cur_look_offset.lerp(goal_look, blend)
	fov = lerpf(fov, goal_fov, blend)

	var desired := _desired_pos()
	global_position = global_position.lerp(desired, 1.0 - exp(-smooth_speed * delta))
	look_at(_target.global_position + _cur_look_offset, Vector3.UP)
	_sync_dof_focus()
	_update_occlusion_fade(delta)


func _desired_pos() -> Vector3:
	var tx := clampf(_target.global_position.x, min_bounds.x, max_bounds.x)
	var tz := clampf(_target.global_position.z, min_bounds.y, max_bounds.y)
	return Vector3(tx, _target.global_position.y, tz) + _cur_offset


func _update_occlusion_fade(delta: float) -> void:
	var world := get_world_3d()
	if world == null or world.direct_space_state == null:
		return
	var space := world.direct_space_state

	var hit_meshes: Dictionary = {}
	var target_rid: RID = (_target as CollisionObject3D).get_rid() if _target is CollisionObject3D else RID()
	var sample_offsets: Array[Vector3] = [
		Vector3(0.0, 0.75, 0.0),
		Vector3(0.0, 1.25, 0.0),
		Vector3(-0.45, 0.85, 0.0),
		Vector3(0.45, 0.85, 0.0),
	]

	for off: Vector3 in sample_offsets:
		var dest: Vector3 = _target.global_position + off
		var exclude: Array[RID] = []
		if target_rid.is_valid():
			exclude.append(target_rid)
		for _step in range(5):
			var query := PhysicsRayQueryParameters3D.create(global_position, dest)
			query.exclude = exclude
			query.collide_with_areas = false
			var hit := space.intersect_ray(query)
			if hit.is_empty():
				break
			var collider = hit.get("collider")
			if collider is CollisionObject3D:
				exclude.append((collider as CollisionObject3D).get_rid())
			else:
				break
			if _is_valid_occluder(collider, hit.get("normal", Vector3.ZERO)):
				_collect_meshes_for_collider(collider, hit_meshes)

	for m in hit_meshes.keys():
		if not _faded_meshes.has(m):
			_faded_meshes[m] = 0.0

	var to_remove: Array = []
	var blend := 1.0 - exp(-fade_speed * delta)
	for m in _faded_meshes.keys():
		if not is_instance_valid(m):
			to_remove.append(m)
			continue
		var goal := occluder_transparency if hit_meshes.has(m) else 0.0
		var next_val := lerpf(float(_faded_meshes[m]), goal, blend)
		if absf(next_val - goal) < 0.01:
			next_val = goal
		_faded_meshes[m] = next_val
		(m as GeometryInstance3D).transparency = next_val
		if goal == 0.0 and next_val <= 0.005:
			(m as GeometryInstance3D).transparency = 0.0
			to_remove.append(m)

	for m in to_remove:
		_faded_meshes.erase(m)


func _is_valid_occluder(collider: Object, _hit_normal: Vector3) -> bool:
	# Only explicitly tagged hollow-interior roofs/trunks fade out; solid town walls & houses NEVER vanish!
	# Occluded player visibility behind solid buildings is handled cleanly by Player's OccludedSilhouette X-ray shader.
	if not (collider is StaticBody3D):
		return false
	return (collider as Node).is_in_group("occlusion_fadeable")


func _collect_meshes_for_collider(collider: Node, out_map: Dictionary) -> void:
	for child in collider.get_children():
		if child is GeometryInstance3D:
			out_map[child] = true
	var parent := collider.get_parent()
	if parent != null:
		var roof := parent.get_node_or_null(collider.name + "_Roof")
		if roof != null:
			for rc in roof.get_children():
				if rc is GeometryInstance3D:
					out_map[rc] = true
