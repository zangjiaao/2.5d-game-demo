class_name BattleEngine
extends RefCounted

enum BattleStatus { ONGOING, VICTORY, DEFEAT }
enum ActionType { ATTACK, SKILL, DEFEND, ITEM }


class BattleActor extends RefCounted:
	var uid: String
	var data: CombatantData
	var display_name: String
	var is_player: bool
	var slot_index: int
	var max_hp: int
	var hp: int
	var max_mp: int
	var mp: int
	var attack: int
	var defense: int
	var speed: int
	var is_defending: bool = false
	var skills: Array[SkillData] = []

	func is_alive() -> bool:
		return hp > 0


var party_state: PartyState
var encounter: EncounterData
var hero: BattleActor
var enemies: Array[BattleActor] = []
var turn_queue: Array[BattleActor] = []
var round_number: int = 0
var rng: RandomNumberGenerator = RandomNumberGenerator.new()


func setup(p_party: PartyState, p_encounter: EncounterData, seed_val: int = 0) -> void:
	party_state = p_party
	encounter = p_encounter
	enemies.clear()
	turn_queue.clear()
	round_number = 0
	if seed_val != 0:
		rng.seed = seed_val
	else:
		rng.randomize()

	hero = BattleActor.new()
	hero.uid = "hero"
	hero.data = party_state.hero_data
	hero.display_name = party_state.hero_data.display_name if party_state.hero_data != null else "流浪剑士"
	hero.is_player = true
	hero.slot_index = 0
	hero.max_hp = party_state.max_hp
	hero.hp = clampi(party_state.hp, 1, party_state.max_hp)
	hero.max_mp = party_state.max_mp
	hero.mp = clampi(party_state.mp, 0, party_state.max_mp)
	hero.attack = party_state.attack
	hero.defense = party_state.defense
	hero.speed = party_state.speed
	hero.skills = party_state.skills.duplicate()

	var counts: Dictionary = {}
	for i in range(encounter.enemy_units.size()):
		var unit_data: CombatantData = encounter.enemy_units[i]
		counts[unit_data.id] = int(counts.get(unit_data.id, 0)) + 1

	var seen: Dictionary = {}
	for i in range(encounter.enemy_units.size()):
		var unit_data: CombatantData = encounter.enemy_units[i]
		var actor := BattleActor.new()
		actor.uid = "enemy_%d" % i
		actor.data = unit_data
		if int(counts.get(unit_data.id, 0)) > 1:
			seen[unit_data.id] = int(seen.get(unit_data.id, 0)) + 1
			var suffix := String.chr(64 + int(seen[unit_data.id]))
			actor.display_name = "%s %s" % [unit_data.display_name, suffix]
		else:
			actor.display_name = unit_data.display_name
		actor.is_player = false
		actor.slot_index = i
		actor.max_hp = unit_data.max_hp
		actor.hp = unit_data.max_hp
		actor.max_mp = unit_data.max_mp
		actor.mp = unit_data.max_mp
		actor.attack = unit_data.attack
		actor.defense = unit_data.defense
		actor.speed = unit_data.speed
		actor.skills = unit_data.skills.duplicate()
		enemies.append(actor)

	start_new_round()


func start_new_round() -> void:
	round_number += 1
	var candidates: Array[Dictionary] = []
	if hero.is_alive():
		candidates.append({"actor": hero, "init": hero.speed + rng.randi_range(-2, 2)})
	for e in enemies:
		if e.is_alive():
			candidates.append({"actor": e, "init": e.speed + rng.randi_range(-2, 2)})
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a["init"] == b["init"]:
			return a["actor"].is_player and not b["actor"].is_player
		return a["init"] > b["init"]
	)
	turn_queue.clear()
	for entry in candidates:
		turn_queue.append(entry["actor"])


func get_alive_enemies() -> Array[BattleActor]:
	var alive: Array[BattleActor] = []
	for e in enemies:
		if e.is_alive():
			alive.append(e)
	return alive


func get_status() -> BattleStatus:
	if not hero.is_alive():
		return BattleStatus.DEFEAT
	if get_alive_enemies().is_empty():
		return BattleStatus.VICTORY
	return BattleStatus.ONGOING


func peek_next_actor() -> BattleActor:
	while not turn_queue.is_empty():
		var a: BattleActor = turn_queue[0]
		if a.is_alive():
			return a
		turn_queue.pop_front()
	if get_status() == BattleStatus.ONGOING:
		start_new_round()
		return turn_queue[0] if not turn_queue.is_empty() else null
	return null


func pop_next_actor() -> BattleActor:
	var next := peek_next_actor()
	if next != null and not turn_queue.is_empty():
		turn_queue.pop_front()
		next.is_defending = false
	return next


func get_upcoming_turn_order() -> Array[BattleActor]:
	var out: Array[BattleActor] = []
	for a in turn_queue:
		if a.is_alive():
			out.append(a)
	return out


func can_use_skill(actor: BattleActor, skill: SkillData) -> bool:
	return actor != null and skill != null and actor.mp >= skill.mp_cost


func can_use_item(item_id: String) -> bool:
	return party_state != null and party_state.get_item_count(item_id) > 0


func _resolve_enemy_target(preferred: BattleActor) -> BattleActor:
	if preferred != null and preferred.is_alive():
		return preferred
	var alive := get_alive_enemies()
	return alive[0] if not alive.is_empty() else null


func _compute_damage(attacker: BattleActor, target: BattleActor, multiplier: float) -> Dictionary:
	var raw: float = float(attacker.attack) * multiplier - float(target.defense) * 0.5
	var variance: float = rng.randf_range(0.9, 1.1)
	var is_crit: bool = rng.randf() < 0.15
	var dmg_f: float = maxf(1.0, raw * variance)
	if is_crit:
		dmg_f *= 1.5
	if target.is_defending:
		dmg_f *= 0.5
	var dmg: int = maxi(1, int(round(dmg_f)))
	return {"damage": dmg, "is_crit": is_crit, "was_defended": target.is_defending}


func execute_attack(attacker: BattleActor, target: BattleActor) -> Dictionary:
	var resolved_target := target
	if attacker.is_player:
		resolved_target = _resolve_enemy_target(target)
	if resolved_target == null:
		return {"ok": false, "reason": "no_target"}

	var calc := _compute_damage(attacker, resolved_target, 1.0)
	var dmg: int = calc["damage"]
	resolved_target.hp = maxi(0, resolved_target.hp - dmg)
	var msg := "%s 攻击了 %s，造成 %d 点伤害！" % [attacker.display_name, resolved_target.display_name, dmg]
	if calc["is_crit"]:
		msg = "会心一击！" + msg
	return {
		"ok": true,
		"action": ActionType.ATTACK,
		"actor": attacker,
		"target": resolved_target,
		"damage": dmg,
		"is_crit": calc["is_crit"],
		"vfx": SkillData.VfxType.SLASH,
		"message": msg,
		"status": get_status(),
	}


func execute_skill(attacker: BattleActor, skill: SkillData, target: BattleActor = null) -> Dictionary:
	if not can_use_skill(attacker, skill):
		return {"ok": false, "reason": "insufficient_mp"}
	attacker.mp = maxi(0, attacker.mp - skill.mp_cost)

	if skill.target_type == SkillData.TargetType.SELF or skill.heal_ratio > 0.0:
		var heal_amt: int = maxi(1, int(round(float(attacker.max_hp) * skill.heal_ratio)))
		var before := attacker.hp
		attacker.hp = mini(attacker.max_hp, attacker.hp + heal_amt)
		var actual := attacker.hp - before
		return {
			"ok": true,
			"action": ActionType.SKILL,
			"skill": skill,
			"actor": attacker,
			"target": attacker,
			"heal": actual,
			"vfx": skill.vfx_type,
			"message": "%s 施放了【%s】，恢复了 %d 点生命！" % [attacker.display_name, skill.display_name, actual],
			"status": get_status(),
		}

	var resolved_target := target
	if attacker.is_player:
		resolved_target = _resolve_enemy_target(target)
	elif resolved_target == null:
		resolved_target = hero
	if resolved_target == null:
		return {"ok": false, "reason": "no_target"}

	var calc := _compute_damage(attacker, resolved_target, skill.power_multiplier)
	var dmg: int = calc["damage"]
	resolved_target.hp = maxi(0, resolved_target.hp - dmg)
	var msg := "%s 施放【%s】命中 %s，造成 %d 点伤害！" % [attacker.display_name, skill.display_name, resolved_target.display_name, dmg]
	if calc["is_crit"]:
		msg = "会心一击！" + msg
	return {
		"ok": true,
		"action": ActionType.SKILL,
		"skill": skill,
		"actor": attacker,
		"target": resolved_target,
		"damage": dmg,
		"is_crit": calc["is_crit"],
		"vfx": skill.vfx_type,
		"message": msg,
		"status": get_status(),
	}


func execute_defend(actor: BattleActor) -> Dictionary:
	actor.is_defending = true
	var mp_before := actor.mp
	var mp_gain := 3 if actor.is_player else 0
	if mp_gain > 0:
		actor.mp = mini(actor.max_mp, actor.mp + mp_gain)
	var actual_mp := actor.mp - mp_before
	var msg := "%s 摆出防御架势！（受到伤害减半" % actor.display_name
	if actual_mp > 0:
		msg += "，恢复 %d MP）" % actual_mp
	else:
		msg += "）"
	return {
		"ok": true,
		"action": ActionType.DEFEND,
		"actor": actor,
		"target": actor,
		"mp_restored": actual_mp,
		"message": msg,
		"status": get_status(),
	}


func execute_item(actor: BattleActor, item_id: String) -> Dictionary:
	if not can_use_item(item_id):
		return {"ok": false, "reason": "no_item"}
	var item: ItemData = party_state.get_item_data(item_id)
	if item == null:
		return {"ok": false, "reason": "no_item"}
	party_state.consume_item(item_id)

	var hp_gain := 0
	var mp_gain := 0
	if item.hp_restore > 0:
		var before_hp := actor.hp
		actor.hp = mini(actor.max_hp, actor.hp + item.hp_restore)
		hp_gain = actor.hp - before_hp
	if item.mp_restore > 0:
		var before_mp := actor.mp
		actor.mp = mini(actor.max_mp, actor.mp + item.mp_restore)
		mp_gain = actor.mp - before_mp

	var parts: PackedStringArray = PackedStringArray()
	if hp_gain > 0:
		parts.append("恢复 %d HP" % hp_gain)
	if mp_gain > 0:
		parts.append("恢复 %d MP" % mp_gain)
	var effect_text := "，".join(parts) if not parts.is_empty() else "但状态已满"
	return {
		"ok": true,
		"action": ActionType.ITEM,
		"item": item,
		"actor": actor,
		"target": actor,
		"heal": hp_gain,
		"mp_restored": mp_gain,
		"vfx": SkillData.VfxType.HEAL,
		"message": "%s 使用了【%s】，%s！" % [actor.display_name, item.display_name, effect_text],
		"status": get_status(),
	}


func execute_enemy_ai(enemy: BattleActor) -> Dictionary:
	var roll := rng.randf()
	var is_skeleton := enemy.data != null and enemy.data.id == "skeleton"
	if is_skeleton:
		if roll < 0.15:
			return execute_defend(enemy)
		elif roll < 0.40 and not enemy.skills.is_empty():
			return execute_skill(enemy, enemy.skills[0], hero)
		return execute_attack(enemy, hero)

	# Slime or generic enemy
	var low_hp := float(enemy.hp) <= float(enemy.max_hp) * 0.5
	var skill_chance := 0.45 if low_hp else 0.25
	if roll < skill_chance and not enemy.skills.is_empty():
		return execute_skill(enemy, enemy.skills[0], hero)
	return execute_attack(enemy, hero)


func compute_victory_rewards() -> Dictionary:
	var total_exp := encounter.exp_bonus
	for e in enemies:
		if e.data != null:
			total_exp += e.data.exp_reward
	party_state.sync_after_battle(hero.hp, hero.mp)
	var level_info := party_state.grant_exp(total_exp)
	var drop_name := ""
	var drop_count := 0
	if encounter.drop_item != null and encounter.drop_count > 0:
		party_state.add_item(encounter.drop_item, encounter.drop_count)
		drop_name = encounter.drop_item.display_name
		drop_count = encounter.drop_count
	return {
		"exp_gained": total_exp,
		"leveled_up": level_info["leveled_up"],
		"new_level": level_info["new_level"],
		"drop_name": drop_name,
		"drop_count": drop_count,
	}
