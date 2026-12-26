class_name GameRoot
extends Node

enum State { EXPLORING, DIALOGUE, PAUSED, SHOP, TRANSITION, BATTLE, GAME_OVER }

const ZONE_SCENES := {
	"town": "res://scenes/overworld/AbyssEdgeTown.tscn",
	"forest": "res://scenes/overworld/RuinsCampOverworld.tscn",
	"abyss_1": "res://scenes/overworld/AbyssLayer1.tscn",
}

@export var hero_data: CombatantData
@export var eira_data: CombatantData
@export var kain_data: CombatantData
@export var starting_potion: ItemData
@export var starting_dew: ItemData
@export var mega_potion: ItemData
@export var battle_arena_scene: PackedScene

@onready var zone_holder: Node = $ZoneHolder
@onready var battle_holder: Node = $BattleHolder
@onready var overworld_hud: OverworldHud = $UiLayer/OverworldHud
@onready var dialogue_box: DialogueBox = $UiLayer/DialogueBox
@onready var pause_menu: PauseMenu = $UiLayer/PauseMenu
@onready var shop_overlay: ShopOverlay = $UiLayer/ShopOverlay
@onready var blacksmith_overlay: BlacksmithOverlay = get_node_or_null("UiLayer/BlacksmithOverlay") as BlacksmithOverlay
@onready var guild_overlay: GuildBoardOverlay = get_node_or_null("UiLayer/GuildBoardOverlay") as GuildBoardOverlay
@onready var game_over_panel: PanelContainer = $UiLayer/GameOverPanel
@onready var respawn_btn: Button = $UiLayer/GameOverPanel/VBox/RespawnBtn
@onready var transition: TransitionOverlay = $TransitionOverlay

var party: PartyState = PartyState.new()
var state: State = State.EXPLORING
var current_zone: OverworldZone = null
var _active_battle: BattleController = null
var _pending_enemy_id: String = ""
var _post_dialogue_callback: Callable = Callable()


func _ready() -> void:
	if hero_data == null:
		hero_data = load("res://data/combatants/hero.tres")
	if eira_data == null:
		eira_data = load("res://data/combatants/eira.tres")
	if kain_data == null:
		kain_data = load("res://data/combatants/kain.tres")
	if starting_potion == null:
		starting_potion = load("res://data/items/herb_potion.tres")
	if starting_dew == null:
		starting_dew = load("res://data/items/azure_dew.tres")
	if mega_potion == null:
		mega_potion = load("res://data/items/mega_potion.tres")

	party.initialize_from_hero(hero_data)
	party.add_item(starting_potion, 2)
	party.add_item(starting_dew, 1)

	party.stats_changed.connect(_refresh_hud)
	party.quest_changed.connect(_refresh_hud)

	if dialogue_box != null:
		dialogue_box.dialogue_finished.connect(_on_dialogue_finished)
	if pause_menu != null:
		pause_menu.resume_requested.connect(func() -> void: _set_state(State.EXPLORING))
		pause_menu.load_save_requested.connect(_on_load_save_requested)
		pause_menu.item_used.connect(func(iid: String, idx: int) -> void: party.use_item_on_member(iid, idx))
	if shop_overlay != null:
		shop_overlay.shop_closed.connect(func() -> void: _set_state(State.EXPLORING))
		shop_overlay.buy_requested.connect(_on_shop_buy)
	if blacksmith_overlay != null:
		blacksmith_overlay.shop_closed.connect(func() -> void: _set_state(State.EXPLORING))
		blacksmith_overlay.buy_equipment_requested.connect(func(eid: String) -> void: party.buy_equipment(eid))
	if guild_overlay != null:
		guild_overlay.board_closed.connect(func() -> void: _set_state(State.EXPLORING))
		guild_overlay.claim_bounty_requested.connect(func(bid: String) -> void: party.claim_bounty(bid, _item_catalog()))

	if game_over_panel != null:
		game_over_panel.add_theme_stylebox_override("panel", UiThemeHelper.make_panel_style(Color(0.08, 0.06, 0.12, 0.95), Color(0.85, 0.35, 0.35, 0.95), 2, 6))
		game_over_panel.visible = false
	if respawn_btn != null:
		UiThemeHelper.style_button(respawn_btn)
		respawn_btn.pressed.connect(_on_respawn_pressed)

	# Mount starting zone (Abyss Edge Town)
	_mount_zone(party.current_zone_id, party.current_spawn_id)
	_set_state(State.EXPLORING)
	_refresh_hud()


func _unhandled_input(event: InputEvent) -> void:
	if state == State.EXPLORING and event.is_action_pressed("ui_cancel") and pause_menu != null:
		get_viewport().set_input_as_handled()
		AudioManager.play_sfx("ui_confirm", -8.0)
		_set_state(State.PAUSED)
		pause_menu.open_menu(party)


func _combatant_catalog() -> Dictionary:
	return {"hero": hero_data, "eira": eira_data}


func _item_catalog() -> Dictionary:
	return {"herb_potion": starting_potion, "azure_dew": starting_dew, "mega_potion": mega_potion}


func _refresh_hud() -> void:
	if overworld_hud != null:
		var ztitle := current_zone.display_name if current_zone != null else ""
		overworld_hud.update_from_party(party, ztitle)


func _set_state(next: State) -> void:
	state = next
	if current_zone != null:
		current_zone.set_active_exploration(state == State.EXPLORING)
	if overworld_hud != null:
		overworld_hud.visible = (state == State.EXPLORING)


func _mount_zone(zone_id: String, spawn_id: String) -> void:
	if current_zone != null:
		current_zone.queue_free()
		current_zone = null
	var path: String = ZONE_SCENES.get(zone_id, ZONE_SCENES["town"])
	var ps: PackedScene = load(path)
	if ps == null:
		push_error("Failed to load zone scene: " + path)
		return
	current_zone = ps.instantiate() as OverworldZone
	zone_holder.add_child(current_zone)
	party.current_zone_id = zone_id
	party.current_spawn_id = spawn_id

	current_zone.encounter_triggered.connect(_on_encounter_triggered)
	current_zone.interactable_activated.connect(_on_interactable_activated)
	current_zone.portal_entered.connect(_on_portal_entered)
	current_zone.puzzle_flag_triggered.connect(_on_puzzle_flag_triggered)
	current_zone.puzzle_feedback.connect(func(msg: String) -> void: _start_dialogue("遗迹机关", PackedStringArray([msg])))

	current_zone.place_party_at_spawn(spawn_id, party)
	current_zone.sync_world_from_party(party, false)
	_refresh_hud()


func _transition_to_zone(target_zone: String, target_spawn: String, post_dialogue_speaker: String = "", post_dialogue_lines: PackedStringArray = PackedStringArray()) -> void:
	_set_state(State.TRANSITION)
	AudioManager.play_sfx("step", -8.0, 0.85)
	await transition.fade_to_black(0.24)
	_mount_zone(target_zone, target_spawn)
	await transition.fade_from_black(0.24)
	if not post_dialogue_lines.is_empty():
		_start_dialogue(post_dialogue_speaker, post_dialogue_lines)
	else:
		_set_state(State.EXPLORING)


func _on_portal_entered(target_zone: String, target_spawn: String) -> void:
	if state != State.EXPLORING:
		return
	await _transition_to_zone(target_zone, target_spawn)


func _on_puzzle_flag_triggered(flag_id: String, message: String) -> void:
	party.set_flag(flag_id, true)
	if flag_id == "forest_shrine_solved":
		party.set_quest_stage(5)
		message = "三座星象火盆共鸣齐亮！一道青蓝星光直冲北方悬崖——「深渊升降机启钥」已激活！\n快前往森林最北端的「大深渊绝壁崖口」，乘坐探窟升降吊台下潜深渊第一层吧！"
	if party.get_flag("abyss1_plate_lit") and party.get_flag("abyss1_crystal_lit"):
		party.set_flag("abyss1_gate_open", true)
		message += "\n★ 两处神庙机关均已共鸣！中央 Boss 祭坛屏障与秘藏宝箱室一同开启了！"
	if current_zone != null:
		current_zone.sync_world_from_party(party, true)
	_start_dialogue("神庙共鸣", PackedStringArray([message]))


func _on_interactable_activated(target: Node) -> void:
	if state != State.EXPLORING or not (target is OverworldInteractable):
		return
	var inter := target as OverworldInteractable
	AudioManager.play_sfx("ui_confirm", -8.0)

	# Story & special interactables by interact_id
	match inter.interact_id:
		"npc_elder_town":
			_handle_elder_dialogue()
			return
		"npc_friend_a":
			_handle_friend_a_dialogue()
			return
		"npc_friend_b_town":
			_handle_friend_b_dialogue()
			return
		"npc_apothecary":
			_handle_apothecary_interact()
			return
		"npc_blacksmith":
			if blacksmith_overlay != null:
				_set_state(State.SHOP)
				blacksmith_overlay.open_forge(party)
			return
		"npc_guild", "town_bounty_board":
			if guild_overlay != null:
				_set_state(State.SHOP)
				guild_overlay.open_board(party)
			return
		"abyss_gondola_lift":
			_handle_gondola_lift_descent()
			return
		"abyss_return_lift":
			_post_dialogue_callback = func() -> void:
				_transition_to_zone("forest", "abyss_rim")
			_start_dialogue("探窟升降吊台", PackedStringArray(["拉动绞盘把手，木制升降吊台嘎吱作响，载着小队缓缓升回森林大深渊绝壁崖口！"]))
			return
		"npc_eira_sleeping":
			_handle_eira_recharge()
			return
		"event_forest_crisis":
			_handle_forest_crisis_event()
			return
		"boss_abyss_warden_npc":
			_handle_boss_warden_event()
			return
		"abyss_reset_altar":
			if current_zone != null:
				current_zone.reset_push_block()
			_start_dialogue("复位石碑", PackedStringArray(["石碑微光一闪，未锁定的符文石块回到了初始位置。"]))
			return
		"abyss_layer2_stairs":
			_handle_layer2_stairs()
			return

	# Standard Campfire (heal + save)
	if inter.kind == OverworldInteractable.Kind.CAMPFIRE:
		party.full_restore()
		SaveManager.save_game(party)
		AudioManager.play_sfx("heal", -7.0)
		_start_dialogue("篝火营地", PackedStringArray([
			"你在温暖跃动的篝火旁歇息片刻，全队生命值与魔力值已完全恢复！",
			"（冒险进度已自动保存至本机存档，按 Esc 可随时读档或查看背包。）"
		]))
		return

	# Standard Treasure Chest
	if inter.kind == OverworldInteractable.Kind.CHEST:
		if not inter.can_interact():
			return
		inter.set_chest_opened(true)
		party.mark_chest_opened(inter.interact_id)
		var gained_parts: PackedStringArray = PackedStringArray()
		if inter.chest_item_1 != null and inter.chest_count_1 > 0:
			party.add_item(inter.chest_item_1, inter.chest_count_1)
			gained_parts.append("%s ×%d" % [inter.chest_item_1.display_name, inter.chest_count_1])
		if inter.chest_item_2 != null and inter.chest_count_2 > 0:
			party.add_item(inter.chest_item_2, inter.chest_count_2)
			gained_parts.append("%s ×%d" % [inter.chest_item_2.display_name, inter.chest_count_2])
		if inter.interact_id == "abyss_chest_01":
			party.add_gold(60)
			gained_parts.append("60 金币")
		AudioManager.play_sfx("victory", -8.0)
		_start_dialogue("秘藏宝箱", PackedStringArray(["打开了古老的宝箱！", "获得补给：" + "、".join(gained_parts) + "。"]))
		return

	if inter.dialogue != null:
		_start_dialogue(inter.dialogue.speaker_name, inter.dialogue.lines)


func _handle_elder_dialogue() -> void:
	match party.quest_stage:
		0:
			party.set_flag("talked_elder_start", true)
			_start_dialogue("守火老学者", PackedStringArray([
				"哦，你醒了啊！今天也麻烦你和凯恩、米拉帮我去镇外森林收集些遗迹素材了。",
				"凯恩和米拉一大早就先出发去了森林深处……咦？你快看镇北口，凯恩怎么气喘吁吁地跑回来了？",
				"快去问问凯恩出了什么事！"
			]))
		1:
			_start_dialogue("守火老学者", PackedStringArray(["米拉还在森林神庙高台被怪物困住了！快和凯恩从北门出发去救她！"]))
		2, 3:
			_start_dialogue("守火老学者", PackedStringArray([
				"这名救下你们的机械少女，浑身构造都是来自深渊极深处的古代遗物技术……",
				"她的核心能源彻底耗尽了。要唤醒她，需要两样东西：",
				"一是找镇上的药师拿一瓶「导能药液」；二是去镇外森林击败夜光史莱姆，取得「高纯微光晶核」。集齐后去工坊旁为她充电吧！"
			]))
		4:
			_start_dialogue("守火老学者", PackedStringArray([
				"既然你下定决心帮艾拉回到深渊寻找使命，老夫便把先辈留下的『星象拓片』交给你们。",
				"森林神庙高台的三座符文火盆，按『左 → 右 → 中』顺序点亮，就能解开深渊入口的石门封印。一路保重！"
			]))
		5:
			_start_dialogue("守火老学者", PackedStringArray(["深渊第一层「翠影浅渊」布满古代神庙机关与守层强敌。遇到 Boss 蓄力时记得防御，祝你们平安凯旋！"]))
		_:
			party.set_flag("chapter1_reported", true)
			_start_dialogue("守火老学者", PackedStringArray([
				"你们竟然真的击败了深渊第一层的「浅渊守望者」，还唤醒了艾拉的碎片记忆！",
				"『在更深的第二层，有人在等待着她』……看来先辈们留下的谜团才刚刚揭开序幕。",
				"★ 恭喜完成《深渊的呼唤 · 第一章》！你们已开启通往深渊第二层的阶梯，可在篝火处存档并继续自由探索。"
			]))


func _handle_friend_a_dialogue() -> void:
	if party.quest_stage == 0:
		party.set_flag("talked_elder_start", true)
		party.set_quest_stage(1)
		if current_zone != null:
			current_zone.sync_world_from_party(party)
		_start_dialogue("好友 · 凯恩", PackedStringArray([
			"呼、呼……太好了终于找到你了！出大事了！！",
			"我和米拉按老学者的嘱托去镇外森林神庙收集素材，结果突然冲出一只前所未见的恐怖深渊怪物！",
			"米拉为了掩护我逃出来，现在还被困在森林神庙高台上！我们必须立刻冲过去救她！我跟你一起上！"
		]))
	elif party.quest_stage <= 3:
		_start_dialogue("好友 · 凯恩", PackedStringArray([
			"刚才真是命悬一线……幸亏那位银发机械少女突然出现一炮把怪物打跑了！",
			"我们一定要帮老学者集齐充电材料，把救命恩人唤醒才行！"
		]))
	else:
		_start_dialogue("好友 · 凯恩", PackedStringArray([
			"你要陪艾拉一起下深渊吗？不愧是你！镇子和老学者这边就交给我和米拉照看吧，一定要平安回来啊！"
		]))


func _handle_friend_b_dialogue() -> void:
	if party.quest_stage <= 3:
		_start_dialogue("好友 · 米拉", PackedStringArray([
			"吓死我了……谢谢你和凯恩赶来救我，还有那位神秘的机械少女！",
			"她倒下前手臂还发着像深渊晶石一样的蓝光，快找药师和去森林收集材料把她唤醒吧！"
		]))
	else:
		_start_dialogue("好友 · 米拉", PackedStringArray([
			"艾拉醒来后看起来好可靠呢！听说森林神庙高台有三座神秘火盆，按石碑上的星象顺序点亮就能打开深渊入口哦！"
		]))


func _handle_apothecary_interact() -> void:
	if party.quest_stage == 2 and not party.get_flag("has_conductive_solution"):
		party.set_flag("has_conductive_solution", true)
		party.add_item(starting_potion, 1)
		if party.get_flag("has_luminous_core"):
			party.set_quest_stage(3)
		_start_dialogue("镇上药师", PackedStringArray([
			"听说你们救回了一位神秘的古代机械少女？老学者刚才托我调配了这瓶「导能药液」，快拿去用吧！",
			"（获得关键道具「导能药液」与赠品「草药药水 ×1」！今后也可以随时来我这里用金币补给药水。）"
		]))
		return
	_set_state(State.SHOP)
	shop_overlay.open_shop(party)


func _on_shop_buy(item_id: String, price: int) -> void:
	if not party.spend_gold(price):
		return
	var catalog := _item_catalog()
	if catalog.has(item_id):
		party.add_item(catalog[item_id], 1)


func _handle_eira_recharge() -> void:
	var has_core := party.get_flag("has_luminous_core")
	var has_sol := party.get_flag("has_conductive_solution")
	if not has_core or not has_sol:
		var missing: PackedStringArray = PackedStringArray()
		if not has_sol:
			missing.append("镇上药师的「导能药液」")
		if not has_core:
			missing.append("森林夜光史莱姆的「微光晶核」")
		_start_dialogue("休眠中的机械少女", PackedStringArray([
			"银发机械少女胸口的核心微弱闪烁着，目前仍处于低电量休眠状态。",
			"还需要收集：" + " 与 ".join(missing) + " 才能为她充能唤醒。"
		]))
		return

	# Awaken Eira & permanently recruit Companion #2!
	AudioManager.play_sfx("heal", -5.0)
	party.set_flag("eira_awakened", true)
	party.recruit_companion(eira_data)
	party.set_quest_stage(4)
	SaveManager.save_game(party)
	if current_zone != null:
		current_zone.sync_world_from_party(party)
	_start_dialogue("机械少女 · 艾拉", PackedStringArray([
		"将「微光晶核」与「导能药液」接入核心接口——柔和的青蓝光晕瞬间流遍全身！",
		"艾拉缓缓睁开眼：『……系统重启完成。你是……刚才救下我的人吗？』",
		"『奇怪……我什么都不记得了。但我能清晰感受到，我来自森林最深处的巨大深渊，那里还有我必须回去完成的使命。』",
		"主角握紧剑柄：『既然你救了我和伙伴，这一次换我陪你一起下到深渊深处，找回你的记忆与使命吧！』",
		"★ 机械少女「艾拉」正式加入探窟小队！（大地图随行 + 2 人协同作战，掌握【星辉脉冲】与全队治愈【星辉共鸣】！）",
		"老学者递来先辈的『星象拓片』：去森林神庙高台，按『左 → 右 → 中』顺序点亮三座符文火盆，就能开启深渊之门！"
	]))


func _handle_forest_crisis_event() -> void:
	var enc: EncounterData = load("res://data/encounters/encounter_forest_crisis.tres")
	_post_dialogue_callback = func() -> void:
		_start_battle_with_encounter(enc, "event_forest_crisis", kain_data)
	_start_dialogue("好友 · 米拉", PackedStringArray([
		"米拉被堵在神庙石柱旁：『别过来！这只深渊暴走兽太强了，我完全打不动它！』",
		"凯恩冲上前拔出工具镐：『别怕米拉，我们来了！撑住，一起上！！』"
	]))


func _handle_boss_warden_event() -> void:
	var enc: EncounterData = load("res://data/encounters/encounter_boss_warden.tres")
	_post_dialogue_callback = func() -> void:
		_start_battle_with_encounter(enc, "boss_abyss_warden", null)
	_start_dialogue("浅渊守望者", PackedStringArray([
		"古老的武装骑士缓缓举起铭刻翠绿符文的巨剑，发出了震彻洞窟的嗡鸣……",
		"艾拉胸口核心剧烈闪烁：『好熟悉的气息……它是第一层神庙的守层者！只有堂堂正正击败它，通往第二层的道路才会打开！』",
		"（提示：当守望者蓄力准备释放全体大招【翠渊破灭斩】时，提前选择【防御】可大幅减伤并回复 MP！）"
	]))


func _handle_layer2_stairs() -> void:
	_start_dialogue("通往深渊第二层的悬崖阶梯", PackedStringArray([
		"脚下是更深邃的第二层深渊裂谷，幽蓝与紫金交织的奇异微风从无底深渊中吹拂上来……",
		"艾拉凝望深处：『我的核心在回应更下方的呼唤。下一层，我们一定能找到更多关于我与先辈们的真相。』",
		"（第一章「深渊的呼唤」主线已达成！可以乘南侧升降吊台返回渊畔镇向老学者复命，或清完工会悬赏、备齐装备。）"
	]))


func _handle_gondola_lift_descent() -> void:
	if not party.get_flag("forest_shrine_solved"):
		_start_dialogue("探窟升降吊台", PackedStringArray([
			"悬空在巨大深渊裂谷上方的古老木制升降吊台，目前绞盘符文锁处于熄灭状态。",
			"需要前往森林东侧的「星辉森林神庙」点亮三座符文火盆，激活『深渊升降机启钥』才能启动吊台下潜！"
		]))
		return
	_post_dialogue_callback = func() -> void:
		_transition_to_zone("abyss_1", "surface_lift")
	_start_dialogue("探窟升降吊台", PackedStringArray([
		"升降机核心亮起耀眼青光！木制吊台缓缓滑出悬崖边缘，笔直垂入云雾翻涌的巨大深渊——",
		"艾拉紧握栏杆望向下方：『风变凉了……我们真的来到深渊第一层「翠影浅渊」了！』"
	]))


func _start_dialogue(speaker: String, lines: PackedStringArray) -> void:
	_set_state(State.DIALOGUE)
	dialogue_box.start_dialogue(speaker, lines)


func _on_dialogue_finished() -> void:
	if _post_dialogue_callback.is_valid():
		var cb := _post_dialogue_callback
		_post_dialogue_callback = Callable()
		cb.call()
		return
	if state == State.DIALOGUE:
		_set_state(State.EXPLORING)


func _on_encounter_triggered(encounter: EncounterData, enemy_id: String) -> void:
	if state != State.EXPLORING:
		return
	_start_battle_with_encounter(encounter, enemy_id, null)


func _start_battle_with_encounter(encounter: EncounterData, enemy_id: String, guest_ally: CombatantData) -> void:
	if battle_arena_scene == null:
		return
	_pending_enemy_id = enemy_id
	_set_state(State.TRANSITION)
	AudioManager.play_sfx("alert", -6.0)
	await transition.fade_to_black(0.28)

	if current_zone != null:
		current_zone.visible = false
		current_zone.process_mode = Node.PROCESS_MODE_DISABLED

	_active_battle = battle_arena_scene.instantiate() as BattleController
	battle_holder.add_child(_active_battle)
	_active_battle.battle_finished.connect(_on_battle_finished)

	await transition.fade_from_black(0.25)
	_set_state(State.BATTLE)
	_active_battle.start_battle(party, encounter, guest_ally)


func _on_battle_finished(result: Dictionary) -> void:
	# 1. Fled cleanly from normal battle
	if result.get("fled", false):
		_set_state(State.TRANSITION)
		await transition.fade_to_black(0.22)
		if is_instance_valid(_active_battle):
			_active_battle.queue_free()
			_active_battle = null
		if current_zone != null:
			current_zone.process_mode = Node.PROCESS_MODE_INHERIT
			current_zone.visible = true
			current_zone.grant_encounter_immunity(2.4)
			if current_zone.overworld_camera != null:
				current_zone.overworld_camera.current = true
		await transition.fade_from_black(0.22)
		_set_state(State.EXPLORING)
		return

	# 2. Scripted Forest Rescue climax -> carry unconscious Eira back to Town!
	if result.get("scripted_rescue", false):
		_set_state(State.TRANSITION)
		await transition.fade_to_black(0.32)
		if is_instance_valid(_active_battle):
			_active_battle.queue_free()
			_active_battle = null
		party.set_flag("forest_crisis_cleared", true)
		party.set_quest_stage(2)
		if party.is_enemy_defeated("enemy_slime_01"):
			party.set_flag("has_luminous_core", true)
		party.full_restore()
		_mount_zone("town", "town_hearth")
		SaveManager.save_game(party)
		await transition.fade_from_black(0.30)
		_start_dialogue("守火老学者", PackedStringArray([
			"你们把昏迷的机械少女安全带回了渊畔镇，米拉也平安脱险了。",
			"老学者仔细检查后惊叹道：『这是深渊深处才存在的古代机械少女！刚才那一击耗尽了她的全部能量。』",
			"『想把她充电唤醒，请先向镇上药师拿「导能药液」，再去镇外森林击败夜光史莱姆取得「微光晶核」吧！』"
		]))
		return

	# 3. Normal or Boss Victory
	if result.get("victory", false):
		_set_state(State.TRANSITION)
		await transition.fade_to_black(0.25)
		if is_instance_valid(_active_battle):
			_active_battle.queue_free()
			_active_battle = null
		party.mark_enemy_defeated(_pending_enemy_id)

		var post_speaker := ""
		var post_lines := PackedStringArray()
		if (_pending_enemy_id == "enemy_slime_01" or _pending_enemy_id == "enemy_slime_02") and not party.get_flag("has_luminous_core"):
			party.set_flag("has_luminous_core", true)
			if party.quest_stage == 2 and party.get_flag("has_conductive_solution"):
				party.set_quest_stage(3)
			post_speaker = "任务物品"
			post_lines = PackedStringArray(["从夜光史莱姆身上取得了散发纯净蓝光的「高纯微光晶核」！"])
		elif _pending_enemy_id == "boss_abyss_warden":
			party.set_flag("boss_warden_defeated", true)
			party.set_quest_stage(6)
			SaveManager.save_game(party)
			post_speaker = "机械少女 · 艾拉"
			post_lines = PackedStringArray([
				"浅渊守望者缓缓跪倒化作翠绿星尘，一块古代记忆水晶随之落入艾拉掌心！",
				"艾拉轻声道：『一段记忆回来了……在深渊更深处，曾有一位温柔的探窟前辈托付给我一项重要使命。』",
				"★ 祭坛后方通往【深渊第二层】的石阶封印已解开！可上前查看，或返回渊畔镇向守火老学者复命完成第一章！"
			])

		if current_zone != null:
			current_zone.process_mode = Node.PROCESS_MODE_INHERIT
			current_zone.visible = true
			current_zone.sync_world_from_party(party, true)
			current_zone.grant_encounter_immunity(1.8)
			if current_zone.overworld_camera != null:
				current_zone.overworld_camera.current = true
		await transition.fade_from_black(0.25)
		if not post_lines.is_empty():
			_start_dialogue(post_speaker, post_lines)
		else:
			_set_state(State.EXPLORING)
		return

	# 4. Defeat -> Game Over
	_set_state(State.GAME_OVER)
	if game_over_panel != null:
		game_over_panel.visible = true
	if respawn_btn != null:
		respawn_btn.grab_focus()


func _on_load_save_requested() -> void:
	if not SaveManager.has_save():
		_set_state(State.EXPLORING)
		return
	_set_state(State.TRANSITION)
	await transition.fade_to_black(0.25)
	if SaveManager.load_game(party, _combatant_catalog(), _item_catalog()):
		_mount_zone(party.current_zone_id, party.current_spawn_id)
	await transition.fade_from_black(0.25)
	_start_dialogue("读取存档", PackedStringArray(["已成功读取上次篝火存档，欢迎回来！"]))


func _on_respawn_pressed() -> void:
	if state != State.GAME_OVER:
		return
	AudioManager.play_sfx("heal", -6.0)
	if game_over_panel != null:
		game_over_panel.visible = false
	_set_state(State.TRANSITION)
	await transition.fade_to_black(0.28)
	if is_instance_valid(_active_battle):
		_active_battle.queue_free()
		_active_battle = null
	party.full_restore()
	if current_zone != null:
		current_zone.process_mode = Node.PROCESS_MODE_INHERIT
		current_zone.visible = true
		current_zone.sync_world_from_party(party)
		current_zone.respawn_at_campfire(party)
		if current_zone.overworld_camera != null:
			current_zone.overworld_camera.current = true
	await transition.fade_from_black(0.28)
	_set_state(State.EXPLORING)
