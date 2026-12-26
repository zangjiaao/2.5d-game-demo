class_name PressurePlate
extends Node3D

signal plate_activated(flag_id: String)

@export var flag_id: String = "abyss1_plate_lit"
@export var snap_radius: float = 0.75

var is_pressed: bool = false

@onready var pad_mesh: MeshInstance3D = get_node_or_null("PadMesh") as MeshInstance3D
@onready var glow_light: OmniLight3D = get_node_or_null("GlowLight") as OmniLight3D


func _ready() -> void:
	set_pressed(false)


func set_pressed(pressed: bool) -> void:
	is_pressed = pressed
	if glow_light != null:
		glow_light.visible = pressed
	if pad_mesh != null:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.32, 0.96, 0.82) if pressed else Color(0.24, 0.30, 0.36)
		mat.emission_enabled = pressed
		mat.emission = Color(0.22, 0.92, 0.78)
		mat.emission_energy_multiplier = 2.0
		pad_mesh.material_override = mat


func check_block(block: PushBlock) -> bool:
	if is_pressed or block == null:
		return false
	var dist := Vector2(block.global_position.x - global_position.x, block.global_position.z - global_position.z).length()
	if dist <= snap_radius:
		set_pressed(true)
		block.set_locked(true, Vector3(global_position.x, block.global_position.y, global_position.z))
		AudioManager.play_sfx("victory", -7.0)
		plate_activated.emit(flag_id)
		return true
	return false
