class_name PushBlock
extends StaticBody3D

signal block_moved(new_pos: Vector3)

@export var step_distance: float = 1.0
@export var push_duration: float = 0.22

var start_position: Vector3 = Vector3.ZERO
var locked: bool = false
var _moving: bool = false

@onready var prompt_icon: Sprite3D = get_node_or_null("PromptIcon") as Sprite3D


func _ready() -> void:
	start_position = global_position
	if prompt_icon != null:
		prompt_icon.render_priority = 10
		prompt_icon.visible = false


func can_interact() -> bool:
	return not locked and not _moving


func set_prompt_visible(vis: bool) -> void:
	if prompt_icon != null:
		prompt_icon.visible = vis and can_interact()


func set_locked(is_locked: bool, snap_pos: Vector3 = Vector3.INF) -> void:
	locked = is_locked
	if snap_pos != Vector3.INF:
		global_position = snap_pos
	if locked:
		set_prompt_visible(false)


func reset_to_start() -> void:
	if locked or _moving:
		return
	global_position = start_position
	block_moved.emit(global_position)


func compute_push_dir(pusher_pos: Vector3) -> Vector3:
	var diff := Vector2(global_position.x - pusher_pos.x, global_position.z - pusher_pos.z)
	if absf(diff.x) >= absf(diff.y):
		return Vector3(1.0 if diff.x >= 0.0 else -1.0, 0.0, 0.0)
	return Vector3(0.0, 0.0, 1.0 if diff.y >= 0.0 else -1.0)


func try_push_from(pusher_pos: Vector3, pusher_rid: RID = RID()) -> bool:
	if not can_interact():
		return false
	var dir := compute_push_dir(pusher_pos)
	var dest := global_position + dir * step_distance

	# Physics raycast check so block never clips into walls, pillars, or sealed gates
	var space := get_world_3d().direct_space_state
	if space != null:
		var from := global_position + Vector3(0.0, 0.45, 0.0)
		var to := dest + Vector3(0.0, 0.45, 0.0) + dir * 0.48
		var query := PhysicsRayQueryParameters3D.create(from, to)
		var exclude: Array[RID] = [get_rid()]
		if pusher_rid.is_valid():
			exclude.append(pusher_rid)
		query.exclude = exclude
		query.collide_with_areas = false
		var hit := space.intersect_ray(query)
		if not hit.is_empty():
			AudioManager.play_sfx("ui_cancel", -8.0)
			return false

	_moving = true
	AudioManager.play_sfx("step", -6.0, 0.72)
	var tw := create_tween()
	tw.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(self, "global_position", dest, push_duration)
	await tw.finished
	_moving = false
	block_moved.emit(global_position)
	return true
