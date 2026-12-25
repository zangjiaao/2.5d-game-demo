extends SceneTree

var _passed: int = 0
var _failed: int = 0


func _assert(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("  [PASS] ", label)
	else:
		_failed += 1
		push_error("  [FAIL] " + label)


func _initialize() -> void:
	print("=== Running HD-2D RPG Headless Test Suite ===")
	_test_party_state()
	_test_battle_engine_core()
	_test_battle_engine_victory_and_defeat()
	_test_data_resources_and_scenes()
	print("=== Result: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _make_test_party() -> PartyState:
	var slash := SkillData.new()
	slash.id = "slash_wave"
	slash.display_name = "裂空斩"
	slash.mp_cost = 6
	slash.power_multiplier = 1.65
	slash.target_type = SkillData.TargetType.ENEMY_SINGLE

	var mend := SkillData.new()
	mend.id = "ember_mend"
	mend.display_name = "篝火祈愿"
	mend.mp_cost = 5
	mend.heal_ratio = 0.45
	mend.target_type = SkillData.TargetType.SELF

	var hero := CombatantData.new()
	hero.id = "hero"
	hero.display_name = "流浪剑士"
	hero.max_hp = 80
	hero.max_mp = 24
	hero.attack = 18
	hero.defense = 8
	hero.speed = 12
	hero.is_player = true
	hero.skills = [slash, mend]

	var potion := ItemData.new()
	potion.id = "herb_potion"
	potion.display_name = "草药药水"
	potion.hp_restore = 40

	var dew := ItemData.new()
	dew.id = "azure_dew"
	dew.display_name = "蓝晶露"
	dew.mp_restore = 15

	var party := PartyState.new()
	party.initialize_from_hero(hero)
	party.add_item(potion, 2)
	party.add_item(dew, 1)
	return party


func _make_test_encounter(enemy_hp: int = 42, enemy_atk: int = 14) -> EncounterData:
	var slime := CombatantData.new()
	slime.id = "slime"
	slime.display_name = "夜光史莱姆"
	slime.max_hp = enemy_hp
	slime.attack = enemy_atk
	slime.defense = 4
	slime.speed = 8
	slime.exp_reward = 25

	var drop := ItemData.new()
	drop.id = "herb_potion"
	drop.display_name = "草药药水"
	drop.hp_restore = 40

	var enc := EncounterData.new()
	enc.encounter_id = "test_slime"
	enc.enemy_units = [slime]
	enc.exp_bonus = 10
	enc.drop_item = drop
	enc.drop_count = 1
	return enc


func _test_party_state() -> void:
	print("-- PartyState tests --")
	var party := _make_test_party()
	_assert(party.hp == 80 and party.mp == 24, "Initializes full HP/MP from Hero CombatantData")
	_assert(party.get_item_count("herb_potion") == 2, "Adds starting inventory items")
	_assert(party.consume_item("herb_potion"), "Consumes existing item")
	_assert(party.get_item_count("herb_potion") == 1, "Decrements item count after consume")
	_assert(not party.consume_item("nonexistent"), "Rejects consuming missing item")

	var lvl := party.grant_exp(35)
	_assert(lvl["leveled_up"] == true and party.level == 2, "Levels up when EXP crosses threshold (30)")
	_assert(party.max_hp == 95 and party.attack == 21 and party.exp == 5, "Applies level-up stat bonuses and carries remainder EXP")

	party.mark_enemy_defeated("enemy_slime_01")
	_assert(party.is_enemy_defeated("enemy_slime_01"), "Tracks defeated enemy IDs")


func _test_battle_engine_core() -> void:
	print("-- BattleEngine core tests --")
	var party := _make_test_party()
	var enc := _make_test_encounter(100, 20)
	var eng := BattleEngine.new()
	eng.setup(party, enc, 12345)

	_assert(eng.enemies.size() == 1, "Spawns encounter enemy units")
	_assert(eng.get_status() == BattleEngine.BattleStatus.ONGOING, "Initial battle status is ONGOING")

	# Normal attack
	var hp_before := eng.enemies[0].hp
	var atk_res := eng.execute_attack(eng.hero, eng.enemies[0])
	_assert(atk_res["ok"] and eng.enemies[0].hp < hp_before, "Hero attack reduces enemy HP")

	# Skill MP deduction & damage
	var slash := eng.hero.skills[0]
	var mp_before := eng.hero.mp
	var sk_res := eng.execute_skill(eng.hero, slash, eng.enemies[0])
	_assert(sk_res["ok"] and eng.hero.mp == mp_before - slash.mp_cost, "Skill deducts MP and deals damage")

	# Insufficient MP guard
	eng.hero.mp = 2
	var fail_sk := eng.execute_skill(eng.hero, slash, eng.enemies[0])
	_assert(not fail_sk["ok"] and fail_sk["reason"] == "insufficient_mp", "Rejects skill when MP is insufficient")

	# Defend halves damage and restores +3 MP
	eng.hero.mp = 10
	var def_res := eng.execute_defend(eng.hero)
	_assert(def_res["ok"] and eng.hero.is_defending and eng.hero.mp == 13, "Defend sets stance and restores +3 MP")
	var hero_hp_before := eng.hero.hp
	var e_hit := eng.execute_attack(eng.enemies[0], eng.hero)
	_assert(e_hit["ok"] and (hero_hp_before - eng.hero.hp) <= 16, "Defend mitigates incoming enemy damage")

	# Heal skill clamps to max_hp
	eng.hero.hp = 40
	eng.hero.mp = 20
	var mend := eng.hero.skills[1]
	var heal_res := eng.execute_skill(eng.hero, mend, eng.hero)
	_assert(heal_res["ok"] and eng.hero.hp == 76, "Ember Mend restores 45% max HP (36 HP)")

	# Item consumption and empty-stock guard
	eng.hero.hp = 30
	var item_res := eng.execute_item(eng.hero, "herb_potion")
	_assert(item_res["ok"] and eng.hero.hp == 70 and party.get_item_count("herb_potion") == 1, "Potion heals +40 HP and decrements stock")
	party.consume_item("herb_potion")
	var empty_item := eng.execute_item(eng.hero, "herb_potion")
	_assert(not empty_item["ok"] and empty_item["reason"] == "no_item", "Rejects item when stock is 0")


func _test_battle_engine_victory_and_defeat() -> void:
	print("-- BattleEngine victory/defeat tests --")
	var party := _make_test_party()
	var enc := _make_test_encounter(10, 10)
	var eng := BattleEngine.new()
	eng.setup(party, enc, 42)

	var res := eng.execute_attack(eng.hero, eng.enemies[0])
	_assert(res["status"] == BattleEngine.BattleStatus.VICTORY, "Killing last enemy transitions to VICTORY")
	var rewards := eng.compute_victory_rewards()
	_assert(rewards["exp_gained"] == 35 and rewards["leveled_up"] == true, "Victory rewards grant EXP and level up")
	_assert(party.get_item_count("herb_potion") == 3, "Victory rewards add drop item to inventory")

	# Defeat check
	var eng2 := BattleEngine.new()
	eng2.setup(party, _make_test_encounter(50, 200), 99)
	eng2.hero.hp = 5
	var kill_hero := eng2.execute_attack(eng2.enemies[0], eng2.hero)
	_assert(kill_hero["status"] == BattleEngine.BattleStatus.DEFEAT, "Hero HP reaching 0 transitions to DEFEAT")


func _test_data_resources_and_scenes() -> void:
	print("-- Resource & Scene smoke tests --")
	var paths := [
		"res://data/skills/slash_wave.tres",
		"res://data/skills/ember_mend.tres",
		"res://data/items/herb_potion.tres",
		"res://data/items/azure_dew.tres",
		"res://data/dialogues/elder_intro.tres",
		"res://data/dialogues/campfire_rest.tres",
		"res://data/dialogues/signpost_ruins.tres",
	]
	for p in paths:
		var r := load(p)
		_assert(r != null, "Loads resource " + p)

	var optional_assets := [
		"res://data/combatants/hero.tres",
		"res://data/combatants/slime.tres",
		"res://data/combatants/skeleton.tres",
		"res://data/encounters/encounter_slime.tres",
		"res://data/encounters/encounter_skeleton.tres",
	]
	for p in optional_assets:
		var r := load(p)
		_assert(r != null, "Loads combat/encounter resource " + p)

	var scene_paths := [
		"res://scenes/main/GameRoot.tscn",
		"res://scenes/overworld/RuinsCampOverworld.tscn",
		"res://scenes/battle/BattleArena.tscn",
	]
	for sp in scene_paths:
		if ResourceLoader.exists(sp):
			var ps: PackedScene = load(sp)
			_assert(ps != null, "Loads PackedScene " + sp)
			if ps != null:
				var inst := ps.instantiate()
				_assert(inst != null, "Instantiates " + sp)
				inst.free()
		else:
			_assert(false, "Scene exists: " + sp)
