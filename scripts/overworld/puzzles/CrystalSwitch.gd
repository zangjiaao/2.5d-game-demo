class_name CrystalSwitch
extends OverworldInteractable

signal crystal_activated(flag_id: String)

@export var flag_id: String = "abyss1_crystal_lit"

var is_lit: bool = false

@onready var glow_light: OmniLight3D = get_node_or_null("GlowLight") as OmniLight3D


func _ready() -> void:
	super._ready()
	set_lit(false)


func can_interact() -> bool:
	return not is_lit


func set_lit(lit: bool) -> void:
	is_lit = lit
	if sprite != null and sprite.hframes >= 2:
		sprite.frame = 1 if lit else 0
	if glow_light != null:
		glow_light.visible = lit
	if lit:
		set_prompt_visible(false)


func activate() -> void:
	if not is_lit:
		set_lit(true)
		AudioManager.play_sfx("heal", -6.0)
		crystal_activated.emit(flag_id)
