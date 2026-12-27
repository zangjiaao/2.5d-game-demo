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
	_test_quest_manager_and_dialogue_scripts()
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


func _test_quest_manager_and_dialogue_scripts() -> void:
	print("-- QuestManager & Data-Driven Branching DialogueScriptRunner tests --")
	var party := _make_test_party()
	var i_cat := {
		"herb_potion": load("res://data/items/herb_potion.tres"),
		"azure_dew": load("res://data/items/azure_dew.tres"),
		"mega_potion": load("res://data/items/mega_potion.tres"),
	}
	_assert(party.quests != null and party.quests.is_quest_active("main_prologue_crisis"), "New game initializes main prologue quest in QuestManager")
	_assert(party.quests.get_unlocked_notes().size() >= 2, "New game unlocks starting Abyss Explorer Notes")

	# Test branching script: villager_overlook -> accept sq_rusty_bell
	var runner := DialogueScriptRunner.new()
	_assert(runner.begin("villager_overlook", party, i_cat), "Loads villager_overlook JSON branching script")
	_assert(runner.get_visible_choices().size() == 3, "Exposes 3 branching choices on overlook start node")
	var pick0 := runner.select_choice(0)
	_assert(not pick0["finished"] and party.quests.is_quest_active("sq_rusty_bell"), "Picking choice 0 starts sq_rusty_bell side quest")
	_assert(party.quests.get_active_side_quest_count() == 1, "Tracks 1 active side quest")

	# Test route switching on villager_market once sq_rusty_bell is active
	var m_runner := DialogueScriptRunner.new()
	_assert(m_runner.begin("villager_market", party, i_cat), "Routes villager_market to bell_clue when sq_rusty_bell active")
	m_runner.execute_current_node_actions()
	_assert(party.get_flag("bell_story_learned"), "Executing bell_clue sets bell_story_learned flag")

	# Return to villager_overlook -> completes sq_rusty_bell & grants gold + potion!
	var gold_before := party.gold
	var ov2 := DialogueScriptRunner.new()
	_assert(ov2.begin("villager_overlook", party, i_cat), "Routes villager_overlook to bell_return after clue learned")
	ov2.execute_current_node_actions()
	_assert(party.quests.is_quest_completed("sq_rusty_bell") and party.gold == gold_before + 35, "Completes sq_rusty_bell and grants 35G reward")

	# Test moral dilemma branching on villager_market (sq_whispering_egg -> release)
	var m2 := DialogueScriptRunner.new()
	_assert(m2.begin("villager_market", party, i_cat) and m2.get_visible_choices().size() == 3, "Routes villager_market to egg_dilemma choice branch")
	var mega_before := party.get_item_count("mega_potion")
	m2.select_choice(0)
	_assert(party.get_flag("egg_released") and party.quests.is_quest_completed("sq_whispering_egg") and party.get_item_count("mega_potion") == mega_before + 1, "Choosing release completes sq_whispering_egg and grants Mega Potion")

	# Test npc_watcher_will deferred open_shop action & journal note unlocks
	var w_runner := DialogueScriptRunner.new()
	_assert(w_runner.begin("npc_watcher_will", party, i_cat), "Loads npc_watcher_will JSON script")
	w_runner.execute_current_node_actions()
	_assert(party.get_flag("met_watcher_will") and party.quests.get_unlocked_notes().size() >= 4, "Watcher Will unlocks Sealed Letter & Nalu trace journal notes")

	# Test Prologue Orphanage cast JSON scripts (Edwin, Toby, Mila, Bark)
	var ed_r := DialogueScriptRunner.new()
	_assert(ed_r.begin("npc_elder_town", party, i_cat), "Loads Edwin (npc_elder_town) Prologue JSON script")
	ed_r.execute_current_node_actions()
	_assert(party.get_flag("talked_elder_start"), "Edwin Stage 0 sets talked_elder_start flag")
	var tb_r := DialogueScriptRunner.new()
	_assert(tb_r.begin("npc_friend_a", party, i_cat), "Loads Toby (npc_friend_a) crisis JSON script")
	tb_r.execute_current_node_actions()
	_assert(party.quest_stage == 1, "Toby crisis dialogue advances quest_stage to 1")
	var bk_r := DialogueScriptRunner.new()
	_assert(bk_r.begin("npc_bark", party, i_cat), "Loads Black Whistle Bark (npc_bark) Sealed Letter JSON script")
	bk_r.execute_current_node_actions()
	_assert(party.get_flag("bark_letter_seen"), "Bark delivers Mother Serena's Sealed Letter")
	var ml_r := DialogueScriptRunner.new()
	_assert(ml_r.begin("npc_friend_b_town", party, i_cat), "Loads Mila (npc_friend_b_town) Prologue JSON script")

	# Verify QuestManager persists through SaveManager v3 JSON!
	var save_p := "user://test_quest_v3_save.json"
	_assert(SaveManager.save_game(party, save_p), "Saves v3 PartyState with QuestManager")
	var restored := PartyState.new()
	var c_cat := {"hero": load("res://data/combatants/hero.tres"), "eira": load("res://data/combatants/eira.tres")}
	_assert(SaveManager.load_game(restored, c_cat, i_cat, save_p), "Loads v3 save back cleanly")
	_assert(restored.quests.is_quest_completed("sq_rusty_bell") and restored.quests.is_quest_completed("sq_whispering_egg") and restored.quests.get_unlocked_notes().size() >= 4, "Restores completed side quests & unlocked journal notes from save")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(save_p))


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
		"res://assets/sprites/characters/npc_bark.png",
		"res://assets/art/keyart/cover_keyart.jpg",
		"res://assets/art/cg/cg_eira_rescue.jpg",
		"res://assets/art/cg/cg_town_overlook.jpg",
		"res://assets/art/cg/cg_inverted_forest.jpg",
		"res://assets/art/portraits/portrait_hero.png",
		"res://assets/art/portraits/portrait_eira.png",
		"res://assets/art/portraits/portrait_watcher.png",
		"res://assets/art/portraits/portrait_lino.png",
		"res://assets/art/portraits/portrait_noa.png",
		"res://assets/art/portraits/portrait_nalu.png",
		"res://assets/art/portraits/portrait_fureta.png",
		"res://assets/art/portraits/portrait_toby.png",
		"res://assets/art/portraits/portrait_mila.png",
		"res://assets/art/portraits/portrait_edwin.png",
		"res://assets/art/portraits/portrait_bark.png",
		"res://assets/art/portraits/portrait_serena.png",
		"res://assets/art/portraits/portrait_will.png",
		"res://assets/art/portraits/portrait_karlos.png",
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
		"res://scenes/overworld/OrphanageInterior.tscn",
		"res://scenes/overworld/DelverTavernInterior.tscn",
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
