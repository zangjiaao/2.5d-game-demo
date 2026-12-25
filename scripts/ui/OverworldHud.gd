class_name OverworldHud
extends Control

@onready var panel: PanelContainer = $StatusPanel
@onready var name_label: Label = $StatusPanel/VBox/NameLabel
@onready var hp_bar: ProgressBar = $StatusPanel/VBox/HpRow/HpBar
@onready var hp_label: Label = $StatusPanel/VBox/HpRow/HpValue
@onready var mp_bar: ProgressBar = $StatusPanel/VBox/MpRow/MpBar
@onready var mp_label: Label = $StatusPanel/VBox/MpRow/MpValue
@onready var hint_panel: PanelContainer = $HintPanel


func _ready() -> void:
	if panel != null:
		panel.add_theme_stylebox_override("panel", UiThemeHelper.make_panel_style())
	if hint_panel != null:
		hint_panel.add_theme_stylebox_override("panel", UiThemeHelper.make_panel_style(Color(0.06, 0.08, 0.15, 0.80), Color(0.68, 0.58, 0.36, 0.75), 1, 4))
	if hp_bar != null:
		UiThemeHelper.style_bar(hp_bar, Color(0.28, 0.78, 0.45))
	if mp_bar != null:
		UiThemeHelper.style_bar(mp_bar, Color(0.30, 0.62, 0.94))


func update_from_party(party: PartyState) -> void:
	if party == null:
		return
	var hero_name := party.hero_data.display_name if party.hero_data != null else "流浪剑士"
	if name_label != null:
		name_label.text = "%s   Lv.%d   (EXP %d/%d)" % [hero_name, party.level, party.exp, party.exp_to_next_level()]
	if hp_bar != null:
		hp_bar.max_value = party.max_hp
		hp_bar.value = party.hp
	if hp_label != null:
		hp_label.text = "%d / %d" % [party.hp, party.max_hp]
	if mp_bar != null:
		mp_bar.max_value = party.max_mp
		mp_bar.value = party.mp
	if mp_label != null:
		mp_label.text = "%d / %d" % [party.mp, party.max_mp]
