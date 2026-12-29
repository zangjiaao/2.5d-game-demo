class_name OverworldHud
extends Control

@onready var panel: PanelContainer = $StatusPanel
@onready var members_vbox: VBoxContainer = $StatusPanel/VBox
@onready var quest_panel: PanelContainer = get_node_or_null("QuestPanel") as PanelContainer
@onready var zone_label: Label = get_node_or_null("QuestPanel/VBox/ZoneLabel") as Label
@onready var quest_label: Label = get_node_or_null("QuestPanel/VBox/QuestLabel") as Label
@onready var hint_panel: PanelContainer = $HintPanel
@onready var hint_label := hint_panel.get_child(0) as Label
@onready var default_hint := hint_label.text


func _ready() -> void:
	if panel != null:
		panel.add_theme_stylebox_override("panel", UiThemeHelper.make_panel_style())
	if quest_panel != null:
		quest_panel.add_theme_stylebox_override("panel", UiThemeHelper.make_panel_style(Color(0.06, 0.09, 0.17, 0.88), Color(0.82, 0.70, 0.42, 0.9), 2, 4))
	if hint_panel != null:
		hint_panel.add_theme_stylebox_override("panel", UiThemeHelper.make_panel_style(Color(0.06, 0.08, 0.15, 0.82), Color(0.68, 0.58, 0.36, 0.75), 1, 4))


func update_from_party(party: PartyState, zone_title: String = "") -> void:
	if party == null:
		return
	hint_label.text = "WASD 移动 · E 交互 · 1–3 天气 · T 时段 · Esc 背包" if party.current_zone_id in ["town", "tavern"] else default_hint
	if members_vbox != null:
		for c in members_vbox.get_children():
			c.queue_free()

		var header := Label.new()
		header.text = "探窟小队   |   金币: %d G" % party.gold
		header.add_theme_font_size_override("font_size", 14)
		header.add_theme_color_override("font_color", Color(0.98, 0.86, 0.48))
		members_vbox.add_child(header)

		for m in party.members:
			var mname := m.data.display_name if m.data != null else m.id
			var nl := Label.new()
			nl.text = "%s  Lv.%d  (EXP %d/%d)" % [mname, m.level, m.exp, m.exp_to_next_level()]
			nl.add_theme_font_size_override("font_size", 15)
			nl.add_theme_color_override("font_color", Color(0.97, 0.94, 0.84))
			members_vbox.add_child(nl)

			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 6)

			var hp_bar := ProgressBar.new()
			hp_bar.custom_minimum_size = Vector2(105, 13)
			hp_bar.max_value = m.max_hp
			hp_bar.value = m.hp
			UiThemeHelper.style_bar(hp_bar, Color(0.28, 0.78, 0.45))
			row.add_child(hp_bar)

			var hp_v := Label.new()
			hp_v.text = "%d/%d" % [m.hp, m.max_hp]
			hp_v.custom_minimum_size = Vector2(54, 0)
			hp_v.add_theme_font_size_override("font_size", 12)
			row.add_child(hp_v)

			var mp_bar := ProgressBar.new()
			mp_bar.custom_minimum_size = Vector2(72, 13)
			mp_bar.max_value = maxi(1, m.max_mp)
			mp_bar.value = m.mp
			UiThemeHelper.style_bar(mp_bar, Color(0.30, 0.62, 0.94))
			row.add_child(mp_bar)

			var mp_v := Label.new()
			mp_v.text = "%d" % m.mp
			mp_v.custom_minimum_size = Vector2(26, 0)
			mp_v.add_theme_font_size_override("font_size", 12)
			row.add_child(mp_v)

			members_vbox.add_child(row)

	if zone_label != null and not zone_title.is_empty():
		zone_label.text = "◆ " + zone_title
	if quest_label != null:
		var qtxt := party.get_quest_objective_text()
		if party.quests != null:
			var side_cnt := party.quests.get_active_side_quest_count()
			if side_cnt > 0:
				qtxt += "\n[进行中支线: %d 项 · 按 Esc 查看任务日志]" % side_cnt
		quest_label.text = qtxt
