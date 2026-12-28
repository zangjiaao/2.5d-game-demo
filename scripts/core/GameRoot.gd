class_name GameRoot
extends Node

enum State { TITLE, EXPLORING, DIALOGUE, PAUSED, SHOP, TRANSITION, BATTLE, GAME_OVER }

const ZONE_SCENES := {
	"orphanage": "res://scenes/overworld/OrphanageInterior.tscn",
	"tavern": "res://scenes/overworld/DelverTavernInterior.tscn",
	"town": "res://scenes/overworld/AbyssEdgeTown.tscn",
	"forest": "res://scenes/overworld/RuinsCampOverworld.tscn",
	"abyss_1": "res://scenes/overworld/AbyssLayer1.tscn",
	"abyss_2": "res://scenes/overworld/AbyssLayer2.tscn",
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
@onready var title_overlay: TitleOverlay = get_node_or_null("UiLayer/TitleOverlay") as TitleOverlay
@onready var game_over_panel: PanelContainer = $UiLayer/GameOverPanel
@onready var respawn_btn: Button = $UiLayer/GameOverPanel/VBox/RespawnBtn
@onready var transition: TransitionOverlay = $TransitionOverlay
@onready var diorama_rect: ColorRect = get_node_or_null("DioramaPostLayer/TiltShiftRect") as ColorRect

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
	if party.quests != null:
		party.quests.quests_changed.connect(_refresh_hud)

	if dialogue_box != null:
		dialogue_box.dialogue_finished.connect(_on_dialogue_finished)
		dialogue_box.script_actions_triggered.connect(_on_script_actions)
		dialogue_box.emote_requested.connect(_on_emote_requested)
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

	if title_overlay != null:
		title_overlay.new_game_requested.connect(_on_title_new_game)
		title_overlay.continue_save_requested.connect(_on_title_continue_save)

	# Mount starting zone behind Title Screen & launch orchestral Abyss BGM!
	_mount_zone(party.current_zone_id, party.current_spawn_id)
	if title_overlay != null:
		_set_state(State.TITLE)
		title_overlay.open_title(SaveManager.has_save())
	else:
		_set_state(State.EXPLORING)
	_refresh_hud()


func _play_zone_bgm(zone_id: String) -> void:
	match zone_id:
		"town", "orphanage", "tavern":
			AudioManager.play_bgm("town", -10.5)
		"forest":
			AudioManager.play_bgm("forest", -10.5)
		"abyss_1":
			AudioManager.play_bgm("sunlit_abyss", -10.5)
		"abyss_2":
			AudioManager.play_bgm("inverted_forest", -10.5)
		_:
			AudioManager.play_bgm("sunlit_abyss", -10.5)


func _on_title_new_game() -> void:
	if title_overlay != null:
		title_overlay.visible = false
	_set_state(State.EXPLORING)
	_play_zone_bgm(party.current_zone_id)


func _on_title_continue_save() -> void:
	if title_overlay != null:
		title_overlay.visible = false
	_on_load_save_requested()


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
	if diorama_rect != null:
		diorama_rect.visible = (state != State.TITLE)


func _apply_diorama_grade(zone_id: String) -> void:
	if diorama_rect == null or diorama_rect.material == null:
		return
	var smat := diorama_rect.material as ShaderMaterial
	if smat == null:
		return
	match zone_id:
		"town":
			# Warm golden sunset Orth diorama (top+bottom tilt-shift blur + golden atmospheric horizon haze)
			smat.set_shader_parameter("top_haze_color", Color(0.98, 0.72, 0.46, 1.0))
			smat.set_shader_parameter("top_haze_strength", 0.19)
			smat.set_shader_parameter("max_blur_px", 3.9)
			smat.set_shader_parameter("vignette_strength", 0.34)
			smat.set_shader_parameter("vignette_color", Color(0.09, 0.05, 0.07))
		"forest":
			smat.set_shader_parameter("top_haze_color", Color(0.40, 0.56, 0.78, 1.0))
			smat.set_shader_parameter("top_haze_strength", 0.20)
			smat.set_shader_parameter("max_blur_px", 3.8)
			smat.set_shader_parameter("vignette_strength", 0.38)
			smat.set_shader_parameter("vignette_color", Color(0.03, 0.05, 0.10))
		"abyss_1":
			smat.set_shader_parameter("top_haze_color", Color(0.90, 0.96, 0.98, 1.0))
			smat.set_shader_parameter("top_haze_strength", 0.22)
			smat.set_shader_parameter("max_blur_px", 3.9)
			smat.set_shader_parameter("vignette_strength", 0.26)
			smat.set_shader_parameter("vignette_color", Color(0.06, 0.09, 0.08))
		"abyss_2":
			smat.set_shader_parameter("top_haze_color", Color(0.54, 0.40, 0.80, 1.0))
			smat.set_shader_parameter("top_haze_strength", 0.22)
			smat.set_shader_parameter("max_blur_px", 3.9)
			smat.set_shader_parameter("vignette_strength", 0.38)
			smat.set_shader_parameter("vignette_color", Color(0.06, 0.03, 0.12))
		"orphanage", "tavern":
			smat.set_shader_parameter("top_haze_color", Color(0.96, 0.82, 0.60, 1.0))
			smat.set_shader_parameter("top_haze_strength", 0.04)
			smat.set_shader_parameter("max_blur_px", 2.0)
			smat.set_shader_parameter("vignette_strength", 0.28)
			smat.set_shader_parameter("vignette_color", Color(0.08, 0.05, 0.06))
		_:
			smat.set_shader_parameter("top_haze_strength", 0.15)
			smat.set_shader_parameter("max_blur_px", 3.6)
			smat.set_shader_parameter("vignette_strength", 0.32)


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
	_apply_diorama_grade(zone_id)
	if state == State.TITLE:
		AudioManager.play_bgm("sunlit_abyss", -10.5)
	else:
		_play_zone_bgm(zone_id)
	_refresh_hud()


func _transition_to_zone(target_zone: String, target_spawn: String, post_dialogue_speaker: String = "", post_dialogue_lines: PackedStringArray = PackedStringArray(), post_cg_id: String = "") -> void:
	_set_state(State.TRANSITION)
	AudioManager.play_sfx("step", -8.0, 0.85)
	await transition.fade_to_black(0.24)
	_mount_zone(target_zone, target_spawn)
	await transition.fade_from_black(0.24)
	if not post_dialogue_lines.is_empty():
		_start_dialogue(post_dialogue_speaker, post_dialogue_lines, post_cg_id)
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
	if party.get_flag("abyss1_plate_lit") and party.get_flag("abyss1_crystal_lit") and not party.get_flag("abyss1_gate_open"):
		party.set_flag("abyss1_gate_open", true)
		message += "\n★ 东西两座高崖遗迹均已共鸣！北侧露天祈祷祭坛的封印屏障开启了！"
	if party.get_flag("abyss2_beacon_west") and party.get_flag("abyss2_beacon_center") and party.get_flag("abyss2_beacon_east") and not party.get_flag("abyss2_gate_open"):
		party.set_flag("abyss2_gate_open", true)
		message += "\n★ 逆之森三座遗物灯塔全部点亮！北侧阻挡去路的紫瘴屏障彻底消散了！"
	if current_zone != null:
		current_zone.sync_world_from_party(party, true)
	_start_dialogue("神庙共鸣", PackedStringArray([message]))


func _on_interactable_activated(target: Node) -> void:
	if state != State.EXPLORING or not (target is OverworldInteractable):
		return
	var inter := target as OverworldInteractable
	AudioManager.play_sfx("ui_confirm", -8.0)

	# Data-driven JSON branching dialogue scripts take priority whenever res://data/scripts/<interact_id>.json exists!
	if not inter.interact_id.is_empty() and _try_run_dialogue_script(inter.interact_id):
		return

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
		"abyss_layer2_stairs", "abyss_layer2_lift":
			_handle_layer2_descent()
			return
		"abyss2_return_lift":
			_post_dialogue_callback = func() -> void:
				_transition_to_zone("abyss_1", "layer2_return")
			_start_dialogue("深界二层上升索道", PackedStringArray([
				"拉动索道绞盘向深界一层缓缓攀升……一股强烈的眩晕与寒意袭来（深界二层的『上升负荷』诅咒！）。",
				"诺亚连忙伸出机械臂扶住莉诺：『深渊的诅咒越深越剧烈……还好只是短距折返，深呼吸莉诺，我们回到了阳光明媚的晨曦绿谷！』"
			]), "", "noa")
			return
		"npc_watcher_will":
			_handle_watcher_will_dialogue()
			return
		"boss_corpse_sovereign_npc":
			_handle_boss_sovereign_event()
			return
		"layer3_fault_monument":
			_handle_layer3_monument()
			return
		"villager_overlook":
			if inter.dialogue != null:
				_start_dialogue(inter.dialogue.speaker_name, inter.dialogue.lines, "town_overlook")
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
		if inter.interact_id == "abyss_chest_01" or inter.interact_id == "abyss2_chest_west" or inter.interact_id == "abyss2_chest_east":
			party.add_gold(75)
			gained_parts.append("75 金币")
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
			_start_dialogue("守火老学者", PackedStringArray(["深界一层「阿比斯之渊」是一片阳光普照的巨型高原峡谷，但千万小心潜伏草丛的丝牙蛇与锤喙鸟，以及守层强敌！"]))
		6:
			_start_dialogue("守火老学者", PackedStringArray(["你们已经打通了深界一层，踏入了深界二层「诱惑之森」吗？！一定要先找到『树洞监视基地』的黑笛守望者维尔，万万小心拟声泣尸鸟与剧烈的上升负荷！"]))
		_:
			party.set_flag("chapter1_reported", true)
			_start_dialogue("守火老学者", PackedStringArray([
				"你们竟然穿越了深界一层「阿比斯之渊」与深界二层「诱惑之森」，直抵「深界三层 · 大断层」崖口！！",
				"维尔说得没错……艾拉果然是来自绝界深处的稀世古代遗物。你们的探窟传说，现在才真正开始！",
				"★ 恭喜通关《深渊的呼唤 · 第一章（双层深渊篇）》！可在篝火存档、清完工会悬赏或随时重返两层异世界探索。"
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
			"听说你们救回了一位神秘的古代机械少年？艾德文班长刚才悄悄托我调配了这瓶「导能药液」，拿去用吧，别告诉院长哦！",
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
		_start_dialogue("休眠中的机械少年", PackedStringArray([
			"戴着青铜双耳冠盔的机械少年正安静地蜷缩在布垫上休眠，额心的青蓝星核微弱闪烁着。",
			"还需要收集：" + " 与 ".join(missing) + " 才能为他充能唤醒。"
		]), "", "noa")
		return

	# Awaken Mechanical Boy Noa & permanently recruit Companion #2!
	AudioManager.play_sfx("heal", -5.0)
	party.set_flag("eira_awakened", true)
	party.recruit_companion(eira_data)
	party.set_quest_stage(4)
	SaveManager.save_game(party)
	if current_zone != null:
		current_zone.sync_world_from_party(party)
	_start_dialogue("机械少年 · 诺亚", PackedStringArray([
		"将「微光晶核」与「导能药液」接入机械臂接口——璀璨的青蓝星光瞬间流遍全身！",
		"机械少年揉着金色大眼睛缓缓坐起：『……我、我是谁？刚才好像……有个很重要的声音叫我必须保护好大家……』",
		"莉诺眼睛一亮，笑着拍拍他的肩膀：『既然记不得名字，以后就叫你「诺亚」吧！我把你先假扮成孤儿院新来的伙伴，等准备好了，我陪你一起下到深渊最底层——去找你的记忆，还有我的妈妈「星陨卿·塞蕾娜」！』",
		"诺亚红着脸重重点头：『嗯！不管深渊有多危险，我都会拼命保护莉诺的！』",
		"★ 机械少年「诺亚」正式加入探窟小队！（大地图 Q 萌随行 + 2 人协同作战，掌握【星骸火葬炮】与全队治愈【星辉援护】！）",
		"班长艾德文暗中递来线索：前往森林东侧「星辉神庙」，按『左 → 右 → 中』顺序点亮三座符文火盆，即可启动大深渊绝壁的升降吊台！"
	]), "town_overlook", "noa")


func _handle_forest_crisis_event() -> void:
	var enc: EncounterData = load("res://data/encounters/encounter_forest_crisis.tres")
	_post_dialogue_callback = func() -> void:
		_start_battle_with_encounter(enc, "event_forest_crisis", kain_data)
	_start_dialogue("好友 · 米拉", PackedStringArray([
		"米拉紧紧抱住深渊地图躲在石柱旁：『别过来！这头绯红裂颚兽太强了，我完全跑不掉！』",
		"托比抄起木弹弓和探窟镐冲上前：『别怕米拉，我和莉诺来了！撑住，一起上！！』"
	]), "", "mila")


func _handle_boss_warden_event() -> void:
	var enc: EncounterData = load("res://data/encounters/encounter_boss_warden.tres")
	_post_dialogue_callback = func() -> void:
		_start_battle_with_encounter(enc, "boss_abyss_warden", null)
	_start_dialogue("浅渊守望者", PackedStringArray([
		"古老的武装遗物骑士缓缓举起铭刻翠绿符文的巨剑，发出了震彻峡谷的嗡鸣……",
		"诺亚额心的青蓝星核剧烈共鸣：『好熟悉的力量……它是深界一层的守层遗物！莉诺退后一点，我们联手突破它！』",
		"（提示：当守望者蓄力准备释放全体大招【翠渊破灭斩】时，提前选择【防御】可大幅减伤并回复 MP！）"
	]), "", "noa")


func _handle_layer2_descent() -> void:
	_post_dialogue_callback = func() -> void:
		_transition_to_zone("abyss_2", "layer1_arrival", "机械少年 · 诺亚", PackedStringArray([
			"穿破厚重的紫蓝色云雾，脚下豁然变成一片上下颠倒、光影诡谲的远古密林——",
			"诺亚护在莉诺身前望向高空倒垂的参天巨树：『这里就是深界二层「逆风迷林」……空气里有甜腻的瘴气，小心模仿人声的泣尸鸟！』",
			"『西南方向那棵被掏空的巨树里有温暖炉火，应该就是班长提到的「穹枝堡垒」——守渊卿维尔就在里面，我们快去吧！』"
		]), "inverted_forest")
	_start_dialogue("深界二层下降索道", PackedStringArray([
		"下方 1350 米深处翻涌着神秘的紫绿雾海——深界二层「逆风迷林」就在脚下！",
		"挂好探窟滑轮扣，莉诺与诺亚一同沿悬崖索道滑入迷雾深处……"
	]), "", "lino")


func _handle_watcher_will_dialogue() -> void:
	if not party.get_flag("met_watcher_will"):
		party.set_flag("met_watcher_will", true)
		party.add_item(mega_potion, 1)
		_start_dialogue("黑笛守望者 · 维尔", PackedStringArray([
			"哟？居然有这么年轻的赤笛小鬼能活着下到 1350 米以下的「诱惑之森」……咦？！你身旁那位银发少女……",
			"维尔目光骤凝：『这不是普通机械——这种无缝合金与星辉核心，是连白笛都只在绝界深层见过传闻的「干涉级遗物」！』",
			"『听好了：二层的上升负荷会引发剧烈呕吐与麻痹，林间的【泣尸鸟】会模仿遇难探窟者的哭声诱杀猎物。』",
			"『若你们真要去北边的深界三层【大断层】，先点亮散落在西、中、东三处的「遗物共鸣灯塔」驱散紫瘴，再打倒霸占林海的【逆森泣尸巨枭】！』",
			"（维尔赠送了「秘境大药水 ×1」；再次与他对话可随时进行监视基地补给！）"
		]))
		return
	_set_state(State.SHOP)
	shop_overlay.open_shop(party)


func _handle_boss_sovereign_event() -> void:
	var enc: EncounterData = load("res://data/encounters/encounter_boss_sovereign.tres")
	_post_dialogue_callback = func() -> void:
		_start_battle_with_encounter(enc, "boss_corpse_sovereign", null)
	_start_dialogue("逆森泣尸巨枭", PackedStringArray([
		"一阵令人毛骨悚然、宛如无数探窟者呼救的诡异悲鸣从倒悬树冠间炸响！",
		"一头翼展巨大的深紫巨枭俯冲而下，苍白的骨面下三只妖瞳死死锁定了你们！",
		"（提示：当逆森泣尸巨枭蓄力准备释放【万骸哀鸣】时，及时【防御】可大幅减伤并回复 MP！）"
	]))


func _handle_layer3_monument() -> void:
	party.set_flag("chapter1_reported", true)
	_start_dialogue("深界三层 · 千仞大断层先辈纪念碑", PackedStringArray([
		"莉诺与诺亚站在深界二层最北端的悬崖边，脚下是垂直落差数千米、云海翻腾的【深界三层 · 千仞大断层】！",
		"诺亚按住胸口共鸣的核心，眼中泛起金色星光：『我想起来了一点……那个在奈落之底等待的声音，还有塞蕾娜大人温暖的笑脸，就在更深处！』",
		"莉诺扶正大圆框眼镜，迎着炽烈的上升气流灿烂一笑：『不管有多深，我都会陪你走到底——出发吧，诺亚！』",
		"★ 恭喜完成《深渊的呼唤 · 序章 & 第一章》！深界三层「千仞大断层」与四层「琥珀巨杯 · 娜露篇」敬请期待！"
	]), "", "lino")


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
		"升降机核心亮起耀眼青光！木制吊台缓缓滑出悬崖边缘，笔直垂入阳光普照的巨大深渊峡谷——",
		"莉诺趴在吊台护栏边激动地望向远方瀑布与绿野：『好辽阔的天空……这就是深界一层「晨曦绿谷」！妈妈，我们来了！』"
	]), "", "lino")


func _start_dialogue(speaker: String, lines: PackedStringArray, cg_id: String = "", portrait_id: String = "") -> void:
	_set_state(State.DIALOGUE)
	dialogue_box.start_dialogue(speaker, lines, cg_id, portrait_id)


func _try_run_dialogue_script(script_id: String, forced_entry_node: String = "") -> bool:
	if dialogue_box == null or not DialogueScriptRunner.has_script(script_id):
		return false
	var runner := DialogueScriptRunner.new()
	if not runner.begin(script_id, party, _item_catalog(), forced_entry_node):
		return false
	_set_state(State.DIALOGUE)
	dialogue_box.start_script(runner)
	return true


func _on_emote_requested(emote_key: String, target_id: String) -> void:
	if current_zone != null:
		current_zone.spawn_emotion_bubble(target_id, emote_key)


func _on_script_actions(actions: Array) -> void:
	for act in actions:
		if not (act is Dictionary):
			continue
		var kind := String(act.get("type", ""))
		match kind:
			"play_sfx":
				AudioManager.play_sfx(String(act.get("sfx", "ui_confirm")), -7.0)
			"emote":
				_on_emote_requested(String(act.get("emote", "!")), String(act.get("target", "player")))
			"save_game":
				SaveManager.save_game(party)
			"sync_world":
				if current_zone != null:
					current_zone.sync_world_from_party(party, true)
			"open_shop":
				_post_dialogue_callback = func() -> void:
					_set_state(State.SHOP)
					shop_overlay.open_shop(party)
			"open_blacksmith":
				_post_dialogue_callback = func() -> void:
					if blacksmith_overlay != null:
						_set_state(State.SHOP)
						blacksmith_overlay.open_forge(party)
			"open_guild":
				_post_dialogue_callback = func() -> void:
					if guild_overlay != null:
						_set_state(State.SHOP)
						guild_overlay.open_board(party)
	_refresh_hud()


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
	var is_boss_enc := false
	for u in encounter.enemy_units:
		if u != null and u.is_boss:
			is_boss_enc = true
			break
	AudioManager.play_bgm("battle_boss" if is_boss_enc else "battle_normal", -9.5)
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
		_play_zone_bgm(party.current_zone_id)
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
		_mount_zone("orphanage", "from_town")
		SaveManager.save_game(party)
		await transition.fade_from_black(0.30)
		_start_dialogue("神秘机械少年 · 诺亚", PackedStringArray([
			"千钧一发之际，一名戴着青铜双耳冠盔的机械少年自高空疾落，一记耀眼的【星骸火葬炮】轰退了恐怖的绯红裂颚兽！",
			"你们把耗尽能量昏迷的少年偷偷搬回了晨星孤儿院东侧的秘密工坊，米拉也平安脱险了。",
			"班长艾德文低声说道：『看在他救了米拉的份上先替你们保密。想唤醒他，去向药师取「导能药液」，再去森林西侧古林击败夜光史莱姆取得「微光晶核」吧——对了，黑笛巴克大叔正在镇南探窟酒馆里找你！』"
		]), "eira_rescue", "noa")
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
			post_speaker = "机械少年 · 诺亚"
			post_lines = PackedStringArray([
				"浅渊守望者化作金色光尘消散，北侧悬崖通往【深界二层 · 逆风迷林】的下降索道随之亮起！",
				"诺亚凝望下方翻涌的紫色雾海：『我的核心正回应着更深处的呼唤……走吧莉诺，下潜至深界二层「逆风迷林」！』"
			])
		elif _pending_enemy_id == "boss_corpse_sovereign":
			party.set_flag("boss_sovereign_defeated", true)
			party.set_quest_stage(7)
			SaveManager.save_game(party)
			post_speaker = "机械少年 · 诺亚"
			post_lines = PackedStringArray([
				"伴随着最后一声凄厉悲鸣，霸占逆风迷林的【逆森泣尸巨枭】彻底倒下了！",
				"北侧迷雾缓缓散开——前方就是直坠数千米的【深界三层 · 千仞大断层】先辈纪念碑崖口！快上前看看吧！"
			])

		if current_zone != null:
			current_zone.process_mode = Node.PROCESS_MODE_INHERIT
			current_zone.visible = true
			current_zone.sync_world_from_party(party, true)
			current_zone.grant_encounter_immunity(1.8)
			if current_zone.overworld_camera != null:
				current_zone.overworld_camera.current = true
		await transition.fade_from_black(0.25)
		_play_zone_bgm(party.current_zone_id)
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
	_play_zone_bgm(party.current_zone_id)
