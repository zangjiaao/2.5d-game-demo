class_name PartyState
extends RefCounted

signal stats_changed
signal inventory_changed

var hero_data: CombatantData
var level: int = 1
var exp: int = 0
var hp: int = 80
var mp: int = 24
var max_hp: int = 80
var max_mp: int = 24
var attack: int = 18
var defense: int = 8
var speed: int = 12
var skills: Array[SkillData] = []

# Maps item_id -> {"item": ItemData, "count": int}
var inventory: Dictionary = {}
var defeated_enemy_ids: Dictionary = {}
var opened_chest_ids: Dictionary = {}


func initialize_from_hero(data: CombatantData) -> void:
	hero_data = data
	level = 1
	exp = 0
	max_hp = data.max_hp
	max_mp = data.max_mp
	hp = max_hp
	mp = max_mp
	attack = data.attack
	defense = data.defense
	speed = data.speed
	skills = data.skills.duplicate()
	inventory.clear()
	defeated_enemy_ids.clear()
	opened_chest_ids.clear()
	stats_changed.emit()
	inventory_changed.emit()


func exp_to_next_level() -> int:
	return level * 30


func full_restore() -> void:
	hp = max_hp
	mp = max_mp
	stats_changed.emit()


func sync_after_battle(new_hp: int, new_mp: int) -> void:
	hp = clampi(new_hp, 0, max_hp)
	mp = clampi(new_mp, 0, max_mp)
	stats_changed.emit()


func add_item(item: ItemData, count: int = 1) -> void:
	if item == null or count <= 0:
		return
	if inventory.has(item.id):
		inventory[item.id]["count"] += count
	else:
		inventory[item.id] = {"item": item, "count": count}
	inventory_changed.emit()


func get_item_count(item_id: String) -> int:
	if not inventory.has(item_id):
		return 0
	return int(inventory[item_id]["count"])


func get_item_data(item_id: String) -> ItemData:
	if not inventory.has(item_id):
		return null
	return inventory[item_id]["item"]


func get_all_items() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for key in inventory.keys():
		result.append(inventory[key])
	return result


func consume_item(item_id: String) -> bool:
	if get_item_count(item_id) <= 0:
		return false
	inventory[item_id]["count"] -= 1
	inventory_changed.emit()
	return true


func grant_exp(amount: int) -> Dictionary:
	var gained := maxi(0, amount)
	exp += gained
	var levels_gained := 0
	while exp >= exp_to_next_level():
		exp -= exp_to_next_level()
		level += 1
		levels_gained += 1
		max_hp += 15
		max_mp += 4
		attack += 3
		defense += 2
		speed += 1
		hp = mini(max_hp, hp + 15)
		mp = mini(max_mp, mp + 4)
	stats_changed.emit()
	return {
		"exp_gained": gained,
		"leveled_up": levels_gained > 0,
		"levels_gained": levels_gained,
		"new_level": level,
	}


func mark_enemy_defeated(enemy_id: String) -> void:
	if not enemy_id.is_empty():
		defeated_enemy_ids[enemy_id] = true


func is_enemy_defeated(enemy_id: String) -> bool:
	return defeated_enemy_ids.has(enemy_id)


func mark_chest_opened(chest_id: String) -> void:
	if not chest_id.is_empty():
		opened_chest_ids[chest_id] = true


func is_chest_opened(chest_id: String) -> bool:
	return opened_chest_ids.has(chest_id)
