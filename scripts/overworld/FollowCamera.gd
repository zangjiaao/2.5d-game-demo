class_name FollowCamera
extends Camera3D

@export var target_path: NodePath
@export var offset: Vector3 = Vector3(0.0, 8.2, 11.2)
@export var smooth_speed: float = 6.5
@export var min_bounds: Vector2 = Vector2(-10.5, -9.5)
@export var max_bounds: Vector2 = Vector2(10.5, 9.5)

var _target: Node3D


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


func _desired_pos() -> Vector3:
	var tx := clampf(_target.global_position.x, min_bounds.x, max_bounds.x)
	var tz := clampf(_target.global_position.z, min_bounds.y, max_bounds.y)
	return Vector3(tx, _target.global_position.y, tz) + offset
