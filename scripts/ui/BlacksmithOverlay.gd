class_name BlacksmithOverlay
extends Control

signal shop_closed
signal buy_equipment_requested(equip_id: String)

@onready var panel: PanelContainer = $CenterPanel
@onready var gold_label: Label = $CenterPanel/VBox/GoldLabel
@onready var stock_list: VBoxContainer = $CenterPanel/VBox/StockList
@onready var msg_label: Label = $CenterPanel/VBox/MsgLabel
@onready var close_btn: Button = $CenterPanel/VBox/CloseBtn

var _party: PartyState


func _ready() -> void:
	visible = false
	if panel != null:
		panel.add_theme_stylebox_override("panel", UiThemeHelper.make_panel_style(Color(0.08, 0.08, 0.14, 0.96), Color(0.95, 0.68, 0.35, 1.0), 2, 6))
	if close_btn != null:
		UiThemeHelper.style_button(close_btn)
		close_btn.pressed.connect(func() -> void:
			AudioManager.play_sfx("ui_cancel")
			visible = false
			shop_closed.emit()
		)


func open_forge(party: PartyState) -> void:
	_party = party
	visible = true
	if msg_label != null:
		msg_label.text = "铁匠：想下深渊，没件趁手的精钢武器和护甲可不行！"
	refresh()
	if close_btn != null:
		close_btn.grab_focus()


func refresh() -> void:
	if _party == null:
		return
	if gold_label != null:
		gold_label.text = "当前金币：%d G" % _party.gold
	if stock_list == null:
		return
	for c in stock_list.get_children():
		c.queue_free()
	for eq in PartyState.EQUIPMENT_CATALOG:
		var eid: String = eq["id"]
		var price: int = int(eq["price"])
		var owned := _party.has_equipment(eid)
		var btn := Button.new()
		if owned:
			btn.text = "✓ [已装备] %s — %s" % [eq["name"], eq["desc"]]
		else:
			btn.text = "%s (%d G) — %s" % [eq["name"], price, eq["desc"]]
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		UiThemeHelper.style_button(btn)
		btn.disabled = owned or (_party.gold < price)
		btn.pressed.connect(func() -> void:
			AudioManager.play_sfx("victory", -7.0)
			buy_equipment_requested.emit(eid)
			if msg_label != null:
				msg_label.text = "锻造完成！已为小队自动装备【%s】（%s）！" % [eq["name"], eq["desc"]]
			refresh()
		)
		stock_list.add_child(btn)


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		AudioManager.play_sfx("ui_cancel")
		visible = false
		shop_closed.emit()
