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
	print("=== Running HD-2D Abyss RPG Chapter 1 Headless Test Suite ===")
	_test_party_state_and_save()
	_test_battle_engine_core_and_flee()
	_test_two_member_party_and_boss_mechanics()
	_test_rune_sequence_puzzle()
	_test_data_resources_and_scenes()
	print("=== Result: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _make_test_party() -> PartyState:
	var hero: CombatantData = load("res://data/combatants/hero.tres")
	var potion: ItemData = load("res://data/items/herb_potion.tres")
	var dew: ItemData = load("res://data/items/azure_dew.tres")
	var party := PartyState.new()
	party.initialize_from_hero(hero)
	party.add_item(potion, 2)
	party.add_item(dew, 1)
	return party


func _test_party_state_and_save() -> void:
	print("-- PartyState, Companion & SaveManager tests --")
	var party := _make_test_party()
	var eira: CombatantData = load("res://data/combatants/eira.tres")
	_assert(party.hp == 80 and party.mp == 24 and party.gold == 20, "Initializes Hero stats and starting gold")
	_assert(party.spend_gold(15) and party.gold == 5, "Spends gold when sufficient")
	_assert(not party.spend_gold(99), "Rejects spending gold when insufficient")

	party.add_gold(40)
	party.recruit_companion(eira)
	_assert(party.members.size() == 2 and party.has_companion("eira"), "Recruits Mechanical Girl Eira into 2-member party")

	# Equipment purchase & stat stacking
	party.add_gold(150)
	var atk_before := party.attack
	var eq_res := party.buy_equipment("steel_sword")
	_assert(eq_res["ok"] and party.attack == atk_before + 6 and party.has_equipment("steel_sword"), "Buys Steel Sword and increases Hero ATK by +6")
	var dup_eq := party.buy_equipment("steel_sword")
	_assert(not dup_eq["ok"] and dup_eq["reason"] == "already_owned", "Prevents buying duplicate equipment")

	var def_before := party.defense
	var eira_def_before := party.members[1].defense
	_assert(party.buy_equipment("delver_armor")["ok"] and party.defense == def_before + 4 and party.members[1].defense == eira_def_before + 4, "Delver Armor buffs full party DEF and HP")

	# Guild Bounty kill tracking & claim
	party.record_monster_kill("slime")
	_assert(not party.can_claim_bounty("bounty_slime"), "Bounty not claimable at 1/2 slimes")
	party.record_monster_kill("slime")
	_assert(party.can_claim_bounty("bounty_slime"), "Bounty claimable at 2/2 slimes")
	var gold_before_bounty := party.gold
	var claim := party.claim_bounty("bounty_slime", {"herb_potion": load("res://data/items/herb_potion.tres")})
	_assert(claim["ok"] and party.gold == gold_before_bounty + 60 and party.is_bounty_claimed("bounty_slime"), "Claiming bounty grants gold and marks claimed")

	var lvl := party.grant_exp(35)
	_assert(lvl["leveled_up"] and party.level == 2 and party.members[1].level == 2, "Shared EXP levels up both party members")

	party.set_quest_stage(4)
	party.set_flag("eira_awakened", true)
	party.current_zone_id = "forest"
	party.current_spawn_id = "south_exit"
	party.mark_enemy_defeated("enemy_slime_01")

	var test_save_path := "user://test_chapter1_save.json"
	_assert(SaveManager.save_game(party, test_save_path), "Saves PartyState to JSON file")

	var loaded := PartyState.new()
	var c_cat := {"hero": load("res://data/combatants/hero.tres"), "eira": eira}
	var i_cat := {
		"herb_potion": load("res://data/items/herb_potion.tres"),
		"azure_dew": load("res://data/items/azure_dew.tres"),
		"mega_potion": load("res://data/items/mega_potion.tres"),
	}
	_assert(SaveManager.load_game(loaded, c_cat, i_cat, test_save_path), "Loads PartyState back from JSON file")
	_assert(loaded.members.size() == 2 and loaded.quest_stage == 4, "Restores 2 members and quest stage")
	_assert(loaded.has_equipment("steel_sword") and loaded.is_bounty_claimed("bounty_slime"), "Restores owned equipment and claimed bounties from save")
	_assert(loaded.get_flag("eira_awakened") and loaded.is_enemy_defeated("enemy_slime_01"), "Restores world flags and defeated enemies")
	_assert(loaded.current_zone_id == "forest" and loaded.current_spawn_id == "south_exit", "Restores saved zone and spawn point")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(test_save_path))


func _test_battle_engine_core_and_flee() -> void:
	print("-- BattleEngine core & Flee tests --")
	var party := _make_test_party()
	var enc: EncounterData = load("res://data/encounters/encounter_slime.tres")
	var eng := BattleEngine.new()
	eng.setup(party, enc, 12345)

	_assert(eng.can_flee(), "Normal encounter allows fleeing")
	var flee_res := eng.execute_flee(eng.hero)
	_assert(flee_res["ok"] and eng.get_status() == BattleEngine.BattleStatus.FLED, "Flee succeeds and sets status to FLED")

	# Boss encounter forbids fleeing
	var boss_enc: EncounterData = load("res://data/encounters/encounter_boss_warden.tres")
	var boss_eng := BattleEngine.new()
	boss_eng.setup(party, boss_enc, 555)
	_assert(not boss_eng.can_flee(), "Boss encounter forbids fleeing")
	var no_flee := boss_eng.execute_flee(boss_eng.hero)
	_assert(not no_flee["ok"] and no_flee["reason"] == "cannot_flee", "Rejects flee attempt on Boss battle")

	# Defend + MP restore + item consume
	boss_eng.hero.mp = 10
	var def_r := boss_eng.execute_defend(boss_eng.hero)
	_assert(def_r["ok"] and boss_eng.hero.is_defending and boss_eng.hero.mp == 13, "Defend activates mitigation and restores +3 MP")


func _test_two_member_party_and_boss_mechanics() -> void:
	print("-- 2-Member Party, Party Heal & Boss Phase 2 / Charge tests --")
	var party := _make_test_party()
	party.recruit_companion(load("res://data/combatants/eira.tres"))
	var boss_enc: EncounterData = load("res://data/encounters/encounter_boss_warden.tres")
	var eng := BattleEngine.new()
	eng.setup(party, boss_enc, 777)

	_assert(eng.allies.size() == 2, "Spawns 2 allies (Hero + Eira) in battle")
	var eira_actor := eng.allies[1]

	# Party-wide heal (Starlit Grace)
	eng.allies[0].hp = 30
	eng.allies[1].hp = 20
	var heal_skill: SkillData = load("res://data/skills/starlit_grace.tres")
	var heal_res := eng.execute_skill(eira_actor, heal_skill, eira_actor)
	_assert(heal_res["ok"] and eng.allies[0].hp > 30 and eng.allies[1].hp > 20, "Eira's Starlit Grace heals all alive allies")

	# Boss Phase 2 trigger at <= 50% HP + Charge telegraph + AoE cleave next turn
	var boss := eng.enemies[0]
	var atk_before := boss.attack
	boss.hp = int(boss.max_hp * 0.45)
	var p2_res := eng.execute_enemy_ai(boss)
	_assert(p2_res["action"] == BattleEngine.ActionType.CHARGE and boss.phase2_triggered and boss.attack > atk_before and boss.is_charging, "Boss enters Phase 2 below 50% HP, boosts ATK, and telegraphs charge")

	var hp0 := eng.allies[0].hp
	var hp1 := eng.allies[1].hp
	var aoe_res := eng.execute_enemy_ai(boss)
	_assert(aoe_res["ok"] and aoe_res.has("hits") and eng.allies[0].hp < hp0 and eng.allies[1].hp < hp1 and not boss.is_charging, "Charged Boss unleashes AoE Abyssal Cleave hitting both allies")

	# Killing Boss grants EXP + Gold + Drop
	boss.hp = 1
	var kill := eng.execute_attack(eng.allies[0], boss)
	_assert(kill["status"] == BattleEngine.BattleStatus.VICTORY, "Defeating Boss triggers VICTORY")
	var rew := eng.compute_victory_rewards()
	_assert(rew["gold_gained"] == 130 and rew["exp_gained"] == 120, "Boss victory rewards grant expected Gold and EXP")


func _test_rune_sequence_puzzle() -> void:
	print("-- RuneSequencePuzzle tests --")
	var puz := RuneSequencePuzzle.new()
	_assert(puz.submit_id("left")["state"] == "progress", "Accepts first correct rune (left)")
	_assert(puz.submit_id("center")["state"] == "reset", "Resets sequence on wrong second rune (center)")
	_assert(puz.submit_id("left")["state"] == "progress", "Restart step 1 (left)")
	_assert(puz.submit_id("right")["state"] == "progress", "Accepts step 2 (right)")
	_assert(puz.submit_id("center")["state"] == "solved" and puz.solved, "Solves puzzle on exact left->right->center sequence")
	puz.free()


func _test_data_resources_and_scenes() -> void:
	print("-- Chapter 1 Resources & Scenes smoke tests --")
	var res_paths := [
		"res://data/combatants/hero.tres",
		"res://data/combatants/eira.tres",
		"res://data/combatants/kain.tres",
		"res://data/combatants/slime.tres",
		"res://data/combatants/crystal_slime.tres",
		"res://data/combatants/skeleton.tres",
		"res://data/combatants/abyss_beast.tres",
		"res://data/combatants/boss_warden.tres",
		"res://data/combatants/silkfang.tres",
		"res://data/combatants/hammerbeak.tres",
		"res://data/combatants/corpse_weeper.tres",
		"res://data/combatants/inbyo.tres",
		"res://data/combatants/boss_corpse_sovereign.tres",
		"res://data/encounters/encounter_slime.tres",
		"res://data/encounters/encounter_skeleton.tres",
		"res://data/encounters/encounter_forest_crisis.tres",
		"res://data/encounters/encounter_crystal_slime.tres",
		"res://data/encounters/encounter_boss_warden.tres",
		"res://data/encounters/encounter_silkfang.tres",
		"res://data/encounters/encounter_hammerbeak.tres",
		"res://data/encounters/encounter_corpse_weeper.tres",
		"res://data/encounters/encounter_inbyo.tres",
		"res://data/encounters/encounter_boss_sovereign.tres",
		"res://data/items/mega_potion.tres",
		"res://data/skills/starlight_bolt.tres",
		"res://data/skills/starlit_grace.tres",
		"res://data/skills/abyss_cleave.tres",
		"res://data/skills/silk_bind.tres",
		"res://data/skills/hammer_smash.tres",
		"res://data/skills/mimic_wail.tres",
		"res://data/skills/shadow_pounce.tres",
		"res://data/skills/sovereign_requiem.tres",
		"res://assets/art/keyart/cover_keyart.jpg",
		"res://assets/art/cg/cg_eira_rescue.jpg",
		"res://assets/art/cg/cg_town_overlook.jpg",
		"res://assets/art/cg/cg_inverted_forest.jpg",
		"res://assets/art/portraits/portrait_hero.png",
		"res://assets/art/portraits/portrait_eira.png",
		"res://assets/art/portraits/portrait_watcher.png",
		"res://assets/audio/bgm/bgm_town.mp3",
		"res://assets/audio/bgm/bgm_forest.mp3",
		"res://assets/audio/bgm/bgm_sunlit_abyss.mp3",
		"res://assets/audio/bgm/bgm_inverted_forest.mp3",
		"res://assets/audio/bgm/bgm_battle_normal.mp3",
		"res://assets/audio/bgm/bgm_battle_boss.mp3",
	]
	for p in res_paths:
		_assert(load(p) != null, "Loads resource " + p)

	var scene_paths := [
		"res://scenes/main/GameRoot.tscn",
		"res://scenes/overworld/AbyssEdgeTown.tscn",
		"res://scenes/overworld/RuinsCampOverworld.tscn",
		"res://scenes/overworld/AbyssLayer1.tscn",
		"res://scenes/overworld/AbyssLayer2.tscn",
		"res://scenes/battle/BattleArena.tscn",
		"res://scenes/ui/PauseMenu.tscn",
		"res://scenes/ui/ShopOverlay.tscn",
		"res://scenes/ui/BlacksmithOverlay.tscn",
		"res://scenes/ui/GuildBoardOverlay.tscn",
		"res://scenes/ui/TitleOverlay.tscn",
	]
	for sp in scene_paths:
		var ps: PackedScene = load(sp)
		_assert(ps != null, "Loads PackedScene " + sp)
		if ps != null:
			var inst := ps.instantiate()
			_assert(inst != null, "Instantiates " + sp)
			inst.free()
