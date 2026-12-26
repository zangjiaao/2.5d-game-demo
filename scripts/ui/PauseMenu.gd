class_name PauseMenu
extends Control

signal resume_requested
signal load_save_requested
signal item_used(item_id: String, member_index: int)

@onready var panel: PanelContainer = $CenterPanel
@onready var stats_label: Label = $CenterPanel/VBox/StatsLabel
@onready var items_list: VBoxContainer = $CenterPanel/VBox/ItemsList
@onready var feedback_label: Label = $CenterPanel/VBox/FeedbackLabel
@onready var load_btn: Button = $CenterPanel/VBox/ButtonsRow/LoadSaveBtn
@onready var resume_btn: Button = $CenterPanel/VBox/ButtonsRow/ResumeBtn

var _party: PartyState


func _ready() -> void:
	visible = false
	if panel != null:
		panel.add_theme_stylebox_override("panel", UiThemeHelper.make_panel_style(Color(0.06, 0.09, 0.17, 0.96), Color(0.88, 0.74, 0.44, 1.0), 2, 6))
	for b in [load_btn, resume_btn]:
		if b != null:
			UiThemeHelper.style_button(b)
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


func open_menu(party: PartyState) -> void:
	_party = party
	visible = true
	if feedback_label != null:
		feedback_label.text = "按 [Esc] 返回探索"
	refresh()
	if resume_btn != null:
		resume_btn.grab_focus()


func refresh() -> void:
	if _party == null:
		return
	var lines: PackedStringArray = PackedStringArray()
	lines.append("当前任务：%s" % _party.get_quest_objective_text())
	var eq_names := _party.get_owned_equipment_names()
	var eq_str := "、".join(eq_names) if not eq_names.is_empty() else "无（可在渊畔镇铁匠铺锻造）"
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

	if load_btn != null:
		load_btn.disabled = not SaveManager.has_save()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		AudioManager.play_sfx("ui_cancel")
		visible = false
		resume_requested.emit()
