class_name EncounterData
extends Resource

@export var encounter_id: String = ""
@export var title: String = ""
@export var enemy_units: Array[CombatantData] = []
@export var exp_bonus: int = 0
@export var drop_item: ItemData
@export var drop_count: int = 1
