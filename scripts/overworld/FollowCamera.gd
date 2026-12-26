class_name FollowCamera
extends Camera3D

@export var target_path: NodePath
@export var offset: Vector3 = Vector3(0.0, 8.2, 11.2)
@export var smooth_speed: float = 6.5
@export var min_bounds: Vector2 = Vector2(-10.5, -9.5)
@export var max_bounds: Vector2 = Vector2(10.5, 9.5)
@export var occluder_transparency: float = 0.74
@export var fade_speed: float = 10.0

var _target: Node3D
# Tracks MeshInstance3D -> current fade target (0.0 opaque, occluder_transparency faded)
var _faded_meshes: Dictionary = {}


func _ready() -> void:
	if not target_path.is_empty():
		_target = get_node_or_null(target_path) as Node3D
	if _target != null:
		global_position = _desired_pos()
		look_at(_target.global_position + Vector3(0.0, 0.7, 0.0), Vector3.UP)


func _process(delta: float) -> void:
	if _target == null:
		return
	var desired := _desired_pos()
	global_position = global_position.lerp(desired, 1.0 - exp(-smooth_speed * delta))
	look_at(_target.global_position + Vector3(0.0, 0.7, 0.0), Vector3.UP)
	_update_occlusion_fade(delta)


func _desired_pos() -> Vector3:
	var tx := clampf(_target.global_position.x, min_bounds.x, max_bounds.x)
	var tz := clampf(_target.global_position.z, min_bounds.y, max_bounds.y)
	return Vector3(tx, _target.global_position.y, tz) + offset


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
		# Cast repeatedly through overlapping occluders (e.g. pillar + wall)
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

	# Register newly hit meshes
	for m in hit_meshes.keys():
		if not _faded_meshes.has(m):
			_faded_meshes[m] = 0.0

	# Smoothly interpolate transparency and release fully opaque meshes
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


func _is_valid_occluder(collider: Object, hit_normal: Vector3) -> bool:
	if not (collider is StaticBody3D):
		return false
	var node := collider as Node3D
	var nname := node.name
	# Never fade walkable floors, terraces, ramps, push blocks, or invisible boundary walls
	if nname.contains("Ground") or nname.contains("Floor") or nname.contains("Meadow") or nname.contains("Terrace") or nname.contains("Ramp") or nname.contains("Bound") or nname.contains("PushBlock"):
		return false
	# Skip flat floor tops below player feet
	if hit_normal.y > 0.85 and node.global_position.y < _target.global_position.y + 0.3:
		return false
	return true


func _collect_meshes_for_collider(collider: Node, out_map: Dictionary) -> void:
	for child in collider.get_children():
		if child is GeometryInstance3D:
			out_map[child] = true
	# Also fade matching House roof sibling (e.g. ElderWorkshop -> ElderWorkshop_Roof)
	var parent := collider.get_parent()
	if parent != null:
		var roof := parent.get_node_or_null(collider.name + "_Roof")
		if roof != null:
			for rc in roof.get_children():
				if rc is GeometryInstance3D:
					out_map[rc] = true
