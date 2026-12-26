class_name PartyState
extends RefCounted

signal stats_changed
signal inventory_changed
signal quest_changed


class PartyMember extends RefCounted:
	var id: String = ""
	var data: CombatantData
	var level: int = 1
	@warning_ignore("shadowed_global_identifier")
	var exp: int = 0
	var hp: int = 80
	var mp: int = 24
	var max_hp: int = 80
	var max_mp: int = 24
	var attack: int = 18
	var defense: int = 8
	var speed: int = 12
	var skills: Array[SkillData] = []

	func init_from_data(d: CombatantData) -> void:
		data = d
		id = d.id
		level = 1
		exp = 0
		max_hp = d.max_hp
		max_mp = d.max_mp
		hp = max_hp
		mp = max_mp
		attack = d.attack
		defense = d.defense
		speed = d.speed
		skills = d.skills.duplicate()

	func exp_to_next_level() -> int:
		return level * 30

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
		return {
			"exp_gained": gained,
			"leveled_up": levels_gained > 0,
			"levels_gained": levels_gained,
			"new_level": level,
		}

	func to_dict() -> Dictionary:
		return {
			"id": id,
			"level": level,
			"exp": exp,
			"hp": hp,
			"mp": mp,
			"max_hp": max_hp,
			"max_mp": max_mp,
			"attack": attack,
			"defense": defense,
			"speed": speed,
		}

	func apply_dict(d: Dictionary) -> void:
		level = int(d.get("level", level))
		exp = int(d.get("exp", exp))
		max_hp = int(d.get("max_hp", max_hp))
		max_mp = int(d.get("max_mp", max_mp))
		hp = clampi(int(d.get("hp", max_hp)), 1, max_hp)
		mp = clampi(int(d.get("mp", max_mp)), 0, max_mp)
		attack = int(d.get("attack", attack))
		defense = int(d.get("defense", defense))
		speed = int(d.get("speed", speed))


var members: Array[PartyMember] = []
var gold: int = 20
var quest_stage: int = 0
var current_zone_id: String = "town"
var current_spawn_id: String = "home_start"

# Maps item_id -> {"item": ItemData, "count": int}
var inventory: Dictionary = {}
var defeated_enemy_ids: Dictionary = {}
var opened_chest_ids: Dictionary = {}
var world_flags: Dictionary = {}

# Backward-compatible Hero accessors (members[0])
var hero_data: CombatantData:
	get: return members[0].data if members.size() > 0 else null
var level: int:
	get: return members[0].level if members.size() > 0 else 1
	set(v):
		if members.size() > 0: members[0].level = v
@warning_ignore("shadowed_global_identifier")
var exp: int:
	get: return members[0].exp if members.size() > 0 else 0
	set(v):
		if members.size() > 0: members[0].exp = v
var hp: int:
	get: return members[0].hp if members.size() > 0 else 0
	set(v):
		if members.size() > 0: members[0].hp = v
var mp: int:
	get: return members[0].mp if members.size() > 0 else 0
	set(v):
		if members.size() > 0: members[0].mp = v
var max_hp: int:
	get: return members[0].max_hp if members.size() > 0 else 80
	set(v):
		if members.size() > 0: members[0].max_hp = v
var max_mp: int:
	get: return members[0].max_mp if members.size() > 0 else 24
	set(v):
		if members.size() > 0: members[0].max_mp = v
var attack: int:
	get: return members[0].attack if members.size() > 0 else 18
	set(v):
		if members.size() > 0: members[0].attack = v
var defense: int:
	get: return members[0].defense if members.size() > 0 else 8
	set(v):
		if members.size() > 0: members[0].defense = v
var speed: int:
	get: return members[0].speed if members.size() > 0 else 12
	set(v):
		if members.size() > 0: members[0].speed = v
var skills: Array[SkillData]:
	get: return members[0].skills if members.size() > 0 else []


func initialize_from_hero(data: CombatantData) -> void:
	members.clear()
	var m := PartyMember.new()
	m.init_from_data(data)
	members.append(m)
	gold = 20
	quest_stage = 0
	current_zone_id = "town"
	current_spawn_id = "home_start"
	inventory.clear()
	defeated_enemy_ids.clear()
	opened_chest_ids.clear()
	world_flags.clear()
	stats_changed.emit()
	inventory_changed.emit()
	quest_changed.emit()


func recruit_companion(data: CombatantData) -> void:
	if data == null or has_companion(data.id):
		return
	var m := PartyMember.new()
	m.init_from_data(data)
	# Match hero's level slightly if hero already leveled up
	if members.size() > 0 and members[0].level > 1:
		var bonus_lvls := members[0].level - 1
		m.level += bonus_lvls
		m.max_hp += 12 * bonus_lvls
		m.max_mp += 4 * bonus_lvls
		m.attack += 2 * bonus_lvls
		m.defense += 2 * bonus_lvls
		m.speed += bonus_lvls
		m.hp = m.max_hp
		m.mp = m.max_mp
	members.append(m)
	stats_changed.emit()


func has_companion(member_id: String) -> bool:
	for m in members:
		if m.id == member_id:
			return true
	return false


func get_member(member_id: String) -> PartyMember:
	for m in members:
		if m.id == member_id:
			return m
	return null


func exp_to_next_level() -> int:
	return members[0].exp_to_next_level() if members.size() > 0 else 30


func full_restore() -> void:
	for m in members:
		m.hp = m.max_hp
		m.mp = m.max_mp
	stats_changed.emit()


func sync_after_battle(new_hp: int, new_mp: int) -> void:
	if members.size() > 0:
		members[0].hp = clampi(new_hp, 0, members[0].max_hp)
		members[0].mp = clampi(new_mp, 0, members[0].max_mp)
	stats_changed.emit()


func sync_members_after_battle(ally_actors: Array) -> void:
	for a in ally_actors:
		var m := get_member(a.data.id if a.data != null else "")
		if m != null:
			m.hp = clampi(a.hp, 1 if a.hp > 0 else 0, m.max_hp)
			m.mp = clampi(a.mp, 0, m.max_mp)
	stats_changed.emit()


func add_gold(amount: int) -> void:
	gold = maxi(0, gold + amount)
	stats_changed.emit()


func spend_gold(amount: int) -> bool:
	if amount < 0 or gold < amount:
		return false
	gold -= amount
	stats_changed.emit()
	return true


func set_quest_stage(stage: int) -> void:
	if stage > quest_stage:
		quest_stage = stage
		quest_changed.emit()


func set_flag(flag_id: String, value: bool = true) -> void:
	if flag_id.is_empty():
		return
	world_flags[flag_id] = value
	quest_changed.emit()


func get_flag(flag_id: String) -> bool:
	return bool(world_flags.get(flag_id, false))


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


func use_item_on_member(item_id: String, member_index: int = 0) -> bool:
	if member_index < 0 or member_index >= members.size():
		return false
	if not consume_item(item_id):
		return false
	var item := get_item_data(item_id)
	var m := members[member_index]
	if item.hp_restore > 0:
		m.hp = mini(m.max_hp, m.hp + item.hp_restore)
	if item.mp_restore > 0:
		m.mp = mini(m.max_mp, m.mp + item.mp_restore)
	stats_changed.emit()
	return true


func grant_exp(amount: int) -> Dictionary:
	var any_level_up := false
	var hero_new_lvl := level
	var total_lvls := 0
	for i in range(members.size()):
		var res := members[i].grant_exp(amount)
		if res["leveled_up"]:
			any_level_up = true
			total_lvls = maxi(total_lvls, int(res["levels_gained"]))
		if i == 0:
			hero_new_lvl = int(res["new_level"])
	stats_changed.emit()
	return {
		"exp_gained": maxi(0, amount),
		"leveled_up": any_level_up,
		"levels_gained": total_lvls,
		"new_level": hero_new_lvl,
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


func get_quest_objective_text() -> String:
	match quest_stage:
		0:
			if not get_flag("talked_elder_start"):
				return "【渊畔镇】找守火老学者领取今日收集委托"
			return "【渊畔镇】镇北口的好友凯恩似乎有急事，快去问问！"
		1:
			return "【紧急营救】立刻前往镇外森林高台，营救被困的好友米拉！"
		2:
			var has_core := get_flag("has_luminous_core")
			var has_sol := get_flag("has_conductive_solution")
			if not has_core and not has_sol:
				return "【唤醒少女】向镇上药师取「导能药液」，并击败森林史莱姆取得「微光晶核」"
			elif not has_sol:
				return "【唤醒少女】找渊畔镇药师取得「导能药液」"
			elif not has_core:
				return "【唤醒少女】前往镇外森林击败夜光史莱姆取得「微光晶核」"
			return "【唤醒少女】带着充能材料返回渊畔镇，为休眠中的机械少女充电！"
		3:
			return "【唤醒少女】与工坊旁休眠的机械少女互动，为她充能！"
		4:
			return "【开启深渊】携艾拉前往森林神庙高台，按石碑线索点亮三座符文火盆"
		5:
			if not get_flag("abyss1_gate_open"):
				return "【翠影浅渊】潜入深渊第一层，解开「推石压力板 + 共鸣晶柱」双机关"
			return "【翠影浅渊】进入中央祭坛，击败第一层守层 Boss「浅渊守望者」！"
		_:
			if not get_flag("chapter1_reported"):
				return "【第一章尾声】查看深渊二层阶梯，或返回渊畔镇向老学者汇报发现"
			return "【第一章完结】已开启深渊第二层入口，可自由探索与篝火存档"


func to_save_dict() -> Dictionary:
	var m_arr: Array = []
	for m in members:
		m_arr.append(m.to_dict())
	var inv_dict: Dictionary = {}
	for k in inventory.keys():
		inv_dict[k] = int(inventory[k]["count"])
	return {
		"version": 1,
		"gold": gold,
		"quest_stage": quest_stage,
		"current_zone_id": current_zone_id,
		"current_spawn_id": current_spawn_id,
		"members": m_arr,
		"inventory": inv_dict,
		"defeated_enemy_ids": defeated_enemy_ids.keys(),
		"opened_chest_ids": opened_chest_ids.keys(),
		"world_flags": world_flags.duplicate(),
	}


func from_save_dict(d: Dictionary, combatant_catalog: Dictionary, item_catalog: Dictionary) -> bool:
	if d.is_empty() or not d.has("members"):
		return false
	members.clear()
	for md in d["members"]:
		var cid: String = String(md.get("id", ""))
		if combatant_catalog.has(cid):
			var m := PartyMember.new()
			m.init_from_data(combatant_catalog[cid])
			m.apply_dict(md)
			members.append(m)
	if members.is_empty():
		return false

	gold = int(d.get("gold", 20))
	quest_stage = int(d.get("quest_stage", 0))
	current_zone_id = String(d.get("current_zone_id", "town"))
	current_spawn_id = String(d.get("current_spawn_id", "home_start"))

	inventory.clear()
	var inv: Dictionary = d.get("inventory", {})
	for iid in inv.keys():
		if item_catalog.has(iid):
			inventory[iid] = {"item": item_catalog[iid], "count": int(inv[iid])}

	defeated_enemy_ids.clear()
	for eid in d.get("defeated_enemy_ids", []):
		defeated_enemy_ids[String(eid)] = true

	opened_chest_ids.clear()
	for cid in d.get("opened_chest_ids", []):
		opened_chest_ids[String(cid)] = true

	world_flags = d.get("world_flags", {}).duplicate()
	stats_changed.emit()
	inventory_changed.emit()
	quest_changed.emit()
	return true
