class_name BattleEngine
extends RefCounted

enum BattleStatus { ONGOING, VICTORY, DEFEAT, FLED }
enum ActionType { ATTACK, SKILL, DEFEND, ITEM, FLEE, CHARGE }


class BattleActor extends RefCounted:
	var uid: String
	var data: CombatantData
	var display_name: String
	var is_player: bool
	var is_guest: bool = false
	var slot_index: int
	var max_hp: int
	var hp: int
	var max_mp: int
	var mp: int
	var attack: int
	var defense: int
	var speed: int
	var is_defending: bool = false
	var is_charging: bool = false
	var phase2_triggered: bool = false
	var boss_turn_count: int = 0
	var skills: Array[SkillData] = []

	func is_alive() -> bool:
		return hp > 0


var party_state: PartyState
var encounter: EncounterData
var allies: Array[BattleActor] = []
var hero: BattleActor:
	get: return allies[0] if allies.size() > 0 else null
var enemies: Array[BattleActor] = []
var turn_queue: Array[BattleActor] = []
var round_number: int = 0
var fled: bool = false
var rng: RandomNumberGenerator = RandomNumberGenerator.new()


func setup(p_party: PartyState, p_encounter: EncounterData, seed_val: int = 0, guest_ally: CombatantData = null) -> void:
	party_state = p_party
	encounter = p_encounter
	allies.clear()
	enemies.clear()
	turn_queue.clear()
	round_number = 0
	fled = false
	if seed_val != 0:
		rng.seed = seed_val
	else:
		rng.randomize()

	for i in range(party_state.members.size()):
		var pm := party_state.members[i]
		var actor := BattleActor.new()
		actor.uid = "ally_%d" % i if i > 0 else "hero"
		actor.data = pm.data
		actor.display_name = pm.data.display_name if pm.data != null else "流浪剑士"
		actor.is_player = true
		actor.slot_index = i
		actor.max_hp = pm.max_hp
		actor.hp = clampi(pm.hp, 1, pm.max_hp)
		actor.max_mp = pm.max_mp
		actor.mp = clampi(pm.mp, 0, pm.max_mp)
		actor.attack = pm.attack
		actor.defense = pm.defense
		actor.speed = pm.speed
		actor.skills = pm.skills.duplicate()
		allies.append(actor)

	if guest_ally != null:
		var g := BattleActor.new()
		g.uid = "guest_0"
		g.data = guest_ally
		g.display_name = guest_ally.display_name
		g.is_player = true
		g.is_guest = true
		g.slot_index = allies.size()
		g.max_hp = guest_ally.max_hp
		g.hp = guest_ally.max_hp
		g.max_mp = guest_ally.max_mp
		g.mp = guest_ally.max_mp
		g.attack = guest_ally.attack
		g.defense = guest_ally.defense
		g.speed = guest_ally.speed
		g.skills = guest_ally.skills.duplicate()
		allies.append(g)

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
	for a in allies:
		if a.is_alive():
			candidates.append({"actor": a, "init": a.speed + rng.randi_range(-2, 2)})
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


func get_alive_allies() -> Array[BattleActor]:
	var alive: Array[BattleActor] = []
	for a in allies:
		if a.is_alive():
			alive.append(a)
	return alive


func get_alive_enemies() -> Array[BattleActor]:
	var alive: Array[BattleActor] = []
	for e in enemies:
		if e.is_alive():
			alive.append(e)
	return alive


func get_status() -> BattleStatus:
	if fled:
		return BattleStatus.FLED
	if get_alive_allies().is_empty():
		return BattleStatus.DEFEAT
	if get_alive_enemies().is_empty():
		return BattleStatus.VICTORY
	return BattleStatus.ONGOING


func can_flee() -> bool:
	if encounter == null:
		return true
	return encounter.can_flee and not encounter.is_scripted_rescue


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


func _pick_alive_ally_target(preferred: BattleActor = null) -> BattleActor:
	if preferred != null and preferred.is_alive():
		return preferred
	var alive := get_alive_allies()
	if alive.is_empty():
		return null
	return alive[rng.randi_range(0, alive.size() - 1)]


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


func execute_flee(actor: BattleActor) -> Dictionary:
	if not can_flee():
		return {
			"ok": false,
			"reason": "cannot_flee",
			"message": "强敌压迫感太强，无法逃离这场战斗！",
		}
	fled = true
	party_state.sync_members_after_battle(allies)
	return {
		"ok": true,
		"action": ActionType.FLEE,
		"actor": actor,
		"message": "%s 掩护小队成功脱离了战斗！" % actor.display_name,
		"status": BattleStatus.FLED,
	}


func execute_attack(attacker: BattleActor, target: BattleActor) -> Dictionary:
	var resolved_target := target
	if attacker.is_player:
		resolved_target = _resolve_enemy_target(target)
	else:
		resolved_target = _pick_alive_ally_target(target)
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

	# Ally-wide heal (e.g., Eira's Starlit Grace)
	if skill.target_type == SkillData.TargetType.ALLY_ALL:
		var heals: Array[Dictionary] = []
		var total_heal := 0
		for a in get_alive_allies():
			var amt: int = maxi(1, int(round(float(a.max_hp) * skill.heal_ratio)))
			var before := a.hp
			a.hp = mini(a.max_hp, a.hp + amt)
			var actual := a.hp - before
			total_heal += actual
			heals.append({"target": a, "amount": actual})
		return {
			"ok": true,
			"action": ActionType.SKILL,
			"skill": skill,
			"actor": attacker,
			"target": attacker,
			"heals": heals,
			"heal": total_heal,
			"vfx": skill.vfx_type,
			"message": "%s 施放了【%s】，治愈了全队生命！" % [attacker.display_name, skill.display_name],
			"status": get_status(),
		}

	# Self heal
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

	# AoE Attack (Boss ENEMY_ALL hits all alive allies; Player ENEMY_ALL hits all alive enemies)
	if skill.target_type == SkillData.TargetType.ENEMY_ALL:
		var targets := get_alive_enemies() if attacker.is_player else get_alive_allies()
		var hits: Array[Dictionary] = []
		var max_dmg := 0
		for t in targets:
			var aoe_calc := _compute_damage(attacker, t, skill.power_multiplier)
			var d: int = aoe_calc["damage"]
			t.hp = maxi(0, t.hp - d)
			max_dmg = maxi(max_dmg, d)
			hits.append({"target": t, "damage": d, "is_crit": aoe_calc["is_crit"]})
		return {
			"ok": true,
			"action": ActionType.SKILL,
			"skill": skill,
			"actor": attacker,
			"target": targets[0] if not targets.is_empty() else null,
			"hits": hits,
			"damage": max_dmg,
			"vfx": skill.vfx_type,
			"message": "%s 释放【%s】横扫全场！" % [attacker.display_name, skill.display_name],
			"status": get_status(),
		}

	# Single-target offensive skill
	var resolved_target := target
	if attacker.is_player:
		resolved_target = _resolve_enemy_target(target)
	else:
		resolved_target = _pick_alive_ally_target(target)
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


func execute_item(actor: BattleActor, item_id: String, target: BattleActor = null) -> Dictionary:
	if not can_use_item(item_id):
		return {"ok": false, "reason": "no_item"}
	var item: ItemData = party_state.get_item_data(item_id)
	if item == null:
		return {"ok": false, "reason": "no_item"}
	party_state.consume_item(item_id)

	var resolved := target if (target != null and target.is_alive()) else actor
	var hp_gain := 0
	var mp_gain := 0
	if item.hp_restore > 0:
		var before_hp := resolved.hp
		resolved.hp = mini(resolved.max_hp, resolved.hp + item.hp_restore)
		hp_gain = resolved.hp - before_hp
	if item.mp_restore > 0:
		var before_mp := resolved.mp
		resolved.mp = mini(resolved.max_mp, resolved.mp + item.mp_restore)
		mp_gain = resolved.mp - before_mp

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
		"target": resolved,
		"heal": hp_gain,
		"mp_restored": mp_gain,
		"vfx": SkillData.VfxType.HEAL,
		"message": "%s 对 %s 使用了【%s】，%s！" % [actor.display_name, resolved.display_name, item.display_name, effect_text],
		"status": get_status(),
	}


func execute_enemy_ai(enemy: BattleActor) -> Dictionary:
	var cid := enemy.data.id if enemy.data != null else ""

	# Layer 1 Boss: Abyssal Warden (Phase 2 at <= 50% HP + Charge Telegraph AoE)
	if cid == "boss_warden":
		enemy.boss_turn_count += 1
		if enemy.is_charging:
			enemy.is_charging = false
			if enemy.skills.size() >= 2:
				return execute_skill(enemy, enemy.skills[1], null)
		if not enemy.phase2_triggered and enemy.hp <= int(enemy.max_hp * 0.5):
			enemy.phase2_triggered = true
			enemy.attack += 4
			enemy.is_charging = true
			return {
				"ok": true,
				"action": ActionType.CHARGE,
				"actor": enemy,
				"target": enemy,
				"phase2": true,
				"message": "【二阶段】浅渊守望者低吼：『回应深渊的呼唤吧！』正在汇聚星渊之力，下回合释放全体大招（建议防御）！",
				"status": get_status(),
			}
		var cycle := 2 if enemy.phase2_triggered else 3
		if enemy.boss_turn_count % cycle == 0:
			enemy.is_charging = true
			return {
				"ok": true,
				"action": ActionType.CHARGE,
				"actor": enemy,
				"target": enemy,
				"message": "⚠ 浅渊守望者正在汇聚星渊之力！下回合将释放全体强攻【翠渊破灭斩】，建议防御！",
				"status": get_status(),
			}
		if rng.randf() < 0.45 and not enemy.skills.is_empty():
			return execute_skill(enemy, enemy.skills[0], _pick_alive_ally_target())
		return execute_attack(enemy, _pick_alive_ally_target())

	# Scripted Forest Crisis Beast: deals heavy scary hits without one-shotting Hero immediately
	if cid == "abyss_beast":
		var tgt := _pick_alive_ally_target()
		var res := execute_attack(enemy, tgt)
		return res

	var roll := rng.randf()
	if cid == "skeleton":
		if roll < 0.15:
			return execute_defend(enemy)
		elif roll < 0.40 and not enemy.skills.is_empty():
			return execute_skill(enemy, enemy.skills[0], _pick_alive_ally_target())
		return execute_attack(enemy, _pick_alive_ally_target())

	var low_hp := float(enemy.hp) <= float(enemy.max_hp) * 0.5
	var skill_chance := 0.45 if low_hp else 0.25
	if roll < skill_chance and not enemy.skills.is_empty():
		return execute_skill(enemy, enemy.skills[0], _pick_alive_ally_target())
	return execute_attack(enemy, _pick_alive_ally_target())


func compute_victory_rewards() -> Dictionary:
	var total_exp := encounter.exp_bonus
	var total_gold := encounter.gold_bonus
	for e in enemies:
		if e.data != null:
			total_exp += e.data.exp_reward
			total_gold += e.data.gold_reward
			party_state.record_monster_kill(e.data.id)
	party_state.sync_members_after_battle(allies)
	party_state.add_gold(total_gold)
	var level_info := party_state.grant_exp(total_exp)
	var drop_name := ""
	var drop_count := 0
	if encounter.drop_item != null and encounter.drop_count > 0:
		party_state.add_item(encounter.drop_item, encounter.drop_count)
		drop_name = encounter.drop_item.display_name
		drop_count = encounter.drop_count
	return {
		"exp_gained": total_exp,
		"gold_gained": total_gold,
		"leveled_up": level_info["leveled_up"],
		"new_level": level_info["new_level"],
		"drop_name": drop_name,
		"drop_count": drop_count,
	}
