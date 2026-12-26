class_name OverworldEnemy
extends CharacterBody3D

signal player_caught(encounter: EncounterData, enemy_id: String)

enum AiState { PATROL, CHASE, RETURN }

@export var enemy_id: String = "enemy_slime_01"
@export var encounter: EncounterData
@export var patrol_speed: float = 1.7
@export var chase_speed: float = 3.1
@export var return_speed: float = 2.6
@export var detect_radius: float = 4.6
@export var lose_interest_radius: float = 6.4
@export var leash_radius: float = 8.0
@export var patrol_offsets: Array[Vector3] = [Vector3(-2.0, 0.0, 0.0), Vector3(2.0, 0.0, 0.0)]
@export var anim_fps: float = 7.5
@export var gravity: float = 18.0

var ai_enabled: bool = true
var ai_state: AiState = AiState.PATROL
var home_position: Vector3 = Vector3.ZERO
var _patrol_index: int = 0
var _wait_timer: float = 0.0
var _reaggro_cooldown: float = 0.0
var _anim_t: float = 0.0
var _facing_row: int = 0
var _player: Node3D = null
var _defeated: bool = false

# Telemetry for automated regression tests
var alert_count: int = 0

@onready var sprite: Sprite3D = $Sprite3D
@onready var alert_icon: Sprite3D = $AlertIcon
@onready var trigger_area: Area3D = $TriggerArea
@onready var body_collider: CollisionShape3D = $CollisionShape3D


func _ready() -> void:
	home_position = global_position
	floor_max_angle = deg_to_rad(48.0)
	if alert_icon != null:
		alert_icon.visible = false
	if trigger_area != null:
		trigger_area.body_entered.connect(_on_trigger_body_entered)


func set_defeated(dead: bool) -> void:
	_defeated = dead
	visible = not dead
	ai_enabled = not dead
	process_mode = Node.PROCESS_MODE_DISABLED if dead else Node.PROCESS_MODE_INHERIT
	collision_layer = 0 if dead else 1
	collision_mask = 0 if dead else 1
	if body_collider != null:
		body_collider.set_deferred("disabled", dead)
		body_collider.disabled = dead
	if trigger_area != null:
		trigger_area.set_deferred("monitoring", not dead)
		trigger_area.set_deferred("monitorable", not dead)
		trigger_area.monitoring = not dead
		trigger_area.monitorable = not dead
	if dead and alert_icon != null:
		alert_icon.visible = false


func set_player_ref(p: Node3D) -> void:
	_player = p


func reset_to_home() -> void:
	global_position = home_position
	velocity = Vector3.ZERO
	ai_state = AiState.PATROL
	_patrol_index = 0
	_wait_timer = 0.6
	_reaggro_cooldown = 0.0
	if alert_icon != null:
		alert_icon.visible = false


func _set_state(next: AiState) -> void:
	if ai_state == next:
		return
	ai_state = next
	if ai_state == AiState.CHASE:
		alert_count += 1
		if alert_icon != null:
			alert_icon.visible = true
		AudioManager.play_sfx("alert", -8.0)
	else:
		if alert_icon != null:
			alert_icon.visible = false
		if ai_state == AiState.RETURN:
			_reaggro_cooldown = 1.6


func _physics_process(delta: float) -> void:
	if not visible:
		return
	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = 0.0

	if not ai_enabled:
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		return

	if _reaggro_cooldown > 0.0:
		_reaggro_cooldown = maxf(0.0, _reaggro_cooldown - delta)

	var target_vel := Vector3.ZERO
	var dist_home := Vector2(global_position.x - home_position.x, global_position.z - home_position.z).length()
	var dist_player := INF
	if _player != null:
		dist_player = Vector2(global_position.x - _player.global_position.x, global_position.z - _player.global_position.z).length()

	match ai_state:
		AiState.PATROL:
			if _player != null and _reaggro_cooldown <= 0.0 and dist_player < detect_radius and dist_home < (leash_radius - 1.5):
				_set_state(AiState.CHASE)
			elif patrol_offsets.size() > 0:
				if _wait_timer > 0.0:
					_wait_timer -= delta
				else:
					var wp := home_position + patrol_offsets[_patrol_index]
					var to_wp := Vector3(wp.x - global_position.x, 0.0, wp.z - global_position.z)
					if to_wp.length() < 0.35:
						_patrol_index = (_patrol_index + 1) % patrol_offsets.size()
						_wait_timer = 1.1
					else:
						target_vel = to_wp.normalized() * patrol_speed

		AiState.CHASE:
			if _player == null or dist_home >= leash_radius or dist_player > lose_interest_radius:
				_set_state(AiState.RETURN)
			else:
				var to_player := Vector3(_player.global_position.x - global_position.x, 0.0, _player.global_position.z - global_position.z)
				if to_player.length() > 0.1:
					target_vel = to_player.normalized() * chase_speed

		AiState.RETURN:
			# Commit to returning all the way home before allowing re-aggro (prevents leash thrashing)
			var return_target := _compute_return_waypoint()
			var to_target := Vector3(return_target.x - global_position.x, 0.0, return_target.z - global_position.z)
			if dist_home < 1.1 and absf(global_position.y - home_position.y) < 0.45:
				_set_state(AiState.PATROL)
				_wait_timer = 0.7
			elif to_target.length() > 0.1:
				target_vel = to_target.normalized() * return_speed

	velocity.x = target_vel.x
	velocity.z = target_vel.z
	move_and_slide()
	_update_anim(target_vel, delta)


func _compute_return_waypoint() -> Vector3:
	# If home is on the elevated north ruins terrace and enemy walked down the stairs,
	# route back through the stairs centerline (x=0) so it never snags on retaining walls.
	if home_position.y > 0.8 and global_position.y < 1.05:
		if global_position.z > -0.9 and absf(global_position.x) > 1.2:
			return Vector3(0.0, global_position.y, -0.75)
		if global_position.z > -3.7:
			return Vector3(0.0, home_position.y, -3.9)
	return home_position


func _update_anim(move_vec: Vector3, delta: float) -> void:
	if sprite == null:
		return
	var cols := maxi(1, sprite.hframes)
	var rows := maxi(1, sprite.vframes)
	var moving := Vector2(move_vec.x, move_vec.z).length() > 0.1
	if rows >= 4 and moving:
		if absf(move_vec.x) > absf(move_vec.z):
			_facing_row = 1 if move_vec.x > 0.0 else 3
		else:
			_facing_row = 0 if move_vec.z > 0.0 else 2
	var row := clampi(_facing_row, 0, rows - 1)
	if moving or rows == 1:
		var mult := 1.35 if ai_state == AiState.CHASE else (1.15 if ai_state == AiState.RETURN else 1.0)
		_anim_t += delta * (anim_fps * mult)
		var col := int(floor(_anim_t)) % cols
		sprite.frame = row * cols + col
	else:
		sprite.frame = row * cols


func _on_trigger_body_entered(body: Node3D) -> void:
	if not ai_enabled or not visible or encounter == null:
		return
	if body is PlayerController:
		player_caught.emit(encounter, enemy_id)
