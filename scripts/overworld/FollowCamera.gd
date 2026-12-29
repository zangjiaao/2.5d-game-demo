class_name FollowCamera
extends Camera3D

@export var target_path: NodePath
@export var offset: Vector3 = Vector3(0.0, 10.6, 22.0)
@export var default_look_offset: Vector3 = Vector3(0.0, 0.7, 0.0)
@export var base_fov: float = 29.0
@export var smooth_speed: float = 6.5
@export var min_bounds: Vector2 = Vector2(-22.0, -22.0)
@export var max_bounds: Vector2 = Vector2(22.0, 22.0)
## Small dioramas can also constrain the aim point to keep the set edges off screen.
@export var clamp_look_target: bool = false
@export var occluder_transparency: float = 0.74
@export var fade_speed: float = 10.0

# Unified Scheme D Screen-Space Bayer Occlusion Parameters (shared across all occluders via shader_globals!)
@export var occlusion_inner_radius_1080p: float = 102.0
@export var occlusion_outer_radius_1080p: float = 185.0
@export var occlusion_center_opacity: float = 0.0
@export var occlusion_depth_margin: float = 0.50
@export var occlusion_fade_in_time: float = 0.15
@export var occlusion_fade_out_time: float = 0.25

var _target: Node3D
var _faded_meshes: Dictionary = {}
var _dof_mat: ShaderMaterial = null
var _bayer_occ_strength: float = 0.0
var _player_chest_offset: Vector3 = Vector3(0.0, 0.78, 0.0)

# Dynamic Panoramic Vista Override (for Abyss Overlook & Great Rim!)
var _in_vista: bool = false
var _vista_offset: Vector3 = Vector3(0.0, 12.2, 24.0)
var _vista_look_offset: Vector3 = Vector3(0.0, -2.2, -7.2)
var _vista_fov: float = 46.0
var _cur_offset: Vector3 = Vector3(0.0, 10.6, 22.0)
var _cur_look_offset: Vector3 = Vector3(0.0, 0.7, 0.0)


func _ready() -> void:
	_cur_offset = offset
	_cur_look_offset = default_look_offset
	fov = base_fov
	var dof_quad := get_node_or_null("DepthDofQuad") as MeshInstance3D
	if dof_quad != null and dof_quad.mesh != null:
		var m := dof_quad.get_active_material(0)
		if m is ShaderMaterial:
			_dof_mat = m.duplicate() as ShaderMaterial
			dof_quad.set_surface_override_material(0, _dof_mat)
	if not target_path.is_empty():
		_target = get_node_or_null(target_path) as Node3D
	snap_to_target()


func snap_to_target() -> void:
	if _target != null:
		global_position = _desired_pos()
		look_at(_look_target() + _cur_look_offset, Vector3.UP)
		_sync_dof_focus()
		_update_bayer_occlusion_globals(1.0)


func configure_dof_grade(haze_col: Color, haze_str: float, max_blur: float, vig_str: float, vig_col: Color, near_margin: float = 2.6, far_margin: float = 4.8, bloom_tint: Color = Color(1.0, 0.94, 0.82, 1.0), bloom_str: float = 0.54, hi_boost: float = 2.9, sat: float = 0.84) -> void:
	if _dof_mat == null:
		return
	_dof_mat.set_shader_parameter("far_haze_color", haze_col)
	_dof_mat.set_shader_parameter("far_haze_strength", haze_str)
	_dof_mat.set_shader_parameter("max_blur_px", max_blur)
	_dof_mat.set_shader_parameter("vignette_strength", vig_str)
	_dof_mat.set_shader_parameter("vignette_color", vig_col)
	_dof_mat.set_shader_parameter("focus_near_margin", near_margin)
	_dof_mat.set_shader_parameter("focus_far_margin", far_margin)
	_dof_mat.set_shader_parameter("bokeh_bloom_tint", bloom_tint)
	_dof_mat.set_shader_parameter("bokeh_bloom_strength", bloom_str)
	_dof_mat.set_shader_parameter("bokeh_highlight_boost", hi_boost)
	_dof_mat.set_shader_parameter("saturation", sat)


func set_dof_enabled(enabled: bool) -> void:
	if _dof_mat != null:
		_dof_mat.set_shader_parameter("dof_enabled", 1.0 if enabled else 0.0)


func _sync_dof_focus() -> void:
	if _dof_mat == null or _target == null:
		return
	var dist := global_position.distance_to(_target.global_position + Vector3(0.0, 0.7, 0.0))
	_dof_mat.set_shader_parameter("focus_distance", dist)


func _update_bayer_occlusion_globals(delta: float) -> void:
	if _target == null:
		return
	var vp := get_viewport()
	if vp == null:
		return
	var vp_size := vp.get_visible_rect().size
	if vp_size.x <= 1.0 or vp_size.y <= 1.0:
		return

	var chest_world := _target.global_position + _player_chest_offset
	var in_front := not is_position_behind(chest_world)
	var screen_px := unproject_position(chest_world)
	var screen_uv := Vector2(screen_px.x / vp_size.x, screen_px.y / vp_size.y)
	# Exact view-space depth along camera -Z axis (matches -VERTEX.z in fragment shader!)
	var cam_local := global_transform.affine_inverse() * chest_world
	var view_depth := maxf(0.1, -cam_local.z)

	# Detect whether ANY tagged occluder (building, roof, arch, bridge, tree) sits between camera & player!
	var occluded := in_front and _is_occluded_by_tagged_meshes(chest_world)

	# Smooth fade-in (0.15s) / fade-out (0.25s) animation (Requirement 14!)
	var goal := 1.0 if occluded else 0.0
	var dur := occlusion_fade_in_time if goal > _bayer_occ_strength else occlusion_fade_out_time
	_bayer_occ_strength = move_toward(_bayer_occ_strength, goal, delta / maxf(0.01, dur))

	RenderingServer.global_shader_parameter_set(
		&"hd2d_player_screen_depth",
		Vector4(screen_uv.x, screen_uv.y, view_depth, _bayer_occ_strength)
	)
	RenderingServer.global_shader_parameter_set(&"hd2d_player_world_pos", _target.global_position)
	RenderingServer.global_shader_parameter_set(&"hd2d_main_cam_world_pos", global_position)
	RenderingServer.global_shader_parameter_set(
		&"hd2d_occlusion_params",
		Vector4(occlusion_inner_radius_1080p, occlusion_outer_radius_1080p, occlusion_center_opacity, occlusion_depth_margin)
	)


func _is_occluded_by_tagged_meshes(chest_world: Vector3) -> bool:
	var tree := get_tree()
	if tree == null:
		return false
	var occluders := tree.get_nodes_in_group("hd2d_occluder")
	if occluders.is_empty():
		return false

	var cam_pos := global_position
	var py := _target.global_position.y
	# 5 sample points covering player head, chest, feet & left/right shoulder margins
	var samples: Array[Vector3] = [
		chest_world,
		_target.global_position + Vector3(0.0, 1.32, 0.0),
		_target.global_position + Vector3(0.0, 0.28, 0.0),
		chest_world + Vector3(-0.42, 0.0, 0.0),
		chest_world + Vector3(0.42, 0.0, 0.0),
	]

	for node in occluders:
		if not (node is MeshInstance3D):
			continue
		var mi := node as MeshInstance3D
		if not mi.visible or mi.mesh == null:
			continue
		var aabb: AABB = mi.global_transform * mi.mesh.get_aabb()
		# Ignore occluders entirely below player's feet
		if aabb.end.y <= py + 0.10:
			continue
		# For mixed terrace (shared with floor slab), test only above player feet!
		if mi.get_meta("hd2d_is_mixed_terrace", false):
			aabb = AABB(Vector3(aabb.position.x, maxf(aabb.position.y, py + 0.15), aabb.position.z),
				Vector3(aabb.size.x, maxf(0.1, aabb.end.y - maxf(aabb.position.y, py + 0.15)), aabb.size.z))
		# For walkable bridges: if player is ON TOP of the bridge deck, only trigger if parapet/arch rises above chest!
		if mi.get_meta("hd2d_is_bridge", false) and py >= aabb.end.y - 1.15:
			continue

		for pt in samples:
			var dist_to_pt := cam_pos.distance_to(pt)
			# If standing inside concave arch/roof AABB (e.g. under Stone Arch Bridge!), it's occluding!
			if aabb.has_point(pt) and aabb.end.y > py + 0.45:
				return true
			var hit = aabb.intersects_segment(cam_pos, pt)
			if hit != null:
				var hit_dist := cam_pos.distance_to(hit as Vector3)
				if hit_dist < dist_to_pt - 0.35:
					return true
	return false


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
	var goal_look := _vista_look_offset if _in_vista else default_look_offset
	var goal_fov := _vista_fov if _in_vista else base_fov
	_cur_offset = _cur_offset.lerp(goal_off, blend)
	_cur_look_offset = _cur_look_offset.lerp(goal_look, blend)
	fov = lerpf(fov, goal_fov, blend)

	var desired := _desired_pos()
	global_position = global_position.lerp(desired, 1.0 - exp(-smooth_speed * delta))
	look_at(_look_target() + _cur_look_offset, Vector3.UP)
	_sync_dof_focus()
	_update_bayer_occlusion_globals(delta)
	_update_occlusion_fade(delta)


func _look_target() -> Vector3:
	return _bounded_target() if clamp_look_target else _target.global_position


func _desired_pos() -> Vector3:
	return _bounded_target() + _cur_offset


func _bounded_target() -> Vector3:
	var tx := clampf(_target.global_position.x, min_bounds.x, max_bounds.x)
	var tz := clampf(_target.global_position.z, min_bounds.y, max_bounds.y)
	return Vector3(tx, _target.global_position.y, tz)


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
