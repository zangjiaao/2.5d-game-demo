class_name DialogueBox
extends Control

signal dialogue_finished
signal script_actions_triggered(actions: Array)
signal emote_requested(emote_key: String, target_id: String)

const PORTRAIT_PATHS := {
	"hero": "res://assets/art/portraits/portrait_hero.png",
	"eira": "res://assets/art/portraits/portrait_eira.png",
	"watcher": "res://assets/art/portraits/portrait_will.png",
	"lino": "res://assets/art/portraits/portrait_lino.png",
	"noa": "res://assets/art/portraits/portrait_noa.png",
	"nalu": "res://assets/art/portraits/portrait_nalu.png",
	"fureta": "res://assets/art/portraits/portrait_fureta.png",
	"toby": "res://assets/art/portraits/portrait_toby.png",
	"mila": "res://assets/art/portraits/portrait_mila.png",
	"edwin": "res://assets/art/portraits/portrait_edwin.png",
	"bark": "res://assets/art/portraits/portrait_bark.png",
	"serena": "res://assets/art/portraits/portrait_serena.png",
	"will": "res://assets/art/portraits/portrait_will.png",
	"karlos": "res://assets/art/portraits/portrait_karlos.png",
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
@onready var choices_panel: PanelContainer = get_node_or_null("ChoicesPanel") as PanelContainer
@onready var choices_box: VBoxContainer = get_node_or_null("ChoicesPanel/ChoicesBox") as VBoxContainer

var _lines: PackedStringArray = PackedStringArray()
var _line_index: int = 0
var _revealing: bool = false
var _reveal_progress: float = 0.0
var _chars_per_sec: float = 44.0

var _runner: DialogueScriptRunner = null
var _awaiting_choice: bool = false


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
	if choices_panel != null:
		choices_panel.add_theme_stylebox_override("panel", UiThemeHelper.make_panel_style(Color(0.05, 0.08, 0.16, 0.96), Color(0.92, 0.78, 0.44, 1.0), 2, 6))
		choices_panel.visible = false
	if cg_backdrop != null:
		cg_backdrop.visible = false


func _resolve_portrait_key(speaker: String, explicit_key: String) -> String:
	if not explicit_key.is_empty():
		return explicit_key
	if speaker.contains("莉诺"):
		return "lino"
	if speaker.contains("诺亚"):
		return "noa"
	if speaker.contains("娜露"):
		return "nalu"
	if speaker.contains("芙蕾塔"):
		return "fureta"
	if speaker.contains("托比"):
		return "toby"
	if speaker.contains("米拉"):
		return "mila"
	if speaker.contains("艾德文") or speaker.contains("班长"):
		return "edwin"
	if speaker.contains("巴克"):
		return "bark"
	if speaker.contains("塞蕾娜") or speaker.contains("星陨卿"):
		return "serena"
	if speaker.contains("维尔") or speaker.contains("守渊卿"):
		return "will"
	if speaker.contains("卡洛斯") or speaker.contains("苍白卿"):
		return "karlos"
	if speaker.contains("艾拉") or speaker.contains("机械少女"):
		return "eira"
	if speaker.contains("主角") or speaker.contains("流浪剑士"):
		return "hero"
	return ""


func _apply_visuals(speaker: String, cg_id: String, portrait_id: String) -> void:
	if speaker_label != null:
		speaker_label.text = "◆ " + speaker

	var pkey := _resolve_portrait_key(speaker, portrait_id)
	if portrait_panel != null and portrait_rect != null:
		if PORTRAIT_PATHS.has(pkey) and ResourceLoader.exists(PORTRAIT_PATHS[pkey]):
			portrait_rect.texture = load(PORTRAIT_PATHS[pkey])
			portrait_panel.visible = true
		else:
			portrait_panel.visible = false

	if cg_backdrop != null and cg_image != null:
		if CG_PATHS.has(cg_id) and ResourceLoader.exists(CG_PATHS[cg_id]):
			cg_image.texture = load(CG_PATHS[cg_id])
			if not cg_backdrop.visible:
				cg_backdrop.visible = true
				cg_backdrop.modulate.a = 0.0
				var tw := create_tween()
				tw.tween_property(cg_backdrop, "modulate:a", 1.0, 0.35)
		else:
			cg_backdrop.visible = false


func start_dialogue(speaker: String, lines: PackedStringArray, cg_id: String = "", portrait_id: String = "") -> void:
	_runner = null
	_hide_choices()
	if lines.is_empty():
		dialogue_finished.emit()
		return
	_lines = lines
	_line_index = 0
	_apply_visuals(speaker, cg_id, portrait_id)
	visible = true
	_show_current_line()


func start_script(runner: DialogueScriptRunner) -> void:
	_runner = runner
	_hide_choices()
	if _runner == null or not _runner.is_active():
		_finish_all()
		return
	visible = true
	_present_script_node()


func _present_script_node() -> void:
	if _runner == null or not _runner.is_active():
		_finish_all()
		return
	_hide_choices()
	var node := _runner.get_current_node()
	var speaker := String(node.get("speaker", "旁白"))
	var portrait := String(node.get("portrait", ""))
	var cg := String(node.get("cg", ""))
	var emote := String(node.get("emote", ""))
	var emote_target := String(node.get("emote_target", ""))
	var sfx := String(node.get("sfx", ""))

	if not sfx.is_empty():
		AudioManager.play_sfx(sfx, -7.0)
	if not emote.is_empty():
		emote_requested.emit(emote, emote_target)

	var deferred := _runner.execute_current_node_actions()
	if not deferred.is_empty():
		script_actions_triggered.emit(deferred)

	var raw_lines: Array = node.get("lines", [])
	_lines = PackedStringArray()
	for ln in raw_lines:
		_lines.append(String(ln))
	_line_index = 0
	_apply_visuals(speaker, cg, portrait)

	if _lines.is_empty():
		_handle_node_lines_completed()
		return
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


func _hide_choices() -> void:
	_awaiting_choice = false
	if choices_panel != null:
		choices_panel.visible = false
	if choices_box != null:
		for c in choices_box.get_children():
			c.queue_free()


func _show_choices(choices: Array[Dictionary]) -> void:
	if choices_panel == null or choices_box == null:
		# Fallback if scene lacks ChoicesPanel
		_on_choice_picked(0)
		return
	for c in choices_box.get_children():
		c.queue_free()
	_awaiting_choice = true
	choices_panel.visible = true
	if prompt_label != null:
		prompt_label.visible = true
		prompt_label.text = "◆ 请用方向键或鼠标选择回复"

	var first_btn: Button = null
	for i in range(choices.size()):
		var ch: Dictionary = choices[i]
		var btn := Button.new()
		btn.text = "▸  " + String(ch.get("label", "继续"))
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.custom_minimum_size = Vector2(490, 0)
		btn.add_theme_font_size_override("font_size", 15)
		UiThemeHelper.style_button(btn)
		var idx := i
		btn.pressed.connect(func() -> void:
			AudioManager.play_sfx("ui_confirm", -7.0)
			_on_choice_picked(idx)
		)
		choices_box.add_child(btn)
		if first_btn == null:
			first_btn = btn
	if first_btn != null:
		first_btn.grab_focus()


func _on_choice_picked(idx: int) -> void:
	if _runner == null:
		_finish_all()
		return
	_hide_choices()
	var res := _runner.select_choice(idx)
	var deferred: Array = res.get("deferred_actions", [])
	if not deferred.is_empty():
		script_actions_triggered.emit(deferred)
	if res.get("finished", true):
		_finish_all()
	else:
		_present_script_node()


func _handle_node_lines_completed() -> void:
	if _runner == null:
		_finish_all()
		return
	var choices := _runner.get_visible_choices()
	if not choices.is_empty():
		_show_choices(choices)
		return
	var res := _runner.advance_after_lines()
	if res.get("finished", true):
		_finish_all()
	else:
		_present_script_node()


func _finish_all() -> void:
	_runner = null
	_hide_choices()
	visible = false
	if cg_backdrop != null:
		cg_backdrop.visible = false
	dialogue_finished.emit()


func _process(delta: float) -> void:
	if not visible or not _revealing or body_label == null:
		return
	var total := body_label.get_total_character_count()
	_reveal_progress += delta * _chars_per_sec
	var count := mini(total, int(_reveal_progress))
	body_label.visible_characters = count
	if count >= total:
		_revealing = false
		_on_line_fully_revealed()


func _on_line_fully_revealed() -> void:
	var is_last := _line_index >= _lines.size() - 1
	if is_last and _runner != null and not _runner.get_visible_choices().is_empty():
		_show_choices(_runner.get_visible_choices())
		return
	if prompt_label != null:
		prompt_label.visible = true
		var has_more := (not is_last) or (_runner != null and not String(_runner.get_current_node().get("next", "")).is_empty())
		prompt_label.text = "▼ 按 [E / Enter / Space] 继续" if has_more else "◆ 按 [E / Enter / Space] 结束"


func _unhandled_input(event: InputEvent) -> void:
	if not visible or _awaiting_choice:
		return
	if event.is_action_pressed("interact") or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		get_viewport().set_input_as_handled()
		AudioManager.play_sfx("ui_confirm", -9.0)
		if _revealing and body_label != null:
			body_label.visible_characters = body_label.get_total_character_count()
			_revealing = false
			_on_line_fully_revealed()
		else:
			_line_index += 1
			if _line_index >= _lines.size():
				_handle_node_lines_completed()
			else:
				_show_current_line()
