class_name EmotionBubble
extends Node3D

const EMOTE_STYLES := {
	"!": {"text": "！", "color": Color(1.0, 0.36, 0.32)},
	"?": {"text": "？", "color": Color(0.42, 0.86, 1.0)},
	"...": {"text": "…", "color": Color(0.88, 0.90, 0.96)},
	"heart": {"text": "♥", "color": Color(1.0, 0.46, 0.68)},
	"music": {"text": "♪", "color": Color(1.0, 0.88, 0.38)},
	"star": {"text": "★", "color": Color(1.0, 0.90, 0.44)},
	"sweat": {"text": "💦", "color": Color(0.54, 0.88, 1.0)},
}

var _label: Label3D = null


static func spawn_over(target: Node3D, emote_key: String, duration: float = 1.45, height_y: float = 2.25) -> EmotionBubble:
	if target == null or not is_instance_valid(target):
		return null
	# Remove any existing active bubble on this actor so bubbles never stack messily
	var old := target.get_node_or_null("ActiveEmotionBubble")
	if old != null:
		old.queue_free()
	var bubble := EmotionBubble.new()
	bubble.name = "ActiveEmotionBubble"
	bubble.position = Vector3(0.0, height_y, 0.0)
	target.add_child(bubble)
	bubble.play(emote_key, duration)
	return bubble


func play(emote_key: String, duration: float = 1.45) -> void:
	var style: Dictionary = EMOTE_STYLES.get(emote_key, {"text": emote_key, "color": Color(1.0, 0.92, 0.55)})
	_label = Label3D.new()
	_label.text = String(style["text"])
	_label.font_size = 56
	_label.outline_size = 12
	_label.outline_modulate = Color(0.06, 0.08, 0.14, 0.96)
	_label.modulate = style["color"]
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.render_priority = 12
	_label.scale = Vector3(0.15, 0.15, 0.15)
	add_child(_label)

	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(_label, "scale", Vector3(1.12, 1.12, 1.12), 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_label, "position:y", 0.32, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.chain().tween_property(_label, "scale", Vector3(1.0, 1.0, 1.0), 0.10)
	tw.chain().tween_interval(maxf(0.2, duration - 0.55))
	tw.chain().tween_property(_label, "modulate:a", 0.0, 0.28)
	tw.finished.connect(func() -> void:
		if is_instance_valid(self):
			queue_free()
	)
