class_name PauseMenu
extends Control

signal resume_requested
signal load_save_requested
signal item_used(item_id: String, member_index: int)

@onready var panel: PanelContainer = $CenterPanel
@onready var tab_party_btn: Button = get_node_or_null("CenterPanel/VBox/TabsRow/TabPartyBtn") as Button
@onready var tab_quest_btn: Button = get_node_or_null("CenterPanel/VBox/TabsRow/TabQuestBtn") as Button
@onready var party_view: VBoxContainer = get_node_or_null("CenterPanel/VBox/PartyView") as VBoxContainer
@onready var quest_view: ScrollContainer = get_node_or_null("CenterPanel/VBox/QuestView") as ScrollContainer
@onready var quest_list: VBoxContainer = get_node_or_null("CenterPanel/VBox/QuestView/QuestList") as VBoxContainer
@onready var stats_label: Label = get_node_or_null("CenterPanel/VBox/PartyView/StatsLabel") as Label
@onready var items_list: VBoxContainer = get_node_or_null("CenterPanel/VBox/PartyView/ItemsList") as VBoxContainer
@onready var feedback_label: Label = $CenterPanel/VBox/FeedbackLabel
@onready var load_btn: Button = $CenterPanel/VBox/ButtonsRow/LoadSaveBtn
@onready var resume_btn: Button = $CenterPanel/VBox/ButtonsRow/ResumeBtn

var _party: PartyState
var _active_tab: int = 0 # 0 = Party/Bag, 1 = Quest Log & Journal


func _ready() -> void:
	visible = false
	if stats_label == null:
		stats_label = get_node_or_null("CenterPanel/VBox/StatsLabel") as Label
	if items_list == null:
		items_list = get_node_or_null("CenterPanel/VBox/ItemsList") as VBoxContainer
	if panel != null:
		panel.add_theme_stylebox_override("panel", UiThemeHelper.make_panel_style(Color(0.06, 0.09, 0.17, 0.96), Color(0.88, 0.74, 0.44, 1.0), 2, 6))
	for b in [tab_party_btn, tab_quest_btn, load_btn, resume_btn]:
		if b != null:
			UiThemeHelper.style_button(b)
	if tab_party_btn != null:
		tab_party_btn.pressed.connect(func() -> void:
			AudioManager.play_sfx("ui_move")
			_set_tab(0)
		)
	if tab_quest_btn != null:
		tab_quest_btn.pressed.connect(func() -> void:
			AudioManager.play_sfx("ui_move")
			_set_tab(1)
		)
	if resume_btn != null:
		resume_btn.pressed.connect(func() -> void:
			AudioManager.play_sfx("ui_cancel")
			visible = false
			resume_requested.emit()
		)
	if load_btn != null:
		load_btn.pressed.connect(func() -> void:
			AudioManager.play_sfx("ui_confirm")
			visible = false
			load_save_requested.emit()
		)


func open_menu(party: PartyState, start_tab: int = 0) -> void:
	_party = party
	visible = true
	if feedback_label != null:
		feedback_label.text = "按 [Esc] 返回探索  |  可切换「小队与背包」与「探窟任务日志」"
	_set_tab(start_tab)
	if resume_btn != null:
		resume_btn.grab_focus()


func _set_tab(tab_idx: int) -> void:
	_active_tab = tab_idx
	if party_view != null:
		party_view.visible = (_active_tab == 0)
	if quest_view != null:
		quest_view.visible = (_active_tab == 1)
	if tab_party_btn != null:
		tab_party_btn.modulate = Color(1.0, 0.94, 0.70) if _active_tab == 0 else Color(0.76, 0.78, 0.84)
	if tab_quest_btn != null:
		tab_quest_btn.modulate = Color(1.0, 0.94, 0.70) if _active_tab == 1 else Color(0.76, 0.78, 0.84)
	refresh()


func refresh() -> void:
	if _party == null:
		return
	_refresh_party_tab()
	_refresh_quest_tab()
	if load_btn != null:
		load_btn.disabled = not SaveManager.has_save()


func _refresh_party_tab() -> void:
	var lines: PackedStringArray = PackedStringArray()
	lines.append("当前主线：%s" % _party.get_quest_objective_text())
	var eq_names := _party.get_owned_equipment_names()
	var eq_str := "、".join(eq_names) if not eq_names.is_empty() else "无（可在环渊之城铁匠铺锻造）"
	lines.append("持有金币：%d G   |   已装备：%s" % [_party.gold, eq_str])
	for m in _party.members:
		var nm := m.data.display_name if m.data != null else m.id
		lines.append("• %s Lv.%d | HP %d/%d | MP %d/%d | 攻 %d 防 %d 速 %d" % [nm, m.level, m.hp, m.max_hp, m.mp, m.max_mp, m.attack, m.defense, m.speed])
	if stats_label != null:
		stats_label.text = "\n".join(lines)

	if items_list != null:
		for c in items_list.get_children():
			c.queue_free()
		var items := _party.get_all_items()
		if items.is_empty():
			var empty := Label.new()
			empty.text = "背包中暂无消耗品"
			items_list.add_child(empty)
		for entry in items:
			var item: ItemData = entry["item"]
			var cnt: int = int(entry["count"])
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 8)
			var lbl := Label.new()
			lbl.text = "%s ×%d (%s)" % [item.display_name, cnt, item.description]
			lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(lbl)
			for idx in range(_party.members.size()):
				var m := _party.members[idx]
				var mname := m.data.display_name if m.data != null else m.id
				var btn := Button.new()
				btn.text = "用于%s" % mname
				UiThemeHelper.style_button(btn)
				btn.disabled = (cnt <= 0)
				btn.pressed.connect(func() -> void:
					AudioManager.play_sfx("heal")
					item_used.emit(item.id, idx)
					if feedback_label != null:
						feedback_label.text = "已对 %s 使用了【%s】！" % [mname, item.display_name]
					refresh()
				)
				row.add_child(btn)
			items_list.add_child(row)


func _add_section_header(parent: VBoxContainer, title_text: String, col: Color) -> void:
	var h := Label.new()
	h.text = title_text
	h.add_theme_font_size_override("font_size", 16)
	h.add_theme_color_override("font_color", col)
	parent.add_child(h)


func _refresh_quest_tab() -> void:
	if quest_list == null or _party.quests == null:
		return
	for c in quest_list.get_children():
		c.queue_free()

	var qm: QuestManager = _party.quests
	var active_main := qm.get_active_quests("main")
	var active_side := qm.get_active_quests("side")
	var done_all := qm.get_completed_quests()
	var notes := qm.get_unlocked_notes()

	_add_section_header(quest_list, "★ 进行中的主线任务", Color(1.0, 0.88, 0.44))
	if active_main.is_empty():
		var l := Label.new()
		l.text = "  （当前章节主线已全部完结）"
		quest_list.add_child(l)
	for q in active_main:
		var lbl := Label.new()
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.text = "• 【%s】\n  当前目标：%s\n  简介：%s" % [q["title"], q["objective"], q["summary"]]
		lbl.add_theme_font_size_override("font_size", 14)
		quest_list.add_child(lbl)

	_add_section_header(quest_list, "◆ 进行中的支线委托（%d）" % active_side.size(), Color(0.56, 0.92, 0.88))
	if active_side.is_empty():
		var l := Label.new()
		l.text = "  （暂无进行中支线——多与城镇观景台镇民、集市商旅和深渊石碑交谈吧！）"
		l.add_theme_font_size_override("font_size", 13)
		l.add_theme_color_override("font_color", Color(0.75, 0.78, 0.85))
		quest_list.add_child(l)
	for q in active_side:
		var lbl := Label.new()
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.text = "• 【%s】（委托人：%s）\n  目标：%s" % [q["title"], q["giver"], q["objective"]]
		lbl.add_theme_font_size_override("font_size", 14)
		quest_list.add_child(lbl)

	if not done_all.is_empty():
		_add_section_header(quest_list, "✓ 已完成记录（%d）" % done_all.size(), Color(0.64, 0.90, 0.64))
		for q in done_all:
			var bstr: String = " — %s" % q["branch"] if not String(q["branch"]).is_empty() else ""
			var lbl := Label.new()
			lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			lbl.text = "✓ 【%s】%s" % [q["title"], bstr]
			lbl.add_theme_font_size_override("font_size", 13)
			lbl.add_theme_color_override("font_color", Color(0.78, 0.86, 0.78))
			quest_list.add_child(lbl)

	_add_section_header(quest_list, "📖 探窟手记与深渊见闻（%d）" % notes.size(), Color(0.92, 0.78, 1.0))
	for n in notes:
		var lbl := Label.new()
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.text = "◈ %s：%s" % [n["title"], n["body"]]
		lbl.add_theme_font_size_override("font_size", 13)
		lbl.add_theme_color_override("font_color", Color(0.88, 0.86, 0.96))
		quest_list.add_child(lbl)


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		AudioManager.play_sfx("ui_cancel")
		visible = false
		resume_requested.emit()
