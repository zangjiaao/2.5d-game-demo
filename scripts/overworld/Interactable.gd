class_name OverworldInteractable
extends Node3D

enum Kind { DIALOGUE, CAMPFIRE, CHEST }

@export var kind: Kind = Kind.DIALOGUE
@export var interact_id: String = ""
@export var dialogue: DialogueData
@export var anim_fps: float = 6.0
@export var animate_sprite: bool = false
@export var chest_item_1: ItemData
@export var chest_count_1: int = 2
@export var chest_item_2: ItemData
@export var chest_count_2: int = 1

var is_opened: bool = false
var _anim_t: float = 0.0

@onready var sprite: Sprite3D = get_node_or_null("Sprite3D") as Sprite3D
@onready var prompt_icon: Sprite3D = get_node_or_null("PromptIcon") as Sprite3D


func _ready() -> void:
	if prompt_icon != null:
		prompt_icon.render_priority = 10
		prompt_icon.visible = false


func _process(delta: float) -> void:
	if animate_sprite and sprite != null and sprite.hframes > 1:
		_anim_t += delta * anim_fps
		sprite.frame = int(floor(_anim_t)) % sprite.hframes
	if prompt_icon != null and prompt_icon.visible:
		prompt_icon.position.y = 1.95 + sin(Time.get_ticks_msec() * 0.006) * 0.08


func can_interact() -> bool:
	if kind == Kind.CHEST and is_opened:
		return false
	return true


func set_prompt_visible(vis: bool) -> void:
	if prompt_icon != null:
		prompt_icon.visible = vis and can_interact()


func set_chest_opened(opened: bool) -> void:
	is_opened = opened
	if kind == Kind.CHEST and sprite != null and sprite.hframes >= 2:
		sprite.frame = 1 if opened else 0
	if opened:
		set_prompt_visible(false)
