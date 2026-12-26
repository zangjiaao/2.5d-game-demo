class_name DialogueBox
extends Control

signal dialogue_finished

const PORTRAIT_PATHS := {
	"hero": "res://assets/art/portraits/portrait_hero.png",
	"eira": "res://assets/art/portraits/portrait_eira.png",
	"watcher": "res://assets/art/portraits/portrait_watcher.png",
}

const CG_PATHS := {
	"eira_rescue": "res://assets/art/cg/cg_eira_rescue.jpg",
	"town_overlook": "res://assets/art/cg/cg_town_overlook.jpg",
	"inverted_forest": "res://assets/art/cg/cg_inverted_forest.jpg",
}

@onready var cg_backdrop: ColorRect = get_node_or_null("CgBackdrop") as ColorRect
@onready var cg_image: TextureRect = get_node_or_null("CgBackdrop/CgImage") as TextureRect
@onready var panel: PanelContainer = $BoxPanel
@onready var portrait_panel: PanelContainer = get_node_or_null("BoxPanel/HBox/PortraitPanel") as PanelContainer
@onready var portrait_rect: TextureRect = get_node_or_null("BoxPanel/HBox/PortraitPanel/PortraitRect") as TextureRect
@onready var speaker_label: Label = get_node_or_null("BoxPanel/HBox/VBox/SpeakerLabel") as Label
@onready var body_label: RichTextLabel = get_node_or_null("BoxPanel/HBox/VBox/BodyLabel") as RichTextLabel
@onready var prompt_label: Label = get_node_or_null("BoxPanel/HBox/VBox/PromptLabel") as Label

var _lines: PackedStringArray = PackedStringArray()
var _line_index: int = 0
var _revealing: bool = false
var _reveal_progress: float = 0.0
var _chars_per_sec: float = 44.0


func _ready() -> void:
	visible = false
	if speaker_label == null:
		speaker_label = get_node_or_null("BoxPanel/VBox/SpeakerLabel") as Label
	if body_label == null:
		body_label = get_node_or_null("BoxPanel/VBox/BodyLabel") as RichTextLabel
	if prompt_label == null:
		prompt_label = get_node_or_null("BoxPanel/VBox/PromptLabel") as Label
	if panel != null:
		panel.add_theme_stylebox_override("panel", UiThemeHelper.make_panel_style(Color(0.05, 0.08, 0.16, 0.94), Color(0.90, 0.76, 0.46, 1.0), 2, 6))
	if portrait_panel != null:
		portrait_panel.add_theme_stylebox_override("panel", UiThemeHelper.make_panel_style(Color(0.08, 0.11, 0.20, 1.0), Color(0.90, 0.78, 0.48, 1.0), 2, 4))
	if cg_backdrop != null:
		cg_backdrop.visible = false


func _resolve_portrait_key(speaker: String, explicit_key: String) -> String:
	if not explicit_key.is_empty():
		return explicit_key
	if speaker.contains("艾拉") or speaker.contains("机械少女"):
		return "eira"
	if speaker.contains("维尔"):
		return "watcher"
	if speaker.contains("主角") or speaker.contains("流浪剑士"):
		return "hero"
	return ""


func start_dialogue(speaker: String, lines: PackedStringArray, cg_id: String = "", portrait_id: String = "") -> void:
	if lines.is_empty():
		dialogue_finished.emit()
		return
	_lines = lines
	_line_index = 0
	if speaker_label != null:
		speaker_label.text = "◆ " + speaker

	# Bind Character Portrait if matched
	var pkey := _resolve_portrait_key(speaker, portrait_id)
	if portrait_panel != null and portrait_rect != null:
		if PORTRAIT_PATHS.has(pkey) and ResourceLoader.exists(PORTRAIT_PATHS[pkey]):
			portrait_rect.texture = load(PORTRAIT_PATHS[pkey])
			portrait_panel.visible = true
		else:
			portrait_panel.visible = false

	# Bind Fullscreen Story CG Illustration if provided
	if cg_backdrop != null and cg_image != null:
		if CG_PATHS.has(cg_id) and ResourceLoader.exists(CG_PATHS[cg_id]):
			cg_image.texture = load(CG_PATHS[cg_id])
			cg_backdrop.visible = true
			cg_backdrop.modulate.a = 0.0
			var tw := create_tween()
			tw.tween_property(cg_backdrop, "modulate:a", 1.0, 0.35)
		else:
			cg_backdrop.visible = false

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
				if cg_backdrop != null:
					cg_backdrop.visible = false
				dialogue_finished.emit()
			else:
				_show_current_line()
