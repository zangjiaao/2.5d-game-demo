class_name CombatantData
extends Resource

@export var id: String = ""
@export var display_name: String = ""
@export var max_hp: int = 50
@export var max_mp: int = 10
@export var attack: int = 12
@export var defense: int = 5
@export var speed: int = 10
@export var exp_reward: int = 15
@export var gold_reward: int = 12
@export var is_player: bool = false
@export var is_boss: bool = false
@export var sprite_texture: Texture2D
@export var hframes: int = 8
@export var vframes: int = 4
@export var battle_row: int = 1
@export var flip_h_in_battle: bool = false
@export var battle_scale: float = 1.0
@export var foot_offset_y: float = 26.0
@export var skills: Array[SkillData] = []
