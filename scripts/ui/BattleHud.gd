class_name BattleHud
extends Control

signal command_attack(target: BattleEngine.BattleActor)
signal command_skill(skill: SkillData, target: BattleEngine.BattleActor)
signal command_defend
signal command_item(item_id: String)
signal command_flee
signal target_hovered(target: BattleEngine.BattleActor)
signal victory_confirmed

enum MenuMode { NONE, ROOT, SKILL, ITEM, TARGET }

@onready var turn_bar_panel: PanelContainer = $TurnOrderPanel
@onready var turn_order_label: Label = $TurnOrderPanel/TurnOrderLabel
@onready var banner_panel: PanelContainer = $BannerPanel
@onready var banner_label: Label = $BannerPanel/BannerLabel
@onready var party_panel: PanelContainer = $BottomRow/HeroStatusPanel
@onready var party_vbox: VBoxContainer = $BottomRow/HeroStatusPanel/VBox

@onready var cmd_panel: PanelContainer = $BottomRow/CommandPanel
@onready var btn_attack: Button = $BottomRow/CommandPanel/Grid/AttackBtn
@onready var btn_skill: Button = $BottomRow/CommandPanel/Grid/SkillBtn
@onready var btn_defend: Button = $BottomRow/CommandPanel/Grid/DefendBtn
@onready var btn_item: Button = $BottomRow/CommandPanel/Grid/ItemBtn
@onready var btn_flee: Button = get_node_or_null("BottomRow/CommandPanel/Grid/FleeBtn") as Button

@onready var sub_panel: PanelContainer = $SubMenuPanel
@onready var sub_title: Label = $SubMenuPanel/VBox/SubTitle
@onready var sub_list: VBoxContainer = $SubMenuPanel/VBox/SubList
@onready var sub_back_btn: Button = $SubMenuPanel/VBox/BackBtn

@onready var victory_panel: PanelContainer = $VictoryPanel
@onready var victory_text: Label = $VictoryPanel/VBox/RewardText
@onready var victory_btn: Button = $VictoryPanel/VBox/ContinueBtn

var _engine: BattleEngine
var _party: PartyState
var _active_actor: BattleEngine.BattleActor = null
var _mode: MenuMode = MenuMode.NONE
var _pending_skill: SkillData = null


func _ready() -> void:
	for p in [turn_bar_panel, banner_panel, party_panel, cmd_panel, sub_panel, victory_panel]:
		if p != null:
			p.add_theme_stylebox_override("panel", UiThemeHelper.make_panel_style())
	for b in [btn_attack, btn_skill, btn_defend, btn_item, btn_flee, sub_back_btn, victory_btn]:
		if b != null:
			UiThemeHelper.style_button(b)

	if btn_attack != null:
		btn_attack.pressed.connect(_on_attack_pressed)
	if btn_skill != null:
		btn_skill.pressed.connect(_on_skill_pressed)
	if btn_defend != null:
		btn_defend.pressed.connect(_on_defend_pressed)
	if btn_item != null:
		btn_item.pressed.connect(_on_item_pressed)
	if btn_flee != null:
		btn_flee.pressed.connect(_on_flee_pressed)
	if sub_back_btn != null:
		sub_back_btn.pressed.connect(_return_to_root_menu)
	if victory_btn != null:
		victory_btn.pressed.connect(func() -> void:
			AudioManager.play_sfx("ui_confirm")
			victory_confirmed.emit()
		)

	if sub_panel != null:
		sub_panel.visible = false
	if victory_panel != null:
		victory_panel.visible = false


func bind_state(engine: BattleEngine, party: PartyState) -> void:
	_engine = engine
	_party = party
	if btn_flee != null:
		btn_flee.text = "↩  逃跑" if _engine.can_flee() else "✕  无法逃跑"
	refresh_all(null)


func set_banner(msg: String) -> void:
	if banner_label != null:
		banner_label.text = msg


func set_commands_enabled(enabled: bool) -> void:
	for b in [btn_attack, btn_skill, btn_defend, btn_item]:
		if b != null:
			b.disabled = not enabled
	if btn_flee != null:
		btn_flee.disabled = (not enabled) or (_engine != null and not _engine.can_flee())
	if not enabled:
		_mode = MenuMode.NONE
		if sub_panel != null:
			sub_panel.visible = false
		target_hovered.emit(null)


func open_player_menu(actor: BattleEngine.BattleActor = null) -> void:
	_active_actor = actor if actor != null else _engine.hero
	_mode = MenuMode.ROOT
	_pending_skill = null
	set_commands_enabled(true)
	if btn_skill != null:
		btn_skill.disabled = (_active_actor == null or _active_actor.skills.is_empty())
	if sub_panel != null:
		sub_panel.visible = false
	target_hovered.emit(null)
	if btn_attack != null:
		btn_attack.grab_focus()


func refresh_all(active_actor: BattleEngine.BattleActor) -> void:
	if _engine == null:
		return
	_active_actor = active_actor
	_rebuild_party_cards(active_actor)

	if turn_order_label != null:
		var parts: PackedStringArray = PackedStringArray()
		if active_actor != null and active_actor.is_alive():
			parts.append("【%s】" % active_actor.display_name)
		for a in _engine.get_upcoming_turn_order():
			parts.append(a.display_name)
		turn_order_label.text = "回合 %d  行动顺位:  " % _engine.round_number + "  →  ".join(parts)


func _rebuild_party_cards(active_actor: BattleEngine.BattleActor) -> void:
	if party_vbox == null:
		return
	for c in party_vbox.get_children():
		c.queue_free()

	for a in _engine.allies:
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 3)
		var name_lbl := Label.new()
		var mark := "▶ " if (a == active_actor) else "   "
		var def_tag := " [防御]" if a.is_defending else ""
		var dead_tag := " [倒下]" if not a.is_alive() else ""
		name_lbl.text = "%s%s%s%s" % [mark, a.display_name, def_tag, dead_tag]
		name_lbl.add_theme_font_size_override("font_size", 15)
		name_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.45) if a == active_actor else Color(0.90, 0.92, 0.96))
		box.add_child(name_lbl)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var hp_bar := ProgressBar.new()
		hp_bar.custom_minimum_size = Vector2(115, 14)
		hp_bar.max_value = a.max_hp
		hp_bar.value = a.hp
		UiThemeHelper.style_bar(hp_bar, Color(0.28, 0.78, 0.45))
		row.add_child(hp_bar)

		var hp_val := Label.new()
		hp_val.text = "HP %d/%d" % [a.hp, a.max_hp]
		hp_val.custom_minimum_size = Vector2(78, 0)
		hp_val.add_theme_font_size_override("font_size", 13)
		row.add_child(hp_val)

		var mp_bar := ProgressBar.new()
		mp_bar.custom_minimum_size = Vector2(76, 14)
		mp_bar.max_value = maxi(1, a.max_mp)
		mp_bar.value = a.mp
		UiThemeHelper.style_bar(mp_bar, Color(0.30, 0.62, 0.94))
		row.add_child(mp_bar)

		var mp_val := Label.new()
		mp_val.text = "MP %d" % a.mp
		mp_val.custom_minimum_size = Vector2(48, 0)
		mp_val.add_theme_font_size_override("font_size", 13)
		row.add_child(mp_val)

		box.add_child(row)
		party_vbox.add_child(box)


func show_victory(rewards: Dictionary) -> void:
	set_commands_enabled(false)
	var lines: PackedStringArray = PackedStringArray()
	lines.append("获得经验值：+%d EXP    金币：+%d G" % [int(rewards.get("exp_gained", 0)), int(rewards.get("gold_gained", 0))])
	if rewards.get("leveled_up", false):
		lines.append("★ 小队升级！当前 Lv.%d（生命/魔力/攻防提升）" % int(rewards.get("new_level", 1)))
	if not String(rewards.get("drop_name", "")).is_empty():
		lines.append("获得战利品：%s × %d" % [String(rewards["drop_name"]), int(rewards.get("drop_count", 1))])
	if victory_text != null:
		victory_text.text = "\n".join(lines)
	if victory_panel != null:
		victory_panel.visible = true
	if victory_btn != null:
		victory_btn.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and _mode in [MenuMode.SKILL, MenuMode.ITEM, MenuMode.TARGET]:
		get_viewport().set_input_as_handled()
		AudioManager.play_sfx("ui_cancel")
		_return_to_root_menu()


func _return_to_root_menu() -> void:
	_pending_skill = null
	_mode = MenuMode.ROOT
	if sub_panel != null:
		sub_panel.visible = false
	target_hovered.emit(null)
	if btn_attack != null:
		btn_attack.grab_focus()


func _clear_sub_list() -> void:
	for child in sub_list.get_children():
		child.queue_free()


func _on_attack_pressed() -> void:
	AudioManager.play_sfx("ui_confirm")
	_pending_skill = null
	var alive := _engine.get_alive_enemies()
	if alive.size() == 1:
		command_attack.emit(alive[0])
	else:
		_open_target_selector("选择攻击目标")


func _on_skill_pressed() -> void:
	if _active_actor == null or _active_actor.skills.is_empty():
		return
	AudioManager.play_sfx("ui_confirm")
	_mode = MenuMode.SKILL
	_clear_sub_list()
	sub_title.text = "◆ %s 的技能" % _active_actor.display_name
	var first_btn: Button = null
	for sk in _active_actor.skills:
		var btn := Button.new()
		btn.text = "%s  (%d MP) — %s" % [sk.display_name, sk.mp_cost, sk.description]
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		UiThemeHelper.style_button(btn)
		btn.disabled = not _engine.can_use_skill(_active_actor, sk)
		btn.pressed.connect(func() -> void:
			AudioManager.play_sfx("ui_confirm")
			if sk.target_type in [SkillData.TargetType.SELF, SkillData.TargetType.ALLY_ALL, SkillData.TargetType.ENEMY_ALL]:
				command_skill.emit(sk, _active_actor)
			else:
				_pending_skill = sk
				var alive := _engine.get_alive_enemies()
				if alive.size() == 1:
					command_skill.emit(sk, alive[0])
				else:
					_open_target_selector("选择【%s】的目标" % sk.display_name)
		)
		sub_list.add_child(btn)
		if first_btn == null and not btn.disabled:
			first_btn = btn
	sub_panel.visible = true
	if first_btn != null:
		first_btn.grab_focus()
	else:
		sub_back_btn.grab_focus()


func _on_defend_pressed() -> void:
	AudioManager.play_sfx("ui_confirm")
	command_defend.emit()


func _on_flee_pressed() -> void:
	command_flee.emit()


func _on_item_pressed() -> void:
	AudioManager.play_sfx("ui_confirm")
	_mode = MenuMode.ITEM
	_clear_sub_list()
	sub_title.text = "◆ 选择道具"
	var first_btn: Button = null
	var items := _party.get_all_items()
	if items.is_empty():
		var lbl := Label.new()
		lbl.text = "背包里暂时没有道具。"
		sub_list.add_child(lbl)
	for entry in items:
		var item: ItemData = entry["item"]
		var cnt: int = int(entry["count"])
		var btn := Button.new()
		btn.text = "%s ×%d — %s" % [item.display_name, cnt, item.description]
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		UiThemeHelper.style_button(btn)
		btn.disabled = cnt <= 0
		btn.pressed.connect(func() -> void:
			AudioManager.play_sfx("ui_confirm")
			command_item.emit(item.id)
		)
		sub_list.add_child(btn)
		if first_btn == null and not btn.disabled:
			first_btn = btn
	sub_panel.visible = true
	if first_btn != null:
		first_btn.grab_focus()
	else:
		sub_back_btn.grab_focus()


func _open_target_selector(title_text: String) -> void:
	_mode = MenuMode.TARGET
	_clear_sub_list()
	sub_title.text = "◆ " + title_text
	var alive := _engine.get_alive_enemies()
	var first_btn: Button = null
	for enemy in alive:
		var btn := Button.new()
		btn.text = "%s   (HP %d / %d)" % [enemy.display_name, enemy.hp, enemy.max_hp]
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		UiThemeHelper.style_button(btn)
		btn.focus_entered.connect(func() -> void:
			AudioManager.play_sfx("ui_move", -10.0)
			target_hovered.emit(enemy)
		)
		btn.mouse_entered.connect(func() -> void:
			target_hovered.emit(enemy)
		)
		btn.pressed.connect(func() -> void:
			AudioManager.play_sfx("ui_confirm")
			if _pending_skill != null:
				command_skill.emit(_pending_skill, enemy)
			else:
				command_attack.emit(enemy)
		)
		sub_list.add_child(btn)
		if first_btn == null:
			first_btn = btn
	sub_panel.visible = true
	if first_btn != null:
		first_btn.grab_focus()
		target_hovered.emit(alive[0])
