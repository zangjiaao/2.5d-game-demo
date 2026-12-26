class_name ShopOverlay
extends Control

signal shop_closed
signal buy_requested(item_id: String, price: int)

@onready var panel: PanelContainer = $CenterPanel
@onready var gold_label: Label = $CenterPanel/VBox/GoldLabel
@onready var stock_list: VBoxContainer = $CenterPanel/VBox/StockList
@onready var msg_label: Label = $CenterPanel/VBox/MsgLabel
@onready var close_btn: Button = $CenterPanel/VBox/CloseBtn

const CATALOG := [
	{"id": "herb_potion", "name": "草药药水", "desc": "恢复 40 HP", "price": 20},
	{"id": "azure_dew", "name": "蓝晶露", "desc": "恢复 15 MP", "price": 25},
	{"id": "mega_potion", "name": "圣愈灵药", "desc": "恢复 90 HP + 15 MP", "price": 55},
]

var _party: PartyState


func _ready() -> void:
	visible = false
	if panel != null:
		panel.add_theme_stylebox_override("panel", UiThemeHelper.make_panel_style(Color(0.06, 0.09, 0.17, 0.96), Color(0.88, 0.74, 0.44, 1.0), 2, 6))
	if close_btn != null:
		UiThemeHelper.style_button(close_btn)
		close_btn.pressed.connect(func() -> void:
			AudioManager.play_sfx("ui_cancel")
			visible = false
			shop_closed.emit()
		)


func open_shop(party: PartyState) -> void:
	_party = party
	visible = true
	if msg_label != null:
		msg_label.text = "药师：欢迎光临！下潜深渊前多备些补给吧。"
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
	for entry in CATALOG:
		var iid: String = entry["id"]
		var price: int = int(entry["price"])
		var owned := _party.get_item_count(iid)
		var btn := Button.new()
		btn.text = "%s (%d G) — %s  [已持有: %d]" % [entry["name"], price, entry["desc"], owned]
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		UiThemeHelper.style_button(btn)
		btn.disabled = (_party.gold < price)
		btn.pressed.connect(func() -> void:
			AudioManager.play_sfx("ui_confirm")
			buy_requested.emit(iid, price)
			if msg_label != null:
				msg_label.text = "购买成功！获得【%s】×1。" % entry["name"]
			refresh()
		)
		stock_list.add_child(btn)


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		AudioManager.play_sfx("ui_cancel")
		visible = false
		shop_closed.emit()
