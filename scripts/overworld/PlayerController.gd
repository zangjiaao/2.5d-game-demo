class_name PlayerController
extends CharacterBody3D

signal interact_pressed(interactable: Node)

@export var move_speed: float = 4.6
@export var lowest_floor := -4.8
@export var gravity: float = 18.0
@export var walk_fps: float = 9.0

var control_enabled: bool = true
var facing_row: int = 0 # 0=S, 1=E, 2=N, 3=W
var _anim_time: float = 0.0
var step_sound := "step"
var _step_timer: float = 0.0
var _nearby_interactables: Array[Node] = []
var _current_target: Node = null
var _last_safe_pos: Vector3 = Vector3.ZERO
var _has_safe_pos: bool = false

@onready var sprite: Sprite3D = $Sprite3D
@onready var interact_area: Area3D = $InteractArea
@onready var _silhouette_mesh: MeshInstance3D = get_node_or_null("OccludedSilhouette") as MeshInstance3D
var _silhouette_mat: ShaderMaterial = null


func _ready() -> void:
	floor_max_angle = deg_to_rad(54.0)
	floor_snap_length = 0.35
	if interact_area != null:
		interact_area.area_entered.connect(_on_area_entered)
		interact_area.area_exited.connect(_on_area_exited)
	if _silhouette_mesh != null:
		var m := _silhouette_mesh.get_active_material(0)
		if m is ShaderMaterial:
			_silhouette_mat = m.duplicate() as ShaderMaterial
			_silhouette_mesh.set_surface_override_material(0, _silhouette_mat)
	_update_sprite_frame(false, 0.0)


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = 0.0

	var input_vec := Vector2.ZERO
	if control_enabled:
		input_vec = Input.get_vector("move_left", "move_right", "move_up", "move_down")

	var moving := input_vec.length() > 0.1
	if moving:
		var dir := input_vec.normalized()
		velocity.x = dir.x * move_speed
		velocity.z = dir.y * move_speed
		if absf(dir.x) > absf(dir.y):
			facing_row = 1 if dir.x > 0.0 else 3
		else:
			facing_row = 0 if dir.y > 0.0 else 2
	else:
		velocity.x = move_toward(velocity.x, 0.0, move_speed * 10.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, move_speed * 10.0 * delta)
		_step_timer = 0.08

	move_and_slide()
	if moving and is_on_floor() and get_position_delta().length_squared() > 0.000001:
		_step_timer -= delta
		if _step_timer <= 0.0:
			_step_timer = 0.34
			AudioManager.play_sfx(step_sound, -14.0, randf_range(0.92, 1.08))
	if is_on_floor() and global_position.y >= lowest_floor:
		_last_safe_pos = global_position
		_has_safe_pos = true
	elif global_position.y < lowest_floor - 3.7 and _has_safe_pos:
		global_position = _last_safe_pos + Vector3(0.0, 0.25, 0.0)
		velocity = Vector3.ZERO
	_update_sprite_frame(moving, delta)
	_refresh_nearest_interactable()


func _unhandled_input(event: InputEvent) -> void:
	if not control_enabled:
		return
	if event.is_action_pressed("interact") and _current_target != null:
		get_viewport().set_input_as_handled()
		interact_pressed.emit(_current_target)


func _update_sprite_frame(moving: bool, delta: float) -> void:
	if sprite == null:
		return
	var cols := maxi(1, sprite.hframes)
	var rows := maxi(1, sprite.vframes)
	var row := clampi(facing_row, 0, rows - 1)
	var col := 0
	if moving:
		_anim_time += delta * walk_fps
		col = int(floor(_anim_time)) % cols
		sprite.frame = row * cols + col
	else:
		_anim_time = 0.0
		sprite.frame = row * cols
	if _silhouette_mat != null:
		_silhouette_mat.set_shader_parameter("frame_uv_scale", Vector2(1.0 / float(cols), 1.0 / float(rows)))
		_silhouette_mat.set_shader_parameter("frame_uv_offset", Vector2(float(col) / float(cols), float(row) / float(rows)))


func _on_area_entered(area: Area3D) -> void:
	var owner_node := area.get_parent()
	if owner_node != null and owner_node.has_method("set_prompt_visible"):
		if not _nearby_interactables.has(owner_node):
			_nearby_interactables.append(owner_node)


func _on_area_exited(area: Area3D) -> void:
	var owner_node := area.get_parent()
	if _nearby_interactables.has(owner_node):
		_nearby_interactables.erase(owner_node)
		if owner_node.has_method("set_prompt_visible"):
			owner_node.set_prompt_visible(false)


func _refresh_nearest_interactable() -> void:
	var best: Node = null
	var best_dist := INF
	for i in range(_nearby_interactables.size() - 1, -1, -1):
		var n := _nearby_interactables[i]
		if not is_instance_valid(n) or not n.visible:
			_nearby_interactables.remove_at(i)
			continue
		if n.has_method("can_interact") and not n.can_interact():
			n.set_prompt_visible(false)
			continue
		var d := global_position.distance_squared_to(n.global_position)
		if d < best_dist:
			best_dist = d
			best = n

	if _current_target != best:
		if is_instance_valid(_current_target) and _current_target.has_method("set_prompt_visible"):
			_current_target.set_prompt_visible(false)
		_current_target = best
	if is_instance_valid(_current_target) and _current_target.has_method("set_prompt_visible"):
		_current_target.set_prompt_visible(control_enabled)
