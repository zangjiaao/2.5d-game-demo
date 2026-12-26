class_name CompanionFollower
extends Node3D

@export var follow_distance: float = 1.15
@export var move_speed: float = 5.4
@export var walk_fps: float = 9.0

var _target: Node3D = null
var _trail: Array[Vector3] = []
var _anim_t: float = 0.0
var _facing_row: int = 0
var _active: bool = false

@onready var sprite: Sprite3D = $Sprite3D


func set_follow_target(target: Node3D, enabled: bool) -> void:
	_target = target
	_active = enabled
	visible = enabled
	if enabled and _target != null:
		snap_behind(_target.global_position)


func snap_behind(pos: Vector3) -> void:
	var start := pos + Vector3(-0.75, 0.0, 0.75)
	global_position = start
	_trail.clear()
	_trail.append(start)
	_trail.append(pos)
	_facing_row = 0
	if sprite != null:
		sprite.frame = 0


func _physics_process(delta: float) -> void:
	if not _active or _target == null:
		return
	var target_pos := _target.global_position
	if _trail.is_empty() or _trail[_trail.size() - 1].distance_to(target_pos) > 0.14:
		_trail.append(target_pos)
		if _trail.size() > 64:
			_trail.pop_front()

	# Find desired waypoint roughly follow_distance behind player along trail
	var desired := global_position
	var accum := 0.0
	for i in range(_trail.size() - 1, 0, -1):
		var seg := _trail[i].distance_to(_trail[i - 1])
		accum += seg
		if accum >= follow_distance:
			desired = _trail[i - 1]
			break

	var diff := desired - global_position
	var flat_dist := Vector2(diff.x, diff.z).length()
	var moving := flat_dist > 0.12
	if moving:
		var step := diff.normalized() * minf(diff.length(), move_speed * delta)
		global_position += step
		if absf(diff.x) > absf(diff.z):
			_facing_row = 1 if diff.x > 0.0 else 3
		else:
			_facing_row = 0 if diff.z > 0.0 else 2
	else:
		global_position.y = lerpf(global_position.y, target_pos.y, minf(1.0, delta * 10.0))

	if sprite != null:
		var cols := maxi(1, sprite.hframes)
		var rows := maxi(1, sprite.vframes)
		var row := clampi(_facing_row, 0, rows - 1)
		if moving:
			_anim_t += delta * walk_fps
			sprite.frame = row * cols + (int(floor(_anim_t)) % cols)
		else:
			_anim_t = 0.0
			sprite.frame = row * cols
