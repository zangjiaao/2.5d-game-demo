class_name TitleOverlay
extends Control

signal new_game_requested
signal continue_save_requested

@onready var cover_rect: TextureRect = $CoverRect
@onready var start_btn: Button = $MenuBox/StartBtn
@onready var continue_btn: Button = $MenuBox/ContinueBtn


func _ready() -> void:
	if cover_rect != null and ResourceLoader.exists("res://assets/art/keyart/cover_keyart.jpg"):
		cover_rect.texture = load("res://assets/art/keyart/cover_keyart.jpg")
	if start_btn != null:
		UiThemeHelper.style_button(start_btn)
		start_btn.pressed.connect(func() -> void:
			AudioManager.play_sfx("ui_confirm", -6.0)
			new_game_requested.emit()
		)
	if continue_btn != null:
		UiThemeHelper.style_button(continue_btn)
		continue_btn.pressed.connect(func() -> void:
			AudioManager.play_sfx("ui_confirm", -6.0)
			continue_save_requested.emit()
		)


func open_title(has_save: bool) -> void:
	visible = true
	if continue_btn != null:
		continue_btn.visible = has_save
	if start_btn != null:
		start_btn.grab_focus()
