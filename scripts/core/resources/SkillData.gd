class_name SkillData
extends Resource

enum TargetType { ENEMY_SINGLE, SELF, ALLY_ALL, ENEMY_ALL }
enum VfxType { SLASH, EMBER, HEAL, BEAM }

@export var id: String = ""
@export var display_name: String = ""
@export var description: String = ""
@export var mp_cost: int = 0
@export var power_multiplier: float = 1.0
@export var heal_ratio: float = 0.0
@export var target_type: TargetType = TargetType.ENEMY_SINGLE
@export var vfx_type: VfxType = VfxType.SLASH
