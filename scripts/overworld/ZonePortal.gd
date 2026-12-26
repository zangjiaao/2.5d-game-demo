class_name ZonePortal
extends Area3D

signal portal_triggered(target_zone_id: String, target_spawn_id: String)

@export var target_zone_id: String = "forest"
@export var target_spawn_id: String = "south_exit"
@export var required_flag: String = ""

var _locked: bool = false
var _cooldown: float = 0.0


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	if _cooldown > 0.0:
		_cooldown = maxf(0.0, _cooldown - delta)


func set_locked(locked: bool) -> void:
	_locked = locked


func arm_cooldown(sec: float = 0.8) -> void:
	_cooldown = maxf(_cooldown, sec)


func _on_body_entered(body: Node3D) -> void:
	if _locked or _cooldown > 0.0:
		return
	if body is PlayerController:
		portal_triggered.emit(target_zone_id, target_spawn_id)
