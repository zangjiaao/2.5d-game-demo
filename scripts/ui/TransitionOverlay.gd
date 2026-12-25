class_name TransitionOverlay
extends CanvasLayer

@onready var rect: ColorRect = $FadeRect


func _ready() -> void:
	if rect != null:
		rect.color = Color(0.03, 0.04, 0.08, 0.0)
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE


func fade_to_black(duration: float = 0.25) -> void:
	if rect == null:
		return
	var tw := create_tween()
	tw.tween_property(rect, "color:a", 1.0, duration)
	await tw.finished


func fade_from_black(duration: float = 0.25) -> void:
	if rect == null:
		return
	var tw := create_tween()
	tw.tween_property(rect, "color:a", 0.0, duration)
	await tw.finished
