class_name PartyState
extends RefCounted

signal stats_changed
signal inventory_changed
signal quest_changed

const EQUIPMENT_CATALOG := [
	{"id": "steel_sword", "name": "精钢探窟镐", "desc": "莉诺攻击 +6", "price": 55, "target": "hero", "atk": 6, "def": 0, "hp": 0, "mp": 0},
	{"id": "starlight_blade", "name": "星陨符文镐", "desc": "莉诺攻击 +13", "price": 110, "target": "hero", "atk": 13, "def": 0, "hp": 0, "mp": 0},
	{"id": "star_amplifier", "name": "星能增幅核", "desc": "诺亚攻击 +6、最大MP +10", "price": 65, "target": "eira", "atk": 6, "def": 0, "hp": 0, "mp": 10},
	{"id": "delver_armor", "name": "探窟抗咒斗篷", "desc": "全队防御 +4、最大HP +20", "price": 60, "target": "all", "atk": 0, "def": 4, "hp": 20, "mp": 0},
]

const BOUNTY_CATALOG := [
	{"id": "bounty_slime", "title": "微光古林清剿", "desc": "在镇外森林击败 2 只夜光史莱姆", "monster_id": "slime", "goal": 2, "gold": 60, "item_id": "herb_potion", "item_count": 2},
	{"id": "bounty_skeleton", "title": "神庙骷髅讨伐", "desc": "击败森林神庙的遗迹骷髅兵", "monster_id": "skeleton", "goal": 1, "gold": 80, "item_id": "azure_dew", "item_count": 2},
	{"id": "bounty_layer1", "title": "阿比斯浅层生态调查", "desc": "在深界一层击败 2 只丝牙蛇或锤喙鸟", "monster_id": "layer1_fauna", "goal": 2, "gold": 110, "item_id": "mega_potion", "item_count": 1},
	{"id": "bounty_layer2", "title": "诱惑之森泣尸鸟讨伐", "desc": "在深界二层击败 2 只泣尸鸟或暗影茵必幼", "monster_id": "layer2_fauna", "goal": 2, "gold": 160, "item_id": "mega_potion", "item_count": 2},
]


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
var current_zone_id: String = "orphanage"
var current_spawn_id: String = "lino_bed"

var inventory: Dictionary = {}
var defeated_enemy_ids: Dictionary = {}
var opened_chest_ids: Dictionary = {}
var world_flags: Dictionary = {}
var owned_equipment: Dictionary = {}
var bounty_kills: Dictionary = {}
var claimed_bounties: Dictionary = {}
var quests: QuestManager = QuestManager.new()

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
	get:
		if members.size() > 0:
			return members[0].skills
		var empty: Array[SkillData] = []
		return empty


func initialize_from_hero(data: CombatantData) -> void:
	members.clear()
	var m := PartyMember.new()
	m.init_from_data(data)
	members.append(m)
	gold = 20
	quest_stage = 0
	current_zone_id = "orphanage"
	current_spawn_id = "lino_bed"
	inventory.clear()
	defeated_enemy_ids.clear()
	opened_chest_ids.clear()
	world_flags.clear()
	owned_equipment.clear()
	bounty_kills.clear()
	claimed_bounties.clear()
	quests.reset_for_new_game()
	stats_changed.emit()
	inventory_changed.emit()
	quest_changed.emit()


func recruit_companion(data: CombatantData) -> void:
	if data == null or has_companion(data.id):
		return
	var m := PartyMember.new()
	m.init_from_data(data)
	if members.size() > 0 and members[0].level > 1:
		var bonus_lvls := members[0].level - 1
		m.level += bonus_lvls
		m.max_hp += 12 * bonus_lvls
		m.max_mp += 4 * bonus_lvls
		m.attack += 2 * bonus_lvls
		m.defense += 2 * bonus_lvls
		m.speed += bonus_lvls
	# Retroactively apply any already-bought equipment affecting this companion
	for eq in EQUIPMENT_CATALOG:
		if owned_equipment.has(eq["id"]):
			var tgt: String = eq["target"]
			if tgt == "all" or tgt == m.id:
				m.attack += int(eq["atk"])
				m.defense += int(eq["def"])
				m.max_hp += int(eq["hp"])
				m.max_mp += int(eq["mp"])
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


func has_equipment(equip_id: String) -> bool:
	return owned_equipment.has(equip_id)


func buy_equipment(equip_id: String) -> Dictionary:
	if owned_equipment.has(equip_id):
		return {"ok": false, "reason": "already_owned"}
	var entry: Dictionary = {}
	for eq in EQUIPMENT_CATALOG:
		if eq["id"] == equip_id:
			entry = eq
			break
	if entry.is_empty():
		return {"ok": false, "reason": "unknown_equipment"}
	var price: int = int(entry["price"])
	if not spend_gold(price):
		return {"ok": false, "reason": "insufficient_gold"}
	owned_equipment[equip_id] = true
	var tgt: String = entry["target"]
	for m in members:
		if tgt == "all" or tgt == m.id:
			m.attack += int(entry["atk"])
			m.defense += int(entry["def"])
			m.max_hp += int(entry["hp"])
			m.max_mp += int(entry["mp"])
			m.hp = mini(m.max_hp, m.hp + int(entry["hp"]))
			m.mp = mini(m.max_mp, m.mp + int(entry["mp"]))
	stats_changed.emit()
	return {"ok": true, "name": entry["name"], "desc": entry["desc"]}


func get_owned_equipment_names() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for eq in EQUIPMENT_CATALOG:
		if owned_equipment.has(eq["id"]):
			out.append(String(eq["name"]))
	return out


func record_monster_kill(monster_id: String) -> void:
	if monster_id.is_empty():
		return
	bounty_kills[monster_id] = int(bounty_kills.get(monster_id, 0)) + 1
	if monster_id == "silkfang" or monster_id == "hammerbeak" or monster_id == "crystal_slime":
		bounty_kills["layer1_fauna"] = int(bounty_kills.get("layer1_fauna", 0)) + 1
	elif monster_id == "corpse_weeper" or monster_id == "inbyo":
		bounty_kills["layer2_fauna"] = int(bounty_kills.get("layer2_fauna", 0)) + 1


func get_bounty_progress(bounty_id: String) -> int:
	for b in BOUNTY_CATALOG:
		if b["id"] == bounty_id:
			return mini(int(b["goal"]), int(bounty_kills.get(b["monster_id"], 0)))
	return 0


func is_bounty_claimed(bounty_id: String) -> bool:
	return claimed_bounties.has(bounty_id)


func can_claim_bounty(bounty_id: String) -> bool:
	if is_bounty_claimed(bounty_id):
		return false
	for b in BOUNTY_CATALOG:
		if b["id"] == bounty_id:
			return int(bounty_kills.get(b["monster_id"], 0)) >= int(b["goal"])
	return false


func claim_bounty(bounty_id: String, item_catalog: Dictionary) -> Dictionary:
	if not can_claim_bounty(bounty_id):
		return {"ok": false}
	for b in BOUNTY_CATALOG:
		if b["id"] == bounty_id:
			claimed_bounties[bounty_id] = true
			add_gold(int(b["gold"]))
			var item_name := ""
			var iid: String = b["item_id"]
			if item_catalog.has(iid):
				add_item(item_catalog[iid], int(b["item_count"]))
				item_name = (item_catalog[iid] as ItemData).display_name
			return {"ok": true, "title": b["title"], "gold": int(b["gold"]), "item_name": item_name, "item_count": int(b["item_count"])}
	return {"ok": false}


func set_quest_stage(stage: int) -> void:
	if stage > quest_stage:
		quest_stage = stage
		quests.sync_from_legacy_stage(quest_stage)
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
				return "【晨星孤儿院】在室内找班长艾德文报到（也可出门逛环渊之城、去探窟酒馆找黑笛巴克大叔）"
			return "【环渊之城】走出孤儿院，东门旁的好友托比气喘吁吁地跑回来了，快去问问！"
		1:
			return "【紧急营救】从东门进入镇外广阔森林，与托比一起赶往东侧「森林神庙高台」营救米拉！"
		2:
			var has_core := get_flag("has_luminous_core")
			var has_sol := get_flag("has_conductive_solution")
			if not has_core and not has_sol:
				return "【唤醒诺亚】向集市或酒馆二楼药师取「导能药液」，并击败森林西侧古林史莱姆取得「微光晶核」"
			elif not has_sol:
				return "【唤醒诺亚】找集市或酒馆二楼药师取得「导能药液」"
			elif not has_core:
				return "【唤醒诺亚】前往森林西侧微光古林击败夜光史莱姆取得「微光晶核」"
			return "【唤醒诺亚】带齐材料返回西侧高台，为休眠中的机械少年充能唤醒！"
		3:
			return "【唤醒诺亚】前往西侧高台孤儿院工坊旁，为休眠中的机械少年充能！"
		4:
			return "【午夜启程】携诺亚前往森林东侧「星辉神庙」，按石碑线索（左→右→中）点亮三座火盆启动吊台"
		5:
			if current_zone_id != "abyss_1":
				return "【下潜深渊】前往森林最北端「大深渊绝壁崖口」，乘坐探窟升降吊台下潜深界一层！"
			if not get_flag("abyss1_gate_open"):
				return "【深界一层·晨曦绿谷】跨越瀑布吊桥，激活西崖推石压力板与东崖共鸣晶柱！"
			return "【深界一层·晨曦绿谷】前往北侧露天祈祷祭坛，击败一层守层头目「浅渊守望者」！"
		6:
			if current_zone_id != "abyss_2":
				return "【踏入逆风迷林】前往深界一层北悬崖，乘索道下潜至深界二层「逆风迷林」！"
			if not get_flag("abyss2_gate_open"):
				return "【深界二层·逆风迷林】探访穹枝堡垒见守渊卿维尔，并点亮三座遗物共鸣灯塔驱散紫瘴！"
			return "【深界二层·逆风迷林】迎战北侧林海霸主「逆森泣尸巨枭」，抵达深界三层大断层断崖！"
		_:
			if not get_flag("chapter1_reported"):
				return "【第一章大结局】在深界三层大断层崖口查看先辈纪念碑，或返回环渊之城向班长汇报！"
			return "【第一章完结】已解锁双层深渊全地图，可自由探索、清支线、购神装！"


func to_save_dict() -> Dictionary:
	var m_arr: Array = []
	for m in members:
		m_arr.append(m.to_dict())
	var inv_dict: Dictionary = {}
	for k in inventory.keys():
		inv_dict[k] = int(inventory[k]["count"])
	return {
		"version": 3,
		"gold": gold,
		"quest_stage": quest_stage,
		"current_zone_id": current_zone_id,
		"current_spawn_id": current_spawn_id,
		"members": m_arr,
		"inventory": inv_dict,
		"defeated_enemy_ids": defeated_enemy_ids.keys(),
		"opened_chest_ids": opened_chest_ids.keys(),
		"world_flags": world_flags.duplicate(),
		"owned_equipment": owned_equipment.keys(),
		"bounty_kills": bounty_kills.duplicate(),
		"claimed_bounties": claimed_bounties.keys(),
		"quests": quests.to_save_dict(),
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

	owned_equipment.clear()
	for eq_id in d.get("owned_equipment", []):
		owned_equipment[String(eq_id)] = true

	bounty_kills = d.get("bounty_kills", {}).duplicate()

	claimed_bounties.clear()
	for bid in d.get("claimed_bounties", []):
		claimed_bounties[String(bid)] = true

	if d.has("quests") and d["quests"] is Dictionary:
		quests.from_save_dict(d["quests"])
	else:
		quests.reset_for_new_game()
		quests.sync_from_legacy_stage(quest_stage)

	stats_changed.emit()
	inventory_changed.emit()
	quest_changed.emit()
	return true
