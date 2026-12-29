class_name BeautyCornerDoorLink
extends Area3D
## Seamless black-fade door portal connecting BeautyCornerDemo <-> BeautyCornerTavernInterior.
## Shows a crisp floating [E] prompt when Player approaches; pressing interact fades cleanly & preserves weather!

static var pending_spawn_pos: Vector3 = Vector3.ZERO
static var pending_facing_row: int = 0
static var has_pending_spawn: bool = false

@export_file("*.tscn") var target_scene_path: String = ""
@export var target_spawn_pos: Vector3 = Vector3.ZERO
@export var target_facing_row: int = 0
@export var prompt_text: String = "[E] 推门进入酒馆"

var _player_inside: PlayerController = null
var _transitioning: bool = false
var _prompt_lbl: Label3D = null


static func apply_pending_spawn(root: Node) -> void:
	if not has_pending_spawn:
		return
	var player := root.get_node_or_null("Player") as PlayerController
	if player != null:
		player.global_position = pending_spawn_pos
		player.velocity = Vector3.ZERO
		player.facing_row = pending_facing_row
	has_pending_spawn = false


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	monitoring = true
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

	_prompt_lbl = Label3D.new()
	_prompt_lbl.name = "DoorPromptLabel"
	_prompt_lbl.text = prompt_text
	_prompt_lbl.position = Vector3(0.0, 2.05, 0.0)
	_prompt_lbl.font_size = 38
	_prompt_lbl.outline_size = 10
	_prompt_lbl.modulate = Color(1.0, 0.94, 0.72)
	_prompt_lbl.outline_modulate = Color(0.08, 0.06, 0.09)
	_prompt_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_prompt_lbl.no_depth_test = true
	_prompt_lbl.render_priority = 12
	_prompt_lbl.visible = false
	add_child(_prompt_lbl)

	# Fade-in smoothly if we just arrived through a door!
	call_deferred("_fade_in_on_arrival")


func _fade_in_on_arrival() -> void:
	var root := get_parent()
	if root != null and not root.has_meta("_bc_door_fade_done"):
		root.set_meta("_bc_door_fade_done", true)
		var cl := CanvasLayer.new()
		cl.layer = 90
		var rect := ColorRect.new()
		rect.color = Color(0.02, 0.02, 0.04, 1.0)
		rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cl.add_child(rect)
		root.add_child(cl)
		var tw := root.create_tween()
		tw.tween_property(rect, "color:a", 0.0, 0.30).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_callback(cl.queue_free)


func _on_body_entered(body: Node3D) -> void:
	if body is PlayerController:
		_player_inside = body as PlayerController
		if _prompt_lbl != null:
			_prompt_lbl.visible = true


func _on_body_exited(body: Node3D) -> void:
	if body == _player_inside:
		_player_inside = null
		if _prompt_lbl != null:
			_prompt_lbl.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if _transitioning or _player_inside == null or target_scene_path.is_empty():
		return
	if event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		_trigger_transition()


func _trigger_transition() -> void:
	_transitioning = true
	AudioManager.play_sfx("door", -8.0)
	var weather := get_node_or_null("../WeatherController") as Hd2dWeatherController
	if weather:
		weather.ambience.leaving = true
	if _player_inside != null:
		_player_inside.control_enabled = false
	if _prompt_lbl != null:
		_prompt_lbl.visible = false
	pending_spawn_pos = target_spawn_pos
	pending_facing_row = target_facing_row
	has_pending_spawn = true

	var cl := CanvasLayer.new()
	cl.layer = 95
	var rect := ColorRect.new()
	rect.color = Color(0.02, 0.02, 0.04, 0.0)
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl.add_child(rect)
	get_tree().root.add_child(cl)

	var tw := get_tree().create_tween()
	tw.tween_property(rect, "color:a", 1.0, 0.28).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		cl.queue_free()
		get_tree().change_scene_to_file(target_scene_path)
	)
