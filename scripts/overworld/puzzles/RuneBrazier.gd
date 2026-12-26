class_name RuneBrazier
extends OverworldInteractable

signal brazier_toggled(brazier_id: String)

@export var brazier_id: String = "left"

var is_lit: bool = false

@onready var flame_light: OmniLight3D = get_node_or_null("FlameLight") as OmniLight3D


func _ready() -> void:
	super._ready()
	set_lit(false)


func can_interact() -> bool:
	return not is_lit


func set_lit(lit: bool) -> void:
	is_lit = lit
	if sprite != null and sprite.hframes >= 2:
		sprite.frame = 1 if lit else 0
	if flame_light != null:
		flame_light.visible = lit
	if lit:
		set_prompt_visible(false)


func activate() -> void:
	if not is_lit:
		brazier_toggled.emit(brazier_id)
