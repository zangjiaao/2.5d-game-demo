class_name DialogueBox
extends Control

signal dialogue_finished

@onready var panel: PanelContainer = $BoxPanel
@onready var speaker_label: Label = $BoxPanel/VBox/SpeakerLabel
@onready var body_label: RichTextLabel = $BoxPanel/VBox/BodyLabel
@onready var prompt_label: Label = $BoxPanel/VBox/PromptLabel

var _lines: PackedStringArray = PackedStringArray()
var _line_index: int = 0
var _revealing: bool = false
var _reveal_progress: float = 0.0
var _chars_per_sec: float = 42.0


func _ready() -> void:
	visible = false
	if panel != null:
		panel.add_theme_stylebox_override("panel", UiThemeHelper.make_panel_style(Color(0.06, 0.09, 0.17, 0.94), Color(0.88, 0.74, 0.44, 1.0), 2, 5))


func start_dialogue(speaker: String, lines: PackedStringArray) -> void:
	if lines.is_empty():
		dialogue_finished.emit()
		return
	_lines = lines
	_line_index = 0
	if speaker_label != null:
		speaker_label.text = "◆ " + speaker
	visible = true
	_show_current_line()


func _show_current_line() -> void:
	if body_label == null:
		return
	body_label.text = _lines[_line_index]
	body_label.visible_characters = 0
	_reveal_progress = 0.0
	_revealing = true
	if prompt_label != null:
		prompt_label.visible = false


func _process(delta: float) -> void:
	if not visible or not _revealing or body_label == null:
		return
	var total := body_label.get_total_character_count()
	_reveal_progress += delta * _chars_per_sec
	var count := mini(total, int(_reveal_progress))
	body_label.visible_characters = count
	if count >= total:
		_revealing = false
		if prompt_label != null:
			prompt_label.visible = true
			prompt_label.text = "▼ 按 [E / Enter / Space] 继续" if _line_index < _lines.size() - 1 else "◆ 按 [E / Enter / Space] 结束"


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("interact") or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		get_viewport().set_input_as_handled()
		AudioManager.play_sfx("ui_confirm", -9.0)
		if _revealing and body_label != null:
			body_label.visible_characters = body_label.get_total_character_count()
			_revealing = false
			if prompt_label != null:
				prompt_label.visible = true
		else:
			_line_index += 1
			if _line_index >= _lines.size():
				visible = false
				dialogue_finished.emit()
			else:
				_show_current_line()
