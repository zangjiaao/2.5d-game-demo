class_name GuildBoardOverlay
extends Control

signal board_closed
signal claim_bounty_requested(bounty_id: String)

@onready var panel: PanelContainer = $CenterPanel
@onready var gold_label: Label = $CenterPanel/VBox/GoldLabel
@onready var bounty_list: VBoxContainer = $CenterPanel/VBox/BountyList
@onready var msg_label: Label = $CenterPanel/VBox/MsgLabel
@onready var close_btn: Button = $CenterPanel/VBox/CloseBtn

var _party: PartyState


func _ready() -> void:
	visible = false
	if panel != null:
		panel.add_theme_stylebox_override("panel", UiThemeHelper.make_panel_style(Color(0.06, 0.10, 0.18, 0.96), Color(0.88, 0.78, 0.44, 1.0), 2, 6))
	if close_btn != null:
		UiThemeHelper.style_button(close_btn)
		close_btn.pressed.connect(func() -> void:
			AudioManager.play_sfx("ui_cancel")
			visible = false
			board_closed.emit()
		)


func open_board(party: PartyState) -> void:
	_party = party
	visible = true
	if msg_label != null:
		msg_label.text = "探窟工会悬赏：击败对应魔物自动计入进度，达标后可在此一键领取赏金！"
	refresh()
	if close_btn != null:
		close_btn.grab_focus()


func refresh() -> void:
	if _party == null:
		return
	if gold_label != null:
		gold_label.text = "探窟小队金币：%d G" % _party.gold
	if bounty_list == null:
		return
	for c in bounty_list.get_children():
		c.queue_free()
	for b in PartyState.BOUNTY_CATALOG:
		var bid: String = b["id"]
		var prog := _party.get_bounty_progress(bid)
		var goal: int = int(b["goal"])
		var claimed := _party.is_bounty_claimed(bid)
		var is_ready := _party.can_claim_bounty(bid)
		var btn := Button.new()
		if claimed:
			btn.text = "✓ [已领奖] %s — %s" % [b["title"], b["desc"]]
		elif is_ready:
			btn.text = "★ [点击领奖!] %s (%d/%d) — 奖励 %d G + 补给" % [b["title"], prog, goal, int(b["gold"])]
		else:
			btn.text = "○ [进行中 %d/%d] %s — %s (赏金 %d G)" % [prog, goal, b["title"], b["desc"], int(b["gold"])]
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		UiThemeHelper.style_button(btn)
		btn.disabled = not is_ready
		btn.pressed.connect(func() -> void:
			AudioManager.play_sfx("victory", -6.0)
			claim_bounty_requested.emit(bid)
			if msg_label != null:
				msg_label.text = "已领取悬赏【%s】奖励：+%d G 与探窟补给！" % [b["title"], int(b["gold"])]
			refresh()
		)
		bounty_list.add_child(btn)


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		AudioManager.play_sfx("ui_cancel")
		visible = false
		board_closed.emit()
