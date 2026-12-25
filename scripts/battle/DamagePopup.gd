class_name DamagePopup
extends Label3D


func setup(text_val: String, color: Color, is_crit: bool = false) -> void:
	text = text_val
	modulate = color
	font_size = 54 if is_crit else 42
	outline_size = 10
	outline_modulate = Color(0.06, 0.08, 0.14, 0.95)
	billboard = BaseMaterial3D.BILLBOARD_ENABLED
	no_depth_test = true


func play_and_free() -> void:
	var start_pos := position
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(self, "position", start_pos + Vector3(randf_range(-0.2, 0.2), 1.15, 0.0), 0.75).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(self, "modulate:a", 0.0, 0.35).set_delay(0.42)
	await tw.finished
	queue_free()
